extends Node3D
## グレネードの管理。投げる、飛ばす、爆発の範囲を計算する。
## 銃と同じく、相手への命中は投げた側の画面で決める。

const Grenade := preload("res://scripts/weapons/grenade.gd")
const GrenadeData := preload("res://scripts/weapons/grenade_data.gd")
const Dummy := preload("res://scripts/player/dummy.gd")
const Rules := preload("res://scripts/match/rules.gd")

const LIFT := 0.08

signal hit(shot: Dictionary)
signal cleared  # ラウンドやマップが変わった

var data: GrenadeData = preload("res://data/weapons/grenade.tres")
var titles := ["grenade", "burst"]  # 投げた知らせと、爆発の知らせの名前。メカの榴弾(shells.gd)では替える
var part := "grenade"              # 当たったときの部位の名前
var _main: Node
var _theirs := {}  # 投げた人の番号 -> 飛んでいるもの(古い順)


func setup(main: Node) -> void:
	_main = main
	main.player.threw.connect(_on_threw)
	Net.event_received.connect(_on_event)


func clear() -> void:
	for each in get_children():
		each.queue_free()
	_theirs.clear()
	cleared.emit()


func _on_threw(from: Vector3, velocity: Vector3) -> void:
	var each := _launch(from, velocity, true)
	each.burst.connect(_explode.bind(each))
	each.flew.connect(_main.smash_between)
	Net.send_event(titles[0], [_main.game.round_id, from, velocity])


func _launch(from: Vector3, velocity: Vector3, mine: bool) -> Node3D:
	var each := Grenade.new()
	each.data = data
	each.velocity = velocity
	each.mine = mine
	each.fuse = data.fuse
	add_child(each)
	each.global_position = from
	return each


func _explode(at: Vector3, from: Node = null) -> void:
	if from:
		from.queue_free()
	show_burst(at)
	_main.smash(_main.map.glass_near(at, data.radius))
	Net.send_event(titles[1], [_main.game.round_id, at])
	if _main.online() and not _main.game.hittable():
		return
	var space := get_world_3d().direct_space_state
	for target: Node3D in get_tree().get_nodes_in_group("targets"):  # 人と、ドローン
		if not target.reachable():
			continue
		var damage := blast(space, at, target.parts_in_world(), target.shield_plate(), data) * _power()
		damage = maxf(damage, _direct(target, from) * _power())
		if damage > 0.0:
			var shot := {"target": target, "part": part, "damage": damage, "walls": 0, "wall": 1.0, "end": at,
					"distance": at.distance_to(target.global_position + Vector3.UP * 0.9)}
			shot.killed = target.take_hit(shot)
			hit.emit(shot)
			Sfx.own("hit", -3.0)
	var player: Node = _main.player
	if not player.dead and player.protect <= 0.0:
		var own := blast(space, at, player.parts_in_world(), player.shield_plate(), data) * data.self_scale * _power()
		if own > 0.0:
			_main.game.report_self(own, player.health - own <= 0.001, at, part)


## 威力の倍率
func _power() -> float:
	return Rules.scale(Rules.OTHER)


## 直撃した相手が、爆風の代わりに受けるダメージ。グレネードにはない
func _direct(_target: Node, _from: Node) -> float:
	return 0.0


## 体の各部から爆発が見えるかを調べ、受けるダメージを出す。壁と盾は爆風を止める。
## parts: 世界の座標での各部の位置。plate: 盾の [位置と向き, 大きさ]。なければ空
static func blast(space: PhysicsDirectSpaceState3D, at: Vector3, parts: Array, plate: Array, data: GrenadeData) -> float:
	var open := 0
	var nearest := INF
	var middle := Vector3.ZERO
	for spot: Vector3 in parts:
		middle += spot / parts.size()
	# 床の小さな段差に隠れないよう、少し上から調べる。天井のすぐ下では、天井の中に入らないよう上げない
	var from := at + Vector3.UP * LIFT
	if _walled(space, at, from + Vector3.UP * 0.02):
		from = at
	for spot: Vector3 in parts:
		if from.distance_to(spot) > data.radius:
			continue
		if _walled(space, from, spot):
			continue
		# 壁に密着した人の腕などが、薄い壁の向こうへ出ていても、そこでは受けない
		var level := Vector3(middle.x, spot.y, middle.z)
		if _walled(space, middle, level) or _walled(space, level, spot):
			continue
		if not plate.is_empty():
			var reach := Dummy.ray_plate(plate[0], plate[1], from, (spot - from).normalized())
			if reach >= 0.0 and reach < from.distance_to(spot):
				continue
		open += 1
		nearest = minf(nearest, from.distance_to(spot))
	if open == 0:
		return 0.0
	var fade := 1.0 - clampf(inverse_lerp(data.full_radius, data.radius, nearest), 0.0, 1.0)
	return data.damage * pow(fade, data.curve) * lerpf(0.3, 1.0, open / float(parts.size()))


static func _walled(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	return not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Grenade.WORLD_MASK)).is_empty()


## at から dir へ、壁に当たるまでの距離。見た目が壁を突き抜けないようにする
func _room(at: Vector3, dir: Vector3, far: float) -> float:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + dir * far, Grenade.WORLD_MASK))
	return far if hit.is_empty() else maxf(0.02, at.distance_to(hit.position) - 0.02)


## 半径1の玉。大きさ wide まで広げたとき、壁のある向きは壁の手前で止まる形にする
func _ball(at: Vector3, wide: float) -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 28
	ball.rings = 14
	var arrays := ball.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i] *= _room(at, points[i].normalized(), wide) / wide
	arrays[Mesh.ARRAY_VERTEX] = points
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


func _on_event(title: String, d: Array, who: int) -> void:
	if not _main.online():
		return
	var flying: Array = _theirs.get_or_add(who, [])
	if title == titles[0] and d.size() == 3 and d[0] is int and d[1] is Vector3 and d[2] is Vector3 \
			and d[0] == _main.game.round_id and d[1].is_finite() and d[2].is_finite() and flying.size() < 8:
		flying.append(_launch(d[1], d[2], false))
		_heard(who, d[1])
	elif title == titles[1] and d.size() == 2 and d[0] is int and d[1] is Vector3 and d[1].is_finite() \
			and d[0] == _main.game.round_id:
		if not flying.is_empty():
			var first: Variant = flying.pop_front()
			if is_instance_valid(first):
				first.queue_free()
		show_burst(d[1])


func _heard(_who: int, from: Vector3) -> void:
	Sfx.at("throw", from, 12.0)


## 白い毛が飛び散る爆発。見た目だけ
func show_burst(at: Vector3) -> void:
	Sfx.at("burst", at, 90.0, 4.0)
	var root := Node3D.new()
	add_child(root)
	root.global_position = at
	for layer: Array in [[1.5, Color(1, 0.96, 0.9, 0.75), 0.22], [2.3, Color(1, 0.75, 0.82, 0.35), 0.4]]:
		var material := _glow(layer[1])
		var node := _part(root, _ball(at, layer[0]), material)
		node.scale = Vector3.ONE * 0.2
		var grow := root.create_tween().set_parallel()
		grow.tween_property(node, "scale", Vector3.ONE * layer[0], layer[2]).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		grow.tween_property(material, "albedo_color:a", 0.0, layer[2])
	for i in 26:
		var puff := SphereMesh.new()
		puff.radius = randf_range(0.03, 0.08)
		puff.height = puff.radius * 2.0
		puff.radial_segments = 8
		puff.rings = 4
		var material := _glow(Color(1, 1, 1, 0.95))
		var node := _part(root, puff, material)
		var away := Vector3(randf_range(-1, 1), randf_range(-0.1, 1), randf_range(-1, 1)).normalized()
		away *= _room(at, away, randf_range(1.2, 3.2))
		var fly := root.create_tween().set_parallel()
		fly.tween_property(node, "position", away, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		fly.tween_property(material, "albedo_color:a", 0.0, 0.7).set_ease(Tween.EASE_IN)
	var life := root.create_tween()
	life.tween_interval(0.8)
	life.tween_callback(root.queue_free)


func _glow(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	return material


func _part(root: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	return node

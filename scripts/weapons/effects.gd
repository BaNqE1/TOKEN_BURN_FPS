extends Node
## 弾の線と弾痕。

const MAX_MARKS := 160
var _marks: Array[Node] = []


## fiery: 炎上スラグ。だいだい色の線と、当たった所に火の粉
func show_shot(shot: Dictionary, muzzle: Vector3, fiery := false) -> void:
	for i: int in shot.marks.size():
		var mark: Array = shot.marks[i]
		var pierced: bool = i < shot.get("walls", 0) * 2  # 入った穴と、出た穴
		var quad := BoxMesh.new()
		quad.size = Vector3(0.075, 0.075, 0.004) if pierced else Vector3(0.035, 0.035, 0.004)
		var node := _spawn(quad, Color(0.98, 0.86, 0.6) if pierced else Color(0.04, 0.04, 0.04))
		if pierced:
			_splinters(mark[0], mark[1])
		var up := Vector3.RIGHT if absf(mark[1].y) > 0.9 else Vector3.UP
		node.look_at_from_position(mark[0], mark[0] + mark[1], up)
		_marks.append(node)
		if _marks.size() > MAX_MARKS:
			_marks.pop_front().queue_free()
	if fiery:
		_embers(shot.end, -shot.dir)
	var length := muzzle.distance_to(shot.end)
	if length < 1.5 or shot.dir.dot(shot.end - muzzle) <= 0.0:
		return
	var line := BoxMesh.new()
	line.size = Vector3(0.03, 0.03, length - 0.8) if fiery else Vector3(0.012, 0.012, length - 0.8)
	var tracer := _spawn(line, Color(1.0, 0.45, 0.08, 0.85) if fiery else Color(1.0, 0.85, 0.45, 0.55))
	var dir := (shot.end as Vector3 - muzzle) / length
	var up := Vector3.RIGHT if absf(dir.y) > 0.99 else Vector3.UP
	tracer.look_at_from_position(muzzle + dir * (length + 0.8) * 0.5, shot.end, up)
	get_tree().create_timer(0.07 if fiery else 0.035).timeout.connect(tracer.queue_free)


## 撃ち抜いた板から飛ぶ木くず
func _splinters(at: Vector3, out: Vector3) -> void:
	_burst(at, out, Vector3(0.02, 0.02, 0.09), Color(0.93, 0.74, 0.46), 9, 0.4)


## 炎上スラグが当たった所に、短い間だけ散る火の粉
func _embers(at: Vector3, out: Vector3) -> void:
	_burst(at, out, Vector3(0.035, 0.035, 0.07), Color(1.0, 0.5, 0.1), 20, 0.6)


func _burst(at: Vector3, out: Vector3, size: Vector3, color: Color, amount: int, life: float) -> void:
	var chip := BoxMesh.new()
	chip.size = size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	chip.material = material
	var burst := CPUParticles3D.new()
	burst.mesh = chip
	burst.amount = amount
	burst.lifetime = life
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.direction = out
	burst.spread = 38.0
	burst.initial_velocity_min = 2.0
	burst.initial_velocity_max = 5.0
	burst.particle_flag_align_y = false
	burst.scale_amount_min = 0.5
	add_child(burst)
	burst.global_position = at
	burst.restart()  # emitting は初めから true なので、入れ直しても粒が出ない
	get_tree().create_timer(life + 0.1).timeout.connect(burst.queue_free)


## 弾痕を全部消す。ラウンドの初めと、マップが変わるときに呼ぶ
func clear() -> void:
	for each in _marks:
		each.queue_free()
	_marks.clear()


func _spawn(mesh: Mesh, color: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

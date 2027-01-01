extends Node3D
## 球とカプセルだけの人形。大きさは固定で、姿勢に合わせて置き直すだけ。
## 当たり判定も同じ形・同じ位置から直接計算するので、見た目とずれない。

const BodyPose := preload("res://scripts/player/body_pose.gd")
const Figure := preload("res://scripts/player/figure.gd")
const Characters := preload("res://scripts/player/characters.gd")
const Melee := preload("res://scripts/weapons/melee.gd")
const TokiModel := preload("res://scripts/weapons/toki_model.gd")
const GunModels := preload("res://scripts/weapons/gun_models.gd")
const Mech := preload("res://scripts/player/mech.gd")

## 部位名 -> [半径, 両端の中心間の長さ]
const PARTS := {
	"head": [0.115, 0.0],
	"chest": [0.17, 0.12],
	"belly": [0.15, 0.06],
	"upper_arm_l": [0.055, BodyPose.UPPER_ARM], "upper_arm_r": [0.055, BodyPose.UPPER_ARM],
	"forearm_l": [0.05, BodyPose.FOREARM], "forearm_r": [0.05, BodyPose.FOREARM],
	"thigh_l": [0.08, BodyPose.THIGH], "thigh_r": [0.08, BodyPose.THIGH],
	"shin_l": [0.06, BodyPose.SHIN], "shin_r": [0.06, BodyPose.SHIN],
}

const RIGHT_GRIP := Vector3(0, -0.13, 0.07)  # 銃の位置から見た右手(body_pose.gd と同じ)

enum Body { DUMMY, PERSON }

@export var body := Body.DUMMY
@export var color := Color(1.0, 0.45, 0.1)

var pose := BodyPose.new()
var parts := {}
var gun := GunModels.create(0)
var gun_kind := 0     # gun_models.gd の番号
var guard := -1.0     # 盾の構え。1=構える 0=下げる。負なら盾を持っていない
var swing := -1.0     # 近接攻撃の進み具合 0..1。負なら振っていない
var mech: Mech        # 乗っているメカ。いなければ null。付け外しは mechs.gd
var _raise := 0.0     # 長い銃の銃口を、壁に刺さらないように上げている角度
var _cake: Node3D
var _shield: Node3D
var _segments := {}
var _radius := {}     # 部位名 -> 半径
var _figure: Figure    # body が PERSON のときだけ
var _painted: Variant  # paint() で決めた色。まだなら null


func _ready() -> void:
	add_to_group("people")
	_build()
	add_child(gun)  # 銃は見た目だけ。弾は当たらない
	apply_pose()


## 選ばれているキャラに作り直す
func rebuild() -> void:
	if _figure == null or _figure.title == Characters.current:
		return
	for old: Node in parts.values() + [_figure]:
		old.free()
	parts.clear()
	_radius.clear()
	_build()
	if _painted != null:
		_figure.paint(_painted)
	apply_pose()


func _build() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	var shape := {}
	if body == Body.PERSON:
		_figure = Figure.new()
		add_child(_figure)
		var segments := _figure.apply(pose)
		var radii := Characters.radii(_figure.title)
		for part_name: String in radii:
			shape[part_name] = [radii[part_name], segments[part_name][0].distance_to(segments[part_name][1])]
		# 判定の形は、当たった瞬間だけ薄く見せる
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Color(1, 1, 1, 0.45)
	else:
		shape = PARTS
	for part_name in shape:
		var radius: float = shape[part_name][0]
		_radius[part_name] = radius
		var mesh := CapsuleMesh.new()
		mesh.radius = radius
		mesh.height = shape[part_name][1] + radius * 2.0
		mesh.radial_segments = 16
		mesh.rings = 6
		var part := MeshInstance3D.new()
		part.name = part_name
		part.mesh = mesh
		part.material_override = material
		part.visible = _figure == null
		add_child(part)
		parts[part_name] = part


## 持っている銃の見た目を替える。拳銃では、両手を寄せて前へ伸ばす
func hold(kind: int) -> void:
	if kind == gun_kind:
		return
	gun_kind = kind
	var long: bool = kind in GunModels.LONG
	pose.reach = Vector3.ZERO if long else Vector3(-0.03, 0.03, -0.1)
	pose.left_grip = Vector3(0, -0.14, -0.19) if long else Vector3(-0.03, -0.15, 0.08)
	if kind in GunModels.TWIN:  # 前へ突き出した両手に1丁ずつ
		pose.reach = Vector3(0.05, 0.02, -0.27)
		pose.left_grip = Vector3(-TokiModel.APART, -0.13, 0.07)
	gun.queue_free()
	gun = GunModels.create(kind)
	pose.reach += gun.reach
	pose.left_grip += gun.support
	add_child(gun)


func apply_pose() -> void:
	pose.left_at = Vector3.INF
	pose.right_at = Vector3.INF
	pose.boots = 0.0
	if mech:
		Mech.seat(pose)
	_raise = lerpf(_raise, _wall_raise(), 0.3)
	var tip := Basis(Vector3.RIGHT, _raise)
	var grip := pose.head() + pose.look_basis() * (BodyPose.GUN + pose.reach + RIGHT_GRIP)
	if _raise > 0.01 and mech == null:
		pose.left_at = grip + pose.look_basis() * tip * (pose.left_grip - RIGHT_GRIP)
	if guard >= 0.0:
		var plate := pose.shield(guard)
		pose.left_at = plate * Vector3(-0.1, 0.02, 0.12)
		if gun_kind == GunModels.SHIELD:
			pose.right_at = plate * Vector3(0.14, -0.06, 0.12)
		if _shield == null:
			_shield = preload("res://models/shield.scn").instantiate()
			add_child(_shield)
		_shield.transform = plate
	var look := pose.look_basis()
	if swing >= 0.0:
		var at := pose.head()
		if _cake == null:
			_cake = Melee.make_cake()
			add_child(_cake)
		_cake.transform = Transform3D(look, at) * Melee.pose(swing, Melee.BODY_PATH)
		pose.right_at = _cake.transform.origin
	if _cake:
		_cake.visible = swing >= 0.0
	gun.visible = swing < 0.0 and mech == null
	if _shield:
		_shield.visible = guard >= 0.0
	_segments = _figure.apply(pose) if _figure else pose.segments()
	if mech:
		mech.follow(pose)
	gun.transform = Transform3D(look * tip, grip + look * tip * (gun.held - RIGHT_GRIP))
	for part_name in _segments:
		var from: Vector3 = _segments[part_name][0]
		var to: Vector3 = _segments[part_name][1]
		var up := (to - from).normalized() if from.distance_to(to) > 0.001 else Vector3.UP
		if up.y < 0.0:
			up = -up  # カプセルは上下対称。真下向きの計算の乱れを避ける
		var basis := Basis(Quaternion(Vector3.UP, up))
		parts[part_name].transform = Transform3D(basis, (from + to) * 0.5)


## 長い銃が目の前の壁に刺さらないように、銃口を上げる角度
func _wall_raise() -> float:
	if gun.barrel <= 0.0 or not is_inside_tree():
		return 0.0
	var look := pose.look_basis()
	var from := pose.head() + look * (BodyPose.GUN + pose.reach + RIGHT_GRIP)
	var start := pose.head()
	start.y = from.y
	var way := (from + look * Vector3.FORWARD * gun.barrel) - start
	var hit := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(global_transform * start, global_transform * (start + way), 1))
	if hit.is_empty():
		return 0.0
	var room := (global_transform * from).distance_to(hit.position) - 0.05
	return clampf(acos(clampf(room / gun.barrel, 0.0, 1.0)), 0.0, maxf(0.0, 1.45 - pose.pitch))


## 敵か味方かで色を変える(キャラだけ)
func paint(enemy: bool) -> void:
	_painted = enemy
	if _figure:
		_figure.paint(enemy)
	if mech:
		mech.set_enemy(enemy)


## 当たった部位を一瞬だけ白く光らせる
func flash_part(part_name: String) -> void:
	if not parts.has(part_name):  # 盾やグレネード
		return
	var part: MeshInstance3D = parts[part_name]
	if _figure:
		part.visible = true
		get_tree().create_timer(0.09).timeout.connect(func() -> void:
			if is_instance_valid(part):
				part.visible = false)
		return
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color(1, 0.95, 0.9)
	part.material_overlay = white
	get_tree().create_timer(0.09).timeout.connect(func() -> void:
		if is_instance_valid(part) and part.material_overlay == white:
			part.material_overlay = null)


## 弾が最初に当たる部位。外れたら空
func raycast(from: Vector3, dir: Vector3) -> Dictionary:
	var inverse := global_transform.affine_inverse()
	var o := inverse * from
	var d := (inverse.basis * dir).normalized()
	# 体から遠い弾は細かく調べない
	var center := Vector3(0, 0.9, 0)
	if (o + d * maxf(0.0, (center - o).dot(d))).distance_to(center) > (1.7 if mech == null else maxf(2.0, mech.parts.body.position.length() + 2.0)):
		return {}
	var out := {}
	var head := -1.0
	for part_name in _segments:
		var t := _ray_capsule(o, d, _segments[part_name][0], _segments[part_name][1], _radius[part_name])
		if t >= 0.0 and (out.is_empty() or t < out.distance):
			out = {"part": part_name, "distance": t}
		if part_name == "head":
			head = t
	if guard >= 0.0:
		var t := ray_plate(pose.shield(guard), BodyPose.SHIELD, o, d)
		if t >= 0.0 and (out.is_empty() or t < out.distance):
			out = {"part": "shield", "distance": t}
	return mech.raycast(o, d, out, head) if mech else out


## いま攻撃を受けられるか
func reachable() -> bool:
	return visible


## 世界の座標での、各部の中心
func parts_in_world() -> Array:
	var out := _segments.values().map(func(s: Array) -> Vector3: return global_transform * ((s[0] + s[1]) * 0.5))
	return out + mech.spots().map(func(at: Vector3) -> Vector3: return global_transform * at) if mech else out


var soaked := 0.0  # 直前の命中で、メカのシールドが実際に減った分。成績に使う


## メカに乗っていれば、シールドが受けて true。乗り手の体力は減らない
func soak(shot: Dictionary) -> bool:
	soaked = 0.0
	if mech == null:
		return false
	if not Mech.is_part(shot.part):  # 爆風とロールケーキ
		shot.part = Mech.BODY
	var ride := mech
	var before := ride.shield
	ride.take(shot.damage, shot.get("end", global_position + Vector3.UP * 1.5))
	soaked = before - ride.shield
	shot.left = ride.shield
	return true


## 盾の [位置と向き, 大きさ]。なければ空
func shield_plate() -> Array:
	return [global_transform * pose.shield(guard), BodyPose.SHIELD] if guard >= 0.0 else []


## 板に当たるまでの距離。外れと、板の中から撃ったときは -1
static func ray_plate(plate: Transform3D, size: Vector3, from: Vector3, dir: Vector3) -> float:
	var inverse := plate.affine_inverse()
	var o := inverse * from
	var d := inverse.basis * dir
	var enter := 0.0
	var leave := INF
	for axis in 3:
		var half := size[axis] * 0.5
		if absf(d[axis]) < 0.000001:
			if absf(o[axis]) > half:
				return -1.0
			continue
		var a := (-half - o[axis]) / d[axis]
		var b := (half - o[axis]) / d[axis]
		enter = maxf(enter, minf(a, b))
		leave = minf(leave, maxf(a, b))
	return enter if enter > 0.0 and enter <= leave else -1.0


## 当たるまでの距離。外れは -1
static func _ray_capsule(o: Vector3, d: Vector3, a: Vector3, b: Vector3, r: float) -> float:
	var ba := b - a
	var oa := o - a
	var baba := ba.dot(ba)
	if baba > 0.000001:
		var bard := ba.dot(d)
		var baoa := ba.dot(oa)
		var k2 := baba - bard * bard
		var k1 := baba * oa.dot(d) - baoa * bard
		var k0 := baba * oa.dot(oa) - baoa * baoa - r * r * baba
		var h := k1 * k1 - k2 * k0
		if h < 0.0:
			return -1.0
		if k2 > 0.000001:
			var t := (-k1 - sqrt(h)) / k2
			var y := baoa + t * bard
			if y > 0.0 and y < baba:
				return t
	var best := -1.0
	for end: Vector3 in [a, b]:
		var oc := o - end
		var half := oc.dot(d)
		var disc := half * half - oc.dot(oc) + r * r
		if disc >= 0.0:
			var t := -half - sqrt(disc)
			if t >= 0.0 and (best < 0.0 or t < best):
				best = t
	return best

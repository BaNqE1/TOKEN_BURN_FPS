extends Node3D
## 乗り込んだメカ。見た目、シールドの残り、当たり判定をひとまとめにして、人形(dummy.gd)の子にする。
## 判定は見えている三角形とシールドの形そのもの。脚は、乗り手の脚の動きについていく。

const MechData := preload("res://scripts/player/mech_data.gd")
const BodyPose := preload("res://scripts/player/body_pose.gd")
const SCENE := preload("res://models/mech.scn")
const BUBBLE := Vector3(0.41, 0.6, 0.41)          # シールドの、中心から端まで
const BUBBLE_AT := Vector3(0, 1.56, 0.0)
const BOOTS := 0.25                                # 乗り手の足の高さ
const ARM := Vector3(0.62, 1.0, 0.03)              # 腕のガトリングが上下に回る軸
const SPIN := Vector3(0.742, 0.983, 0)             # 砲身が回る軸
const GRIP := Vector3(0.265, 1.05, -0.18)          # 乗り手が握る所
const MUZZLE := Vector3(0.742, 0.983, -0.91)
const LAND_AT := 0.55                              # 呼んでから着地まで。call_time に対する割合
const BLUE := Color(0.3, 0.65, 1.0)
const RED := Color(1.0, 0.25, 0.2)
const HEAD := "mech_head"                          # 部位の名前。"mech" で始まるものは、シールドが受ける
const BODY := "mech"

signal hurt(from: Vector3)
signal broken

static var _shapes := {}  # 部品の名前 -> 三角形の判定
static var _rest := {}    # まっすぐ立った乗り手の脚

var data: MechData = preload("res://data/mech.tres")
var shield := data.shield
var boarding := data.call_time  # 0より大きい間は乗り込んでいる途中
var fall := 6.0                 # 降ってくる高さ。天井が低ければ、天井から
var side := 1                   # 次に撃つ腕
var parts := {}
var paint := ShaderMaterial.new()
var _bubble := MeshInstance3D.new()
var _beam := MeshInstance3D.new()
var _glow := ShaderMaterial.new()
var _kick := {"l": 0.0, "r": 0.0}
var _turn := {"l": 0.0, "r": 0.0}
var _age := 9.0
var _step := 0.0


static func is_part(part: String) -> bool:
	return part.begins_with(BODY)


## 乗っている間に使える操作だけを残す
static func limit(cmd: RefCounted, boarding_now: bool) -> RefCounted:
	var out: RefCounted = cmd.get_script().new()
	if not boarding_now:
		out.move = cmd.move
		out.jump = cmd.jump
	return out


func _init() -> void:
	paint.shader = preload("res://shaders/mech.gdshader")
	var scene := SCENE.instantiate()
	for part: MeshInstance3D in scene.get_children():
		scene.remove_child(part)
		part.owner = null
		paint.set_shader_parameter("paint", part.mesh.surface_get_material(0).albedo_texture)
		part.material_override = paint
		part.extra_cull_margin = 1.0
		add_child(part)
		parts[str(part.name)] = part
		if not _shapes.has(str(part.name)):
			_shapes[str(part.name)] = part.mesh.generate_triangle_mesh()
	scene.free()
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 48
	ball.rings = 24
	_glow.shader = preload("res://shaders/mech_shield.gdshader")
	_glow.set_shader_parameter("size", BUBBLE)
	_put(_bubble, ball, _glow, BUBBLE_AT)
	_bubble.scale = BUBBLE
	var pillar := CylinderMesh.new()
	pillar.top_radius = 0.75
	pillar.bottom_radius = 0.75
	pillar.height = 1.0
	pillar.cap_top = false
	pillar.cap_bottom = false
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.cull_mode = BaseMaterial3D.CULL_DISABLED
	_put(_beam, pillar, light, Vector3.ZERO)
	set_enemy(false)


func _put(node: MeshInstance3D, mesh: Mesh, material: Material, at: Vector3) -> void:
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func set_enemy(enemy: bool) -> void:
	paint.set_shader_parameter("enemy", float(enemy))
	_glow.set_shader_parameter("color", RED if enemy else BLUE)
	_beam.material_override.albedo_color = Color(RED if enemy else BLUE, 0.0)


## 乗り手の足と手の置き場所。体の形を決める前に呼ぶ
static func seat(pose: BodyPose) -> void:
	pose.boots = BOOTS
	pose.left_at = GRIP * Vector3(-1, 1, 1)
	pose.right_at = GRIP


func _process(delta: float) -> void:
	if boarding > 0.0:
		var before := progress()
		boarding = maxf(0.0, boarding - delta)
		if before < LAND_AT and progress() >= LAND_AT:
			Sfx.at("mech_land", global_position, 45.0, 2.0)
	_age += delta
	for arm: String in _kick:
		_kick[arm] = maxf(0.0, _kick[arm] - delta / 0.35)
		_turn[arm] = move_toward(_turn[arm], 0.0, delta * TAU)
	_glow.set_shader_parameter("left", shield / data.shield)
	_glow.set_shader_parameter("age", _age)
	_glow.set_shader_parameter("opening", clampf(progress() * 2.5, 0.0, 1.0))
	paint.set_shader_parameter("flash", exp(-_age * 14.0))
	_beam.visible = boarding > 0.0
	_beam.scale = Vector3(1, fall, 1)
	_beam.position.y = fall * 0.5
	_beam.material_override.albedo_color.a = 0.32 * sin(PI * clampf(progress() * 1.15, 0.0, 1.0))


## 乗り込みの進み具合 0..1
func progress() -> float:
	return 1.0 - boarding / data.call_time


## 乗り手の姿勢に合わせて、部品を動かす
func follow(pose: BodyPose) -> void:
	if _rest.is_empty():
		var still := BodyPose.new()
		still.eye_height = data.eye
		seat(still)
		_rest = still.segments()
	var t := clampf(progress() / LAND_AT, 0.0, 1.0)
	var drop := Vector3.UP * fall * (1.0 - t * t)
	var legs := pose.segments()
	var bob := Vector3(0, -0.035 * absf(sin(pose.phase)) * minf(1.0, pose.stride * 5.0), 0)
	parts.body.position = drop + bob
	for arm: String in ["l", "r"]:
		var mirror := Vector3(-1 if arm == "l" else 1, 1, 1)
		for bone: String in ["thigh_", "shin_"]:
			parts[bone + arm].transform = Transform3D(Basis.IDENTITY, drop) * _between(_rest[bone + arm], legs[bone + arm])
		# 腕は狙う向きへ上下し、撃つと下がる
		var aim := Basis(Vector3.RIGHT, clampf(pose.pitch, -0.6, 0.6) + _kick[arm] * 0.06)
		var at := ARM * mirror
		var gun := Transform3D(aim, drop + bob + at + aim * (Vector3(0, 0, 0.13) * _kick[arm] - at))
		parts["gun_" + arm].transform = gun
		var axis := SPIN * mirror
		var spin := Basis(Vector3.BACK, _turn[arm])
		parts["spin_" + arm].transform = gun * Transform3D(spin, axis - spin * axis)


## 線分 a を b へ重ねる動き
static func _between(a: Array, b: Array) -> Transform3D:
	var turn := Basis(Quaternion((a[1] - a[0]).normalized(), (b[1] - b[0]).normalized()))
	return Transform3D(turn, b[0] - turn * a[0])


## 足音を鳴らす番か。片足ごとに1回
func stepped(phase: float, stride: float) -> bool:
	var now := signf(sin(phase))
	var out := now != _step and _step != 0.0 and stride > 0.05
	_step = now
	return out


func shoot() -> void:
	var arm := "r" if side > 0 else "l"
	_kick[arm] = 1.0
	_turn[arm] = TAU / 3.0
	side = -side


## 次に撃つ砲口
func muzzle() -> Vector3:
	return parts["gun_" + ("r" if side > 0 else "l")].global_transform * (MUZZLE * Vector3(side, 1, 1))


# ---- シールドと当たり判定 ----

## ダメージを受ける。足りない分は乗り手へ通さない
func take(damage: float, from: Vector3) -> void:
	if shield <= 0.0:
		return
	shield = maxf(0.0, shield - clampf(damage, 0.0, data.shield))
	if shield <= 0.001:
		shield = 0.0
	_age = 0.0
	_glow.set_shader_parameter("hit", to_local(from) - BUBBLE_AT)
	hurt.emit(from)
	if shield == 0.0:
		broken.emit()


## 人形の座標での弾の線。body は体に当たった結果、head は頭までの距離(当たらなければ -1)
func raycast(o: Vector3, d: Vector3, body: Dictionary, head: float) -> Dictionary:
	var near: float = body.get("distance", INF)
	var metal := INF
	for title: String in parts:
		var inverse: Transform3D = parts[title].transform.affine_inverse()
		var hit: Dictionary = _shapes[title].intersect_ray(inverse * o, inverse.basis * d)
		if not hit.is_empty():
			metal = minf(metal, o.distance_to(parts[title].transform * (hit.position as Vector3)))
	near = minf(near, metal)
	var a := (o - BUBBLE_AT) / BUBBLE
	var b := d / BUBBLE
	var half := a.dot(b) / b.length_squared()
	var inside := half * half - (a.length_squared() - 1.0) / b.length_squared()
	if inside >= 0.0 and -half - sqrt(inside) >= 0.0:
		near = minf(near, -half - sqrt(inside))
	if near == INF:
		return {}
	return {"part": HEAD if head >= 0.0 and head < metal else BODY, "distance": near}


## 爆風が届くかを調べる点。人形の座標
func spots() -> Array:
	return [parts.body.transform * Vector3(0, 1.25, 0.2), parts.gun_l.transform * (ARM * Vector3(-1, 1, 1)), parts.gun_r.transform * ARM]

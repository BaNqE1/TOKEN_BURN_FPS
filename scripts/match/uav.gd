extends Node3D
## 上空を回るUAV(アヤネのヘリコプター)1機。見た目、音、体力、当たり判定。
## どこにいるかは飛び始めてからの秒数だけで決まるので、位置は送らない。
## 判定は、回る羽根を除いた見えている形そのもの。人形(dummy.gd)と同じ呼び方で弾が当たる。

const UavData := preload("res://scripts/match/uav_data.gd")
const SCENE := preload("res://models/uav.scn")
const PART := "uav_body"
const SIZE := 4.6                  # 中心からこれより遠くには、形がない(m)
const ARRIVE := 2.5                # 上から降りてきて、いつもの高さに着くまで(秒)
const ROTOR := Vector3(0, 0, -0.825)
const TAIL := Vector3(0.221, 0.941, 3.366)
const BLUE := Color(0.45, 0.8, 1.0)

signal hurt(damage: float)         # 自分の弾や爆風が当たった

static var _shape: TriangleMesh

var data: UavData = preload("res://data/uav.tres")
var owner_id := 0
var serial := 0                    # 出した人ごとの通し番号
var health := data.health
var age := 0.0
var mine := false
var enemy := false
var radius := 8.0                  # 回る輪の半径
var start := 0.0                   # 飛び始める向き(ラジアン)
var quiet := 0.0                   # 最後に知らせが届いてからの秒数
var can_hit := func() -> bool: return false
var _parts := {}
var _paint := ShaderMaterial.new()
var _flash := 0.0
var _chop := 0.0
var _tag: Label3D


func _ready() -> void:
	add_to_group("targets")
	_paint.shader = preload("res://shaders/mech.gdshader")
	_paint.set_shader_parameter("enemy", float(enemy))
	var scene := SCENE.instantiate()
	for part: MeshInstance3D in scene.get_children():
		scene.remove_child(part)
		part.owner = null
		_paint.set_shader_parameter("paint", part.mesh.surface_get_material(0).albedo_texture)
		part.material_override = _paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # 上空の影が床を横切り続けないように
		add_child(part)
		_parts[String(part.name)] = part
	scene.free()
	_parts.rotor.position = ROTOR
	_parts.tail.position = TAIL
	if _shape == null:
		_shape = _parts.body.mesh.generate_triangle_mesh()
	if not enemy:  # 味方が撃たないように、壁越しにも見える印
		_tag = Label3D.new()
		_tag.text = "UAV\n▼"
		_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_tag.no_depth_test = true
		_tag.fixed_size = true
		_tag.pixel_size = 0.0008
		_tag.font_size = 30
		_tag.outline_size = 10
		_tag.modulate = BLUE
		_tag.position.y = 2.2
		add_child(_tag)
	_place()


func left() -> float:
	return maxf(0.0, data.life_time - age)


## いまの秒数での位置と向き。輪の内側へ少し傾けて回る
func _place() -> void:
	var turn := start + age * data.speed / radius
	var down := 1.0 - pow(1.0 - clampf(age / ARRIVE, 0.0, 1.0), 2.0)
	position = Vector3(cos(turn) * radius, data.altitude + 9.0 * (1.0 - down) + 0.25 * sin(age * 1.3), sin(turn) * radius)
	basis = Basis.looking_at(Vector3(-sin(turn), 0, cos(turn))) * Basis(Vector3.BACK, -0.14) * Basis(Vector3.RIGHT, -0.06)


func _process(delta: float) -> void:
	quiet += delta
	age += delta
	_place()
	_parts.rotor.rotation.y = fmod(age * 27.0, TAU)
	_parts.tail.rotation.x = fmod(age * 33.0, TAU)
	_flash = maxf(0.0, _flash - delta / 0.12)
	_paint.set_shader_parameter("flash", _flash)
	_chop -= delta
	if _chop <= 0.0:
		_chop = 0.9
		Sfx.at("uav_rotor", global_position, 55.0, -5.0).pitch_scale = 1.0


## ダメージを受ける。落ちたら true
func take(damage: float) -> bool:
	health = maxf(0.0, health - clampf(damage, 0.0, data.health))
	_flash = 1.0
	Sfx.at("clang", global_position, 34.0, -2.0)
	return health <= 0.001


# ---- 人形(dummy.gd)と同じ呼び方 ----

func reachable() -> bool:
	return health > 0.001 and not is_queued_for_deletion() and can_hit.call()


func raycast(from: Vector3, dir: Vector3) -> Dictionary:
	if not reachable():
		return {}
	var near := (global_position - from).dot(dir)
	if near < -SIZE or (from + dir * near).distance_to(global_position) > SIZE:
		return {}
	var inverse := global_transform.affine_inverse()
	var hit := _shape.intersect_ray(inverse * from, (inverse.basis * dir).normalized())
	return {} if hit.is_empty() else {"part": PART, "distance": from.distance_to(global_transform * (hit.position as Vector3))}


func parts_in_world() -> Array:
	return [global_position, global_transform * Vector3(0, 0, -2.2), global_transform * Vector3(0, 0, 2.2)]


func shield_plate() -> Array:
	return []


## 人を倒したことにはならないので、いつも false
func take_hit(shot: Dictionary) -> bool:
	shot.part = PART
	shot.left = maxf(0.0, health - shot.damage)
	hurt.emit(shot.damage)
	return false


func flash_part(_part: String) -> void:
	_flash = 1.0

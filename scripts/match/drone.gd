extends Node3D
## 飛んでいるドローン1機。見た目、音、体力、当たり判定。動かすのは出した人の画面で、ほかの人の画面では届いた位置を追う。
## 判定は、プロペラを除いた見えている形そのもの。人形(dummy.gd)と同じ呼び方で、弾、爆風、近接攻撃が当たる。

const DroneData := preload("res://scripts/match/drone_data.gd")
const SCENE := preload("res://models/drone.scn")
const PART := "drone_body"         # 撃たれたときの部位の名前。"drone" は、ドローンに撃たれたとき
const ROTOR := 0.336               # プロペラの軸。中心から左右へ(m)
const PODS := [Vector3(-0.336, 0.0, 0.0), Vector3(0.336, 0.0, 0.0)]
const CATCH_UP := 14.0             # ほかの人の画面で、届いた位置へ寄る速さ
const BLUE := Color(0.45, 0.8, 1.0)

enum { PATROL, CHASE, LOCK }       # 見回り、追跡、狙いを付けた

signal hurt(damage: float)         # 自分の弾や爆風が当たった

static var _shape: TriangleMesh

var data: DroneData = preload("res://data/drone.tres")
var owner_id := 0
var serial := 0                    # 出した人ごとの通し番号。古い機体への知らせを見分ける
var health := data.health
var left := data.life_time
var mine := false
var enemy := false
var mode := PATROL
var velocity := Vector3.ZERO
var yaw := 0.0
var quiet := 0.0                   # 最後に知らせが届いてからの秒数
var can_hit := func() -> bool: return false
var _goal := Vector3.ZERO
var _goal_yaw := 0.0
var _body: MeshInstance3D
var _rotors: Array[MeshInstance3D] = []
var _model := Node3D.new()
var _paint := ShaderMaterial.new()
var _age := 0.0
var _flash := 0.0
var _beep := 0.3
var _side := 1


func _ready() -> void:
	add_to_group("targets")
	add_child(_model)
	_paint.shader = preload("res://shaders/mech.gdshader")
	_paint.set_shader_parameter("enemy", float(enemy))
	var scene := SCENE.instantiate()
	for part: MeshInstance3D in scene.get_children():
		scene.remove_child(part)
		part.owner = null
		_paint.set_shader_parameter("paint", part.mesh.surface_get_material(0).albedo_texture)
		part.material_override = _paint
		_model.add_child(part)
		if part.name == "body":
			_body = part
		else:
			_rotors.append(part)
	scene.free()
	if _shape == null:
		_shape = _body.mesh.generate_triangle_mesh()
	if not enemy:  # 味方が撃たないように、壁越しにも見える印
		var tag := Label3D.new()
		tag.text = "▼"
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.no_depth_test = true
		tag.fixed_size = true
		tag.pixel_size = 0.0011
		tag.font_size = 34
		tag.outline_size = 10
		tag.modulate = BLUE
		tag.position.y = 0.55
		add_child(tag)
	rotation.y = yaw
	_goal = global_position
	_goal_yaw = yaw


## 届いた知らせ
func follow(at: Vector3, turn: float, speed: Vector3, now: int) -> void:
	quiet = 0.0
	if at.distance_to(global_position) > 4.0:
		global_position = at
	_goal = at
	_goal_yaw = turn
	velocity = speed
	set_mode(now)


func set_mode(now: int) -> void:
	if now == LOCK and mode != LOCK:  # 狙われた合図。撃たれる前に鳴る
		Sfx.at("drone_lock", global_position, 30.0, 1.0)
	if now != mode:
		_beep = minf(_beep, 0.25)
	mode = now


func _process(delta: float) -> void:
	_age += delta
	quiet += delta
	if not mine:
		if quiet < 0.25:
			_goal += velocity * delta
		global_position = global_position.lerp(_goal, 1.0 - exp(-CATCH_UP * delta))
		yaw = lerp_angle(yaw, _goal_yaw, 1.0 - exp(-CATCH_UP * delta))
	rotation.y = yaw
	# 進む向きへ傾き、ゆっくり上下する。大きくは動かさず、狙った所に当たるようにする
	var flow := Basis(Vector3.UP, yaw).inverse() * velocity
	var lean := Vector3(clampf(flow.z * 0.05, -0.25, 0.25), 0, clampf(-flow.x * 0.05, -0.25, 0.25))
	_model.rotation = _model.rotation.lerp(lean, 1.0 - exp(-6.0 * delta))
	_model.position.y = 0.04 * sin(_age * 2.6)
	var open := smoothstep(0.0, 0.5, _age)
	_model.scale = Vector3.ONE * lerpf(0.3, 1.0, open)
	for i in _rotors.size():
		var axis := Vector3(ROTOR * (-1 if _rotors[i].name == "rotor_l" else 1), 0, 0)
		var spin := Basis(Vector3.UP, _age * 31.0 * (1 if i == 0 else -1))
		_rotors[i].transform = Transform3D(spin, axis - spin * axis)
	_flash = maxf(0.0, _flash - delta / 0.12)
	_paint.set_shader_parameter("flash", _flash)
	_beep -= delta
	if _beep <= 0.0:  # 見回りはゆっくり、追っている間は速く、少しだけ高く鳴る
		_beep = 1.0 if mode == PATROL else 0.5
		Sfx.at("drone_beep", global_position, 20.0 if mode == PATROL else 26.0, -5.0).pitch_scale = 1.0 if mode == PATROL else 1.12


## 撃つ所。左右のポッドから交互に
func muzzle() -> Vector3:
	_side = -_side
	return _model.global_transform * Vector3(ROTOR * _side, 0.0, -0.42)


## ダメージを受ける。落ちたら true
func take(damage: float) -> bool:
	health = maxf(0.0, health - clampf(damage, 0.0, data.health))
	_flash = 1.0
	Sfx.at("clang", global_position, 20.0, -4.0)
	return health <= 0.001


# ---- 人形(dummy.gd)と同じ呼び方 ----

func reachable() -> bool:
	return health > 0.001 and not is_queued_for_deletion() and can_hit.call()


func raycast(from: Vector3, dir: Vector3) -> Dictionary:
	if not reachable():
		return {}
	var inverse := _body.global_transform.affine_inverse()
	var hit := _shape.intersect_ray(inverse * from, (inverse.basis * dir).normalized())
	return {} if hit.is_empty() else {"part": PART, "distance": from.distance_to(_body.global_transform * (hit.position as Vector3))}


func parts_in_world() -> Array:
	return [global_position] + PODS.map(func(at: Vector3) -> Vector3: return _body.global_transform * at)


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

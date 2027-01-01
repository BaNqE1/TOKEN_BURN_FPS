extends "res://scripts/map/door.gd"
## 炉を囲む4枚の隔壁。エリアが開く15秒に合わせて、床へ沈む。途中で復活するモードでは、初めから開いている。
## 動きは時刻だけで決まる。沈むだけなので、人を挟まない。

const Parts := preload("res://scripts/map/burner_props.gd")
const Modes := preload("res://scripts/match/modes.gd")
const HALF := 4.3
const TALL := 2.6
const THICK := 0.3
const FALL := 1.4     # 沈みきるまで(秒)
const WARN := 3.0     # 開く何秒前から警報が鳴るか

var map: Node3D
var body := AnimatableBody3D.new()
var _sparks := CPUParticles3D.new()
var _told := 0


func _ready() -> void:
	collision_layer = 0
	body.sync_to_physics = false
	add_child(body)
	var build := Parts.new()
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI / 2)
		var wide := HALF * 2 + THICK if side % 2 == 0 else HALF * 2 - THICK
		var shape := BoxShape3D.new()
		shape.size = (turn * Vector3(wide, TALL, THICK)).abs()
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = turn * Vector3(0, -TALL / 2, HALF)
		body.add_child(collider)
		build.box(collider.position, shape.size, Parts.PLATE, Vector3.ZERO, false)
		for face: int in [-1, 1]:
			var out := HALF + (THICK / 2 + 0.01) * face
			var count := 14
			for i in count:
				build.box(turn * Vector3((i + 0.5) * wide / count - wide / 2, -0.14, out), (turn * Vector3(wide / count, 0.28, 0.02)).abs(), Parts.MUSTARD if i % 2 == 0 else Parts.DARK, Vector3.ZERO, false)
			for i in 4:
				var x := (i - 1.5) * 2.1
				build.box(turn * Vector3(x, -1.35, out), (turn * Vector3(1.8, 1.6, 0.02)).abs(), Parts.PLATE.lightened(0.08), Vector3.ZERO, false)
				build.glow(turn * Vector3(x, -1.35, out + 0.012 * face), (turn * Vector3(1.1, 0.07, 0.01)).abs(), Parts.FIRE)
			build.box(turn * Vector3(0, -2.5, out), (turn * Vector3(wide, 0.2, 0.03)).abs(), Parts.DARK, Vector3.ZERO, false)
	var visual := MeshInstance3D.new()
	visual.mesh = build._finish()[0]
	body.add_child(visual)
	var bit := BoxMesh.new()
	bit.size = Vector3.ONE * 0.035
	bit.material = StandardMaterial3D.new()
	bit.material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bit.material.albedo_color = Parts.FIRE
	_sparks.mesh = bit
	_sparks.amount = 90
	_sparks.lifetime = 1.3
	_sparks.one_shot = true
	_sparks.explosiveness = 0.7
	_sparks.emitting = false
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_sparks.emission_box_extents = Vector3(HALF, 0.05, HALF)
	_sparks.direction = Vector3.UP
	_sparks.spread = 40.0
	_sparks.initial_velocity_min = 1.5
	_sparks.initial_velocity_max = 4.0
	_sparks.position.y = 0.1
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sparks)
	reset()


static func open_at() -> float:
	return Modes.config.zone_appear_time


func reset() -> void:
	is_open = false
	_told = 0
	_t = _goal()
	_set_body()


func _goal() -> float:
	return 1.0 if is_open or Modes.respawning() else clampf((map.time - open_at()) / FALL, 0.0, 1.0)


func _set_body() -> void:
	body.position.y = lerpf(TALL, -0.02, _t * _t)


func move_to(open: bool) -> void:
	is_open = open


func occupied(_spots: Array) -> bool:
	return false


func _physics_process(_delta: float) -> void:
	var left: float = open_at() - map.time
	if not Modes.respawning() and _told < 1 and left <= WARN and left > 0.0:
		_told = 1
		Sfx.at("mech_alarm", to_global(Vector3.UP * 3), 45.0)
	var goal := _goal()
	if goal == _t:
		return
	if _told < 2 and goal > 0.0 and goal < 1.0:
		_told = 2
		_sparks.restart()
		Sfx.at("mech_land", to_global(Vector3.UP), 45.0).pitch_scale = 0.7
	_t = goal
	_set_body()

extends "res://scripts/map/door.gd"
## カーニバルの山車。太鼓を鳴らすと、地点の西の端と東の端の間を動く。大きな動く遮蔽で、台の上にも乗れる。
## 自分は見えない。中の _car が動く。人はひかず、押しのける。

const Mover := preload("res://scripts/map/brazil_mover.gd")
const Parts := preload("res://scripts/map/brazil_props.gd")
const RIDE := 3.2    # 端から端までの秒数
const BEATS := [1.0, 0.0, 0.5, 0.5, 0.8, 0.0, 0.6, 0.4]  # 太鼓の強さ

var reach := 5.2     # 真ん中から端まで
var car: Mover
var _confetti := CPUParticles3D.new()
var _beat := 0


func _ready() -> void:
	collision_layer = 0
	car = Mover.new("float", [[Vector3(0, Parts.FLOAT.y / 2, 0), Parts.FLOAT], [Vector3(0, 1.95, 0), Vector3(0.7, 1.8, 1.7)]], Parts.FLOAT)
	add_child(car)
	var bit := BoxMesh.new()
	bit.size = Vector3(0.07, 0.01, 0.05)
	bit.material = StandardMaterial3D.new()
	bit.material.vertex_color_use_as_albedo = true
	_confetti.mesh = bit
	_confetti.amount = 50
	_confetti.lifetime = 2.2
	_confetti.position.y = 3.0
	_confetti.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_confetti.emission_box_extents = Vector3(1.8, 0.1, 0.8)
	_confetti.spread = 70.0
	_confetti.initial_velocity_min = 1.0
	_confetti.initial_velocity_max = 2.4
	_confetti.gravity = Vector3.DOWN * 2.6
	_confetti.angular_velocity_max = 400.0
	_confetti.angle_max = 360.0
	var paint := Gradient.new()
	paint.set_color(0, Parts.FLAG_YELLOW)
	paint.set_color(1, Parts.FLAG_GREEN.lightened(0.2))
	paint.add_point(0.5, Parts.CREAM)
	_confetti.color_initial_ramp = paint
	_confetti.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(_confetti)
	reset()


func reset() -> void:
	is_open = starts_open
	_t = 1.0 if is_open else 0.0
	_beat = 0
	position = closed_at
	_confetti.emitting = false
	if car.is_inside_tree():
		car.go(spot())


## _t のときの、台の位置。閉=-X の端、開=+X の端
func spot() -> Vector3:
	return Vector3(lerpf(-reach, reach, smoothstep(0.0, 1.0, _t)), 0, 0)


func move_to(open: bool) -> void:
	is_open = open


func occupied(_spots: Array) -> bool:
	return false


func _physics_process(delta: float) -> void:
	var goal := 1.0 if is_open else 0.0
	_confetti.emitting = _t != goal
	if _t == goal:
		_beat = 0
		return
	_t = move_toward(_t, goal, delta / RIDE)
	car.go(spot())
	_beat += 1
	if _beat % 16 == 1:  # 動く間、サンバの太鼓が鳴る
		var hard: float = BEATS[_beat / 16 % BEATS.size()]
		if hard > 0.0:
			Sfx.at("impact", car.global_position + Vector3.UP, 45.0, linear_to_db(hard) + 3.0).pitch_scale = 0.35 if hard > 0.7 else 0.6

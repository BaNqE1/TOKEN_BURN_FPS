extends "res://scripts/map/door.gd"
## 風船でつり上げた垂れ幕。風船を撃つか、ひもを引く(F)と、大通りいっぱいに幕が下りて見通しを切る。
## 幕は弾も人も素通しする。開いている = 幕が下りている。時間がたつとホストが閉じて、風船が戻る。

const Parts := preload("res://scripts/map/park_props.gd")
const DROP := 0.45    # 下りきるまで(秒)
const TALL := 2.62

var use := -1
var _cloth := MeshInstance3D.new()
var _balloons: Node3D
var _confetti := CPUParticles3D.new()


func _ready() -> void:
	collision_layer = 0
	_cloth.mesh = _weave()
	_cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cloth)
	_balloons = Parts.make("float_balloons")
	_balloons.position.y = TALL + 0.1
	_balloons.get_child(1).set_meta("hatch", use)
	add_child(_balloons)
	var bit := QuadMesh.new()
	bit.size = Vector2(0.07, 0.05)
	bit.material = StandardMaterial3D.new()
	bit.material.cull_mode = BaseMaterial3D.CULL_DISABLED
	bit.material.vertex_color_use_as_albedo = true
	_confetti.mesh = bit
	_confetti.amount = 110
	_confetti.lifetime = 2.6
	_confetti.one_shot = true
	_confetti.explosiveness = 0.9
	_confetti.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_confetti.emission_box_extents = Vector3(0.3, 0.4, 2.4)
	_confetti.position.y = TALL + 0.9
	_confetti.spread = 180.0
	_confetti.initial_velocity_min = 0.6
	_confetti.initial_velocity_max = 2.6
	_confetti.gravity = Vector3.DOWN * 1.7
	_confetti.angular_velocity_max = 400.0
	_confetti.color_initial_ramp = Gradient.new()
	_confetti.color_initial_ramp.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	_confetti.color_initial_ramp.offsets = PackedFloat32Array([0.0, 0.33, 0.66])
	_confetti.color_initial_ramp.colors = PackedColorArray([Parts.MUSTARD, Parts.CREAM, Parts.AQUA.lightened(0.3)])
	_confetti.emitting = false
	add_child(_confetti)
	reset()


## しま模様の幕。上の端が原点で、下へ伸びる。size.z が幅
func _weave() -> Mesh:
	var build := Parts.new()
	var count := 18
	for i in count:
		var z0 := lerpf(-size.z / 2, size.z / 2, float(i) / count)
		var z1 := lerpf(-size.z / 2, size.z / 2, float(i + 1) / count)
		var color := Parts.PLUM.lightened(0.1) if i % 2 == 0 else Parts.MUSTARD.darkened(0.1)
		for face: int in [-1, 1]:
			var x := 0.012 * face
			build.quad(Vector3(x, 0, z0), Vector3(x, 0, z1), Vector3(x, -TALL, z1), Vector3(x, -TALL, z0), Vector3(face, 0, 0), color, false)
			build.box(Vector3(x, -0.3, (z0 + z1) / 2), Vector3(0.012, 0.4, z1 - z0), Parts.CREAM, Vector3.ZERO, false)
	build.box(Vector3(0, -TALL, 0), Vector3(0.06, 0.06, size.z), Parts.CREAM, Vector3.ZERO, false)
	return build._finish()[0]


func reset() -> void:
	super()
	_confetti.emitting = false
	_show()


func move_to(open: bool) -> void:
	if open == is_open:
		return
	is_open = open
	if open:
		_confetti.restart()
		for i in 3:
			Sfx.at("impact", to_global(Vector3(0, TALL + 0.9, i - 1)), 34.0, 1.0).pitch_scale = 1.5 + i * 0.2  # 割れる音
	_show()


## 幕は素通しなので、人を挟まない
func occupied(_spots: Array) -> bool:
	return false


func _show() -> void:
	_balloons.visible = not is_open
	_balloons.get_child(1).collision_layer = 0 if is_open else 8
	_cloth.position.y = TALL + 0.1
	_cloth.scale.y = lerpf(0.07, 1.0, _t)  # 上がっている間は、綱に巻き付いて見える


func _physics_process(delta: float) -> void:
	var goal := 1.0 if is_open else 0.0
	if _t != goal:
		_t = move_toward(_t, goal, delta / DROP)
		_show()

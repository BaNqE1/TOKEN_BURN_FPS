extends Node3D
## 乗っている間に、自分の画面の隅に見えるメカの腕。見た目だけ。

const Mech := preload("res://scripts/player/mech.gd")
const AT := Vector3(0.68, -0.45, -0.34)   # 砲身の軸の位置。画面の下の両隅
const SIZE := 0.8

var _player: Node
var _arms := {}   # -1 / 1 -> 腕
var _spins := {}
var _kick := {-1: 0.0, 1: 0.0}
var _turn := {-1: 0.0, 1: 0.0}
var _bob := 0.0


func setup(player: Node) -> void:
	_player = player
	visible = false
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/mech.gdshader")
	paint.set_shader_parameter("near", 0.2)
	var scene := Mech.SCENE.instantiate()
	for side: int in _kick:
		var arm := Node3D.new()
		arm.scale = Vector3.ONE * SIZE
		add_child(arm)
		_arms[side] = arm
		var spin := Node3D.new()
		arm.add_child(spin)
		_spins[side] = spin
		for title: String in ["gun_", "spin_"]:
			var part: MeshInstance3D = scene.get_node(title + ("r" if side > 0 else "l"))
			scene.remove_child(part)
			part.owner = null
			paint.set_shader_parameter("paint", part.mesh.surface_get_material(0).albedo_texture)
			part.material_override = paint
			part.position = -Mech.SPIN * Vector3(side, 1, 1)
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(arm if title == "gun_" else spin).add_child(part)
	scene.free()


func shoot(side: int) -> void:
	_kick[side] = 1.0
	_turn[side] = TAU / 3.0


func muzzle(side: int) -> Vector3:
	return _arms[side].global_transform * Vector3(0, 0, Mech.MUZZLE.z)


func _process(delta: float) -> void:
	var mech: Mech = _player.mech
	visible = mech != null and not _player.third_person and not _player.dead
	if not visible:
		return
	_bob += delta * _player.horizontal_speed() * 1.6
	var sway: float = minf(_player.horizontal_speed() / 4.0, 1.0) * 0.012
	var t := clampf(mech.progress() / Mech.LAND_AT, 0.0, 1.0)
	position = Vector3(cos(_bob) * sway, -absf(sin(_bob)) * sway + 2.0 * (1.0 - t * t), 0)  # 上から降りてくる
	for side: int in _arms:
		_kick[side] = maxf(0.0, _kick[side] - delta / 0.35)
		_turn[side] = move_toward(_turn[side], 0.0, delta * TAU)
		_arms[side].position = AT * Vector3(side, 1, 1) + Vector3(0, 0.02, 0.14) * _kick[side]
		_arms[side].rotation = Vector3(0.05 * _kick[side], 0.06 * side, 0)
		_spins[side].rotation.z = _turn[side]

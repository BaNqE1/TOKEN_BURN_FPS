extends "res://scripts/weapons/pistol_model.gd"
## 回転式拳銃: 明星ヒマリの武器。撃っても動く部品はなく、込めるときは回る筒を左へ振り出す。


func _init() -> void:
	super()
	muzzle = Vector3(0, -0.03, -0.155)
	hip = Vector3(0.09, -0.085, -0.44)
	aim = Vector3(0, 0, -0.42)
	held = Vector3(0, -0.035, 0.04)
	at_mag = Vector3(-0.02, 0.07, -0.062)
	mag_drop = Vector3(-0.042, -0.012, 0)
	at_bolt = Vector3(-0.012, 0.058, -0.05)
	_grip = Vector3(0.008, -0.115, 0.056)


func _build() -> void:
	_use(preload("res://models/himari.scn"))
	var dot := SphereMesh.new()
	dot.radius = _dot_size
	dot.height = _dot_size * 2.0
	var glow := _material(Color(1.0, 0.75, 0.25))
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add(dot, Vector3(0, -0.001, -0.123), glow)
	if first_person:
		_arm(left_hand, _grip + Vector3(-0.024, -0.008, -0.024), _grip + Vector3(-0.178, -0.268, 0.196))
		_arm(self, _grip, _grip + Vector3(0.132, -0.248, 0.276))

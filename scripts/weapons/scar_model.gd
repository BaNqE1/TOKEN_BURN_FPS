extends "res://scripts/weapons/gun_model.gd"
## 大口径の自動小銃: 茨城ヨシミの銃。原点は前の照準器の輪の中心。輪の中の赤い点を相手に合わせる。


func _init() -> void:
	muzzle = Vector3(0, -0.095, -0.455)
	hip = Vector3(0.105, -0.075, -0.32)
	aim = Vector3(0, 0, -0.25)
	held = Vector3(0, 0.03, -0.04)
	at_mag = Vector3(0.0, -0.085, 0.165)
	at_bolt = Vector3(0.028, 0.09, 0.05)


func _build() -> void:
	_use(preload("res://models/scar.scn"))
	var dot := SphereMesh.new()
	dot.radius = 0.0017
	dot.height = 0.0034
	var glow := _material(Color(1.0, 0.15, 0.15))
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add(dot, Vector3(0, 0, -0.272), glow)
	if first_person:
		_arm(left_hand, Vector3(-0.004, -0.15, -0.15), Vector3(-0.17, -0.4, 0.12))
		_arm(self, Vector3(0.004, -0.2, 0.14), Vector3(0.12, -0.4, 0.36))

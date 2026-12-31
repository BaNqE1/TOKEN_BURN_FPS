extends "res://scripts/weapons/gun_model.gd"
## 短機関銃: 竜華キサキの銃。原点は前の照準器の輪の中心。輪の中の点を相手に合わせる。


func _init() -> void:
	muzzle = Vector3(0, -0.064, -0.41)
	hip = Vector3(0.105, -0.12, -0.24)
	aim = Vector3(0, 0, -0.3)
	held = Vector3(0, -0.036, 0.06)
	at_mag = Vector3(-0.022, 0.12, 0.03)
	mag_drop = Vector3(-0.3, -0.36, 0.12)  # 上に載っているので、左下へ外す
	at_bolt = Vector3(-0.026, 0.085, 0.1)


func _build() -> void:
	_use(preload("res://models/kisaki.scn"))
	var dot := SphereMesh.new()
	dot.radius = 0.0015
	dot.height = 0.003
	var glow := _material(Color(1.0, 0.3, 0.2))
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add(dot, Vector3(0, 0, -0.182), glow)
	if first_person:
		_arm(left_hand, Vector3(-0.004, -0.134, -0.109), Vector3(-0.17, -0.38, 0.14))
		_arm(self, Vector3(0.004, -0.134, 0.04), Vector3(0.12, -0.36, 0.28))

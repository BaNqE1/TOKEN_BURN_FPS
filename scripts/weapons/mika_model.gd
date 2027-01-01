extends "res://scripts/weapons/gun_model.gd"
## 短機関銃: 聖園ミカの銃。原点は照星のてっぺんの高さ。弾倉は左の真横に差さっている。照星の光る点を相手に合わせる。


func _init() -> void:
	muzzle = Vector3(0, -0.034, -0.4)
	hip = Vector3(0.11, -0.13, -0.32)
	aim = Vector3(0, 0, -0.34)
	held = Vector3(0, -0.06, -0.07)
	at_mag = Vector3(-0.13, 0.055, 0.0)
	mag_drop = Vector3(-0.36, -0.26, 0.1)  # 真横へ抜いて、左下へ外す
	at_bolt = Vector3(0.03, 0.05, 0.2)
	tilt_turn = Vector3(0.25, 0.3, 0.3)


func _build() -> void:
	_use(preload("res://models/mika.scn"))
	var dot := SphereMesh.new()
	dot.radius = 0.0024
	dot.height = 0.0048
	var glow := _material(Color(1.0, 0.2, 0.25))
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add(dot, Vector3(0, -0.0005, -0.368), glow)
	if first_person:
		_arm(left_hand, Vector3(-0.004, -0.09, -0.17), Vector3(-0.18, -0.34, 0.12))
		_arm(self, Vector3(0.004, -0.1, 0.16), Vector3(0.13, -0.33, 0.38))

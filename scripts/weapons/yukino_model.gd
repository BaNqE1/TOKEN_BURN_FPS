extends "res://scripts/weapons/gun_model.gd"
## 自動小銃: 七度ユキノの銃。原点はホロサイトの窓の中心。窓の中の赤い点を相手に合わせる。


func _init() -> void:
	muzzle = Vector3(0, -0.091, -0.385)
	hip = Vector3(0.105, -0.085, -0.34)
	aim = Vector3(0, 0, -0.25)
	held = Vector3(0, 0.02, -0.08)
	at_mag = Vector3(0.0, -0.055, 0.155)
	at_bolt = Vector3(0.0, 0.12, 0.27)


func _build() -> void:
	_use(preload("res://models/yukino.scn"))
	var dot := SphereMesh.new()
	dot.radius = 0.0014
	dot.height = 0.0028
	var glow := _material(Color(1.0, 0.15, 0.15))
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add(dot, Vector3.ZERO, glow)
	if first_person:
		_arm(left_hand, Vector3(-0.004, -0.2, -0.12), Vector3(-0.17, -0.42, 0.14))
		_arm(self, Vector3(0.004, -0.22, 0.18), Vector3(0.12, -0.42, 0.4))

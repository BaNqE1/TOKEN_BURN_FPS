extends "res://scripts/weapons/gun_model.gd"
## 単発のライフル: 才羽ミドリの銃。原点はスコープの軸。のぞいた後は hud.gd の照準に切り替わる。


func _init() -> void:
	muzzle = Vector3(0, -0.09, -0.42)
	hip = Vector3(0.11, -0.085, -0.36)
	aim = Vector3(0, -0.002, -0.3)
	held = Vector3(0, 0.03, -0.065)
	at_mag = Vector3(0.0, -0.09, 0.14)
	at_bolt = Vector3(-0.02, 0.09, -0.03)


func _build() -> void:
	_use(preload("res://models/midori.scn"))
	if first_person:
		_arm(left_hand, Vector3(-0.004, -0.145, -0.12), Vector3(-0.17, -0.4, 0.14))
		_arm(self, Vector3(0.004, -0.2, 0.17), Vector3(0.12, -0.4, 0.38))

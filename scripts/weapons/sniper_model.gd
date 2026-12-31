extends "res://scripts/weapons/gun_model.gd"
## 狙撃銃の見た目: 陸八魔アルの銃。原点はスコープの軸。のぞいた後は hud.gd の照準に切り替わる。


func _init() -> void:
	muzzle = Vector3(0, -0.079, -0.74)
	hip = Vector3(0.13, -0.125, -0.46)
	aim = Vector3(0, -0.004, -0.27)
	held = Vector3(0, 0, 0.04)
	at_mag = Vector3(0, -0.05, 0.16)
	at_bolt = Vector3(0.04, 0.085, 0.26)


func _build() -> void:
	_use(preload("res://models/aru.scn"))
	if first_person:
		_arm(left_hand, Vector3(-0.004, -0.14, -0.25), Vector3(-0.19, -0.4, 0.05))
		_arm(self, Vector3(0.004, -0.17, 0.065), Vector3(0.13, -0.4, 0.3))

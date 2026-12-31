extends "res://scripts/weapons/pistol_model.gd"
## リボルバー: 天雨アコの武器。照星のてっぺんの青い点を相手に合わせる。


func _init() -> void:
	super()
	_scene = preload("res://models/ako.scn")
	muzzle = Vector3(0, -0.035, -0.15)
	hip = Vector3(0.09, -0.085, -0.46)
	aim = Vector3(0, 0, -0.44)
	held = Vector3(0, -0.042, 0.022)
	at_mag = Vector3(0.014, -0.05, 0.06)
	at_bolt = Vector3(-0.002, 0.098, 0.035)  # 上のつまみ
	_dot = Vector3(0, -0.001, -0.122)
	_dot_color = Color(0.35, 0.75, 1.0)
	_mag_at = Vector3(0, -0.124, 0.082)
	_grip = Vector3(0.008, -0.113, 0.075)


func _mag_tilt() -> float:
	return -38.0

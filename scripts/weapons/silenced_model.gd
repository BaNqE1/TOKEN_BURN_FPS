extends "res://scripts/weapons/pistol_model.gd"
## 消音器付きの拳銃: HK-P30。発射の光は消音器の中に隠れる。


func _init() -> void:
	super()
	_scene = preload("res://models/hk.scn")
	muzzle = Vector3(0, -0.02, -0.272)
	hip = Vector3(0.09, -0.1, -0.4)
	held = Vector3(0, -0.055, 0.042)
	quiet = true
	_dot = Vector3(0, -0.0022, -0.079)
	_dot_color = Color(1.0, 0.25, 0.2)
	_mag_at = Vector3(0, -0.105, 0.052)
	_grip = Vector3(0.008, -0.09, 0.058)

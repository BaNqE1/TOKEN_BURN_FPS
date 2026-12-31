extends "res://scripts/weapons/pistol_model.gd"
## 大口径の拳銃: 調月リオの武器。


func _init() -> void:
	super()
	_scene = preload("res://models/rio.scn")
	muzzle = Vector3(0, -0.02, -0.184)
	held = Vector3(0, -0.055, 0.065)
	_dot = Vector3(0, -0.001, -0.162)
	_dot_color = Color(1.0, 0.2, 0.25)
	_mag_at = Vector3(0, -0.105, 0.032)
	_grip = Vector3(0.008, -0.1, 0.032)

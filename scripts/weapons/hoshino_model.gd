extends "res://scripts/weapons/pistol_model.gd"
## 盾とそろいの拳銃: 小鳥遊ホシノの武器。


func _init() -> void:
	super()
	_scene = preload("res://models/hoshino.scn")
	muzzle = Vector3(0, -0.017, -0.132)
	held = Vector3(0, -0.055, 0.065)
	_dot = Vector3(0, 0.0, -0.105)
	_dot_color = Color(1.0, 0.45, 0.65)
	_mag_at = Vector3(0, -0.085, 0.035)
	_grip = Vector3(0.008, -0.085, 0.034)

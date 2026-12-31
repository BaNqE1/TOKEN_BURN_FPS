extends "res://scripts/weapons/gun_model.gd"
## ショットガンの見た目: 剣先ツルギの銃。原点は狙いの線。先端の赤い点を相手に合わせる。

const BEAD := Vector3(0, -0.001, -0.33)


func _init() -> void:
	muzzle = Vector3(0, -0.035, -0.345)
	hip = Vector3(0.12, -0.12, -0.4)
	aim = Vector3(0, 0.0, -0.5)
	held = Vector3(0, -0.05, -0.09)
	at_mag = Vector3(0.0, -0.02, 0.13)
	at_bolt = Vector3(0.0, -0.07, 0.25)


func _build() -> void:
	_use(preload("res://models/tsurugi.scn"))
	# 元のモデルには狙う目印がないので、銃身の先に足す
	_box(BEAD + Vector3(0, -0.011, 0), Vector3(0.003, 0.02, 0.006), METAL)
	var bead := SphereMesh.new()
	bead.radius = 0.0026
	bead.height = 0.0052
	var glow := _material(Color(1.0, 0.25, 0.2))
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add(bead, BEAD, glow)
	# リロードのとき左手が持ってくる弾。ふだんは銃の中に隠れている
	var shell := CylinderMesh.new()
	shell.top_radius = 0.011
	shell.bottom_radius = 0.011
	shell.height = 0.06
	_add(shell, Vector3(0, -0.075, 0.07), _material(Color(0.75, 0.08, 0.08)), mag).rotation_degrees.x = 90
	if first_person:
		_arm(left_hand, Vector3(-0.004, -0.085, -0.12), Vector3(-0.19, -0.35, 0.16))
		_arm(self, Vector3(0.004, -0.125, 0.195), Vector3(0.13, -0.36, 0.42))

extends "res://scripts/weapons/gun_model.gd"
## サイドアームの見た目: 食蜂操祈の武器。原点は照星と照門を結ぶ線の上。
## ほかの拳銃は、これを継いで寸法だけを変える。

var _scene: PackedScene = preload("res://models/misaki.scn")
var _dot := Vector3(0, 0, -0.146)            # 照星の光る点
var _dot_color := Color(0.3, 1.0, 0.4)
var _dot_size := 0.0019
var _mag_at := Vector3(0, -0.09, 0.008)      # 握りの中に隠れている弾倉
var _grip := Vector3(0.008, -0.092, 0.024)   # 右手


func _init() -> void:
	muzzle = Vector3(0, -0.024, -0.165)
	hip = Vector3(0.09, -0.1, -0.42)
	aim = Vector3(0, 0, -0.4)
	held = Vector3(0, -0.055, 0.073)
	at_mag = Vector3(0.014, -0.045, 0.014)
	at_bolt = Vector3(0.014, 0.075, 0.01)  # スライドの後ろ


## 握りの傾き(度)
func _mag_tilt() -> float:
	return -20.0


func _build() -> void:
	_use(_scene)
	# 握りの中に隠れている弾倉の胴。元のモデルにはないので足す
	_box(_mag_at, Vector3(0.017, 0.08, 0.03), METAL, _mag_tilt(), mag)
	var dot := SphereMesh.new()
	dot.radius = _dot_size
	dot.height = _dot_size * 2.0
	var glow := _material(_dot_color)
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add(dot, _dot, glow, slide)
	if first_person:
		_arm(left_hand, _grip + Vector3(-0.024, -0.008, -0.024), _grip + Vector3(-0.178, -0.268, 0.196))
		_arm(self, _grip, _grip + Vector3(0.132, -0.248, 0.276))

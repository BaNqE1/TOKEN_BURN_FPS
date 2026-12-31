extends "res://scripts/weapons/gun_model.gd"
## サイドアームの見た目: 食蜂操祈の武器。原点は照星と照門を結ぶ線の上。


func _init() -> void:
	muzzle = Vector3(0, -0.024, -0.165)
	hip = Vector3(0.09, -0.1, -0.42)
	aim = Vector3(0, 0, -0.4)
	held = Vector3(0, -0.055, 0.073)
	at_mag = Vector3(0.014, -0.045, 0.014)
	at_bolt = Vector3(0.014, 0.075, 0.01)  # スライドの後ろ


func _build() -> void:
	_use(preload("res://models/misaki.scn"))
	# 握りの中に隠れている弾倉の胴。元のモデルにはないので足す
	_box(Vector3(0, -0.09, 0.008), Vector3(0.017, 0.08, 0.03), METAL, -20, mag)
	var dot := SphereMesh.new()
	dot.radius = 0.0019
	dot.height = 0.0038
	var glow := _material(Color(0.3, 1.0, 0.4))
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add(dot, Vector3(0, 0, -0.146), glow, slide)
	if first_person:
		_arm(left_hand, Vector3(-0.016, -0.1, 0.0), Vector3(-0.17, -0.36, 0.22))
		_arm(self, Vector3(0.008, -0.092, 0.024), Vector3(0.14, -0.34, 0.3))

extends "res://scripts/weapons/gun_model.gd"
## 機関銃: 空崎ヒナの銃。原点は照星のてっぺんの高さ。照門の間から、照星に足した赤い点を相手に合わせる。
## 弾の箱と弾帯は元のモデルにないので、左側に足す。リロードでは機関部のふたを開けて弾帯を入れ直す。

const HINGE := Vector3(0, -0.031, 0.011)    # ふたの付け根
const HANDLE := Vector3(0, -0.11, 0.21)     # 上の取っ手の付け根
const FEED := Vector3(-0.03, -0.056, 0.093)  # 弾帯が入る口
const BOX := Vector3(-0.082, -0.178, 0.093)
const DOT := Vector3(0, 0.011, -0.252)      # 狙いの点。照星を少し伸ばして、前を見やすくする
const BRASS := Color(0.78, 0.58, 0.25)
const PURPLE := Color(0.33, 0.22, 0.34)

var cover := Node3D.new()


func _init() -> void:
	muzzle = Vector3(0, -0.071, -0.61)
	hip = Vector3(0.125, -0.095, -0.36)
	aim = Vector3(0, -DOT.y, -0.37)
	held = Vector3(0, -0.018, -0.115)
	at_mag = Vector3(-0.09, -0.11, 0.2)
	mag_drop = Vector3(-0.2, -0.52, 0.16)
	at_bolt = Vector3(0.039, 0.035, 0.25)


func _build() -> void:
	_use(preload("res://models/hina.scn"))
	_pivot(cover, get_node("cover"), HINGE)
	if first_person:  # 構えたときに前をふさぐので、取っ手は後ろへ倒しておく
		var handle := Node3D.new()
		_pivot(handle, get_node("handle"), HANDLE)
		handle.rotation.x = 1.62
	_box(BOX, Vector3(0.07, 0.1, 0.12), METAL, 0.0, mag)
	_box(BOX + Vector3(0, 0.053, 0), Vector3(0.076, 0.012, 0.126), PURPLE, 0.0, mag)
	_box(BOX + Vector3(0, -0.053, 0), Vector3(0.076, 0.01, 0.126), PURPLE, 0.0, mag)
	var round_shape := CylinderMesh.new()
	round_shape.top_radius = 0.0035
	round_shape.bottom_radius = 0.0058
	round_shape.height = 0.06
	round_shape.radial_segments = 8
	var from := BOX + Vector3(-0.012, 0.05, 0)
	for i in 9:  # 箱の口から、外へふくらんで受け口へ入る
		var at := from.bezier_interpolate(from + Vector3(0, 0.07, 0), FEED + Vector3(-0.045, 0.012, 0), FEED, i / 8.0)
		_add(round_shape, at, _material(BRASS), mag).rotation_degrees.x = -90
	var dot := SphereMesh.new()
	dot.radius = 0.002
	dot.height = 0.004
	var glow := _material(Color(1.0, 0.2, 0.25))
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add(dot, DOT, glow)
	_box(DOT * Vector3(1, 0, 1) + Vector3(0, 0.004, 0), Vector3(0.002, 0.012, 0.004), METAL)
	if first_person:
		_arm(left_hand, Vector3(-0.004, -0.118, -0.112), Vector3(-0.18, -0.38, 0.14))
		_arm(self, Vector3(0.004, -0.155, 0.185), Vector3(0.12, -0.37, 0.4))


## part を、at を中心に回せるようにする
func _pivot(node: Node3D, part: Node3D, at: Vector3) -> void:
	add_child(node)
	node.position = at
	part.reparent(node, false)
	part.position = -at


func animate(_delta: float, reload: float) -> void:
	var lift := smoothstep(0.03, 0.11, reload) * (1.0 - smoothstep(0.62, 0.68, reload)) if reload >= 0.0 else 0.0
	cover.rotation.x = -1.15 * lift

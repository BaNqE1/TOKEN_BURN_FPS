extends "res://scripts/map/door.gd"
## 落とし戸。2階の床の、両開きの板。下へ開き、上に立っている人は1階へ落ちる。
## 板なので撃ち抜け、撃たれると開く。size は (幅, 厚さ, 奥行き)、closed_at は板の中心。

const LEAF := Color(0.5, 0.27, 0.13)

var use := -1  # map_base.gd の uses の番号
var _leaves: Array[StaticBody3D] = []


func _ready() -> void:
	for side: int in [-1, 1]:
		var leaf := StaticBody3D.new()
		leaf.position = Vector3(size.x / 2 * side, 0, 0)  # ちょうつがい
		var half := Vector3(size.x / 2 - 0.01, size.y, size.z)
		var shape := BoxShape3D.new()
		shape.size = half
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position.x = -size.x / 4 * side
		leaf.add_child(collider)
		var mesh := BoxMesh.new()
		mesh.size = half
		mesh.material = look
		var visual := MeshInstance3D.new()
		visual.mesh = mesh
		visual.position = collider.position
		leaf.add_child(visual)
		var iron := BoxMesh.new()  # 取っ手と補強の金具。上からも下からも見える
		iron.size = Vector3(0.05, size.y + 0.014, 0.34)
		iron.material = StandardMaterial3D.new()
		iron.material.albedo_color = Color(0.2, 0.21, 0.23)
		var grip := MeshInstance3D.new()
		grip.mesh = iron
		grip.position.x = -(size.x / 2 - 0.1) * side
		leaf.add_child(grip)
		leaf.set_meta("density", 1.0)
		leaf.set_meta("size", half)
		leaf.set_meta("hatch", use)
		add_child(leaf)
		_leaves.append(leaf)
	reset()


var look: Material


func reset() -> void:
	is_open = starts_open
	_t = 1.0 if is_open else 0.0
	position = closed_at
	_swing()


## 閉じるときに、穴の中と、板が通る所に人がいるか
func occupied(spots: Array) -> bool:
	for spot: Vector3 in spots:
		var d := spot - closed_at
		if absf(d.x) < size.x / 2 + 0.3 and absf(d.z) < size.z / 2 + 0.3 and d.y > -2.5 and d.y < -0.03:
			return true
	return false


func _swing() -> void:
	for i in _leaves.size():
		_leaves[i].rotation.z = PI / 2 * _t * _t * (-1.0 if i == 0 else 1.0)


func _physics_process(delta: float) -> void:
	var goal := 1.0 if is_open else 0.0
	if _t != goal:
		_t = move_toward(_t, goal, delta / TIME)
		_swing()

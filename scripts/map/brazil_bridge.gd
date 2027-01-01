extends "res://scripts/map/door.gd"
## 跳ね橋。水道橋の端に立ててあり、F か弾で路地の上へ倒れて、家の2階とつながる。F でまた上がる。
## 開いている = 下りている。板なので撃ち抜ける。closed_at はちょうつがいの位置で、-X へ倒れる。

const Parts := preload("res://scripts/map/brazil_props.gd")
const LONG := 3.5
const WIDE := 1.7
const SWING := 0.7   # 倒れきるまで(秒)
const UP := deg_to_rad(-87)

var use := -1
var look: Material
var _leaf := StaticBody3D.new()


func _ready() -> void:
	size = Vector3(LONG, 0.1, WIDE)
	collision_layer = 0
	var middle := Vector3(-LONG / 2, -0.05, 0)
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = middle
	_leaf.add_child(collider)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = look
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = middle
	_leaf.add_child(visual)
	_leaf.set_meta("density", 1.0)
	_leaf.set_meta("size", size)
	_leaf.set_meta("hatch", use)
	_leaf.add_child(_trim())
	add_child(_leaf)
	reset()


## 縁の綱と、裏の横木。見た目だけ
func _trim() -> MeshInstance3D:
	var build := Parts.new()
	for z: int in [-1, 1]:
		build.box(Vector3(-LONG / 2, 0.0, (WIDE / 2 - 0.03) * z), Vector3(LONG, 0.03, 0.06), Parts.FLAG_YELLOW, Vector3.ZERO, false)
	for i in 5:
		build.box(Vector3(-0.35 - i * 0.7, -0.115, 0), Vector3(0.12, 0.04, WIDE - 0.1), [Parts.FLAG_GREEN, Parts.FLAG_YELLOW][i % 2], Vector3.ZERO, false)
	var out := MeshInstance3D.new()
	out.mesh = build._finish()[0]
	return out


func reset() -> void:
	super()
	_swing()


func _swing() -> void:
	_leaf.rotation.z = UP * (1.0 - _t * _t)


## 上に人がいる間は上げない
func occupied(spots: Array) -> bool:
	for spot: Vector3 in spots:
		var d := to_local(spot)
		if d.x > -LONG - 0.3 and d.x < 0.35 and absf(d.z) < WIDE / 2 + 0.3 and d.y > -0.4 and d.y < 3.0:
			return true
	return false


func _physics_process(delta: float) -> void:
	var goal := 1.0 if is_open else 0.0
	if _t != goal:
		_t = move_toward(_t, goal, delta / SWING)
		_swing()

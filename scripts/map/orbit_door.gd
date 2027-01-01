extends "res://scripts/map/door.gd"
## 人やドローンが近づくと開く自動ドアの、板1枚。左右の2枚で1組。
## だれの位置も全員の画面でほぼ同じなので、知らせは送らず、それぞれの画面で開け閉めする。

const Parts := preload("res://scripts/map/orbit_props.gd")
const REACH := 1.9     # この距離まで近づくと開く(m)
const KEEP := 0.6      # 人が離れてから閉まるまで(秒)

var map: Node3D
var middle := Vector3.ZERO   # 出入口の真ん中。床の高さ
var chimes := false          # 2枚のうち1枚だけが音を出す
var _left := 0.0
var _tick := 0


func _ready() -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)
	var build := Parts.new()
	var thin := Vector3(0.012, 0, 0) if size.x < size.z else Vector3(0, 0, 0.012)
	build.box(Vector3.ZERO, size, Parts.PALE, Vector3.ZERO, false)
	build.box(Vector3.DOWN * 0.95, Vector3(size.x, 0.3, size.z) + thin, Parts.PLATE, Vector3.ZERO, false)
	build.glow(Vector3.UP * 0.15, Vector3(size.x * 0.9, 0.05, size.z * 0.9) + thin * 2.5, Parts.ICE)
	var visual := MeshInstance3D.new()
	visual.mesh = build._finish()[0]
	add_child(visual)
	_tick = get_index() % 4
	reset()


func reset() -> void:
	super()
	_left = 0.0


func move_to(open: bool) -> void:
	if open == is_open:
		return
	is_open = open
	if chimes:
		Sfx.at("door", to_global(Vector3.ZERO), 16.0, -4.0).pitch_scale = 1.5


func near_someone() -> bool:
	for spot: Vector3 in map.crowd.call():
		var d := spot - middle
		if d.y > -0.6 and d.y < 2.5 and Vector2(d.x, d.z).length() < REACH:
			return true
	return false


func _physics_process(delta: float) -> void:
	super(delta)
	_left = maxf(_left - delta, 0.0)
	_tick += 1
	if _tick % 4 == 0 and map.crowd.is_valid():  # 1秒に30回で足りる
		if near_someone():
			_left = KEEP
		move_to(_left > 0.0)

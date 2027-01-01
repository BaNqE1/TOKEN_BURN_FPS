extends AnimatableBody3D
## 中央の回転木馬。床ごと回り、乗った人も運ばれる。木馬と馬車は、いっしょに回る遮蔽になる。
## 止まっている時と回っている時が交互に来る。角度は map_base.gd の time だけで決まる。屋根の上にも立てる。

const Parts := preload("res://scripts/map/park_props.gd")
const STOP := 5.0
const RUN := 15.0
const TURN := TAU * 1.25   # 1回の運転で回る角度
const SEAT := 2.55         # 木馬の輪の半径

var map: Node3D
var _horses: Array[Node3D] = []
var _going := false


func _ready() -> void:
	sync_to_physics = false
	add_child(Parts.make("carousel"))
	_round(0.05, Parts.DISC, 0.0)
	_round(3.0, 0.9, 0.05)
	var roof := ConvexPolygonShape3D.new()
	var points := PackedVector3Array([Vector3.UP * 4.35])
	for i in 16:
		var way := Vector3(sin(i * TAU / 16), 0, cos(i * TAU / 16)) * 3.72
		points.append_array([way + Vector3.UP * 3.05, way + Vector3.UP * 2.95])
	roof.points = points
	var collider := CollisionShape3D.new()
	collider.shape = roof
	add_child(collider)
	for i in 6:
		var kind := "swan" if i % 3 == 0 else "horse:%d" % (i % 3)
		var seat := Parts.make(kind)
		var a := i * TAU / 6 + 0.35
		seat.position = Vector3(sin(a) * SEAT, 0.05, cos(a) * SEAT)
		seat.rotation.y = a - PI / 2
		add_child(seat)
		if kind != "swan":
			_horses.append(seat)
	_place()


func _round(tall: float, wide: float, from: float) -> void:
	var shape := CylinderShape3D.new()
	shape.height = tall
	shape.radius = wide
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = from + tall / 2
	add_child(collider)


## 止まっている間は同じ角度。動き出しと止まり際はゆっくり
static func angle(time: float) -> float:
	var ride := floorf(time / (STOP + RUN))
	var t := clampf((time - ride * (STOP + RUN) - STOP) / RUN, 0.0, 1.0)
	return (ride + lerpf(t, smoothstep(0.0, 1.0, t), 0.7)) * TURN


func _place() -> void:
	rotation.y = angle(map.time)
	for i in _horses.size():  # 回った角度に合わせて上下する。向かい合う馬は同じ高さ
		_horses[i].position.y = 0.05 + 0.11 * (1.0 - cos(rotation.y * 4.0 + (i % 2) * PI)) * minf(1.0, angle(map.time))


func _physics_process(_delta: float) -> void:
	var going := fposmod(map.time, STOP + RUN) > STOP
	if going and not _going:
		Sfx.at("clang", global_position + Vector3.UP * 3, 24.0, -10.0).pitch_scale = 2.0  # 開始のベル
	_going = going
	_place()

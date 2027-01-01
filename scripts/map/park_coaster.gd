extends Node3D
## 園をひと回りするコースター。レールの板の上は歩ける。3両の列車が2本、向かい合って走り、乗り場どうしを結ぶ。
## 車両は乗れる。内側(大通りの側)だけに壁があり、しゃがむと隠れられる。走っている間は、2階と大通りの射線を切る。
## 位置は map_base.gd の time だけで決まる。線路にいる人はひかれず、大通りの側へ落とされる。

const Parts := preload("res://scripts/map/park_props.gd")
const STOP := 4.0        # 乗り場で止まる秒数
const RUN := 10.0        # 次の乗り場までの秒数
const LONG := 14.5       # まっすぐな所の端の x
const WIDE := 5.2        # まっすぐな所の z。両端は、この半径の半円
const HIGH := 2.88       # 板の上面の高さ
const RISE := 0.7        # 半円の所で高くなる分
const LAP := 2.0 * (2.0 * LONG + PI * WIDE)
const STATION := 9.25    # 北の列車が止まる所の x(真ん中の車両)
const GAP := 2.4         # 車両と車両の間(中心から中心)
const FLOOR := Parts.CAR_FLOOR
const INNER := 0.7 + 0.34  # 落とすときに、線路の中心から離す距離

var map: Node3D
var _cars: Array[AnimatableBody3D] = []
var _places: Array[float] = []  # 車両の、列車の真ん中からのずれ
var _skip: Array[RID] = []
var _person := CapsuleShape3D.new()
var _going := false


func _ready() -> void:
	_person.radius = 0.3
	_person.height = 1.7
	_build_track()
	for train in 2:
		for i: int in [-1, 0, 1]:
			var car := AnimatableBody3D.new()
			car.sync_to_physics = false
			car.add_child(Parts.make("car:%d" % i))
			var size := Parts.CAR
			_wall(car, Vector3(0, FLOOR / 2, 0), Vector3(size.x, FLOOR, size.z))
			_wall(car, Vector3(-size.x / 2 + 0.04, FLOOR + size.y / 2, 0), Vector3(0.08, size.y, size.z))
			if i != 0:
				_wall(car, Vector3(0, FLOOR + size.y / 2, (size.z / 2 - 0.04) * i), Vector3(size.x, size.y, 0.08))
			add_child(car)
			_cars.append(car)
			_skip.append(car.get_rid())
			_places.append(train * LAP / 2 - i * GAP)
	_place()


func _wall(to: Node, at: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position = at
	to.add_child(collider)


## 北の直線の東の端から、s メートル進んだ所。北では西へ、南では東へ進む
static func spot(s: float) -> Vector3:
	s = fposmod(s, LAP)
	var side := 1.0
	if s >= LAP / 2:
		s -= LAP / 2
		side = -1.0
	var at := Vector3(LONG - s, HIGH, -WIDE)
	if s > 2.0 * LONG:
		var t := (s - 2.0 * LONG) / (PI * WIDE)
		at = Vector3(-LONG - WIDE * sin(t * PI), HIGH + RISE * smoothstep(0.0, 1.0, minf(t, 1.0 - t) * 2.0), -WIDE * cos(t * PI))
	return at * Vector3(side, 1, side)


## 北の乗り場から、time 秒の間に進んだ道のり
static func gone(time: float) -> float:
	var turn := floorf(time / (STOP + RUN))
	var t := clampf((time - turn * (STOP + RUN) - STOP) / RUN, 0.0, 1.0)
	return (turn + lerpf(t, smoothstep(0.0, 1.0, t), 0.75)) * LAP / 2


func riding(time: float) -> bool:
	return fposmod(time, STOP + RUN) > STOP


func _place() -> void:
	var s := LONG - STATION + gone(map.time)
	for i in _cars.size():
		var at := spot(s + _places[i])
		_cars[i].transform = Transform3D(Basis.looking_at(spot(s + _places[i] + 0.4) - spot(s + _places[i] - 0.4)), at)


func _physics_process(_delta: float) -> void:
	var going := riding(map.time)
	if going and not _going:
		for i: int in [1, 4]:
			Sfx.at("clang", _cars[i].global_position, 30.0, -6.0)  # 発車
	_going = going
	_place()
	if going:
		for car in _cars:
			_push(car)


## 車両の前や下にいる人を、輪の内側へ出す。乗り場の縁で車両に触れている人は、外へ離すか、壁があれば乗せる。乗っている人には触らない
func _push(car: AnimatableBody3D) -> void:
	var box := BoxShape3D.new()
	box.size = Parts.CAR + Vector3(0, 0.15, 0.3)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = car.transform * Transform3D(Basis.IDENTITY, Vector3.UP * 0.55)
	query.collision_mask = 2
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 8):
		var body: Node3D = hit.collider
		var at := car.transform.affine_inverse() * body.global_position
		if at.y < FLOOR - 0.05 and at.y > -1.6 and at.x > -INNER:
			body.global_position = car.transform * Vector3(-INNER, at.y, at.z)
		elif at.y < 1.0 and at.x > 0.7 and at.x < INNER:
			var out := car.transform * Vector3(INNER, at.y, at.z)
			var body_room := PhysicsShapeQueryParameters3D.new()
			body_room.shape = _person
			body_room.transform.origin = out + Vector3.UP * 0.95
			body_room.collision_mask = 1 | 4 | 16
			body_room.exclude = _skip
			var free := get_world_3d().direct_space_state.intersect_shape(body_room, 1).is_empty()
			body.global_position = out if free else car.transform * Vector3(0.35, maxf(at.y, FLOOR), at.z)


## 板とレール。板だけに当たり判定がある
func _build_track() -> void:
	var build := Parts.new()
	var count := 130
	for i in count:
		var a := spot(i * LAP / count)
		var b := spot((i + 1) * LAP / count)
		var ra := _right(i * LAP / count)
		var rb := _right((i + 1) * LAP / count)
		var thick := Vector3.DOWN * 0.1
		var color := Parts.OAK.darkened(0.3 if i % 2 == 0 else 0.38)
		build.quad(a - ra * 0.7, a + ra * 0.7, b + rb * 0.7, b - rb * 0.7, Vector3.UP, color)
		build.quad(a - ra * 0.7 + thick, a + ra * 0.7 + thick, b + rb * 0.7 + thick, b - rb * 0.7 + thick, Vector3.DOWN, Parts.IRON)
		for side: float in [-0.7, 0.7]:
			build.quad(a + ra * side, b + rb * side, b + rb * side + thick, a + ra * side + thick, ra * side, Parts.MUSTARD)
		for side: float in [-0.5, 0.5]:  # レール
			var up := Vector3.UP * 0.035
			build.quad(a + ra * (side - 0.04) + up, a + ra * (side + 0.04) + up, b + rb * (side + 0.04) + up, b + rb * (side - 0.04) + up, Vector3.UP, Parts.CREAM, false)
			for edge: float in [-0.04, 0.04]:
				build.quad(a + ra * (side + edge), b + rb * (side + edge), b + rb * (side + edge) + up, a + ra * (side + edge) + up, ra * edge, Parts.CREAM, false)
		if i % 2 == 0:
			for side: float in [-0.72, 0.72]:
				build.bulb(a + ra * side + thick / 2, 0.07)
	var made := build._finish()
	var visual := MeshInstance3D.new()
	visual.mesh = made[0]
	add_child(visual)
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = made[1]
	body.add_child(collider)
	add_child(body)


static func _right(s: float) -> Vector3:
	return ((spot(s + 0.05) - spot(s - 0.05)) * Vector3(1, 0, 1)).normalized().cross(Vector3.UP)

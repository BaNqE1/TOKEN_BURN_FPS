extends RefCounted
## ドローンの飛ぶ道。マップごとに道を書かなくて済むよう、当たり判定を調べて、通れる点を網の目につなぐ。
## 床から人の頭くらいの高さに点を置き、低い遮蔽は上を越え、階段は上り、屋根の上や壁の中は使わない。
## 調べる量が多いので、work() を毎フレーム少しずつ呼んで進める。

const STEP := 0.8
const RADIUS := 0.42                # 通れるかを調べる玉。機体の半幅より少し小さい
const CORE := 0.3
const HEIGHTS := [1.9, 1.5, 1.2]    # 床からの高さ。天井が低ければ、低いほうを使う
const CLIMB := 1.5                  # 隣の点との高さの差は、ここまで
const TOP := 16.0
const MASK := 1 | 4 | 8 | 16        # 壁、乗り物、窓ガラス
const AROUND := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]

var ready := false
var ids := PackedInt64Array()       # 行ける点の番号
var _star := AStar3D.new()
var _map: Node3D
var _space: PhysicsDirectSpaceState3D
var _ball := PhysicsShapeQueryParameters3D.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _half := Vector2i.ZERO
var _columns := {}                  # 網の目 -> そこにある点の番号
var _order: Array[Vector2i] = []
var _next := 0
var _linking := false
var _shut := {}                     # 塞がっていた点 -> また使う時刻(ミリ秒)


func begin(map: Node3D) -> void:
	_map = map
	_space = map.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = RADIUS
	_ball.shape = ball
	_ball.collision_mask = MASK
	_ray.collision_mask = MASK
	var doors: Array[RID] = []      # 戸は開いているとみなし、閉まっていたら、その場で別の道を探す
	for door: CollisionObject3D in map.doors:
		doors.append(door.get_rid())
	_ball.exclude = doors
	_ray.exclude = doors
	_half = Vector2i((map.size / 2.0 / STEP).ceil())
	for x in range(-_half.x, _half.x + 1):
		for z in range(-_half.y, _half.y + 1):
			_order.append(Vector2i(x, z))


func for_map(map: Node3D) -> bool:
	return is_instance_valid(_map) and _map == map


## usec マイクロ秒だけ進める。終わったら true
func work(usec: int) -> bool:
	var until := Time.get_ticks_usec() + usec
	while not ready and Time.get_ticks_usec() < until:
		if _next >= _order.size():
			_next = 0
			if _linking:
				_keep_reachable()
				_ball.exclude = []
				_ray.exclude = []  # ここからは、飛ぶときの壁。閉まっている戸には当たる
				ready = true
			_linking = true
			continue
		if _linking:
			_link(_order[_next])
		else:
			_probe(_order[_next])
		_next += 1
	return ready


## その列の床をすべて見つけ、上に点を置く
func _probe(cell: Vector2i) -> void:
	var x := cell.x * STEP
	var z := cell.y * STEP
	var from := TOP
	var here := []
	for i in 8:
		_ray.from = Vector3(x, from, z)
		_ray.to = Vector3(x, -2.0, z)
		var hit := _space.intersect_ray(_ray)
		if hit.is_empty():
			break
		from = hit.position.y - 0.05
		if hit.normal.y < 0.6:
			continue
		for high: float in HEIGHTS:
			var at := Vector3(x, hit.position.y + high, z)
			if here.any(func(id: int) -> bool: return absf(_star.get_point_position(id).y - at.y) < 0.3):
				break
			if vacant(at):
				var id := _star.get_available_point_id()
				_star.add_point(id, at)
				here.append(id)
				break
	if not here.is_empty():
		_columns[cell] = here


func _link(cell: Vector2i) -> void:
	for a: int in _columns.get(cell, []):
		var at := _star.get_point_position(a)
		for off: Vector2i in AROUND:
			for b: int in _columns.get(cell + off, []):
				var to := _star.get_point_position(b)
				if absf(to.y - at.y) <= CLIMB and clear(at, to):
					_star.connect_points(a, b)


## 開始位置から行けない点(屋根の上、閉じた箱の中)を消す
func _keep_reachable() -> void:
	var seen := {}
	var open := []
	for spot: Transform3D in _map.spawns:
		var first := _star.get_closest_point(spot.origin + Vector3.UP * HEIGHTS[0])
		if first >= 0 and not seen.has(first):
			seen[first] = true
			open.append(first)
	while not open.is_empty():
		for id in _star.get_point_connections(open.pop_back()):
			if not seen.has(id):
				seen[id] = true
				open.append(id)
	for id in _star.get_point_ids():
		if not seen.has(id):
			_star.remove_point(id)
	for cell: Vector2i in _columns.keys():
		_columns[cell] = _columns[cell].filter(func(id: int) -> bool: return seen.has(id))
	ids = _star.get_point_ids()


func vacant(at: Vector3) -> bool:
	_ball.transform = Transform3D(Basis.IDENTITY, at)
	_ball.motion = Vector3.ZERO
	return _space.intersect_shape(_ball, 1).is_empty()


## 壁に触れているとき、離れる向き。触れていなければ 0
func away(at: Vector3) -> Vector3:
	_ball.transform = Transform3D(Basis.IDENTITY, at)
	_ball.motion = Vector3.ZERO
	var touch := _space.get_rest_info(_ball)
	return touch.get("normal", Vector3.ZERO)


## 機体の芯が、まっすぐ通れるか。壁に触れていて clear が使えないとき用
func core_clear(from: Vector3, to: Vector3) -> bool:
	_ray.from = from
	_ray.to = to + from.direction_to(to) * CORE
	return _space.intersect_ray(_ray).is_empty()


## まっすぐ飛べるか
func clear(from: Vector3, to: Vector3) -> bool:
	_ball.transform = Transform3D(Basis.IDENTITY, from)
	_ball.motion = to - from
	return _space.cast_motion(_ball)[0] >= 1.0


func spot(id: int) -> Vector3:
	return _star.get_point_position(id)


## 近くの点。open を true にすると、そこから壁に当たらずに飛べるものを選ぶ。なければ -1
func near(at: Vector3, open := false) -> int:
	if open:
		var middle := Vector2i(roundi(at.x / STEP), roundi(at.z / STEP))
		var found := []
		for x in range(-2, 3):
			for z in range(-2, 3):
				found.append_array(_columns.get(middle + Vector2i(x, z), []))
		found.sort_custom(func(a: int, b: int) -> bool: return at.distance_squared_to(spot(a)) < at.distance_squared_to(spot(b)))
		for id: int in found.slice(0, 12):
			if clear(at, spot(id)):
				return id
	return _star.get_closest_point(at)


## from から to への道。行けなければ空
func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var now := Time.get_ticks_msec()
	for id: int in _shut.keys():
		if now >= _shut[id]:
			_star.set_point_disabled(id, false)
			_shut.erase(id)
	var a := near(from, true)
	var b := near(to)
	return PackedVector3Array() if a < 0 or b < 0 else _star.get_point_path(a, b, true)


## 閉まった戸などで進めなかった。しばらく別の道を通る
func shut(at: Vector3) -> void:
	var id := _star.get_closest_point(at)
	if id >= 0:
		_star.set_point_disabled(id)
		_shut[id] = Time.get_ticks_msec() + 6000

extends Control
## 左上のミニマップ。自分が真ん中で、見ている向きが上。壁の形は、マップの当たり判定から作る。
## 出すもの: 味方、味方の誰かに見えている敵(recon.gd)、UAVのピン(uavs.gd)、PING(pings.gd)、エリアと地点。
## 2階では、2階の壁に切り替わる。高さの違う人には ▲▼ が付く。

const Look := preload("res://scripts/ui/look.gd")
const Door := preload("res://scripts/map/door.gd")
const SIDE := 216.0
const CORNER := Vector2(20, 18)
const VIEW := 20.0          # 真ん中から端まで(m)
const STORY := 1.7          # これより高さが違えば、別の階とみなす
const ENEMY := Color(1.0, 0.33, 0.28)
const ALLY := Color(0.45, 0.8, 1.0)
const GROUND := Color(0.27, 0.34, 0.43)
const SLOPE := Color(0.38, 0.45, 0.53)
const LOW := Color(0.5, 0.57, 0.65)
const TALL := Color(0.87, 0.91, 0.95)

var main: Node
var me := Vector3.ZERO      # 真ん中に置く人の足元
var facing := 0.0           # 見ている向き
var zoom := SIDE / 2.0 / VIEW
var floors: Array = [0.0]   # いまのマップの、階ごとの床の高さ
var story := 0
var _map: Node
var _shapes: Array = []     # 階ごとの [[多角形, 色], ...]。下に塗るものから
var _land := Node2D.new()   # 壁と床。階が変わったときだけ描き直し、あとは回すだけ
var _clip := Control.new()
var _marks := Control.new()


func setup(_hud: Node, from: Node) -> void:
	main = from
	position = CORNER
	size = Vector2(SIDE, SIDE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for each: Control in [_clip, _marks]:
		each.size = size
		each.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(each)
	_clip.clip_contents = true
	_clip.add_child(_land)
	_land.draw.connect(_draw_land)
	_marks.draw.connect(_draw_marks)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.07, 0.11, 0.78))


func _process(_delta: float) -> void:
	if main.map == null or not main.map.is_inside_tree():
		return
	if main.map != _map:
		_map = main.map
		story = -1
		_shapes.clear()
	if _shapes.is_empty():
		floors = find_floors(_map)
		_shapes = floors.map(func(base: float) -> Array: return outline(_map, base))
	_follow()
	var now := floors.size() - 1 if floors.size() > 1 and me.y > floors[1] - 0.8 else 0
	if now != story:
		story = now
		_land.queue_redraw()
	_land.transform = Transform2D(facing, Vector2.ONE * zoom, 0.0, spot(Vector3.ZERO))
	_marks.queue_redraw()


## 誰を真ん中に置くか。倒れた後は見ている味方、観戦で誰も見ていなければマップの全体
func _follow() -> void:
	var player: Node = main.player
	var watched: Variant = player.watching
	zoom = SIDE / 2.0 / VIEW
	if player.dead and is_instance_valid(watched):
		me = watched.global_position
		facing = watched.global_rotation.y
	elif Net.spectating():
		me = Vector3.ZERO
		facing = 0.0
		zoom = SIDE / (maxf(_map.size.x, _map.size.y) + 2.0)
	else:
		me = player.global_position
		facing = player.yaw


## マップの中の場所が、ミニマップのどこになるか
func spot(at: Vector3) -> Vector2:
	return size / 2.0 + Vector2(at.x - me.x, at.z - me.z).rotated(facing) * zoom


# ---- 壁の形 ----

## 人がぶつかる形を1つずつ [xzの多角形, 下端, 上端, 坂か] にする。動くもの(ドアなど)は入れない
static func solids(map: Node3D) -> Array:
	var out := []
	for body: StaticBody3D in map.find_children("*", "StaticBody3D", true, false):
		if body.collision_layer & 5 == 0 or body is AnimatableBody3D or body is Door or body.is_queued_for_deletion():
			continue
		for each in body.get_children():
			if not each is CollisionShape3D or each.disabled or each.shape == null:
				continue
			var points := PackedVector3Array()
			if each.shape is BoxShape3D:
				for i in 8:
					points.append(each.shape.size * (Vector3(i & 1, i >> 1 & 1, i >> 2 & 1) - Vector3.ONE * 0.5))
			elif each.shape is ConvexPolygonShape3D:
				points = each.shape.points
			elif each.shape is CylinderShape3D:
				for i in 24:
					points.append(Vector3(cos(i * TAU / 12) * each.shape.radius, each.shape.height * (0.5 if i < 12 else -0.5), sin(i * TAU / 12) * each.shape.radius))
			if points.is_empty():
				continue
			var flat := PackedVector2Array()
			var low := INF
			var high := -INF
			for point: Vector3 in each.global_transform * points:
				flat.append(Vector2(point.x, point.z))
				low = minf(low, point.y)
				high = maxf(high, point.y)
			var hull := Geometry2D.convex_hull(flat)
			hull.resize(hull.size() - 1)  # 最後は最初と同じ点
			if hull.size() >= 3 and area(hull) > 0.005:
				out.append([hull, low, high, each.shape is ConvexPolygonShape3D])
	return out


static func area(shape: PackedVector2Array) -> float:
	var sum := 0.0
	for i in shape.size():
		sum += shape[i].cross(shape[(i + 1) % shape.size()])
	return absf(sum) / 2.0


## いちばん狭い向きの幅
static func _thin(shape: PackedVector2Array) -> float:
	var out := INF
	for i in shape.size():
		var side := (shape[(i + 1) % shape.size()] - shape[i]).normalized().orthogonal()
		var along := Array(shape).map(func(p: Vector2) -> float: return p.dot(side))
		out = minf(out, along.max() - along.min())
	return out


## 1階の床と、広い2階があればその床の高さ
static func find_floors(map: Node3D) -> Array:
	var wide := {}
	for each: Array in solids(map):
		var top := snappedf(each[2], 0.1)
		if top > 2.2 and top < 3.7 and area(each[0]) > 5.0 and _thin(each[0]) > 1.1 and not each[3]:  # 塀の上は床ではない
			wide[top] = wide.get(top, 0.0) + area(each[0])
	var best := 0.0
	for top: float in wide:
		if wide[top] > wide.get(best, 30.0):
			best = top
	return [0.0, best] if best > 0.0 else [0.0]


## ある階に立った人から見た、床、坂、低い物、壁
static func outline(map: Node3D, base: float) -> Array:
	var kinds := [[], [], [], []]
	for each: Array in solids(map):
		var low: float = each[1] - base
		var high: float = each[2] - base
		if each[3]:
			if (absf(low) < 0.5 and high > 0.4) or (absf(high) < 0.5 and low < -0.4):
				kinds[1].append([each[0], SLOPE])
		elif low < 1.1 and high >= 1.5:
			kinds[3].append([each[0], TALL])
		elif low < 0.9 and high > 0.35:
			kinds[2].append([each[0], LOW])
		elif absf(high) <= 0.35:
			kinds[0].append([each[0], GROUND])
	return kinds[0] + kinds[1] + kinds[2] + kinds[3]


func _draw_land() -> void:
	if _shapes.is_empty():
		return
	for each: Array in _shapes[maxi(0, story)]:
		_land.draw_colored_polygon(each[0], each[1])


# ---- 印 ----

func _draw_marks() -> void:
	if _map == null:
		return
	_marks.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.35), false, 1.5)
	_draw_goals()
	var old: float = main.streaks.uavs.pin_age / main.streaks.uavs.data.sweep
	if old < 1.1:  # 古くなるほど薄くしながら、次に立て直すまで残す
		var fade := lerpf(1.0, 0.4, old)
		for at: Vector3 in main.streaks.uavs.pins:
			_pin(at, Color(ENEMY, fade))
	var friends: Array = main.remotes.values().filter(func(each: Node) -> bool: return each.playing and each.visible and not each.dead)
	for each: Node3D in friends:
		if each == main.player.watching and main.player.dead:
			continue
		if Net.team_of(each.id) == Net.side():
			_arrow(each.global_position, each.global_rotation.y, ALLY, 7.0)
		elif Net.spectating():
			_arrow(each.global_position, each.global_rotation.y, ENEMY, 7.0)
	for each: Node3D in main.recon.seen():
		_dot(each.global_position)
	for who: int in main.pings.marks:
		var ping: Dictionary = main.pings.marks[who]
		var at := _inside(spot(ping.at))
		var wave: float = fmod(main.pings.STAY - ping.left, 1.0)
		_marks.draw_arc(at, 5.0 + wave * 13.0, 0, TAU, 24, Color(Look.YELLOW, 1.0 - wave), 2.0, true)
		_diamond(at, 6.5, Look.YELLOW)
	if not Net.spectating() or (main.player.dead and is_instance_valid(main.player.watching)):
		_arrow(me, facing, Color.WHITE, 8.0)


func _inside(at: Vector2) -> Vector2:
	return at.clamp(Vector2.ONE * 9.0, size - Vector2.ONE * 9.0)


## エリアの枠と、地点の名前
func _draw_goals() -> void:
	var squares := []
	if main.map.zone:
		for i: int in main.map.zone.sites.size():
			squares.append([main.map.zone.sites[i], main.map.zone.half_size, "", Look.YELLOW])
	for i: int in main.game.conquest.sites.size():
		squares.append([main.map.flags[i], main.map.flag_half, "AB"[i], Color.WHITE])
	for each: Array in squares:
		var half: float = each[1]
		var line := PackedVector2Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
			line.append(spot(each[0] + Vector3(corner.x * half, 0, corner.y * half)))
		for i in 4:  # 枠の外へはみ出す分は描かない
			var cut := _cut(line[i], line[i + 1])
			if not cut.is_empty():
				_marks.draw_line(cut[0], cut[1], Color(each[3], 0.9), 2.0, true)
		if each[2] != "":
			var font := get_theme_default_font()
			_marks.draw_string_outline(font, _inside(spot(each[0])) + Vector2(-6, 6), each[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color(0, 0, 0, 0.8))
			_marks.draw_string(font, _inside(spot(each[0])) + Vector2(-6, 6), each[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, each[3])


## 線の、ミニマップの内側にある部分。なければ空
func _cut(a: Vector2, b: Vector2) -> PackedVector2Array:
	var box := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	var out := Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, b]), box)
	return out[0] if not out.is_empty() else PackedVector2Array()


func _arrow(at: Vector3, yaw: float, color: Color, r: float) -> void:
	var p := spot(at)
	if p != _inside(p):  # 遠い味方は、端に小さな点で出す
		_marks.draw_circle(_inside(p), 3.5, color, true, -1.0, true)
		return
	var turn := facing - yaw
	var shape := PackedVector2Array([Vector2(0, -r), Vector2(r * 0.75, r * 0.8), Vector2(0, r * 0.35), Vector2(-r * 0.75, r * 0.8)])
	for i in 4:
		shape[i] = p + shape[i].rotated(turn)
	_marks.draw_colored_polygon(shape, color)
	shape.append(shape[0])
	_marks.draw_polyline(shape, Color(0, 0, 0, 0.7), 1.2, true)
	_height(at, p, color)


## いま見えている敵
func _dot(at: Vector3) -> void:
	var p := _inside(spot(at))
	_marks.draw_circle(p, 6.5, Color(0, 0, 0, 0.7), true, -1.0, true)
	_marks.draw_circle(p, 5.2, ENEMY, true, -1.0, true)
	_height(at, p, ENEMY)


## UAVのピン。先がその場所を指す
func _pin(at: Vector3, color: Color) -> void:
	var p := _inside(spot(at))
	var dark := Color(0, 0, 0, 0.7 * color.a)
	_marks.draw_colored_polygon(PackedVector2Array([p, p + Vector2(-5.5, -9), p + Vector2(5.5, -9)]), dark)
	_marks.draw_circle(p + Vector2(0, -11), 6.5, dark, true, -1.0, true)
	_marks.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -2), p + Vector2(-4, -9), p + Vector2(4, -9)]), color)
	_marks.draw_circle(p + Vector2(0, -11), 5.2, color, true, -1.0, true)
	_marks.draw_circle(p + Vector2(0, -11), 2.0, Color(1, 1, 1, color.a), true, -1.0, true)
	_height(at, p, color)


func _diamond(at: Vector2, r: float, color: Color) -> void:
	for each: Array in [[r + 1.5, Color(0, 0, 0, 0.7)], [r, color]]:
		_marks.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -each[0]), at + Vector2(each[0], 0), at + Vector2(0, each[0]), at + Vector2(-each[0], 0)]), each[1])


## 上か下の階にいる人の、右に付ける小さな三角
func _height(at: Vector3, p: Vector2, color: Color) -> void:
	if absf(at.y - me.y) < STORY or Net.spectating():
		return
	var way := -1.0 if at.y > me.y else 1.0
	var c := p + Vector2(11, -3)
	_marks.draw_colored_polygon(PackedVector2Array([c + Vector2(0, 4.5 * way), c + Vector2(4, -2.5 * way), c + Vector2(-4, -2.5 * way)]), Color(1, 1, 1, color.a))

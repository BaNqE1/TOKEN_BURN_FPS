extends "res://tests/test_movement.gd"
## 全マップ共通の検査: 公平さ、開始直後の射線、通れるか、エリアまでの道のり、エリア内の撃ち合い。

const Ballistics := preload("res://scripts/weapons/ballistics.gd")
const MapBase := preload("res://scripts/map/map_base.gd")
const Maps := preload("res://scripts/map/maps.gd")
const CELL := 0.25
## 歩いて上がれるはずの高い所
const HIGH := {"town": [Vector3(-12.5, 2.7, 0), Vector3(-10.2, 2.7, 0)], "heli": [Vector3(0, 1.2, 0), Vector3(-15.8, 2.7, 0)],
	"depot": [Vector3(-10, 2.8, 2.5), Vector3(-17, 2.8, 8)],
	"station": [Vector3(0, 1, 3), Vector3(-7.6, 1, 4)], "site": [Vector3(-10.5, 2.6, 1)],
	"office": [Vector3(-7, 3, 1.5), Vector3(-7, 3, -7), Vector3(2, 3, -5.5)],
	"academy": [Vector3(0, 3, 0), Vector3(-10, 3, -4.5), Vector3(-7.5, 3, -8.8), Vector3(1.5, 3, -6.4)],
	"china": [Vector3(-12.5, 3, -6), Vector3(0, 3, -6), Vector3(0, 3, 0)],
	"sand": [Vector3(8, 1.3, -12), Vector3(6, 1.3, -12)],
	"orbit": [Vector3(-14, 3, -8), Vector3(1, 3, -9), Vector3(6, 3, -6.9)],
	"burner": [Vector3(-8.5, 3, -9), Vector3(4, 3, -7.25), Vector3(-17, 3, -10.6)],
	"park": [Vector3(-10, 3, -11), Vector3(0.5, 3, -10.75), Vector3(9, 3, -9.5), Vector3(-5, 2.88, -5.25), Vector3(-18, 3.4, 3)],
	"brazil": [Vector3(-12, 3, 9), Vector3(0, 3, 8), Vector3(-18, 3, -9), Vector3(-5, 3, -8)]}
const CLIMB := 0.13  # 1マス進む間に上がれる高さ(坂)

var arena: Node3D
var space: PhysicsDirectSpaceState3D
var half := Vector2.ZERO


func _run() -> void:
	get_child(0).free()
	var only := OS.get_cmdline_user_args()
	if only.is_empty() or "vehicles" in only:
		await _vehicles()
	for which: String in Maps.playable():
		if which in ["arena", "small"] or (not only.is_empty() and not which in only):
			continue  # この2枚には専用のテストがある
		arena = Maps.make(which)
		add_child(arena)
		await ticks(2)
		space = arena.get_world_3d().direct_space_state
		half = Vector2(absf(arena.spawns[0].origin.x) + 1.0, 14.5)
		await _check(which)
		arena.free()
		await ticks(1)


## 乗り物: 見えている形と、弾が当たる形が合っているか
func _vehicles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for each: Array in [["ヘリ", preload("res://models/helicopter.scn"), 2.9], ["バイク", preload("res://models/bike.scn"), 1.3], ["戦車", preload("res://models/tank.scn"), 2.6]]:
		var it: Node3D = MapBase.make_vehicle(each[1])
		add_child(it)
		await ticks(2)
		space = it.get_world_3d().direct_space_state
		var mesh: MeshInstance3D = it.find_children("*", "MeshInstance3D")[0]
		var tri := TriangleMesh.new()
		tri.create_from_faces(MapBase.vehicle_faces(each[1], it))
		var box := mesh.mesh.get_aabb()
		var through := 0  # 見えているのに弾が抜ける
		var ghost := 0    # 何もない所で弾が止まる
		for i in 3000:
			var to := box.position + Vector3(rng.randf() * box.size.x, rng.randf() * each[2], rng.randf() * box.size.z)
			var from := Vector3(0, rng.randf_range(0.3, 2.5), 0) + Vector3(12, 0, 0).rotated(Vector3.UP, rng.randf() * TAU)
			var far := to + (to - from).normalized() * 14.0
			var seen: Dictionary = tri.intersect_segment(from, far)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, far, Ballistics.WORLD_MASK))
			through += int(not seen.is_empty() and hit.is_empty())
			ghost += int(seen.is_empty() and not hit.is_empty())
		check("%s: 見た目と当たる形が合っている" % each[0], through <= 3 and ghost <= 3, "3000本中 すり抜け%d 見えない壁%d" % [through, ghost])
		for lump: CollisionShape3D in it.get_node("solid").get_children():
			if not lump.shape is BoxShape3D:
				check("%s: 人には箱としてぶつかる" % each[0], false)
		if each[0] == "バイク":
			check("バイク: 人には箱1つ、弾は車輪のすき間を通る", it.get_node("solid").get_child_count() == 1 and _bike_gap())
		if each[0] == "戦車":
			var sign_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-3, 1.6, -2.9), Vector3(3, 1.6, -2.9), 0xff))
			var tall := PhysicsShapeQueryParameters3D.new()
			tall.shape = CapsuleShape3D.new()
			tall.shape.radius = 0.32
			tall.shape.height = 1.8
			tall.transform.origin = Vector3(0, 0.91, -3.0)
			check("戦車: 「巡回中」の札は、弾も人も通す", sign_hit.is_empty() and space.intersect_shape(tall).is_empty())
			check("戦車: 砲身には弾が当たる", not space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-3, 1.96, -2.9), Vector3(3, 1.96, -2.9), 8)).is_empty())
		it.free()


## 箱の中なのに、弾が抜ける所があるか
func _bike_gap() -> bool:
	for y in 24:
		for z in 34:
			var at := Vector3(0, 0.05 + y * 0.04, -0.7 + z * 0.04)
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.LEFT * 3, at + Vector3.RIGHT * 3, 8)).is_empty():
				return true
	return false


func _check(which: String) -> void:
	var wrong := 0
	var reach_x := maxi(120, ceili(arena.size.x / 2.0 / 0.147))
	var reach_z := maxi(98, ceili(arena.size.y / 2.0 / 0.147))
	for y: float in [6.0, 5.0, 2.4, 1.0]:  # 屋根の上、2階の部屋、2階の床の下、低い窓の下から、それぞれ下を見る
		for ix in range(-reach_x, reach_x + 1):
			for iz in range(-reach_z, reach_z + 1):
				if absf(_floor(ix * 0.147, y, iz * 0.147) - _floor(-ix * 0.147, y, -iz * 0.147)) > 0.01:
					wrong += 1
	check(which + ": 180度回しても同じ地形", wrong == 0, "不一致 %d" % wrong)

	# ドアが閉まっていても開いていても、陣地どうしは見えず、撃ち抜けない
	var sniper: Resource = load("res://data/weapons/sniper.tres")
	for open: bool in [false, true]:
		await _doors(open)
		var seen := 0
		var pierced := 0
		var lines := []
		var x: float = arena.spawns[0].origin.x
		var rows := maxi(13, floori((arena.size.y / 2.0 - 0.5) / 0.95))
		for az in range(-rows, rows + 1):
			for bz in range(-rows, rows + 1):
				for h: float in [1.05, 1.65, 2.1]:
					var a := Vector3(x + 0.4, h, az * 0.95)
					var b := Vector3(-x - 0.4, 1.6, bz * 0.95)
					if _solid(a) or _solid(b) or _floor(a.x, 2.4, a.z) < 0.0 or _floor(b.x, 2.4, b.z) < 0.0:
						continue
					if _clear(a, b):
						seen += 1
						if open:
							lines.append("%.1f→%.1f(高さ%.2f)" % [a.z, b.z, h])
					if h > 1.5 and h < 2.0 and Ballistics.trace(space, [], a, (b - a).normalized(), sniper).end.x > -x - 1.0:
						pierced += 1
						if open:
							lines.append("抜%.1f→%.1f" % [a.z, b.z])
		check("%s: 開始位置から相手の陣地が見えない(ドア%s)" % [which, "開" if open else "閉"], seen == 0 and pierced == 0,
				"見える%d 狙撃銃で抜ける%d %s" % [seen, pierced, " ".join(lines.slice(0, 40))])

	# 歩き(坂あり)と乗り越えだけで行ける場所。ドアは開けた状態
	var reach := _flood(arena.spawns[0].origin)
	var other := _flood(arena.spawns[1].origin)
	check(which + ": 相手の陣地まで歩ける", _cost(reach, arena.spawns[1].origin) > 0.0)
	for spot: Vector3 in HIGH.get(which, []):
		check("%s: 高い所まで歩いて上がれる %s" % [which, spot], _cost(reach, spot) > 0.0 and _cost(other, spot * Vector3(-1, 1, -1)) > 0.0)
	var clear := true
	for side in 2:
		for index in arena.spread.size():
			var spot: Transform3D = arena.spawn_spot(side, index)
			var at := spot.origin
			clear = clear and absf(_floor(at.x, 2.4, at.z)) < 0.02 and _cost(reach, at) >= 0.0 \
					and at.is_equal_approx(arena.spawn_spot(1 - side, index).origin * Vector3(-1, 1, -1))
			for turn in 8:  # 体の太さの分、周りに何もない
				var edge := at + Vector3(0.42, 0, 0).rotated(Vector3.UP, turn * PI / 4)
				for h: float in [0.2, 0.9, 1.7]:
					clear = clear and not _solid(edge + Vector3.UP * h)
	check(which + ": 味方5人が並んで立てる", clear)
	var text := ""
	var far := 0.0
	var fair := true
	for i in arena.zone.sites.size():
		var a := _to_site(reach, i)
		var b := _to_site(other, i)
		text += "%s %.0fm/%.0fm  " % [arena.zone.names[i], a, b]
		far = maxf(far, maxf(a, b))
		if arena.zone.sites[i] * Vector3(1, 0, 1) == Vector3.ZERO:
			fair = fair and absf(a - b) < 0.6
		else:  # 北と南は、互いに入れ替えた形になっていること
			fair = fair and absf(a - _to_site(other, arena.zone.sites.find(-arena.zone.sites[i]))) < 0.6 and absf(a - b) < 6.0
	check(which + ": エリアまでの道のりが公平", fair and far > 0.0 and far < 32.0, text)

	# エリアの中: 立てば撃ち合え、しゃがめば隠れられる壁がある
	for i in arena.zone.sites.size():
		var spots: Array[Vector3] = []
		for ix in range(-12, 13):
			for iz in range(-12, 13):
				var at: Vector3 = arena.zone.sites[i] + Vector3(ix, 0, iz) * arena.zone.half_size / 12.5
				if reach.has(_cell(at)) and not _solid(at + Vector3.UP * 0.65):
					spots.append(at)
		await _doors(false)  # せり上がる壁がある場合は、上げた状態で調べる
		var fights := 0
		var hides := 0
		for a in spots:
			for b in spots:
				if a.distance_to(b) < 2.2 or a.x > b.x:
					continue
				var standing := _clear(a + Vector3.UP * 1.65, b + Vector3.UP * 1.65)
				fights += int(standing)
				hides += int(standing and not _clear(a + Vector3.UP * 1.65, b + Vector3.UP * 1.1))
		await _doors(true)
		check("%s: %sの中で撃ち合いと隠れ合いができる" % [which, arena.zone.names[i]], fights > 200 and hides > 60,
				"立って撃てる%d しゃがむと隠れる%d" % [fights, hides])


func _doors(open: bool) -> void:
	for door: Node in arena.doors:
		door.is_open = open
	await seconds(0.4)


func _floor(x: float, y: float, z: float) -> float:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y, z), Vector3(x, -1, z), 1 | 4))
	return hit.position.y if hit else -1.0


func _clear(a: Vector3, b: Vector3) -> bool:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, Ballistics.WORLD_MASK)).is_empty()


func _solid(at: Vector3) -> bool:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = at
	query.collision_mask = 1 | 4
	return not space.intersect_point(query, 1).is_empty()


func _cell(at: Vector3) -> Vector3i:
	return Vector3i(roundi(at.x / CELL), roundi(at.y / 1.4), roundi(at.z / CELL))


## 坂と階段も含めて、歩いて行ける所を広げる。値は [道のり(m), 床の高さ]
func _flood(from: Vector3) -> Dictionary:
	var start := _cell(from)
	var seen := {start: [0.0, 0.0]}
	var queue: Array[Vector3i] = [start]
	var i := 0
	while i < queue.size():
		var at := queue[i]
		i += 1
		var h: float = seen[at][1]
		for d: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
			var x := (at.x + d.x) * CELL
			var z := (at.z + d.z) * CELL
			var next_h := _floor(x, h + 1.0, z)
			if next_h < -0.5 or absf(next_h - h) > CLIMB:
				continue
			var next := Vector3i(at.x + d.x, roundi(next_h / 1.4), at.z + d.z)
			if seen.has(next) or player._overlaps(player._probe, Vector3(x, next_h + 0.75, z)):
				continue
			seen[next] = [seen[at][0] + CELL, next_h]
			queue.append(next)
	return seen


func _cost(reach: Dictionary, at: Vector3) -> float:
	return reach[_cell(at)][0] if reach.has(_cell(at)) else -1.0


func _to_site(reach: Dictionary, i: int) -> float:
	var best := INF
	for cell: Vector3i in reach:
		var at := Vector3(cell.x * CELL, reach[cell][1], cell.z * CELL)
		var local: Vector3 = at - arena.zone.sites[i]
		if absf(local.x) <= arena.zone.half_size and absf(local.z) <= arena.zone.half_size and absf(local.y) < 0.6:
			best = minf(best, reach[cell][0])
	return best

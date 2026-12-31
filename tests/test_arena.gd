extends "res://tests/test_movement.gd"
## 本番マップの公平さ、通れるか、制圧エリアのテスト。

const Ballistics := preload("res://scripts/weapons/ballistics.gd")
const STEP_M := 0.25
var arena: Node3D
var space: PhysicsDirectSpaceState3D


func _run() -> void:
	get_child(0).free()
	arena = load("res://scenes/maps/arena_01.tscn").instantiate()
	add_child(arena)
	await ticks(2)
	space = arena.get_world_3d().direct_space_state
	_test_symmetry()
	_test_paths()
	_test_spawns()
	await _test_zone()
	await _test_walkthrough()


func height(x: float, z: float) -> Array:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 5, z), Vector3(x, -1, z), 1))
	return [snappedf(hit.position.y, 0.01), hit.collider.has_meta("density")] if hit else [-1.0, false]


func _test_symmetry() -> void:
	var wrong := 0
	var n := 0
	var x := -11.93
	while x < 12:
		var z := -7.93
		while z < 8:
			n += 1
			if height(x, z) != height(-x, -z):
				wrong += 1
			z += 0.11
		x += 0.11
	check("180度回しても同じ地形", wrong == 0, "%d地点で不一致 %d" % [n, wrong])
	var a: Transform3D = arena.spawns[0]
	var b: Transform3D = arena.spawns[1]
	check("開始位置も対称", (a.origin * Vector3(-1, 1, -1)).is_equal_approx(b.origin)
			and (a.basis.z + b.basis.z).length() < 0.001)


func blocked(x: float, z: float) -> bool:
	return player._overlaps(player._probe, Vector3(x, 0.65, z))


## 床を歩くだけで(ジャンプも乗り越えもなしで)行ける範囲を塗る
func flood(from: Vector3) -> Dictionary:
	var start := Vector2i(roundi(from.x / STEP_M), roundi(from.z / STEP_M))
	var seen := {start: 0}
	var queue: Array[Vector2i] = [start]
	var i := 0
	while i < queue.size():
		var at := queue[i]
		i += 1
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next := at + d
			if not seen.has(next) and not blocked(next.x * STEP_M, next.y * STEP_M):
				seen[next] = seen[at] + 1
				queue.append(next)
	return seen


func _test_paths() -> void:
	var reach := flood(arena.spawns[0].origin)
	var lost := 0
	for ix in range(-46, 47):
		for iz in range(-30, 31):
			if not blocked(ix * STEP_M, iz * STEP_M) and not reach.has(Vector2i(ix, iz)):
				lost += 1
	check("閉じ込められる場所がない", lost == 0, "歩ける %d地点、行けない %d" % [reach.size(), lost])
	for spot in [["相手の陣地", Vector2(11, 0)], ["中央", Vector2(0, 0)], ["室内CQB", Vector2(-3, 7)], ["低い遮蔽の側面", Vector2(3, 6.5)]]:
		check("歩いて行ける: " + spot[0], reach.has(Vector2i((spot[1] / STEP_M).round())))


func _test_spawns() -> void:
	var data: Resource = player.weapon.data
	var seen := 0
	var pierced := 0
	# 陣地の中のどこに立っていても、相手の陣地は見えず、撃ち抜けもしない
	for az in range(-7, 8):
		for bz in range(-7, 8):
			for h: float in [1.05, 1.65]:
				var a := Vector3(-11.3, h, az)
				var b := Vector3(11.3, 1.65, bz)
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty():
					seen += 1
					if h > 1.5:
						print("  見える: z=%d → z=%d" % [az, bz])
				var shot := Ballistics.trace(space, [], a, (b - a).normalized(), data)
				if shot.end.x > 9.5:
					pierced += 1
	check("陣地どうしは見えない", seen == 0, "%d本の射線" % seen)
	check("陣地どうしは撃ち抜けない", pierced == 0, "%d本" % pierced)
	# 制圧エリアは、どちらの側からも複数の方向から狙える(1か所で守り切れない)
	var sides := {}
	for ix in range(-46, 47):
		for iz in range(-30, 31):
			var at := Vector3(ix * STEP_M, 1.65, iz * STEP_M)
			if at.length() < 3.0 or blocked(at.x, at.z):
				continue
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(at, Vector3(0, 1.3, 0), 1)).is_empty():
				var lane := "北" if at.z < -3 else ("南" if at.z > 3 else ("西" if at.x < 0 else "東"))
				sides[lane] = sides.get(lane, 0) + 1
	check("中央は4方向から狙える", sides.size() == 4, str(sides))


func _test_zone() -> void:
	var zone: Node3D = arena.zone
	var wins: Array[int] = []
	zone.captured.connect(func(who: int) -> void: wins.append(who))
	var mid := Vector3.ZERO
	var out := Vector3(5, 0, 0)
	zone.tick(14.0, [mid])
	check("15秒までは出ない", not zone.visible and zone.progress[0] == 0.0)
	zone.tick(1.0, [out, out])
	check("15秒で出る", zone.visible)
	zone.tick(3.0, [mid, out])
	zone.tick(1.0, [mid, mid])
	near("2人いると進まない", zone.progress[0], 3.0, 0.001)
	zone.tick(1.0, [out, mid])
	zone.tick(1.0, [out, out])
	near("離れても消えない", zone.progress[0], 3.0, 0.001)
	near("相手の分は別に貯まる", zone.progress[1], 1.0, 0.001)
	zone.tick(3.9, [mid, out])
	check("合計7秒までは勝ちにならない", zone.winner == -1)
	zone.tick(0.1, [mid, out])
	check("合計7秒で制圧", wins == [0] and zone.winner == 0)
	zone.restart()
	zone.tick(15.0, [[out, out], [out]])
	zone.tick(1.0, [[mid, mid, out], [out]])
	near("味方2人で踏んでも速さは同じ", zone.progress[0], 1.0, 0.001)
	zone.tick(1.0, [[mid, mid, out], [mid]])
	near("敵が1人でも入ると止まる", zone.progress[0], 1.0, 0.001)
	zone.tick(1.0, [[], [mid]])
	near("全員倒れたチームは踏めない", zone.progress[1], 1.0, 0.001)
	zone.restart()
	check("やり直すと消える", not zone.visible and zone.progress == [0.0, 0.0])
	check("エリアの中は全部踏める", not blocked(0, 0) and not blocked(1.4, 1.4) and not blocked(-1.4, -1.4))
	await ticks(1)


func _test_walkthrough() -> void:
	# 本物の移動で中央へ走る
	player.spawn_at(arena.spawns[0])
	await seconds(0.2)
	var n := 0
	for goal: Vector3 in [Vector3(-10.0, 0, -2.4), Vector3(-7.0, 0, -2.4), Vector3(-4.0, 0, -2.2), Vector3(-1.0, 0, -1.2)]:
		while n < 1200:
			var to := goal - player.global_position
			to.y = 0
			if to.length() < 0.25:
				break
			player.yaw = atan2(-to.x, -to.z)
			sprint()
			await ticks(1)
			n += 1
	check("ダッシュで中央に着く", n * TICK < 3.2 and arena.zone.contains(player.global_position), "%.2f秒" % (n * TICK))
	player.cmd = Player.Command.new()

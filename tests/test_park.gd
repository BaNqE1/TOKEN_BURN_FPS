extends "res://tests/test_office.gd"
## ゆうやけランド: コースター、回転木馬、鏡、垂れ幕、落とし戸、窓、出入口、復活できる場所。本体(main.tscn)を動かして調べる。

const Coaster := preload("res://scripts/map/park_coaster.gd")
const Carousel := preload("res://scripts/map/park_carousel.gd")
const Mirror := preload("res://scripts/map/park_mirror.gd")
const EAST := -PI / 2


func _run() -> void:
	get_child(0).free()
	player.free()
	Settings.read_only = true
	Settings.map = "park"
	Settings.shuffle = false
	Settings.tough = false
	Settings.primary = 0
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	add_child(main)
	main.close_lobby()
	player = main.player
	player.local_input = false
	map = main.map
	for each: Node in get_tree().get_nodes_in_group("targets"):
		each.free()
	await ticks(3)
	_respawns()
	await _coaster()
	await _carousel()
	await _mirrors()
	await _banner()
	await _drops()
	await _ways()


func named(title: String) -> Array:
	return range(map.uses.size()).filter(func(i: int) -> bool: return map.uses[i].name == title)


## 時刻を from から to まで進める。main が進める分は上書きする
func pass_time(from: float, to: float) -> void:
	for i in roundi((to - from) * 120.0):
		map.time = from + i / 120.0
		await ticks(1)


func walk(time: float, run := false, hop := false) -> void:
	player.cmd.move = Vector2(0, 1)
	player.cmd.sprint = run
	if hop:
		await seconds(0.2)
		player.cmd.jump = true
		await ticks(1)
		player.cmd.jump = false
	await seconds(time)
	player.cmd = Player.Command.new()


func clear(from: Vector3, to: Vector3) -> bool:
	return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1 | 8)).is_empty()


func buried() -> bool:
	return player._overlaps(player._probe, player.global_position + Vector3.UP * 0.7)


func _respawns() -> void:
	var even := true
	var free := true
	var wide := CylinderShape3D.new()
	wide.radius = 0.5
	wide.height = 1.6
	for at: Transform3D in map.respawns:
		even = even and map.respawns.any(func(b: Transform3D) -> bool:
			return b.origin.is_equal_approx(at.origin * Vector3(-1, 1, -1)) and (b.basis.z + at.basis.z).length() < 0.01)
		var floor_hit: Dictionary = player._ray(at.origin + Vector3.UP, at.origin + Vector3.DOWN)
		var ok: bool = not floor_hit.is_empty() and absf(floor_hit.position.y - at.origin.y) < 0.03 and not player._overlaps(wide, at.origin + Vector3.UP * 0.95, 1 | 4 | 8 | 16)
		if not ok:
			print("     ふさがっている ", at.origin)
		free = free and ok
	check("復活できる場所が16か所以上あり、180度回すと重なる", map.respawns.size() >= 16 and even, "%dか所" % map.respawns.size())
	check("復活できる場所の周り0.5mに物がない", free)
	# 出た瞬間に、遠くの立てる場所からどれだけ見えるか
	var worst := 0.0
	for at: Transform3D in map.respawns:
		var seen := 0
		var all := 0
		for ix in range(-12, 13):
			for iz in range(-7, 8):
				var eye := Vector3(ix * 2.0, 1.65, iz * 2.0)
				if eye.distance_to(at.origin) > 14.0 and not player._overlaps(player._probe, eye + Vector3.DOWN * 0.95):
					all += 1
					seen += int(clear(eye, at.origin + Vector3.UP * 1.5))
		worst = maxf(worst, float(seen) / all)
	check("復活した瞬間に、14mより遠くからはほとんど見えない", worst < 0.13, "一番見える所で %.0f%%" % (worst * 100))


func _coaster() -> void:
	var track: Node = map.get_children().filter(func(n: Node) -> bool: return n is Coaster)[0]
	var cars: Array = track._cars
	var even := true
	var fast := 0.0
	for i in 1200:
		var s := Coaster.gone(i / 20.0)
		even = even and Coaster.spot(s).is_equal_approx(Coaster.spot(s + Coaster.LAP / 2) * Vector3(-1, 1, -1))
		fast = maxf(fast, (Coaster.gone((i + 1) / 20.0) - s) * 20.0)
	check("2本の列車は、いつも180度回した位置を走る", even and cars.size() == 6, "最高 %.1fm/s" % fast)
	map.time = 1.0
	await ticks(3)
	check("止まっている時、床は乗り場と同じ高さ", absf(cars[1].global_position.y + Coaster.FLOOR - 3.0) < 0.001 and absf(cars[1].global_position.x - Coaster.STATION) < 0.01)
	# 乗り場から歩いて乗り、向こうの乗り場まで運ばれる
	await stand(Vector3(9.25, 3, -7.0), PI)
	map.time = 1.0
	player.cmd.move = Vector2(0, 1)
	for i in 120:
		map.time = 1.0 + i / 120.0
		await ticks(1)
	player.cmd = Player.Command.new()
	check("歩いて乗れて、内側の壁で止まる", absf(player.global_position.z + 4.88) < 0.06 and player.global_position.y > 2.98, str(player.global_position))
	var steady := true
	for i in 1440:
		map.time = 2.5 + i / 120.0
		await ticks(1)
		steady = steady and player.global_position.distance_to(cars[1].global_position) < 1.0
	check("動いている間、落ちずに運ばれ、反対側の乗り場へ着く", steady and player.global_position.distance_to(Vector3(-9.25, 3, 5.2)) < 0.9, str(player.global_position))
	# 線路にいる人
	for spot: Array in [[Vector3(-9, 2.88, -5.2), "まっすぐな所"], [Coaster.spot(37.0), "曲がる所"], [Vector3(-8.7, 2.88, -5.6), "館の戸口の前"]]:
		map.time = 1.0
		await ticks(2)
		await stand(spot[0], 0.0)
		await pass_time(4.0, 11.0)
		check("線路(%s)に立っていても、ひかれずに大通りの側へ下りる" % spot[1], player.global_position.y < 0.1 and not player.dead and not buried(), str(player.global_position))
	await stand(Vector3(-8.7, 3, -6.9), PI)
	await pass_time(4.0, 11.0)
	check("戸口の中に立つ人は、押されない", player.global_position.distance_to(Vector3(-8.7, 3, -6.9)) < 0.05)
	await stand(Vector3(9.25, 3, -6.05), PI)
	await pass_time(4.0, 14.0)
	check("乗り場の縁に立つ人も、落とされない", player.global_position.y > 2.98, str(player.global_position))
	# 時計が飛んでも埋まらない
	map.time = 1.0
	await ticks(2)
	await stand(Coaster.spot(Coaster.LONG - Coaster.STATION + Coaster.gone(8.0)), 0.0)
	await pass_time(8.0, 9.0)
	check("時計が飛んでも、車両に埋まらない", not buried(), str(player.global_position))
	# 走っている間は、射線を切る
	map.time = 1.0
	await ticks(3)
	var from := Vector3(-4.8, 4.3, -7.0)
	var to := Vector3(-4.8, 1.5, 0.0)
	var open := clear(from, to)
	var cut := 0
	for i in 70:
		map.time = 4.0 + i * 0.1
		await ticks(2)
		cut += int(not clear(from, to))
	check("列車が通る間だけ、2階と大通りの射線が切れる", open and cut > 4 and cut < 40, "%.1f秒" % (cut * 0.1))
	map.reset_doors()
	await ticks(2)
	check("次のラウンドで、始めの乗り場に戻る", absf(cars[1].global_position.x - Coaster.STATION) < 0.01 and absf(cars[4].global_position.x + Coaster.STATION) < 0.01)
	# レールの上から、回転木馬の屋根へ
	await stand(Vector3(0.6, 2.88, -5.0), PI)
	await walk(1.0, true, true)
	check("レールから回転木馬の屋根へ飛び移れる", player.global_position.y > 2.9, str(player.global_position))


func _carousel() -> void:
	var ring: Node3D = map.get_children().filter(func(n: Node) -> bool: return n is Carousel)[0]
	map.time = 1.0
	await ticks(3)
	await stand(Vector3(-4.6, 0, 0.3), EAST)
	await walk(0.6)
	check("回転木馬の床へ歩いて上がれる", player.global_position.x > -3.2 and player.global_position.y > 0.04, str(player.global_position))
	# 床の上の、どこに立っていても運ばれて無事
	for start: Vector3 in [Vector3(-1.6, 0.05, 0.3), Vector3(0.2, 0.05, 1.5), Vector3(-3.1, 0.05, -0.4)]:
		map.time = 1.0
		await ticks(2)
		await stand(start, 0.0)
		var at := player.global_position
		await pass_time(4.9, 11.0)
		var want := at.rotated(Vector3.UP, Carousel.angle(11.0) - Carousel.angle(4.9))
		check("床に立つ人は、床といっしょに回る %s" % start, player.global_position.distance_to(want) < 0.35 and not buried(), "%s 目標%s" % [player.global_position, want])
	# 回る馬の間を、歩き回っても埋まらない
	map.time = 5.0
	await reset(Vector3(-1.6, 0.05, 0), 0.0)
	var stuck := 0
	for i in 1700:
		map.time = 5.0 + i / 120.0
		player.yaw = i * 0.011
		player.cmd.move = Vector2(0, 1)
		player.cmd.jump = i % 170 == 0
		await ticks(1)
		stuck += int(buried() and player.state != player.State.VAULT)
	player.cmd = Player.Command.new()
	check("回っている間に歩き回っても、馬や柱に埋まらない", stuck < 12 and not player.dead, "重なった回数 %d" % stuck)
	# 木馬は動く遮蔽
	var blocked := [0, 0]
	for i in 60:
		map.time = 5.0 + i * 0.25
		await ticks(2)
		blocked[int(clear(Vector3(-4, 1.4, -2.3), Vector3(2.2, 1.4, -2.3)))] += 1
	check("回る馬と馬車で、射線が通ったり切れたりする", blocked[0] > 10 and blocked[1] > 10, "切れる%d 通る%d" % blocked)
	map.reset_doors()
	await ticks(2)
	check("次のラウンドで、元の向きに戻る", absf(ring.rotation.y) < 0.001)


func _mirrors() -> void:
	var all: Array = map.breakables.filter(func(b: Node) -> bool: return b is Mirror)
	check("鏡が12枚ある", all.size() == 12, str(all.size()))
	# 西の部屋から、鏡を撃って東の部屋へ
	await stand(Vector3(-9.3, 0, -7.9), EAST)
	await walk(0.6)
	check("割れていない鏡は通れない", player.global_position.x < -8.8, str(player.global_position))
	await stand(Vector3(-9.6, 0, -8.2), EAST)
	await fire()
	var hit: Array = all.filter(func(b: Node) -> bool: return b.broken)
	check("撃つと、その鏡だけが割れて、向こうが見える", hit.size() == 1 and not hit[0]._whole.visible)
	await walk(0.9)
	check("割れた鏡は、歩いて通り抜けられる", player.global_position.x > -8.0, str(player.global_position))
	map.reset_doors()
	check("次のラウンドで、鏡が元に戻る", all.all(func(b: Node) -> bool: return not b.broken and b._whole.visible))


func _banner() -> void:
	var all := named("垂れ幕")
	check("垂れ幕が2枚ある", all.size() == 2)
	var door: Node = map.doors[map.uses[all[0]].doors[0]]
	await stand(Vector3(-12.3, 0, 0.9), EAST)
	await aim_at(door.global_position + Vector3(-0.18, 3.55, 0.0))
	await fire()
	await seconds(0.6)
	check("風船を撃つと、幕が下りる", door.is_open and door._cloth.scale.y > 0.99)
	check("反対側の幕は動かない", not map.doors[map.uses[all[1]].doors[0]].is_open)
	check("幕は弾を止めない", clear(Vector3(-9.5, 1.5, 0.4), Vector3(-7.9, 1.5, 0.4)))
	await stand(Vector3(-9.6, 0, 0.4), EAST)
	await walk(0.7)
	check("幕は歩いて通り抜けられる", player.global_position.x > -8.0, str(player.global_position))
	await seconds(11.5)
	check("12秒で上がり、風船が戻る", not door.is_open and door._balloons.visible and door._cloth.scale.y < 0.08)
	await stand(Vector3(-9.3, 0, 3.9), EAST)
	await aim_at(Vector3(-8.7, 1.3, 4.6))
	check("柱のひもに F の案内が出る", map.find_use(player.eye_position(), player.aim_basis() * Vector3.FORWARD) == all[0] and map.use_name(all[0]).begins_with("垂れ幕を下ろす"))
	player.used.emit()
	await ticks(3)
	check("F でも下りる", door.is_open)
	map.reset_doors()
	check("次のラウンドで、上がっている", not door.is_open and door._balloons.visible)


func _drops() -> void:
	var hatches := named("落とし戸")
	check("落とし戸が4つある", hatches.size() == 4)
	for use: int in hatches:
		var top: Vector3 = map.uses[use].at[0]
		await stand(Vector3(top.x, 3, top.z), 0.0)
		map.set_use(use, true)
		await seconds(0.9)
		var at := player.global_position
		await walk(0.4)
		check("落とし戸 %s から1階へ落ち、歩き出せる" % top, at.y < 0.05 and player.global_position.distance_to(at) > 0.4, str(at))
	map.reset_doors()
	for spot: Array in [[Vector3(-13.6, 3, -9.3), PI / 2, "館の西"], [Vector3(-5.0, 3, -13.1), 0.0, "館の北"], [Vector3(-3.9, 3, -7.6), EAST, "館の東"], [Vector3(-11.0, 3, -7.1), PI, "館の大通り側"],
			[Vector3(7.5, 3, -12.9), 0.0, "乗り場の北"], [Vector3(4.9, 3, -7.6), PI / 2, "乗り場の西"]]:
		for side: int in [1, -1]:
			await stand(spot[0] * Vector3(side, 1, side), spot[1] + (0.0 if side == 1 else PI))
			await walk(1.5, false, true)
			check("2階の%sの窓から飛び降りられる(%d)" % [spot[2], side], player.global_position.y < 1.6, str(player.global_position))
	check("窓を割っている", not broken().is_empty())
	map.reset_doors()
	check("次のラウンドで、窓が元に戻る", broken().is_empty())


## 階段、橋、1階の出入口のすべてを、実際に歩く
func _ways() -> void:
	for side: int in [1, -1]:
		var flip := Vector3(side, 1, side)
		var turn := 0.0 if side == 1 else PI
		for stair: Array in [[Vector3(-13.3, 0, -13.0), EAST, "館"], [Vector3(15.25, 0, -14.5), PI, "乗り場"]]:
			await stand(stair[0] * flip, stair[1] + turn)
			await walk(1.6, true)
			check("%sの階段をダッシュで上がれる(%d)" % [stair[2], side], absf(player.global_position.y - 3.0) < 0.05, str(player.global_position))
		await stand(Vector3(-4.0, 3, -10.8) * flip, EAST + turn)
		await walk(2.4)
		check("橋を渡れる(%d)" % side, (player.global_position * flip).x > 4.6, str(player.global_position))
		await stand(Vector3(-8.7, 3, -7.2) * flip, PI + turn)
		await walk(0.5)
		var out := absf(player.global_position.z) < 5.6 and absf(player.global_position.y - Coaster.HIGH) < 0.03
		player.yaw += PI
		await walk(0.6)
		check("2階の戸口とレールの板を、歩いて行き来できる(%d)" % side, out and player.global_position.y > 2.98, str(player.global_position))
		for door: Array in [[Vector3(-14.4, 0, -10.45), EAST, "館の西"], [Vector3(-3.1, 0, -10.8), EAST, "館の東"], [Vector3(-12.4, 0, -6.3), PI, "館の南1"], [Vector3(-5.8, 0, -6.3), PI, "館の南2"], [Vector3(-5.05, 0, -13.9), PI, "館の北"],
				[Vector3(-8.6, 0, -11.25), EAST, "館の中1"], [Vector3(-5.35, 0, -9.4), PI, "館の中2"],
				[Vector3(4.1, 0, -8.45), EAST, "乗り場の西"], [Vector3(14.4, 0, -7.0), EAST, "乗り場の東"], [Vector3(5.8, 0, -6.3), PI, "乗り場の南1"], [Vector3(12.6, 0, -6.3), PI, "乗り場の南2"], [Vector3(9.95, 0, -13.7), PI, "乗り場の北"]]:
			var way := Basis(Vector3.UP, door[1]) * Vector3.FORWARD
			var ok := true
			for back: int in [1, -1]:
				await stand((door[0] - way * 0.8 * back) * flip, door[1] + turn + (0.0 if back == 1 else PI))
				await walk(0.45)
				ok = ok and (player.global_position * flip - door[0]).dot(way) * back > 0.7
			check("1階の出入口 %s(%d)" % [door[2], side], ok, str(player.global_position))

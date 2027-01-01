extends "res://tests/test_office.gd"
## リオの丘: ゴンドラ、山車、跳ね橋、落とし戸、窓、出入口、地点と復活できる場所。本体(main.tscn)を動かして調べる。

const Gondola := preload("res://scripts/map/brazil_gondola.gd")
const Float := preload("res://scripts/map/brazil_float.gd")


func _run() -> void:
	get_child(0).free()
	player.free()
	Settings.read_only = true
	Settings.map = "brazil"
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
	_sites()
	await _gondolas()
	await _floats()
	await _bridges()
	await _drops()
	await _doorways()


func named(title: String) -> Array:
	return range(map.uses.size()).filter(func(i: int) -> bool: return map.uses[i].name == title)


## 時刻を from から to まで進める。main が進める分は上書きする
func pass_time(from: float, to: float) -> void:
	for i in roundi((to - from) * 120.0):
		map.time = from + i / 120.0
		await ticks(1)


func walk(at: Vector3, yaw: float, time: float) -> Vector3:
	await stand(at, yaw)
	player.cmd.move = Vector2(0, 1)
	await seconds(time)
	player.cmd = Player.Command.new()
	return player.global_position


## 立っていられて、周り0.5mに何もない
func roomy(at: Vector3) -> bool:
	var space := player.get_world_3d().direct_space_state
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.1, 1 | 4))
	var body := CylinderShape3D.new()
	body.radius = 0.5
	body.height = 1.7
	return not down.is_empty() and not player._overlaps(body, at + Vector3.UP * 0.95)


func _sites() -> void:
	check("地点AとBが、180度回すと入れ替わる", map.flags.size() == 2 and map.flags[1].is_equal_approx(map.flags[0] * Vector3(-1, 1, -1)))
	var all: Array = map.respawns
	var cramped := all.filter(func(t: Transform3D) -> bool: return not roomy(t.origin))
	check("復活できる場所が16か所以上あり、どこも空いている", all.size() >= 16 and cramped.is_empty(), "%d %s" % [all.size(), cramped])
	var even := all.all(func(t: Transform3D) -> bool: return all.any(func(o: Transform3D) -> bool:
			return o.origin.is_equal_approx(t.origin * Vector3(-1, 1, -1)) and o.basis.z.is_equal_approx(t.basis.z * Vector3(-1, 1, -1))))
	check("復活できる場所が公平", even)


func _gondolas() -> void:
	var cabins: Array = map.get_children().filter(func(n: Node) -> bool: return n is Gondola)
	check("ゴンドラが2台ある", cabins.size() == 2)
	var north: Node3D = cabins[0]
	var south: Node3D = cabins[1]
	map.time = 1.0
	await ticks(3)
	check("初めは、北と南の乗り場に1台ずつ", north.position.distance_to(Vector3(-1.6, 3, -5.46)) < 0.01 and south.position.distance_to(Vector3(1.6, 3, 5.46)) < 0.01)
	# 北の水道橋から歩いて乗り、南で歩いて降りる
	map.time = 0.0
	await reset(Vector3(-1.6, 3.01, -7.4), PI)
	player.cmd.move = Vector2(0, 1)
	await pass_time(0.0, 0.5)
	player.cmd = Player.Command.new()
	var aboard: bool = absf(player.global_position.z - north.position.z) < 1.0
	var high := 0.0
	for i in 1140:
		map.time = 0.5 + i / 120.0
		await ticks(1)
		aboard = aboard and absf(player.global_position.y - north.position.y) < 0.12 and absf(player.global_position.z - north.position.z) < 1.1
		high = maxf(high, player.global_position.y)
		if i == 650:
			check("真ん中で2台がすれ違い、いつも180度回した位置", absf(north.position.z + south.position.z) < 0.001 and north.position.x == -south.position.x)
	check("乗っている人を、落とさず運ぶ", aboard and high > 3.5 and player.global_position.z > 4.4, "%s 高さ%.2f" % [player.global_position, high])
	player.cmd.move = Vector2(0, 1)
	await pass_time(10.0, 11.0)
	player.cmd = Player.Command.new()
	check("南の水道橋へ歩いて降りられる", player.global_position.z > 6.9 and absf(player.global_position.y - 3.0) < 0.05, str(player.global_position))
	var fast := 0.0
	for i in 1000:
		fast = maxf(fast, Gondola.spot(i / 50.0).distance_to(Gondola.spot((i + 1) / 50.0)) * 50.0)
	check("走る人より遅い", fast < player.config.sprint_speed, "最高 %.1fm/s" % fast)
	# 腰までの壁は弾を止め、その上は撃てる
	var space := player.get_world_3d().direct_space_state
	map.time = 1.0
	await ticks(3)
	var hull := PhysicsRayQueryParameters3D.create(Vector3(-5, 3.5, -5.2), Vector3(-1.6, 3.5, -5.2), 1 | 8)
	var open := PhysicsRayQueryParameters3D.create(Vector3(-5, 4.6, -5.2), Vector3(-1.6, 4.6, -5.2), 1 | 8)
	check("乗っていると、しゃがめば隠れ、立てば撃ち合える", not space.intersect_ray(hull).is_empty() and space.intersect_ray(open).is_empty())
	# 下に立つ人と、乗り場の端に立つ人に当たらない
	await reset(Vector3(-1.6, 0.01, -5.4), 0.0)
	await pass_time(1.0, 9.0)
	check("下にいる人は、何ともない", player.global_position.distance_to(Vector3(-1.6, 0, -5.4)) < 0.1, str(player.global_position))
	await reset(Vector3(1.6, 3.01, -7.0), 0.0)
	await pass_time(3.0, 10.5)
	check("乗り場の端の人は、来たゴンドラに埋まらない", absf(player.global_position.y - 3.0) < 0.05 and not player._overlaps(player._probe, player.global_position + Vector3.UP * 0.7), str(player.global_position))


func _floats() -> void:
	var all := named("太鼓")
	check("太鼓が2つある", all.size() == 2)
	for n in 2:
		var side := 1 if n == 0 else -1
		var use: int = all[n]
		var ride: Node = map.doors[map.uses[use].doors[0]]
		var flip := Vector3(side, 1, side)
		var turn := 0.0 if side == 1 else PI
		var where: String = "地点A" if side == 1 else "地点B"
		map.reset_doors()
		var drum: Vector3 = map.uses[use].at[0]
		await stand(Vector3(drum.x, 0, drum.z - 1.1 * side), PI + turn)
		check(where + ": 太鼓に F の案内が出る", map.find_use(player.eye_position(), Vector3(0, 0, side)) == use and map.use_name(use).begins_with("太鼓"))
		var space := player.get_world_3d().direct_space_state
		var low := PhysicsRayQueryParameters3D.create(Vector3(-9, 0.8, -13) * flip, Vector3(-1.5, 0.8, -13) * flip, 1 | 8)
		var tall := PhysicsRayQueryParameters3D.create(Vector3(-9, 1.7, -13) * flip, Vector3(-1.5, 1.7, -13) * flip, 1 | 8)
		var before := not space.intersect_ray(low).is_empty() and not space.intersect_ray(tall).is_empty()
		player.used.emit()
		await seconds(Float.RIDE + 0.2)
		check(where + ": 山車が反対の端へ動き、遮蔽の場所が変わる", before and space.intersect_ray(low).is_empty() and (ride.car.global_position * flip).x > 5.19, str(ride.car.global_position))
		# 通り道の人は押しのけられるだけ
		var safe := true
		for x: float in [-4.0, -2.0, 0.0, 2.0, 4.0, 7.0]:
			for z: float in [-13.9, -13.0, -12.1]:
				map.reset_doors()
				await ticks(2)
				var spot := Vector3(x, 0.01, z) * flip
				if absf(x + 5.2) < 2.8:
					continue
				await reset(spot, 0.0)
				map.set_use(use, true)
				await seconds(Float.RIDE + 0.1)
				var at := player.global_position
				safe = safe and at.y < 0.05 and not player.dead and not player._overlaps(player._probe, at + Vector3.UP * 0.66)
				if not safe:
					print(spot, at)
					break
		check(where + ": 通り道に立っていても、押しのけられて無事", safe)
		# 台に乗る
		map.reset_doors()
		await ticks(2)
		await stand(Vector3(-3.6, 0, -11.4) * flip, turn)
		player.cmd.move = Vector2(0, 1)
		player.cmd.jump = true
		await ticks(1)
		player.cmd = Player.Command.new()
		await seconds(0.9)
		var up: bool = absf(player.global_position.y - 1.05) < 0.05
		map.set_use(use, true)
		await seconds(Float.RIDE + 0.2)
		check(where + ": ジャンプで台に乗れて、乗ったまま運ばれる", up and absf(player.global_position.y - 1.05) < 0.05 and (player.global_position * flip).x > 5.5, str(player.global_position))
		map.set_use(use, false)
		await seconds(Float.RIDE + 0.2)
		check(where + ": もう一度鳴らすと戻る", (ride.car.global_position * flip).x < -5.19)
	map.set_use(all[0], true)
	await seconds(1.0)
	map.reset_doors()
	check("次のラウンドで、山車が元の端にある", all.all(func(i: int) -> bool: return absf(absf(map.doors[map.uses[i].doors[0]].car.global_position.x) - 5.2) < 0.01 and not map.doors[map.uses[i].doors[0]].is_open))


func _bridges() -> void:
	var all := named("跳ね橋")
	check("跳ね橋が2つある", all.size() == 2)
	for n in 2:
		var side := 1 if n == 0 else -1
		var flip := Vector3(side, 1, side)
		var use: int = all[n]
		var bridge: Node = map.doors[map.uses[use].doors[0]]
		var east := -PI / 2 * side
		map.reset_doors()
		var out := await walk(Vector3(-13.2, 3, -8.0) * flip, east, 1.0)
		check("跳ね橋%d: 上がっていると、戸口から路地へ落ちる" % n, out.y < 0.1, str(out))
		await stand(Vector3(-13.2, 3, -8.0) * flip, east)
		check("跳ね橋%d: 家の側から F の案内が出る" % n, map.find_use(player.eye_position(), Vector3.RIGHT * side) == use and map.use_name(use) == "跳ね橋を下ろす")
		await aim_at(Vector3(-8.5, 4.4, -8.0) * flip)
		await fire()
		await seconds(1.0)
		out = await walk(Vector3(-13.2, 3, -8.0) * flip, east, 1.6)
		check("跳ね橋%d: 撃つと下りて、水道橋まで歩いて渡れる" % n, bridge.is_open and (out * flip).x > -8.0 and absf(out.y - 3.0) < 0.05, str(out))
		check("跳ね橋%d: 水道橋の側からも F の案内が出る" % n, map.find_use(player.eye_position(), Vector3.LEFT * side) == use and map.use_name(use) == "跳ね橋を上げる")
		check("跳ね橋%d: 渡っている人がいる間は上がらない" % n, map.want_use(use, [Vector3(-10.5, 3, -8) * flip]) and not map.want_use(use, [Vector3(-10.5, 0, -8) * flip]))
		player.yaw = -east
		player.used.emit()
		await seconds(0.9)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(-12.5, 4.2, -8) * flip, Vector3(-7, 4.2, -8) * flip, 1)
		check("跳ね橋%d: 上げると、水道橋の端をふさぐ板になる" % n, not bridge.is_open and not player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty())
	map.set_use(all[0], true)
	map.reset_doors()
	check("次のラウンドで、跳ね橋が上がっている", all.all(func(i: int) -> bool: return not map.doors[map.uses[i].doors[0]].is_open))


func _drops() -> void:
	var hatches := named("落とし戸")
	check("落とし戸が4つある", hatches.size() == 4)
	for use: int in hatches:
		var top: Vector3 = map.uses[use].at[0]
		await stand(Vector3(top.x, 3, top.z), 0.0)
		var held := absf(player.global_position.y - 3.0) < 0.05
		map.set_use(use, true)
		await seconds(0.9)
		var at := player.global_position
		var moved := 0.0
		for turn in 4:
			player.yaw = turn * PI / 2
			player.cmd.move = Vector2(0, 1)
			await seconds(0.4)
			moved = maxf(moved, player.global_position.distance_to(at))
		player.cmd = Player.Command.new()
		check("落とし戸 %s から1階へ落ち、歩き出せる" % top, held and at.y < 0.05 and moved > 0.5, "%s %.1f" % [at, moved])
	map.reset_doors()
	for spot: Array in [[Vector3(-20.1, 3, -9.0), PI / 2, "陣地側"], [Vector3(-13.0, 3, -14.0), -PI / 2, "地点側"], [Vector3(-13.0, 3, -10.5), -PI / 2, "路地側"],
			[Vector3(-18.5, 3, -7.4), PI, "大通り側"], [Vector3(-14.2, 3, -7.4), PI, "大通りの角"], [Vector3(-12.85, 3, -15.6), 0.0, "浜側"],
			[Vector3(-13.5, 3, 6.3), 0.0, "屋上の柵の"], [Vector3(-4.0, 3, -8.4), 0.0, "水道橋の地点側の"]]:
		for side: int in [1, -1]:
			await stand(spot[0] * Vector3(side, 1, side), spot[1] + (0.0 if side == 1 else PI))
			player.cmd.move = Vector2(0, 1)
			await seconds(0.2)
			player.cmd.jump = true
			await ticks(1)
			player.cmd.jump = false
			await seconds(1.5)
			player.cmd = Player.Command.new()
			check("高い所の%s窓や柵から飛び降りられる(%s)" % [spot[2], "西" if side == 1 else "東"], player.global_position.y < 1.2, str(player.global_position))
	check("窓を割っている", not broken().is_empty())
	map.reset_doors()
	check("次のラウンドで、窓が元に戻る", broken().is_empty())


## 1階の出入口を全部、両方の向きに歩いて通る。高台への階段も上る
func _doorways() -> void:
	for spot: Array in [[Vector3(-20.875, 0, -9.65), true, 1.0], [Vector3(-12.125, 0, -13.15), true, 1.0], [Vector3(-14.55, 0, -6.625), false, 1.0], [Vector3(-16.6, 0, -13.55), true, 0.9],
			[Vector3(-10.85, 0, 5.625), false, 0.8], [Vector3(-13.75, 0, 10.375), false, 1.0], [Vector3(-15.375, 0, 6.95), true, 1.0],
			[Vector3(-5.55, 0, -8), false, 1.8], [Vector3(0, 0, -8), false, 1.8], [Vector3(5.55, 0, -8), false, 1.8]]:
		var good := true
		var last := ""
		for side: int in [1, -1]:
			for way: int in [1, -1]:
				var dir := (Vector3.RIGHT if spot[1] else Vector3.BACK) * way
				var mid: Vector3 = spot[0] * Vector3(side, 1, side)
				var at := await walk(mid - dir * spot[2], atan2(-dir.x, -dir.z), 2.0 * spot[2] / 4.0 + 0.15)
				if (at - mid).dot(dir) < spot[2] - 0.25:
					good = false
					last = str(mid, way, at)
		check("出入口 %s を、両方の向きに歩いて通れる" % spot[0], good, last)
	for side: int in [1, -1]:
		var flip := Vector3(side, 1, side)
		var at := await walk(Vector3(-22.2, 0, 9.5) * flip, -PI / 2 * side, 2.6)
		check("タイルの階段で屋上へ上がれる", at.y > 2.95, str(at))
		at = await walk(Vector3(-20.1, 0, -15.5) * flip, -PI / 2 * side, 2.4)
		check("家の階段で2階へ上がれる", at.y > 2.95, str(at))
		at = await walk(Vector3(-11.5, 3, 8.0) * flip, -PI / 2 * side, 1.6)
		check("屋上から水道橋へ歩いて渡れる", (at * flip).x > -7.0 and at.y > 2.95, str(at))

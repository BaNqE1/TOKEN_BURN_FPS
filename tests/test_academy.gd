extends "res://tests/test_office.gd"
## キヴォトス学園: 路面電車、光の盾、黒板の抜け道、落とし戸、2階の窓。本体(main.tscn)を動かして調べる。

const Tram := preload("res://scripts/map/academy_tram.gd")


func _run() -> void:
	get_child(0).free()
	player.free()
	Settings.read_only = true
	Settings.map = "academy"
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
	await _trams()
	await _shield()
	await _boards()
	await _drops()
	await _doorways()


func named(title: String) -> Array:
	return range(map.uses.size()).filter(func(i: int) -> bool: return map.uses[i].name == title)


## 時刻を from から to まで進める。main が進める分は上書きする
func pass_time(from: float, to: float) -> void:
	for i in roundi((to - from) * 120.0):
		map.time = from + i / 120.0
		await ticks(1)


func _trams() -> void:
	var trams: Array = map.get_children().filter(func(n: Node) -> bool: return n is Tram)
	check("電車が2両ある", trams.size() == 2)
	var north: Node3D = trams[0]
	var south: Node3D = trams[1]
	var even := true
	var fast := 0.0
	for i in 2400:
		var x := Tram.x_at(i / 40.0)
		even = even and absf(x) <= Tram.ENDS
		fast = maxf(fast, absf(Tram.x_at((i + 1) / 40.0) - x) * 40.0)
	check("電車は停まる所の間だけを、走る人より遅く動く", even and fast < player.config.sprint_speed, "最高 %.1fm/s" % fast)
	await stand(Vector3(6, 0, 0), 0.0)
	await pass_time(5.0, 6.0)
	check("2両はいつも180度回した位置", absf(north.position.x + south.position.x) < 0.001 and north.position.z == -south.position.z)

	# 線路の上に立ったままの人は、押されるだけで、埋まらない
	map.time = 1.0
	await ticks(2)
	await stand(Vector3(0, 0, -13.5), 0.0)
	await pass_time(3.0, 10.5)
	var at := player.global_position
	check("線路に立っていても、押しのけられて無事", at.x > 12.9 and at.y < 0.05 and not player.dead and not player._overlaps(player._probe, at + Vector3.UP * 0.7), str(at))
	player.cmd.move = Vector2(0, 1)
	player.yaw = -PI / 2
	await seconds(0.4)
	player.cmd = Player.Command.new()
	check("押された後も歩ける", player.global_position.x > at.x + 0.4)
	# 時計が飛んで、電車の中に入ってしまっても出られる
	await stand(Vector3(-2, 0, -13.2), 0.0)
	map.time = 6.3
	await ticks(1)
	await pass_time(6.3, 6.6)
	at = player.global_position
	check("時計が飛んでも、電車に埋まらない", not player._overlaps(player._probe, at + Vector3.UP * 0.7), str(at))

	# 屋根に乗ると運ばれる
	map.time = 1.0
	await ticks(3)
	await reset(Vector3(-10, 2.31, -13.6), 0.0)
	await pass_time(1.0, 6.5)
	check("屋根に乗ると、電車と一緒に運ばれる", player.global_position.y > 2.2 and player.global_position.x > -4.0 and absf(player.global_position.x - north.position.x) < 1.0,
			"人%s 電車%.2f" % [player.global_position, north.position.x])
	# 遮蔽になる
	map.time = 1.0
	await ticks(3)
	var space := player.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3(-10, 1.5, -12), Vector3(-10, 1.5, -15.4), 1 | 8)
	var before := space.intersect_ray(ray)
	map.time = 11.0
	await ticks(3)
	check("停まっている間は弾を止め、走り去ると射線が通る", not before.is_empty() and space.intersect_ray(ray).is_empty())
	# 2階の教室の窓から、ひさしへ出て、電車の屋根へ
	map.reset_doors()
	map.time = 6.5
	await reset(Vector3(-1.0, 3, -10.9), 0.0)
	player.cmd.move = Vector2(0, 1)
	player.cmd.sprint = true
	for i in 90:
		map.time = 6.5
		player.cmd.jump = player.global_position.z < -11.1
		await ticks(1)
	player.cmd = Player.Command.new()
	check("ひさしから電車の屋根へ飛び移れる", player.global_position.y > 2.0, str(player.global_position))
	map.reset_doors()
	await ticks(2)
	check("次のラウンドで、始めの停留所へ戻る", absf(north.position.x + Tram.ENDS) < 0.01 and absf(south.position.x - Tram.ENDS) < 0.01)


func _shield() -> void:
	var all := named("光の盾")
	check("光の盾が2枚ある。初めは消えている", all.size() == 2 and all.all(func(i: int) -> bool: return not map.doors[map.uses[i].doors[0]].is_open))
	var use: int = all[0]
	var door: Node = map.doors[map.uses[use].doors[0]]
	var space := player.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3(-7, 1.5, -0.6), Vector3(-3.5, 1.5, -0.6), 1 | 8)
	check("消えている間は、弾が通る", space.intersect_ray(ray).is_empty())
	await stand(Vector3(-6.0, 0, 1.15), -PI / 2)
	check("スイッチに F の案内が出る", map.find_use(player.eye_position(), Vector3.RIGHT) == use and map.use_name(use).begins_with("光の盾を張る"))
	player.used.emit()
	await seconds(0.5)
	check("張ると、弾が止まる", door.is_open and not space.intersect_ray(ray).is_empty())
	check("中央のもう1枚は動かない", not map.doors[map.uses[all[1]].doors[0]].is_open)
	await stand(Vector3(-6.0, 0, -0.6), -PI / 2)
	player.cmd.move = Vector2(0, 1)
	await seconds(0.8)
	check("張ってある間は、人も通れない", player.global_position.x < -5.1, "%.2f" % player.global_position.x)
	await seconds(4.6)
	check("6秒で消えて、歩いて通れる", not door.is_open and player.global_position.x > -4.5, "%.2f" % player.global_position.x)
	# 重なって立っているときに張られても、埋まらない
	await stand(Vector3(-4.9, 0, -0.6), -PI / 2)
	map.set_use(use, true)
	await seconds(0.3)
	player.cmd.move = Vector2(0, 1)
	await seconds(0.6)
	player.cmd = Player.Command.new()
	check("重なった所に張られても、歩いて出られる", player.global_position.x > -4.3, "%.2f" % player.global_position.x)
	player.yaw = PI / 2
	player.cmd.move = Vector2(0, 1)
	await seconds(0.8)
	player.cmd = Player.Command.new()
	check("一度出ると、もう通れない", player.global_position.x > -4.7, "%.2f" % player.global_position.x)
	map.reset_doors()
	await ticks(2)
	check("次のラウンドで消えている", not door.is_open and space.intersect_ray(ray).is_empty())


func _boards() -> void:
	var all := named("黒板")
	check("動く黒板が4枚ある", all.size() == 4)
	for use: int in all:
		var door: Node = map.doors[map.uses[use].doors[0]]
		var spot: Vector3 = map.uses[use].at[0]
		var floor_y := spot.y - 1.3
		await stand(Vector3(spot.x + 1.2, floor_y, spot.z), PI / 2)
		player.cmd.move = Vector2(0, 1)
		await seconds(0.7)
		player.cmd = Player.Command.new()
		var shut := player.global_position.x > spot.x
		await aim_at(spot)
		await fire()
		await seconds(0.5)
		var opened: bool = door.is_open
		player.yaw = PI / 2
		player.cmd.move = Vector2(0, 1)
		await seconds(0.9)
		player.cmd = Player.Command.new()
		check("黒板 %s: 閉じていると通れず、撃つと滑って隣の教室へ抜ける" % spot, shut and opened and player.global_position.x < spot.x - 0.6,
				"%.2f %s" % [player.global_position.x, shut])
	map.reset_doors()
	check("次のラウンドで、黒板が閉じている", all.all(func(i: int) -> bool: return not map.doors[map.uses[i].doors[0]].is_open))


func _drops() -> void:
	var hatches := named("落とし戸")
	check("落とし戸が4つある", hatches.size() == 4)
	for use: int in hatches:
		var top: Vector3 = map.uses[use].at[0]
		await stand(Vector3(top.x, 3, top.z), 0.0)
		map.set_use(use, true)
		await seconds(0.9)
		var at := player.global_position
		player.cmd.move = Vector2(0, 1)
		await seconds(0.4)
		player.cmd = Player.Command.new()
		check("落とし戸 %s から1階へ落ち、歩き出せる" % top, at.y < 0.05 and player.global_position.distance_to(at) > 0.4, str(at))
	map.reset_doors()
	for spot: Array in [[Vector3(-9.6, 3, -9.2), 0.0, "1組の北"], [Vector3(-11.9, 3, -8.0), PI / 2, "1組の西"], [Vector3(-9.4, 3, -4.3), PI, "廊下の中庭側"], [Vector3(-4.0, 3, -4.3), PI, "廊下の中央側"]]:
		for side: int in [1, -1]:
			await stand(spot[0] * Vector3(side, 1, side), spot[1] + (0.0 if side == 1 else PI))
			player.cmd.move = Vector2(0, 1)
			await seconds(0.2)
			player.cmd.jump = true
			await ticks(1)
			player.cmd.jump = false
			await seconds(1.5)
			player.cmd = Player.Command.new()
			check("2階の%sの窓から飛び降りられる(%s)" % [spot[2], "西" if side == 1 else "東"], player.global_position.y < 0.6, str(player.global_position))
	check("窓を割っている", not broken().is_empty())
	map.reset_doors()
	check("次のラウンドで、窓が元に戻る", broken().is_empty())


## 出入口の前に物がなく、幅のどこからでもまっすぐ通れる
func _doorways() -> void:
	var bad := []
	for side: int in [1, -1]:
		for x: float in [-11.0, -10.65, -10.3]:
			for y: float in [0.0, 3.0]:
				await stand(Vector3(x * side, y, -4.6 * side), 0.0 + (0.0 if side == 1 else PI))
				player.cmd.move = Vector2(0, 1)
				await seconds(0.7)
				if absf(player.global_position.z - -4.6 * side) < 2.0:
					bad.append("%s %s" % [Vector3(x * side, y, 0), player.global_position])
	player.cmd = Player.Command.new()
	check("教室の後ろの出入口を、机に引っかからず通れる", bad.is_empty(), str(bad))

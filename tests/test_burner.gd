extends "res://tests/test_park.gd"
## トークン焼却場: 隔壁、ベルトと箱、換気扇、コインの水槽、シャッター、窓と手すり、落とし戸、復活できる場所。本体(main.tscn)を動かして調べる。

const Belt := preload("res://scripts/map/burner_belt.gd")
const Vault := preload("res://scripts/map/burner_vault.gd")
const Tank := preload("res://scripts/map/burner_tank.gd")
const Modes := preload("res://scripts/match/modes.gd")
const WEST := PI / 2


func _run() -> void:
	get_child(0).free()
	player.free()
	Settings.read_only = true
	Settings.map = "burner"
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
	await _vault()
	await _belts()
	await _fans()
	await _tanks()
	await _routes()


func _vault() -> void:
	var vault: Node = map.doors.filter(func(d: Node) -> bool: return d is Vault)[0]
	check("隔壁が開くのは、エリアが開くのと同じ時刻", Vault.open_at() == Modes.config.zone_appear_time)
	var from := Vector3(-7, 1.5, -3)
	var to := Vector3(-3.5, 1.5, -3)
	map.time = Vault.open_at() - 0.5
	await ticks(2)
	check("開くまでは、炉の中が見えず、入れない", not clear(from, to))
	await stand(Vector3(-5.4, 0, -3), EAST)
	map.time = 2.0
	await walk(0.6, true, true)
	check("閉じた隔壁は、跳んでも越えられない", player.global_position.x < -4.6 and player.global_position.y < 0.6, str(player.global_position))
	# 隔壁の上に立つ人は、いっしょに下りて無事
	map.time = 2.0
	await ticks(2)
	await stand(Vector3(-4.3, 2.6, -2), 0.0)
	var up := player.global_position.y
	await pass_time(Vault.open_at() - 0.2, Vault.open_at() + 2.5)
	check("隔壁の上の人は、床まで下りて埋まらない", up > 2.5 and player.global_position.y < 0.05 and not buried() and not player.dead, "%.2f→%s" % [up, player.global_position])
	check("開いた後は、見えて歩いて入れる", clear(from, to))
	await stand(Vector3(-5.4, 0, -3), EAST)
	await walk(0.6)
	check("隔壁の跡につまずかない", player.global_position.x > -4.0, str(player.global_position))
	# 中に先回りした人も、閉じ込められたままにならない
	map.reset_doors()
	await ticks(2)
	check("次のラウンドでは、また閉じている", vault.body.position.y > 2.5)
	Modes.current = Modes.DEATHMATCH
	map.reset_doors()
	await ticks(2)
	check("途中で復活するモードでは、初めから開いている", vault.body.position.y < 0.0 and clear(from, to))
	Modes.current = Modes.ROUNDS
	map.reset_doors()
	await ticks(2)


func _belts() -> void:
	var belts: Array = map.get_children().filter(func(n: Node) -> bool: return n is Belt)
	var even := belts.size() == 2
	for i in 60:
		map.time = i * 0.31
		await ticks(2)
		for k in Belt.COUNT:
			var a: Vector3 = belts[0].crates[k].global_position
			even = even and a.distance_to(belts[1].crates[k].global_position * Vector3(-1, 1, -1)) < 0.01
	check("両側のベルトの箱は、いつも180度回した位置", even)
	# 乗ると前へ運ばれ、逆らうと遅い
	await stand(Vector3(10.0, 0.03, -10.1), WEST)
	var x := player.global_position.x
	await pass_time(20.0, 21.0)
	check("ベルトに立つと、秒速%.1fで前へ運ばれる" % Belt.SPEED, absf(x - player.global_position.x - Belt.SPEED) < 0.4, "%.2fm" % (x - player.global_position.x))
	# 箱の前、後ろ、横、上、上がってくる所。どこにいても無事
	var unhurt := true
	var text := ""
	for start: Array in [[Vector3(12.9, 0.03, -11.0), "箱が上がる所"], [Vector3(2.9, 0.03, -11.0), "箱が沈む所"], [Vector3(8.0, 0.03, -10.35), "箱の横"], [Vector3(1.5, 0.03, -11.0), "ベルトの終わり"], [Vector3(9.0, 0.03, -12.2), "塀の側"]]:
		for shift: float in [0.0, 0.7, 1.4]:
			map.time = 20.0 + shift
			await ticks(2)
			await stand(start[0], WEST)
			var stuck := 0
			for i in 720:
				map.time = 20.0 + shift + i / 120.0
				await ticks(1)
				stuck = stuck + 1 if buried() else 0
				if stuck > 30:
					break
			var at := player.global_position
			if stuck > 30 or player.dead or absf(at.x) > 15.0 or at.z > -6.6 or at.z < -13.9 or at.y < -0.1:
				unhurt = false
				text += "%s %s  " % [start[1], at]
	check("ベルトのどこに立っても、挟まれず埋まらない", unhurt, text)
	# 箱の上に乗って運ばれ、終わりで床に下りる
	map.time = 2.0
	await ticks(2)
	var best := 0
	for k in Belt.COUNT:
		if Belt.spot(k, 2.0).x > Belt.spot(best, 2.0).x and Belt.spot(k, 2.0).y > 0.0:
			best = k
	await reset(belts[0].crates[best].global_position + Vector3.UP * 1.02, WEST)
	var high := 0
	for i in 840:
		map.time = 2.0 + i / 120.0
		await ticks(1)
		high += int(player.global_position.y > 0.95)
	check("箱の上に乗ったまま運ばれ、最後は床に下りる", high > 180 and player.global_position.y < 0.1 and not buried(), "乗っていた%.1f秒 %s" % [high / 120.0, player.global_position])


func _fans() -> void:
	var from := Vector3(-8.2, 1.5, -9.0)
	var open := 0
	for i in 200:
		map.time = i * 0.05
		await get_tree().process_frame
		await ticks(1)
		open += int(clear(from, Vector3(-7.6, 1.9, -5.8)))
	check("換気扇は、羽根の間だけ撃ち抜ける", open > 60 and open < 170, "通る割合 %d%%" % (open / 2))
	await stand(Vector3(-8.2, 0, -7.6), PI)
	await walk(0.6, true, true)
	check("換気扇の穴は、人は通れない", player.global_position.z < -6.6, str(player.global_position))


func _tanks() -> void:
	var tanks: Array = map.breakables.filter(func(b: Node) -> bool: return b is Tank)
	check("コインの水槽が6枚ある", tanks.size() == 6 and range(map.breakables.size()).all(func(i: int) -> bool: return map.breakables[i].get_meta("breakable") == i))
	# 撃つと割れて、弾はそのまま向こうへ届く
	await stand(Vector3(-12.0, 0, -1.1), EAST)
	await fire()
	check("コインの壁は、1発で崩れる", broken().size() == 1 and map.breakables[broken()[0]] is Tank)
	await seconds(0.4)
	map.reset_doors()
	check("次のラウンドで元に戻る", broken().is_empty())
	# ベルトの先の水槽へ走り込んで、サーバールームへ
	map.time = 20.0
	await stand(Vector3(1.1, 0, -12.2), WEST)
	await walk(1.0, true, true)
	check("水槽を割って、サーバールームへ飛び込める", player.global_position.x < -0.5 and broken().size() >= 1, "%s 割れた%d枚" % [player.global_position, broken().size()])
	map.reset_doors()


func _routes() -> void:
	map.time = 30.0
	await ticks(3)
	# シャッター: 立ったままでは通れず、しゃがみとスライディングなら通れる
	await stand(Vector3(4.4, 0, -8.4), PI)
	await walk(1.0)
	check("半開きのシャッターは、立ったままでは通れない", player.global_position.z < -6.8, str(player.global_position))
	await stand(Vector3(4.4, 0, -7.4), PI)
	player.cmd.crouch = true
	player.cmd.move = Vector2(0, 1)
	await seconds(1.3)
	player.cmd = Player.Command.new()
	check("しゃがめば通れる", player.global_position.z > -6.1, str(player.global_position))
	await stand(Vector3(4.4, 0, -9.6), PI)
	player.cmd.move = Vector2(0, 1)
	player.cmd.sprint = true
	await seconds(0.25)
	player.cmd.crouch = true
	await seconds(0.9)
	player.cmd = Player.Command.new()
	check("スライディングでくぐり抜けられる", player.global_position.z > -6.1, str(player.global_position))
	# 出入口を、実際に歩いて通る: [始まり, 向き, 通った後の条件]
	for way: Array in [
			[Vector3(-16.6, 0, -12.2), EAST, "陣地→サーバールーム", func(p: Vector3) -> bool: return p.x > -14.6],
			[Vector3(-16.6, 0, -4.8), EAST, "陣地→ホール左", func(p: Vector3) -> bool: return p.x > -14.6],
			[Vector3(-16.6, 0, 4.2), EAST, "陣地→ホール右", func(p: Vector3) -> bool: return p.x > -14.6],
			[Vector3(-16.6, 0, 11.0), EAST, "陣地→ベルト", func(p: Vector3) -> bool: return p.x > -14.6],
			[Vector3(-12.6, 0, -7.6), PI, "サーバールーム→ホール左", func(p: Vector3) -> bool: return p.z > -5.8],
			[Vector3(-2.2, 0, -7.6), PI, "サーバールーム→ホール右", func(p: Vector3) -> bool: return p.z > -5.8],
			[Vector3(-1.0, 0, -8.3), EAST, "サーバールーム→搬入口", func(p: Vector3) -> bool: return p.x > 0.6],
			[Vector3(-16.6, 3, -10.6), EAST, "階段の上→監視室", func(p: Vector3) -> bool: return p.x > -14.6 and p.y > 2.9],
			[Vector3(-1.0, 3, -7.3), EAST, "監視室→渡り廊下", func(p: Vector3) -> bool: return p.x > 0.6 and p.y > 2.9]]:
		await stand(way[0], way[1])
		await walk(0.65)
		check("通れる: " + way[2], way[3].call(player.global_position), str(player.global_position))
	await stand(Vector3(-19.3, 0, -3.2), 0.0)
	await walk(2.3)
	check("陣地の階段を上がれる", player.global_position.y > 2.9, str(player.global_position))
	await stand(Vector3(14.8, 0, -7.3), WEST)
	await walk(2.3)
	check("搬入口の階段を上がれる", player.global_position.y > 2.9, str(player.global_position))
	# 2階から飛び降りる
	for jump: Array in [[Vector3(-12.9, 3, -7.9), "窓の端"], [Vector3(-2.0, 3, -7.9), "窓"], [Vector3(4.0, 3, -7.5), "渡り廊下の手すり"]]:
		await stand(jump[0], PI)
		player.cmd.move = Vector2(0, 1)
		await seconds(0.15)
		player.cmd.jump = true
		await ticks(1)
		player.cmd.jump = false
		await seconds(1.5)
		player.cmd = Player.Command.new()
		check("2階の%sから、ホールへ飛び降りられる" % jump[1], player.global_position.z > -6.2 and player.global_position.y < 0.1 and not buried(), str(player.global_position))
	map.reset_doors()
	# 落とし戸
	var index: int = named("落とし戸")[0]
	await stand(Vector3(-10.0, 3, -12.3), 0.0)
	map.set_use(index, true)
	await seconds(1.2)
	check("落とし戸から、サーバールームへ落ちて無事", player.global_position.y < 0.1 and not buried(), str(player.global_position))
	map.reset_doors()

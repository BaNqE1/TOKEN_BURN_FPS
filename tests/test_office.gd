extends "res://tests/test_movement.gd"
## オフィス: 割れる窓、パソコンの画面、落とし戸、階段。本体(main.tscn)を動かし、実際に撃って調べる。

const Loadout := preload("res://scripts/weapons/loadout.gd")
var main: Node
var map: Node3D


func _run() -> void:
	get_child(0).free()
	player.free()
	Settings.read_only = true
	Settings.map = "office"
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
	await _windows()
	await _hatches()
	await _stairs()


func fire() -> void:
	player.cmd.fire = true
	player.cmd.fire_pressed = true
	await ticks(1)
	player.cmd.fire = false
	player.cmd.fire_pressed = false
	await ticks(3)


func stand(at: Vector3, yaw: float, pitch := 0.0) -> void:
	await reset(at, yaw)
	player.pitch = pitch
	await seconds(0.3)


func broken() -> Array:
	return range(map.breakables.size()).filter(func(i: int) -> bool: return map.breakables[i].broken)


func aim_at(spot: Vector3) -> void:
	var to: Vector3 = spot - player.eye_position()
	player.yaw = atan2(-to.x, -to.z)
	player.pitch = asin(to.normalized().y)
	await ticks(2)


func _windows() -> void:
	var glass: Array = map.breakables.filter(func(b: Node) -> bool: return not b.screen)
	var screens: Array = map.breakables.filter(func(b: Node) -> bool: return b.screen)
	check("窓ガラスとパソコンの画面がたくさんある", glass.size() > 60 and screens.size() > 40, "ガラス%d 画面%d" % [glass.size(), screens.size()])
	check("番号が並びと合っている", range(map.breakables.size()).all(func(i: int) -> bool: return map.breakables[i].get_meta("breakable") == i))

	# 割れる前は、歩いては通れず、ジャンプなら割って飛び込める
	await stand(Vector3(-17.0, 0, -6.2), -PI / 2)
	player.cmd.move = Vector2(0, 1)
	await seconds(0.8)
	check("割れていない窓は、歩いては通れない", player.global_position.x < -16.2 and broken().is_empty(), "%.2f" % player.global_position.x)
	player.cmd.jump = true
	await seconds(1.0)
	player.cmd = Player.Command.new()
	check("割れていない窓へ飛び込むと、割れて中へ入る", player.global_position.x > -15.6 and broken().size() in [1, 2], "%.2f 割れた%d枚" % [player.global_position.x, broken().size()])
	map.reset_doors()
	for spot: Array in [[Vector3(-15.0, 3, -7.1), PI / 2, "西"], [Vector3(-11.0, 3, -9.0), 0.0, "北"], [Vector3(-1.0, 3, -9.0), 0.0, "北の桟の前"]]:
		await stand(spot[0], spot[1])
		player.cmd.move = Vector2(0, 1)
		await seconds(0.3)
		player.cmd.jump = true
		await ticks(1)
		player.cmd.jump = false
		await seconds(1.4)
		player.cmd = Player.Command.new()
		var out: Vector3 = player.global_position
		check("2階の%sの窓から飛び降りられる" % spot[2], out.y < 1.2 and (absf(out.x) > 16.0 or absf(out.z) > 10.0), str(out))
	map.reset_doors()
	await stand(Vector3(-17.0, 0, -6.2), -PI / 2)
	var last := {}
	var spy := func(shot: Dictionary) -> void: last.merge(shot, true)
	player.weapon.fired.connect(spy)
	await fire()
	check("撃つと割れる。弾は止まらず、壁抜きにも数えない", broken().size() >= 1 and last.end.x > -14.0 and last.walls == 0, "割れた%d枚 届いた所%s" % [broken().size(), last.end])
	var count := broken().size()
	check("当たった窓だけが割れる", count <= 2)
	player.cmd.move = Vector2(0, 1)
	player.cmd.jump = true
	await seconds(1.0)
	player.cmd = Player.Command.new()
	check("割れた窓は乗り越えて入れる", player.global_position.x > -15.6, "%.2f" % player.global_position.x)

	# ガラス越しのダメージは、何もないときと同じ
	var near: Dictionary = load("res://scripts/weapons/ballistics.gd").trace(player.get_world_3d().direct_space_state, [], Vector3(-17, 1.6, 6.2), Vector3.RIGHT, player.weapon.data)
	check("ガラスは弾の威力を落とさない", near.wall == 1.0 and near.end.x > -15.0)

	# 画面: 弾が止まり、黒くなる
	var screen: Node3D = screens.filter(func(b: Node3D) -> bool: return b.global_position.distance_to(Vector3(-3.9, 1.1, -6.9)) < 0.6)[0]
	await stand(screen.global_position * Vector3(1, 0, 1) + screen.global_basis.z * 1.5, 0.0)
	await aim_at(screen.global_position)
	await fire()
	check("パソコンの画面が割れて、弾が止まる", screen.broken and last.end.distance_to(screen.global_position) < 0.25 and absf(last.end.z - screen.global_position.z) < 0.02, str(last.end))
	player.weapon.fired.disconnect(spy)

	# ロールケーキとグレネード
	map.reset_doors()
	check("次のラウンドで、全部元に戻る", broken().is_empty())
	await stand(Vector3(-16.9, 0, 6.2), -PI / 2)
	player.cmd.melee = true
	await ticks(2)
	player.cmd.melee = false
	await seconds(0.6)
	check("ロールケーキで窓が割れる", not broken().is_empty())
	map.reset_doors()
	main.grenades._on_threw(Vector3(-18, 1.6, -6.2), Vector3(12, 1, 0))
	await seconds(0.3)
	check("投げたグレネードが窓を割って中へ入る", not broken().is_empty() and main.grenades.get_child(0).global_position.x > -15.6)
	main.grenades.clear()
	map.reset_doors()
	await ticks(2)
	main.grenades._explode(Vector3(-15.0, 1.0, -7.0))
	check("爆風で、近くの窓が割れる", broken().size() >= 2, "%d" % broken().size())
	check("爆風は、壁の向こうの窓を割らない", broken().all(func(i: int) -> bool: return map.breakables[i].global_position.distance_to(Vector3(-15, 1, -7)) <= main.grenades.data.radius))
	map.reset_doors()


func _hatches() -> void:
	var all: Array = range(map.uses.size()).filter(func(i: int) -> bool: return map.uses[i].name == "落とし戸")
	check("落とし戸が4つある", all.size() == 4)
	var spot := Vector3(-9.6, 3.0, -7.2)
	var use: int = all[0]
	var door: Node = map.doors[map.uses[use].doors[0]]
	await stand(spot, 0.0)
	check("閉じた落とし戸の上に立てる", absf(player.global_position.y - 3.0) < 0.03)
	check("上から F の案内が出る", map.find_use(player.eye_position(), Vector3.FORWARD) == use and map.use_name(use) == "落とし戸を開ける")
	player.used.emit()
	await seconds(0.9)
	check("F で開き、上の人は1階へ落ちる", door.is_open and player.global_position.y < 0.05, "%.2f" % player.global_position.y)
	check("1階からも F の案内が出る", map.find_use(player.eye_position(), Vector3.FORWARD) == use and map.use_name(use) == "落とし戸を閉じる")
	player.used.emit()
	await seconds(0.5)
	check("1階から閉じられる", not door.is_open)
	check("通り抜けている人がいる間は閉まらない", door.occupied([spot + Vector3.DOWN]) and not door.occupied([spot * Vector3(1, 0, 1)]) and not door.occupied([spot + Vector3(1.3, 0, 0)]))

	# 撃って開ける。上からも下からも
	await stand(spot + Vector3(0, 0, 1.6), 0.0)
	await aim_at(spot + Vector3(0.3, 0, 0))
	await fire()
	await seconds(0.4)
	check("2階から撃つと開く", door.is_open)
	await fire()
	await seconds(0.4)
	check("もう一度撃っても閉じない", door.is_open)
	map.reset_doors()
	check("次のラウンドで閉じている", not door.is_open)
	await stand(spot * Vector3(1, 0, 1) + Vector3(0, 0, 1.2), 0.0)
	await aim_at(spot + Vector3(-0.3, 0, 0))
	await fire()
	await seconds(0.4)
	check("1階から撃っても開く", door.is_open)
	# 開いた穴の下を、頭をぶつけずに歩ける
	await stand(spot * Vector3(1, 0, 1) + Vector3(1.8, 0, 0.2), PI / 2)
	player.cmd.move = Vector2(0, 1)
	await seconds(0.9)
	player.cmd = Player.Command.new()
	check("開いた板の下を歩ける", player.global_position.x < spot.x - 1.0 and player.global_position.y < 0.05, "%.2f" % player.global_position.x)
	map.reset_doors()


func _stairs() -> void:
	await stand(Vector3(-15.2, 0, 3.75), -PI / 2)
	player.cmd.move = Vector2(0, 1)
	player.cmd.sprint = true
	var air := 0
	for i in 200:
		await ticks(1)
		air += int(player.state == player.State.AIR)
		if player.global_position.x > -7.0:
			break
	player.cmd = Player.Command.new()
	check("階段をダッシュで上がれる", player.global_position.x > -7.1 and absf(player.global_position.y - 3.0) < 0.05 and air < 12, "%s 空中%d" % [player.global_position, air])
	await _under_stairs()
	# 手すりを越えて吹き抜けへ
	await stand(Vector3(-5.5, 3, 3.2), -PI / 2)
	await fire()
	player.cmd.move = Vector2(0, 1)
	player.cmd.jump = true
	await seconds(1.0)
	player.cmd = Player.Command.new()
	await seconds(0.8)
	check("手すりを乗り越えて、エリアへ飛び降りられる", player.global_position.y < 0.05 and player.global_position.x > -5.0, str(player.global_position))


## 階段の高い側の下をくぐって、部屋の出入口を通れる。両側とも調べる
func _under_stairs() -> void:
	var bad := []
	for side: int in [1, -1]:
		for z: Array in [[2.2, PI, 1.0], [5.7, 0.0, -1.0]]:  # ロビーから部屋へ、部屋からロビーへ
			for x: float in [-9.4, -9.0, -8.6]:
				for way: String in ["歩き", "ダッシュ", "しゃがみ", "ジャンプ", "メカ"]:
					await reset(Vector3(x * side, 0, z[0] * side), z[1] + (0.0 if side == 1 else PI))
					if way == "メカ":
						main.mechs._board(player._dummy)
						await seconds(0.9)
					player.cmd.move = Vector2(0, 1)
					player.cmd.sprint = way == "ダッシュ"
					player.cmd.crouch = way == "しゃがみ"
					player.cmd.jump = way == "ジャンプ"
					await ticks(1)
					player.cmd.jump = false
					await seconds(1.9 if way == "しゃがみ" else 1.5 if way == "ジャンプ" else 1.1)
					var at: Vector3 = player.global_position * side
					if (at.z - 4.6) * z[2] < 0.6 or absf(player.global_position.y) > 0.6 or not _free():
						bad.append("%s %s→%s" % [way, Vector3(x * side, 0, z[0] * side), player.global_position])
					main.mechs.clear()
	check("階段の下をくぐって、出入口を通れる", bad.is_empty(), str(bad))

	# 下の空間のどこからどちらへ動いても、挟まらず、坂の裏や2階へ抜けない
	bad.clear()
	for x: float in [-9.45, -9.0, -8.3]:
		for z: float in [3.2, 3.7, 4.1]:
			for turn in 8:
				await reset(Vector3(x, 0, z), turn * PI / 4)
				player.cmd.move = Vector2(0, 1)
				player.cmd.jump = true
				await ticks(2)
				player.cmd.jump = false
				var ok := true
				for i in 8:
					await ticks(8)
					ok = ok and _free() and player.global_position.y < 0.7
				var far := player.global_position
				player.cmd.move = Vector2(0, -1)  # 戻れる
				await seconds(0.5)
				if not ok or far.distance_to(player.global_position) < 0.4:
					bad.append("%s %d度 %s" % [Vector3(x, 0, z), turn * 45, far])
	check("階段の下で、挟まったり、裏側へめり込んだりしない", bad.is_empty(), str(bad))

	# 段の上は今までどおり。くぐる所の真上でも立てる
	bad.clear()
	for i in 29:
		var x := -14.4 + i * 0.2
		var hit := player._ray(Vector3(x, 4.5, 3.7), Vector3(x, -1, 3.7), Player.WORLD_MASK)
		if absf(hit.position.y - (x + 14.6) * 0.5) > 0.01:
			bad.append("%.1f %.2f" % [x, hit.position.y])
	check("段の上の高さは変わらない", bad.is_empty(), str(bad))


## 体が、壁や坂にめり込んでいない
func _free() -> bool:
	var body := CapsuleShape3D.new()
	body.radius = Player.RADIUS - 0.03
	body.height = player._shape.height - 0.06
	return not player._overlaps(body, player.global_position + Vector3.UP * player._shape.height * 0.5)

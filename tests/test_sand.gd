extends "res://tests/test_park.gd"
## 砂塵: 動く仕掛けがないこと、木箱と扉の撃ち抜き、射線、通り道、テラス、復活できる場所。本体(main.tscn)を動かして調べる。

const Ballistics := preload("res://scripts/weapons/ballistics.gd")


func _run() -> void:
	get_child(0).free()
	player.free()
	Settings.read_only = true
	Settings.map = "sand"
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
	check("動く仕掛けと割れる物は1つもない", map.doors.is_empty() and map.uses.is_empty() and map.breakables.is_empty())
	_respawns()
	_shots()
	await _ways()


## 撃った弾が、壁を抜けて残る割合。届かなければ 0
func through(from: Vector3, to: Vector3, gun := "ar") -> float:
	var shot := Ballistics.trace(player.get_world_3d().direct_space_state, [], from, (to - from).normalized(), load("res://data/weapons/%s.tres" % gun))
	return shot.wall if from.distance_to(shot.end) >= from.distance_to(to) - 0.01 else 0.0


func _shots() -> void:
	# 2つの扉のすき間ごしに、広場の端から端まで見える
	check("扉のすき間から、向かいの扉の奥まで見通せる", clear(Vector3(-12.0, 1.65, 0.2), Vector3(12.0, 1.65, -0.2)))
	check("扉は、ARで撃ち抜ける", through(Vector3(-11, 1.5, 1.1), Vector3(-7, 1.5, 1.1)) > 0.3, "%.2f" % through(Vector3(-11, 1.5, 1.1), Vector3(-7, 1.5, 1.1)))
	check("木箱は、ARで撃ち抜ける", through(Vector3(-5, 0.7, -2.2), Vector3(-1.5, 0.7, -2.2)) > 0.3, "%.2f" % through(Vector3(-5, 0.7, -2.2), Vector3(-1.5, 0.7, -2.2)))
	check("斜めに撃っても抜ける", through(Vector3(-4.4, 0.7, -3.5), Vector3(-1.8, 0.7, -0.9)) > 0.2)
	check("石の壁は、狙撃銃でも抜けない", through(Vector3(-11, 1.5, 3.5), Vector3(-7, 1.5, 3.5), "sniper") == 0.0 and through(Vector3(-3, 1.5, -10), Vector3(3, 1.5, -10), "sniper") == 0.0)
	check("井戸は、立てば越しに撃て、しゃがめば隠れる", clear(Vector3(-2, 1.65, 0), Vector3(2, 1.65, 0)) and not clear(Vector3(-2, 1.65, 0), Vector3(2, 1.05, 0)))
	check("テラスから、ロングの奥が見える", clear(Vector3(6.0, 1.3 + 1.65, -13.6), Vector3(-10.0, 1.2, -13.6)))


func _ways() -> void:
	for way: Array in [
			[Vector3(-18.2, 0, -11.0), EAST, 0.8, "陣地→ロング", func(p: Vector3) -> bool: return p.x > -16.3],
			[Vector3(-18.2, 0, 4.2), EAST, 0.8, "陣地→扉の前", func(p: Vector3) -> bool: return p.x > -16.3],
			[Vector3(-10.4, 0, 0), EAST, 0.8, "扉のすき間→広場", func(p: Vector3) -> bool: return p.x > -8.4],
			[Vector3(-13.6, 0, -4.6), 0.0, 0.8, "扉の前→ロング", func(p: Vector3) -> bool: return p.z < -6.2],
			[Vector3(-6.8, 0, -4.6), 0.0, 0.8, "広場→ロング", func(p: Vector3) -> bool: return p.z < -6.2],
			[Vector3(5.4, 0, -4.6), 0.0, 0.8, "広場→テラスの下", func(p: Vector3) -> bool: return p.z < -6.2],
			[Vector3(-3.0, 0, -13.6), EAST, 1.5, "塔の奥を通る", func(p: Vector3) -> bool: return p.x > 1.5],
			[Vector3(-2.0, 0, -7.4), EAST, 1.2, "塔の手前を通る", func(p: Vector3) -> bool: return p.x > 1.5],
			[Vector3(18.2, 0, -10.7), PI / 2, 1.8, "陣地→テラス(坂)", func(p: Vector3) -> bool: return p.x < 13.4 and p.y > 1.2],
			[Vector3(18.2, 0, -8.5), PI / 2, 0.8, "陣地→テラスの下", func(p: Vector3) -> bool: return p.x < 16.3]]:
		await stand(way[0], way[1])
		await walk(way[2])
		check("通れる: " + way[3], way[4].call(player.global_position) and not buried(), str(player.global_position))
	await stand(Vector3(0, 0, -4.6), 0.0)
	await walk(1.0, false, true)
	check("広場の窓を乗り越えて、地点Aへ出られる", player.global_position.z < -6.2, str(player.global_position))
	# ロングからテラスへ: 踏み台に跳び乗り、もう一度跳ぶ
	await stand(Vector3(3.0, 0, -14.3), EAST)
	player.cmd.move = Vector2(0, 1)
	for i in 3:
		await seconds(0.15)
		player.cmd.jump = true
		await ticks(1)
		player.cmd.jump = false
		await seconds(0.55)
	player.cmd = Player.Command.new()
	check("踏み台から、テラスへ上がれる", player.global_position.y > 1.2 and player.global_position.x > 5.0, str(player.global_position))
	await stand(Vector3(6.2, 1.3, -12.0), PI / 2)
	await walk(0.9, false, true)
	check("テラスの塀を越えて、ロングへ下りられる", player.global_position.x < 4.9 and player.global_position.y < 0.1, str(player.global_position))

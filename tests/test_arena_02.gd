extends "res://tests/test_movement.gd"
## 大きい本番マップ: 公平さ、陣地の射線、スロープ、高台、中央までの時間。

const Ballistics := preload("res://scripts/weapons/ballistics.gd")
var arena: Node3D
var space: PhysicsDirectSpaceState3D


func _run() -> void:
	get_child(0).free()
	arena = load("res://scenes/maps/arena_02.tscn").instantiate()
	add_child(arena)
	await ticks(2)
	space = arena.get_world_3d().direct_space_state

	var wrong := 0
	for ix in range(-133, 134):
		for iz in range(-93, 94):
			if absf(height(ix * 0.149, iz * 0.149) - height(-ix * 0.149, -iz * 0.149)) > 0.005:
				wrong += 1
				print("  ", ix * 0.149, " ", iz * 0.149, " ", height(ix * 0.149, iz * 0.149), " ", height(-ix * 0.149, -iz * 0.149))
	check("180度回しても同じ地形", wrong == 0, "不一致 %d地点" % wrong)
	var seen := 0
	var pierced := 0
	for az in range(-13, 14):
		for bz in range(-13, 14):
			for h: float in [1.05, 1.65, 2.1]:
				var a := Vector3(-17.0, h, az)
				var b := Vector3(17.0, 1.6, bz)
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty():
					seen += 1
				if Ballistics.trace(space, [], a, (b - a).normalized(), player.weapon.data).end.x > 16.4:
					pierced += 1
	check("陣地どうしは見えず、撃ち抜けない", seen == 0 and pierced == 0, "%d本、%d本" % [seen, pierced])

	# スロープを走って上がり、下りる
	await reset(Vector3(-15.7, 0.01, -11.5), -PI / 2)
	var air := 0
	for i in 110:
		sprint()
		await ticks(1)
		air += int(player.state == player.State.AIR)
	near("スロープで高台に上がれる", player.global_position.y, 1.1, 0.03)
	check("上りで浮かない", air == 0, "%d回 位置%s" % [air, player.global_position])
	await reset(Vector3(-11.6, 1.11, -11.5), PI / 2)
	air = 0
	for i in 100:
		sprint()
		await ticks(1)
		air += int(player.state == player.State.AIR)
	check("下りで浮かない", air == 0 and player.global_position.y < 0.05, "%d回 位置%s" % [air, player.global_position])
	# 路地から高台へ乗り越える
	await reset(Vector3(-7.4, 0.01, -8.7), 0.0)
	player.cmd.move = Vector2(0, 1)
	await jump()
	await seconds(0.6)
	near("路地から高台へ登れる", player.global_position.y, 1.1, 0.03)

	# エリア内の壁: 立てば頭だけでなく撃ち返しも通り、しゃがめば隠れる
	var west := Vector3(-2.5, 0, 0.0)
	var east := Vector3(2.5, 0, 0.0)
	check("壁の裏はどちらもエリアの中", arena.zone.contains(west) and arena.zone.contains(east))
	check("壁越しに立てば撃ち合える", _clear(west + Vector3.UP * 1.65, east + Vector3.UP * 1.65))
	check("しゃがめば頭のてっぺんまで隠れる", not _clear(west + Vector3.UP * 1.65, east + Vector3.UP * 1.235)
			and not _clear(east + Vector3.UP * 1.65, west + Vector3.UP * 1.235))
	await reset(Vector3(-2.3, 0.01, -0.7), -PI / 2)
	player.cmd.move = Vector2(0, 1)
	await jump()
	await seconds(0.6)
	check("エリア内の壁を乗り越えられる", player.global_position.x > -1.4, str(player.global_position))

	player.spawn_at(arena.spawns[0])
	await seconds(0.2)
	var n := 0
	for goal: Vector3 in [Vector3(-17.0, 0, -2.5), Vector3(-13.5, 0, -3.3), Vector3(-7.5, 0, -0.6), Vector3(-2.4, 0, -0.4)]:
		while n < 1200:
			var to := goal - player.global_position
			to.y = 0
			if to.length() < 0.3:
				break
			player.yaw = atan2(-to.x, -to.z)
			sprint()
			await ticks(1)
			n += 1
	check("ダッシュで中央に着く", n * TICK < 5.0 and arena.zone.contains(player.global_position), "%.2f秒" % (n * TICK))
	player.cmd = Player.Command.new()


func _clear(a: Vector3, b: Vector3) -> bool:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()


func height(x: float, z: float) -> float:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 6, z), Vector3(x, -1, z), 1))
	return hit.position.y if hit else -1.0

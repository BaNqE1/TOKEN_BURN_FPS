extends "res://tests/test_movement.gd"
## 拳銃と持ち替え、倒れたときと開始前の動き。

var shots := 0


func _run() -> void:
	var gun: Node = player.weapon
	gun.fired.connect(func(_s: Dictionary) -> void: shots += 1)
	await reset(Vector3(0, 0, 6.5))
	gun.ammo = 7
	await pick(1)
	check("拳銃に替わる", gun.data.display_name == "拳銃" and gun.ammo == 15)
	check("持ち替え中は撃てない", not player.can_fire())
	var n := 1
	while not player.can_fire() and n < 200:
		await ticks(1)
		n += 1
	near("持ち替えの時間", n * TICK, gun.data.draw_time, 0.02)
	player.cmd.fire = true
	player.cmd.fire_pressed = true
	await ticks(1)
	player.cmd.fire_pressed = false
	await seconds(0.6)
	check("押しっぱなしで1発だけ", shots == 1, "%d発" % shots)
	player.cmd.fire = false
	shots = 0
	for i in 60:  # 1秒に20回クリックしても、連射の上限を超えない
		player.cmd.fire_pressed = i % 6 == 0
		await ticks(1)
		await ticks(1)
	check("連打の上限", shots >= 7 and shots <= 8, "1秒に%d発" % shots)
	player.cmd.fire_pressed = false
	player.cmd.reload = true
	await ticks(1)
	player.cmd.reload = false
	var left: int = gun.ammo
	await pick(0)
	check("持ち替えるとリロードは中断", not gun.reloading() and gun.ammo == 7)
	await seconds(0.6)
	await pick(1)
	check("残弾は銃ごとに残る", gun.ammo == left and left < 15)
	var data: Resource = gun.data
	check("拳銃の威力", data.final_damage("head", 30.0, 0.3) == 100.0 and data.final_damage("chest", 5.0, 1.0) * 4.0 >= 100.0
			and data.final_damage("chest", 5.0, 1.0) * 3.0 < 100.0)

	await reset(Vector3(0, 0, 6.5))
	check("復活すると主武器と満タン", gun.slot == 0 and gun.ammo == 30)
	player.frozen = true
	shots = 0
	var from := player.global_position
	player.cmd.move = Vector2(0, 1)
	player.cmd.fire = true
	await seconds(0.3)
	check("開始前は動けず、撃てない", from.distance_to(player.global_position) < 0.01 and shots == 0)
	player.frozen = false
	player.hurt(34.0, false, Vector3.ZERO)
	near("ダメージを受ける", player.health, 66.0, 0.01)
	player.hurt(100.0, true, Vector3.ZERO)
	player.cmd.move = Vector2(0, 1)
	await seconds(0.3)
	check("倒れたら動けない", player.dead and player.health == 0.0 and player.horizontal_speed() < 0.01)
	player.respawn()
	player.frozen = false
	check("次のラウンドで戻る", not player.dead and player.health == 100.0)


func pick(slot: int) -> void:
	player.cmd.slot = slot
	await ticks(1)
	player.cmd.slot = -1

extends "res://tests/test_modes.gd"
## 対戦車ライフル(カリン): 止まらないと狙えないこと、壁抜き、盾ののけぞり、メカへの2倍、動く床の上での狙い。

const GunModels := preload("res://scripts/weapons/gun_models.gd")
const Loadout := preload("res://scripts/weapons/loadout.gd")
const Target := preload("res://scripts/map/target.gd")
const Tram := preload("res://scripts/map/academy_tram.gd")
const Gondola := preload("res://scripts/map/brazil_gondola.gd")
const LANE := Vector3(-11, 0, 6.5)
const EAST := -PI / 2
const ID := 10  # Loadout.PRIMARY の番号

var gun: Node
var data: Resource = Loadout.PRIMARY[ID]


func _ready() -> void:
	get_tree().set_multiplayer(Quiet.new())
	Settings.read_only = true
	Settings.map = "open"
	Settings.shuffle = false
	Settings.tough = false
	Settings.handicap = 0
	Settings.primary = ID
	Settings.sidearm = 0
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	add_child(main)
	player = main.player
	c = player.config
	game = main.game
	main.close_lobby()
	await _run()
	Rules.use(0)
	print("失敗: %d件" % failures)
	get_tree().quit(1 if failures else 0)


func _run() -> void:
	gun = player.weapon
	main.choose_mode(Modes.ROUNDS, 0)
	main.choose_map("range")
	player.choose(ID, 0)
	await reset(LANE, EAST)
	_numbers()
	await _still()
	await _handling()
	await _walls()
	await _shield_target()
	await _network()
	await _mech()
	await _floors()


func _numbers() -> void:
	check("175ダメージ、5発", data.model == GunModels.KARIN and gun.data == data and data.chest_damage == 175.0 and gun.ammo == 5)
	var hits := func(part: String, health: float) -> int: return ceili(health / data.final_damage(part, 30.0, 1.0))
	check("体力100では、どこに当たっても1発", hits.call("chest", 100) == 1 and hits.call("belly", 100) == 1 and hits.call("shin_l", 100) == 1 and hits.call("forearm_r", 100) == 1)
	Rules.use(200)
	check("体力200では胴に2発、頭は350で1発", hits.call("chest", 200) == 2 and hits.call("belly", 200) == 2 and data.final_damage("head", 30.0, 1.0) == 350.0)
	check("体力300の胸に2発。アルは3発", hits.call("chest", 300) == 2 and ceili(300.0 / Loadout.PRIMARY[1].chest_damage) == 3)
	check("メカには、どこに当てても350", data.final_damage("mech", 30.0, 1.0) == 350.0 and data.final_damage("mech_head", 30.0, 1.0) == 350.0)
	Rules.use(0)
	check("ほかの銃のメカへのダメージは変わらない", Loadout.PRIMARY.all(func(d: Resource) -> bool: return d == data or d.shield or d.part_damage("mech") == d.chest_damage))


func aim_for(time: float) -> float:
	player.cmd.ads = true
	await seconds(time)
	return player.ads


func _still() -> void:
	check("止まっていれば、0.7秒で狙える", await aim_for(0.6) < 1.0 and await aim_for(0.15) == 1.0 and gun.spread(player) == 0.0 and not player.ads_refused)
	player.cmd.crouch = true
	player.cmd.lean = 1.0
	await seconds(0.4)
	check("しゃがみと傾きは、狙ったままできる", player.ads == 1.0 and player.crouched and player.lean > 0.9)
	player.cmd.crouch = false
	player.cmd.lean = 0.0
	await seconds(0.3)
	player.cmd.move = Vector2(0, 1)
	await ticks(4)
	check("動き出すと、すぐスコープから目が離れる", player.ads < 0.9 and player.ads_refused, "%.2f" % player.ads)
	await seconds(0.15)
	check("歩いている間は狙えず、理由が出る", player.ads == 0.0 and player.ads_refused and gun.spread(player) > 12.0)
	near("狙うキーを押して歩いても、歩く速さは同じ", player.horizontal_speed(), c.walk_speed * 0.75, 0.05)
	player.cmd.move = Vector2.ZERO
	await seconds(0.9)
	check("止まると、また狙える", player.ads == 1.0 and not player.ads_refused)
	await reset(LANE, EAST)
	player.cmd.crouch = true
	await seconds(0.4)
	player.cmd.move = Vector2(0, 1)
	check("しゃがんでいれば、動きながらでも狙える", await aim_for(0.9) == 1.0 and not player.ads_refused and gun.spread(player) == 0.0)
	near("そのかわり、とても遅い", player.horizontal_speed(), c.crouch_speed * 0.75 * 0.4, 0.03)
	player.cmd.ads = false
	await seconds(0.4)
	near("狙うのをやめると、ふつうのしゃがみ歩きに戻る", player.horizontal_speed(), c.crouch_speed * 0.75, 0.05)
	player.cmd.ads = true
	await seconds(0.9)
	player.cmd.crouch = false
	await seconds(0.5)
	check("狙ったまま立って歩くと解ける", player.ads == 0.0 and player.ads_refused)
	for row: Array in [["ダッシュ", false, true]]:
		await reset(LANE, EAST)
		player.cmd.move = Vector2(0, 1)
		player.cmd.crouch = row[1]
		player.cmd.sprint = row[2]
		await seconds(0.4)
		check("%sの間は狙えない" % row[0], await aim_for(0.5) == 0.0 and player.ads_refused)
	await reset(LANE, EAST)
	await aim_for(0.8)
	await jump()
	await ticks(3)
	check("跳んだ瞬間に解ける", player.ads < 1.0 and player.ads_refused)
	await seconds(0.15)
	check("空中では狙えない", player.state == Player.State.AIR and player.ads == 0.0)
	await reset(Vector3(0, 0, 3.8))
	player.cmd.move = Vector2(0, 1)
	player.cmd.ads = true
	await jump()
	await seconds(0.1)
	check("乗り越えている間は狙えない", player.state == Player.State.VAULT and player.ads == 0.0 and player.ads_refused)
	player.choose(0, 0, true)  # この銃では滑り出す速さに届かないので、ARで滑ってから替える
	await reset(LANE, EAST)
	sprint()
	await seconds(0.4)
	player.cmd.crouch = true
	await ticks(3)
	gun.data = data
	player.cmd.ads = true
	await seconds(0.2)
	check("スライディングの間は狙えない", player.state == Player.State.SLIDE and player.ads == 0.0 and player.ads_refused)
	player.choose(ID, 0)
	await reset(Vector3(-11.6, 0, 6.5), PI / 2)
	player.cmd.move = Vector2(0, 1)
	await seconds(0.4)
	check("壁に向かって歩くキーを押していても、進んでいなければ狙える", await aim_for(0.8) == 1.0, "%.3f m/s" % player.horizontal_speed())
	await reset(LANE, EAST)
	await aim_for(0.8)
	player.global_position.x += 0.1
	await ticks(3)
	check("押しのけられただけでは解けない", player.ads == 1.0)
	player.choose(1, 0)
	await reset(LANE, EAST)
	player.cmd.move = Vector2(0, 1)
	check("アルの狙撃銃は、今までどおり歩きながら狙える", await aim_for(0.8) == 1.0 and not player.ads_refused)
	player.choose(ID, 0)


func _handling() -> void:
	await reset(LANE, EAST)
	player.cmd.move = Vector2(0, 1)
	await seconds(0.5)
	near("歩きは0.75倍", player.horizontal_speed(), c.walk_speed * 0.75, 0.05)
	await reset(LANE, EAST)
	var shots := [0]
	var see := func(_s: Dictionary) -> void: shots[0] += 1
	gun.fired.connect(see)
	player.cmd.fire = true
	for i in 480:
		player.cmd.fire_pressed = i % 4 == 0
		await ticks(1)
		if i == 20:
			check("1発で視点が大きく跳ねる", gun.recoil.y > 7.0, "%.1f度" % gun.recoil.y)
	player.cmd = Player.Command.new()
	check("4秒連打しても3発", shots[0] == 3, str(shots[0]))
	gun.fired.disconnect(see)
	player.cmd.reload = true
	await ticks(1)
	player.cmd.reload = false
	await seconds(3.6)
	var slow: bool = gun.reloading()
	await seconds(0.3)
	check("リロードは3.8秒", slow and gun.ammo == 5)
	player.cmd.slot = 1
	await ticks(1)
	player.cmd.slot = 0
	await ticks(1)
	player.cmd.slot = -1
	await seconds(0.9)
	slow = gun.switching()
	await seconds(0.15)
	check("持ち替えは1秒", slow and player.can_fire())


func _walls() -> void:
	var best := Loadout.PRIMARY + Loadout.SIDEARM
	check("壁抜きは全武器でいちばん強い", best.all(func(d: Resource) -> bool: return d == data or d.shield or d.max_walls <= data.max_walls and d.max_thickness_cm < data.max_thickness_cm and d.wall_factor(20.0, 1.0) < data.wall_factor(20.0, 1.0) and d.wall_factor(5.0, 1.0) < data.wall_factor(5.0, 1.0)))
	var space := player.get_world_3d().direct_space_state
	var who := Target.new()
	main.add_child(who)
	who.global_position = Vector3(0, 30, -6)
	who.apply_pose()
	var made: Array[Node] = []
	var wall := func(z: float, cm: float, solid: bool) -> void:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(4, 4, cm / 100.0)
		body.add_child(shape)
		body.set_meta("size", shape.shape.size)
		if not solid:
			body.set_meta("density", 1.0)
		main.add_child(body)
		body.global_position = Vector3(0, 31, z)
		made.append(body)
	for row: Array in [["10cmの板3枚", [10.0, 10.0, 10.0], false, 3], ["50cmの板", [50.0], false, 1], ["10cmの板4枚は3枚まで", [10.0, 10.0, 10.0, 10.0], false, 0], ["灰色の硬い壁は抜けない", [10.0], true, 0]]:
		for i: int in row[1].size():
			wall.call(-1.0 - i, row[1][i], row[2])
		await ticks(2)
		var at: Vector3 = who.parts.chest.global_position
		var shot := Ballistics.trace(space, [who], Vector3(at.x, at.y, 2), Vector3.FORWARD, data)
		check("壁抜き: " + row[0], shot.has("target") == (row[3] > 0) and (row[3] == 0 or shot.walls == row[3] and shot.damage >= 100.0), "残り%.0f%%" % (shot.wall * 100.0))
		for each in made:
			each.free()
		made.clear()
	who.free()


func _shield_target() -> void:
	await reset(Vector3(-8, 0, 6.5))
	var who := Target.new()
	who.body = who.Body.PERSON
	who.guard = 1.0
	main.add_child(who)
	who.global_position = Vector3(-8, 0, 4.0)
	who.rotation.y = PI
	who.apply_pose()
	var seen := func() -> String:
		var eye := player.eye_position()
		return who.raycast(eye, (who.parts.chest.global_position - eye).normalized()).get("part", "")
	await aim_for(0.8)
	player.pitch = -0.1
	await click()
	check("盾は抜けない", who.health == Rules.max_health())
	await seconds(0.15)
	check("盾がのけぞって開く", seen.call() != "shield" and who.pose.knock > 0.9, seen.call())
	await seconds(0.5)
	check("のけぞりは0.6秒で終わる", seen.call() == "shield" and who.pose.knock == 0.0)
	who._knock_left = 1.0
	who._knock_time = 1.25
	who.take_hit({"part": "shield", "damage": 0.0, "stagger": 0.6})
	check("ロールケーキの長いのけぞりを、短くはしない", who._knock_left == 1.0)
	who.free()


func click() -> void:
	player.cmd.fire_pressed = true
	await ticks(1)
	player.cmd.fire_pressed = false


## 通信で来た命中の知らせ
func _network() -> void:
	player.choose(2, 0)
	await _match(Modes.DEATHMATCH, "town")
	place(2, player.global_position + Vector3(0, 0, -5))
	check("盾を構えている", player.guard == 1.0)
	var life: int = player.life
	game._on_event("hit", [1, 1, "shield", 0.0, false, GunModels.AR, life], 2)
	await ticks(1)
	check("ほかの銃では、のけぞらない", not player.staggered())
	game._on_event("hit", [1, 1, "shield", 0.0, false, GunModels.KARIN, life + 1], 2)
	check("前の命への弾は効かない", not player.staggered())
	game._on_event("hit", [1, 1, "shield", 0.0, false, GunModels.KARIN, life], 2)
	await seconds(0.2)
	check("対戦車ライフルの弾で、自分の盾がのけぞる。体力は減らない", player.pose_knock() > 0.9 and not player.can_fire() and player.health == player_max())
	check("のけぞりが全員へ伝わる", Snapshot.unpack(player.snapshot().pack(1)).knock > 0.9)
	await seconds(0.45)
	check("0.6秒で構え直す", player.pose_knock() == 0.0 and not player.staggered())
	player.knock_shield()
	await seconds(0.3)
	game._on_event("hit", [1, 1, "shield", 0.0, false, GunModels.KARIN, life], 2)
	await seconds(0.6)
	check("殴られた1.25秒は、短くならない", player.staggered())
	game.stop()
	_leave()
	player.choose(ID, 0)


func player_max() -> float:
	return Rules.max_health(Net.side())


## 実際に撃って、撃った側と、知らせを受けた側の両方で、シールドと成績が合うか
func _mech() -> void:
	Settings.tough = true
	Settings.health = 200
	await _match(Modes.DEATHMATCH, "town")
	var foe: Node = main.remotes[2]
	place(2, player.global_position + Basis(Vector3.UP, player.yaw) * Vector3(0, 0, -4))
	main.mechs._board(foe)
	await seconds(1.0)
	for want: float in [150.0, 0.0]:
		gun.reset()
		player.ads = 1.0
		var to: Vector3 = foe.global_position + Vector3.UP * 1.2 - player.eye_position()
		player.yaw = atan2(-to.x, -to.z)
		player.pitch = asin(to.normalized().y)
		gun._fire(player)
		check("メカのシールドは残り%.0f" % want, (foe.mech.shield if foe.mech else 0.0) == want and foe.health == 200.0, str(foe.mech.shield if foe.mech else "壊れた"))
	check("2発で壊れ、成績のダメージは500ちょうど", foe.mech == null and is_equal_approx(_dealt(1), 500.0), "%.0f" % _dealt(1))
	main.mechs._board(player._dummy)
	await seconds(1.0)
	for i in 2:
		game._on_event("hit", [1, 1, "mech", 350.0, false, GunModels.KARIN, player.life], 4)
	check("受けた側でも2発で壊れ、成績は500。体力は減らない", player.mech == null and player.health == 200.0 and is_equal_approx(_dealt(4), 500.0), "%.0f" % _dealt(4))
	game.stop()
	_leave()
	Rules.use(0)
	Settings.tough = false


func _dealt(who: int) -> float:
	return game.stats.of(who)[3]


## 動く床に立って、運ばれながら狙えるか
func _floors() -> void:
	main.choose_mode(Modes.ROUNDS, 0)
	for row: Array in [["路面電車の屋根", "academy", Vector3(-10, 2.31, -13.6), 1.0, 3.5, 7.5], ["回転木馬の床", "park", Vector3(-1.6, 0.05, 0.3), 1.0, 8.0, 14.0],
			["ゴンドラ", "brazil", Vector3(-1.6, 3.02, -5.46), 0.0, 1.5, 9.0], ["コースター", "park", Vector3(9.25, 3.0, -5.3), 1.0, 3.5, 11.0]]:
		main.choose_map(row[1])
		for each: Node in get_tree().get_nodes_in_group("targets"):
			if each is Target:
				each.free()
		player.choose(ID, 0)
		main.map.time = row[3]
		await ticks(3)
		await reset(row[2])
		var steps := roundi((row[5] - row[3]) / TICK)
		var lost := 0
		var fast := 0.0
		var last: Vector3 = player.global_position
		player.cmd.ads = true
		for i in steps:
			main.map.time = row[3] + i * TICK
			await ticks(1)
			fast = maxf(fast, player.global_position.distance_to(last) / TICK)
			last = player.global_position
			if main.map.time > row[4]:
				lost += int(player.ads < 1.0)
		check("%sに運ばれながら狙える" % row[0], lost == 0 and fast > 1.0, "解けた回数 %d/%d、最高 %.1f m/s、%s" % [lost, steps, fast, player.global_position])

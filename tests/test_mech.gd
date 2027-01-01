extends "res://tests/test_movement.gd"
## キルストリークのメカ。呼べる条件、シールド、当たり判定、榴弾、乗っている間にできないこと。

const RemotePlayer := preload("res://scripts/net/remote_player.gd")
const Mech := preload("res://scripts/player/mech.gd")
const Shell := preload("res://scripts/weapons/shell.gd")
const Ballistics := preload("res://scripts/weapons/ballistics.gd")
const Rules := preload("res://scripts/match/rules.gd")
const Snapshot := preload("res://scripts/net/snapshot.gd")
const KillInfo := preload("res://scripts/match/kill_info.gd")

var main: Node
var mechs: Node
var foe: RemotePlayer
var heard := []  # [部位, ダメージ, 倒したか]


func _ready() -> void:
	Settings.read_only = true
	Settings.map = "open"
	Settings.shuffle = false
	Settings.tough = true
	Settings.health = 200
	Settings.primary = 0
	Settings.sidearm = 0
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	add_child(main)
	player = main.player
	c = player.config
	mechs = main.mechs
	main.close_lobby()
	main.choose_map("range")
	await _run()
	Rules.use(0)
	print("失敗: %d件" % failures)
	get_tree().quit(1 if failures else 0)


func _run() -> void:
	await _test_ride()
	await _test_shield()
	await _test_space()
	await _test_hits()
	await _test_shells()
	await _test_streak()
	await _test_rules()
	await _test_maps()


func ride() -> void:
	mechs.clear()
	mechs._board(player._dummy)
	await seconds(1.0)


func _test_ride() -> void:
	await reset(Vector3(0, 0, 5.5))
	mechs.press()
	check("練習中はキーですぐ呼べる", player.mech != null and player.mech.shield == 500.0)
	var from: Vector3 = player.global_position
	player.cmd.move = Vector2(0, 1)
	player.cmd.fire = true
	await seconds(0.7)
	check("乗り込む0.8秒の間は、動けず撃てない", player.global_position.distance_to(from) < 0.02 and mechs.ammo == 4)
	player.cmd.fire = false
	await seconds(0.5)
	near("速さは歩きの0.8倍", player.horizontal_speed(), c.walk_speed * 0.8, 0.05)
	near("目の高さが上がる", player.eye_height, mechs.data.eye, 0.01)
	check("当たりの円柱は、人と同じ太さで少し高いだけ", is_equal_approx(player._shape.radius, 0.32) and is_equal_approx(player._shape.height, mechs.data.height) and mechs.data.height < 2.3)
	check("体力とは別に受ける。盾は構えない", player.guard < 0.0 and player.health == 200.0)

	# できないこと
	await reset(Vector3(0, 0, 6.5))
	await ride()
	var full: int = player.weapon.ammo
	var bombs: int = player.grenades
	player.cmd.move = Vector2(0, 1)
	player.cmd.fire = true
	player.cmd.fire_pressed = true
	player.cmd.sprint = true
	player.cmd.ads = true
	player.cmd.grenade = true
	player.cmd.melee = true
	player.cmd.lean = 1.0
	player.cmd.slot = 1
	await ticks(20)
	check("銃、持ち替え、投げ、殴りは使えない", player.weapon.ammo == full and player.weapon.slot == 0 and player.grenades == bombs
			and player.throw_progress() < 0.0 and player.swing_progress() < 0.0 and not player.can_fire())
	check("走れず、狙えず、傾けない", not player.sprinting and player.ads == 0.0 and player.lean == 0.0 and player.horizontal_speed() < c.walk_speed * 0.85)
	player.cmd.crouch = true
	await ticks(20)
	check("しゃがめず、滑れない", not player.crouched and player.state == Player.State.GROUND and player.eye_height > 1.8)
	await reset(Vector3(0, 0, 4.0))  # 低い遮蔽の前
	await ride()
	player.cmd.move = Vector2(0, 1)
	player.cmd.jump = true
	player.cmd.jump_held = true
	var vaulted := false
	var top := 0.0
	for i in 60:
		await ticks(1)
		player.cmd.jump = false
		vaulted = vaulted or player.state == Player.State.VAULT
		top = maxf(top, player.global_position.y)
	check("乗り越えはできない", not vaulted and player.global_position.z > 3.0)
	near("ジャンプは少しだけできる", top, c.jump_height * 0.7, 0.04)

	mechs.press()
	await ticks(60)
	check("練習中は、もう一度押すと降りて元に戻る", player.mech == null and is_equal_approx(player._shape.height, 1.8) and absf(player.eye_height - c.stand_eye) < 0.01 and player.can_fire())


func _test_shield() -> void:
	await reset(Vector3(0, 0, 5.5))
	await ride()
	var away := player.global_position + Vector3(0, 1.5, -5)
	check("500から引く", mechs.soak(Net.my_id(), 120.0, away) and player.mech.shield == 380.0 and player.health == 200.0)
	mechs.soak(Net.my_id(), 370.0, away)
	check("残り10", player.mech.shield == 10.0)
	mechs.soak(Net.my_id(), 400.0, away)
	check("尽きたら壊れて降り、余りは本人に通らない", player.mech == null and player.health == 200.0 and not player.dead)
	check("降りた後の、メカへの命中の知らせは誰にも効かない", not mechs.soak(Net.my_id(), 50.0, away) and player.health == 200.0)
	await ride()
	main.grenades.clear()
	check("ラウンドが変わると消える", player.mech == null and player._dummy.mech == null)
	await ride()
	player.hurt(200.0, true, away)
	await ticks(2)
	check("倒れたら、メカも消える", player.mech == null)
	player.frozen = false
	main.restart_practice()


func _test_space() -> void:
	await reset(Vector3(9.5, 0, 2.0))
	player.cmd.crouch = true
	await seconds(0.3)
	player.cmd.move = Vector2(0, 1)
	await seconds(1.0)
	player.cmd.move = Vector2.ZERO
	await seconds(0.2)
	check("低い梁の下では呼べない", "天井" in mechs.why_not(), "%s %s" % [player.global_position, mechs.why_not()])
	mechs.press()
	check("呼べないときは何も起きず、理由が出る", player.mech == null and mechs.view.get_parent() == player._camera)
	await reset(Vector3(-11.6, 0, 7.6))
	check("壁ぎわの角では、周りが狭くて呼べない", "周り" in mechs.why_not(), mechs.why_not())
	await reset(Vector3(0, 0, 5.5))
	await jump()
	await ticks(4)
	check("空中では呼べない", "地面" in mechs.why_not(), mechs.why_not())


## つないだつもりで、相手の人形を1人置く
func _make_foe() -> void:
	Net.roster = {2: {"name": "相手", "team": 1, "away": false, "ready": true}}
	foe = RemotePlayer.new()
	foe.id = 2
	foe.on_hit = func(_id: int, part: String, damage: float, killed: bool, _info: int) -> void: heard.append([part, damage, killed])
	main.remotes[2] = foe
	main.add_child(foe)
	foe.revive()


func _stand(at: Vector3, eye := 1.65, yaw := PI) -> void:
	var state := Snapshot.new()
	state.position = at
	state.yaw = yaw
	state.eye_height = eye
	foe._states = [state]
	foe._show(state)


func _test_hits() -> void:
	await reset(Vector3(0, 0, 5.5))
	_make_foe()
	_stand(Vector3(0, 0, 1.0), mechs.data.eye)
	mechs._board(foe)
	await seconds(1.0)
	var eye: Vector3 = foe.global_position + Vector3.UP * mechs.data.eye
	var front: Vector3 = eye + Vector3(0, 0, 5)
	var hit := foe.raycast(front, Vector3.FORWARD)
	check("乗り手の頭を撃つと、頭への命中", hit.get("part") == Mech.HEAD, str(hit))
	var ar: Resource = load("res://data/weapons/ar.tres")
	var sniper: Resource = load("res://data/weapons/sniper.tres")
	check("頭は胸の2倍。一撃にはならない", ar.final_damage(Mech.HEAD, 5.0, 1.0) == ar.chest_damage * 2.0 and ar.final_damage(Mech.BODY, 5.0, 1.0) == ar.chest_damage
			and sniper.final_damage(Mech.HEAD, 5.0, 1.0) == 280.0)
	var gun := foe.global_transform * Vector3(0.74, 0.98, 0)
	hit = foe.raycast(Vector3(gun.x, gun.y, front.z), Vector3.FORWARD)
	check("腕のガトリングに当たる", hit.get("part") == Mech.BODY and hit.distance < 5.0, str(hit))
	check("足の装甲に当たる", foe.raycast(foe.global_position + Vector3(0.13, 0.3, 5), Vector3.FORWARD).get("part") == Mech.BODY)
	check("脚の間と、腕の上の何もない所には当たらない", foe.raycast(foe.global_position + Vector3(0.0, 0.2, 5), Vector3.FORWARD).is_empty()
			and foe.raycast(foe.global_position + Vector3(0.74, 1.95, 5), Vector3.FORWARD).is_empty()
			and foe.raycast(foe.global_position + Vector3(1.0, 1.4, 5), Vector3.FORWARD).is_empty())
	foe.mech.boarding = mechs.data.call_time
	foe.apply_pose()
	check("降ってくる途中のメカは、見えている所だけに当たる", foe.raycast(Vector3(gun.x, gun.y, front.z), Vector3.FORWARD).is_empty())
	foe.mech.boarding = 0.0
	foe.apply_pose()

	heard.clear()
	var shot := {"target": foe, "part": Mech.HEAD, "damage": 280.0, "walls": 0, "wall": 1.0, "distance": 5.0, "end": front}
	shot.killed = foe.take_hit(shot)
	check("狙撃銃で頭に当てても、倒した扱いにならない", not shot.killed and heard == [[Mech.HEAD, 280.0, false]] and foe.mech.shield == 220.0 and foe.health == 200.0 and not foe.dead)
	var cake := {"target": foe, "part": "melee", "damage": 100.0, "walls": 0, "wall": 1.0, "distance": 1.0}
	check("ロールケーキもシールドが受ける", not foe.take_hit(cake) and cake.part == Mech.BODY and foe.mech.shield == 120.0 and heard[-1][2] == false)
	foe.take_hit({"target": foe, "part": Mech.BODY, "damage": 140.0, "walls": 0, "wall": 1.0, "distance": 5.0})
	check("相手も500で壊れ、体力は元のまま", foe.mech == null and foe.health == 200.0 and not foe.dead and heard[-1] == [Mech.BODY, 140.0, false])
	hit = foe.raycast(front + Vector3(0, -0.23, 0), Vector3.FORWARD)
	check("降りた後は、体に当たる", hit.get("part") in ["head", "neck", "chest"], str(hit))


func _test_shells() -> void:
	# 弾道
	var from := Vector3(-9, 2.2, 6.5)
	var start := Vector3(24, 3, 0)
	mechs.shells.fire(from, start, Vector3.ZERO)
	var each: Node = mechs.shells.get_child(-1)
	await ticks(36)
	near("放物線で飛ぶ", each.global_position.distance_to(Shell.path(from, start, each.data.gravity, 0.3)), 0.0, 0.25)
	mechs.shells.clear()
	await ticks(1)

	# 直撃と爆風
	main.game.phase = main.game.Phase.LIVE
	main.game.time_left = 60.0
	await reset(Vector3(0, 0, 5.5))
	await ride()
	_stand(Vector3(0, 0, -0.5))
	foe.health = 200.0
	heard.clear()
	player.yaw = 0.0
	player.pitch = -0.08
	player.cmd.fire = true
	await ticks(1)
	check("射撃キーで1発撃つ", mechs.ammo == 3 and mechs.shells.get_child_count() > 0)
	await ticks(70)
	player.cmd.fire = false
	check("直撃は141(体力100なら100)。体力200なら残る", heard.size() == 1 and heard[0][0] == "shell" and absf(heard[0][1] - 141.4) < 0.1 and not heard[0][2] and absf(foe.health - 58.6) < 0.1, str(heard))
	check("離れた自分には当たらない", player.mech.shield == 500.0)
	var space := player.get_world_3d().direct_space_state
	var data: Resource = mechs.data.shell
	var at := foe.global_position + Vector3(0, 0.05, 0)
	var hurts := [0.6, 1.5, 2.5, 4.4].map(func(d: float) -> float: return mechs.shells.blast(space, at + Vector3(0, 0, d), foe.parts_in_world(), [], data))
	check("爆風は85から、近くで強く、4mで0へ減る", hurts[0] > 65.0 and hurts[0] <= 85.0 and hurts[1] < 65.0 and hurts[2] < 35.0 and hurts[0] > hurts[1] and hurts[1] > hurts[2] and hurts[2] > 0.0 and hurts[3] == 0.0, str(hurts))
	player.pitch = -1.3
	player.cmd.fire = true
	await seconds(1.1)
	player.cmd.fire = false
	check("足元に撃つと、自分のシールドが少し減る", player.mech.shield < 500.0 and player.mech.shield > 430.0 and player.health == 200.0, str(player.mech.shield))

	# 連射と装填
	await ride()
	player.pitch = 0.3
	player.cmd.fire = true
	await seconds(1.05)
	check("次の1発まで1.1秒", mechs.ammo == 3)
	await seconds(2.4)
	check("4発で空になり、装填が始まる", mechs.ammo == 0 and mechs.reload_left > 0.0, str(mechs.ammo))
	await seconds(2.3)
	check("装填は2.5秒", mechs.ammo == 0)
	player.cmd.fire = false
	await seconds(0.3)
	check("4発に戻る", mechs.ammo == 4)
	foe.can_hit = func(_id: int) -> bool: return false
	heard.clear()
	mechs.shells._explode(foe.global_position + Vector3.UP, Shell.new())
	check("味方には当たらない", heard.is_empty())


func _test_streak() -> void:
	await reset(Vector3(0, 0, 5.5))
	mechs.clear()
	var streaks: Node = main.streaks
	var drones: Node = main.drones
	streaks.reset()
	var game: Node = main.game
	game.phase = game.Phase.LIVE
	game.round_id = 1
	var me := Net.my_id()
	check("対戦では、3人倒すまで呼べない", "あと3人" in mechs.why_not(), mechs.why_not())
	game.felled.emit(me, 2, "head", 0)
	check("1人目では、まだ何も呼べない", streaks.count == 1 and not drones.held and not mechs.held and "あと1人" in drones.why_not() and "あと2人" in mechs.why_not())
	game.felled.emit(me, 2, "shell", 0)
	game.felled.emit(3, 2, "head", 0)
	check("味方が倒した分は数えない。2人でドローンだけが使える", streaks.count == 2 and drones.held and not mechs.held)
	game.felled.emit(2, me, "head", 0)
	check("倒れたら0に戻り、使えるようになった分は残る", streaks.count == 0 and drones.held and mechs.left == 3)
	game.felled.emit(me, me, "grenade", 0)
	check("自爆は数えない", streaks.count == 0)
	game.felled.emit(me, 2, "drone", 0)
	check("ドローンが倒した分は数えない", streaks.count == 0)
	for i in 3:
		game.felled.emit(me, 2, "head", 0)
		game.round_id += 1
	check("ラウンドをまたいで3人で呼べる", mechs.held and mechs.why_not() == "", mechs.why_not())
	drones.held = false
	game.felled.emit(me, 2, "head", 0)
	check("4人で一回り。同じ相手を2回は数えない", streaks.count == 0 and streaks.twins.held and drones.left == 2 and not drones.held)
	game.felled.emit(me, 2, "head", 0)
	game.felled.emit(me, 2, "head", 0)
	check("続けて6人目で、もう一度ドローン", drones.held)
	drones.held = false
	check("使った後は、次の周までの人数が出る", drones.left == 4 and streaks.count == 2, str(drones.left))
	game.phase = game.Phase.OVER
	mechs.press()
	check("撃ち合いの間だけ呼べる", "撃ち合い" in mechs.why_not() and player.mech == null and mechs.held)
	game.felled.emit(2, me, "head", 0)
	check("呼べるようになった分は、使うまで持ち越す", mechs.held)
	game.phase = game.Phase.LIVE
	mechs.press()
	check("呼ぶと、また一から", player.mech != null and not mechs.held)
	mechs.press()
	check("対戦では、押し直しても降りない", player.mech != null)

	# 知らせの受け取り
	_stand(Vector3(0, 0, 0))
	foe.revive()
	mechs._on_event("mech", [game.round_id + 5], 2)
	mechs._on_event("mech", ["x"], 2)
	mechs._on_event("mech", [], 2)
	mechs._on_event("mech", [game.round_id], 9)
	check("違うラウンドや壊れた知らせ、知らない人は無視する", foe.mech == null)
	mechs._on_event("mech", [game.round_id], 2)
	check("相手の知らせで、相手がメカに乗る", foe.mech != null)
	game._on_event("hit", [game.round_id, me, Mech.HEAD, 280.0, true, 0], 2)
	check("メカへの命中は、倒した印が付いていても本人に効かない", player.mech.shield == 220.0 and player.health == 200.0 and not player.dead)
	game._on_event("hit", [game.round_id, 2, Mech.BODY, 99999.0, false, 0], 2)
	check("大きすぎる値でも、シールドが壊れるだけ", foe.mech == null and foe.health == 200.0)
	game._on_event("hit", [game.round_id, me, Mech.BODY, NAN, false, 0], 2)
	check("数でない値は無視する", player.mech.shield == 220.0)
	game.phase = game.Phase.IDLE
	mechs.clear()
	main.remotes.clear()
	foe.queue_free()
	Net.roster = {}


func _test_rules() -> void:
	# 使えるのは、頭が一撃にならない、体力200以上のルールだけ
	var said := []
	mechs.told.connect(func(text: String, _kind: int) -> void: said.append(text))
	await reset(Vector3(0, 0, 5.5))
	mechs.clear()
	for row: Array in [[0, false], [100, false], [150, false], [200, true], [1000, true]]:
		Rules.use(row[0])
		said.clear()
		mechs.press()
		check("ルール%d では、練習でも%s" % [row[0], "呼べる" if row[1] else "呼べず、理由が出る"], (player.mech != null) == row[1]
				and (said.is_empty() if row[1] else said == ["このルールではメカは使えません(体力200以上のルールで使えます)"]), str(said))
		mechs.clear()
	var game: Node = main.game
	_make_foe()
	_stand(Vector3.ZERO)
	game.phase = game.Phase.LIVE
	mechs.held = true
	Rules.use(150)
	mechs.press()
	mechs._on_event("mech", [game.round_id], 2)
	check("対戦でも、使えないルールでは、数が足りていても呼べず、相手の知らせも無視する", player.mech == null and mechs.held and foe.mech == null)
	Rules.use(200)
	mechs._on_event("mech", [game.round_id], 2)
	check("体力200なら、相手の知らせで乗る", foe.mech != null)
	# 復活のあるモード: 倒れて復活しても、試合の間は数え続ける
	main.streaks.reset()
	main.streaks.count = 2
	game.felled.emit(2, Net.my_id(), "head", 0)
	player.respawn()
	for i in 3:
		game.felled.emit(Net.my_id(), 2, "head", 0)
	check("倒れて復活した後に3人で呼べる", mechs.held and mechs.why_not() == "", mechs.why_not())
	game.phase = game.Phase.IDLE
	mechs.clear()
	main.streaks.reset()
	main.remotes.clear()
	foe.queue_free()
	Net.roster = {}
	var ar: Resource = load("res://data/weapons/ar.tres")
	check("体力200でも直撃2発。頭の倍率は同じ", mechs.data.direct_damage * mechs.data.power() < 200.0 and mechs.data.direct_damage * mechs.data.power() * 2.0 >= 200.0
			and ar.final_damage(Mech.HEAD, 5.0, 1.0) == ar.chest_damage * 2.0, "%.1f" % (mechs.data.direct_damage * mechs.data.power()))
	check("ARの弾倉1つ分で、シールドを壊せる", ar.chest_damage * ar.magazine >= 500.0)
	check("キルログに、メカの榴弾の名前と絵がある", KillInfo.weapon_name(0, "shell") == "メカの榴弾" and KillInfo.icon(0, "shell") != null and KillInfo.marks(0, "shell").is_empty())


func _test_maps() -> void:
	var tight := []
	for which: String in main.Maps.playable():
		main.show_map(which)
		for side in 2:
			await reset(main.map.spawn_spot(side).origin)
			if mechs.why_not() != "":
				tight.append("%s%d %s" % [which, side, mechs.why_not()])
	check("どのマップでも、最初の位置で呼べる", tight.is_empty(), str(tight))
	main.show_map("office")
	await reset(Vector3(-15.3, 0, 3.7), -PI / 2)
	await ride()
	player.cmd.move = Vector2(0, 1)
	await seconds(3.0)
	check("乗ったまま階段を上がれる", player.global_position.y > 2.9 and player.mech != null, str(player.global_position))

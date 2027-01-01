extends "res://tests/test_movement.gd"
## ミニマップ、味方の視認、UAV、PING、「二階と窓」の2階の乗り越え。

const Maps := preload("res://scripts/map/maps.gd")
const Minimap := preload("res://scripts/ui/minimap.gd")
const RemotePlayer := preload("res://scripts/net/remote_player.gd")
const Snapshot := preload("res://scripts/net/snapshot.gd")
const Ballistics := preload("res://scripts/weapons/ballistics.gd")
const Loadout := preload("res://scripts/weapons/loadout.gd")

var main: Node
var uavs: Node
var said := []


func _ready() -> void:
	Settings.read_only = true
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	add_child(main)
	player = main.player
	c = player.config
	uavs = main.streaks.uavs
	uavs.told.connect(func(text: String, kind: int) -> void: said.append([kind, text]))
	main.close_lobby()
	await _tower()
	await _outlines()
	Settings.tough = true
	Rules.use(200)
	main.show_map("open" if Maps.LIST.has("open") else "arena")
	await ticks(4)
	await _flight()
	await _match()
	print("失敗: %d件" % failures)
	get_tree().quit(failures)


const Rules := preload("res://scripts/match/rules.gd")


func stand_at(at: Vector3, yaw: float) -> void:
	player.cmd = Player.Command.new()
	player.spawn_at(Transform3D(Basis(Vector3.UP, yaw), at))
	player.respawn()
	player.frozen = false
	await ticks(6)


func vaults(at: Vector3, yaw: float) -> bool:
	await stand_at(at, yaw)
	player.cmd.move = Vector2(0, 1)
	player.cmd.jump = true
	player.cmd.jump_held = true
	for i in 50:
		await ticks(1)
		player.cmd.jump = false
		if player.state == Player.State.VAULT:
			return true
	return false


func _tower() -> void:
	main.show_map("tower")
	await ticks(4)
	for side: int in [1, -1]:
		var way := Vector3(side, 1, side)
		var turn := 0.0 if side == 1 else PI
		check("二階と窓(%s): 橋の手すりを越えて飛び降りる" % ["西", "東"][int(side < 0)], await vaults(Vector3(-2, 2.72, 0) * way, PI + turn) and await vaults(Vector3(-2, 2.72, 0) * way, turn))
		await ticks(150)
		check("二階と窓: 降りた先は通り", player.global_position.y < 0.1, str(player.global_position))
		check("二階と窓: 階段の上の方から、手すりを越える", await vaults(Vector3(-11.6, 2.2, -0.25) * way, -PI / 2 + turn))
		await ticks(90)
		check("二階と窓: 越えた先は2階の床", absf(player.global_position.y - 2.7) < 0.1 and player.global_position.x * side > -11.0, str(player.global_position))
		check("二階と窓: 2階の床から、階段へ越える", await vaults(Vector3(-10.5, 2.72, 2.5) * way, PI / 2 + turn))
		for z: float in [-5.0, -3.8, -2.6, 2.4, 3.6, 4.8]:
			if not await vaults(Vector3(-7.2, 2.72, z) * way, -PI / 2 + turn):
				check("二階と窓: 2階の窓 z=%.1f を越える" % z, false)


func _outlines() -> void:
	var empty := []
	var high := []
	var slow := 0
	for which: String in Maps.playable():
		var map: Node3D = Maps.make(which)
		add_child(map)
		await ticks(1)
		var began := Time.get_ticks_msec()
		var floors: Array = Minimap.find_floors(map)
		for base: float in floors:
			var shapes: Array = Minimap.outline(map, base)
			if shapes.size() < 4 or not shapes.any(func(each: Array) -> bool: return each[1] == (Minimap.TALL if base == 0.0 else Minimap.GROUND)):
				empty.append("%s@%.1f" % [which, base])
			for each: Array in shapes:
				if Geometry2D.triangulate_polygon(each[0]).is_empty():
					empty.append("%s: 塗れない形" % which)
		if floors.size() > 1:
			high.append(which)
		slow = maxi(slow, Time.get_ticks_msec() - began)
		map.free()
	check("全マップで、ミニマップの壁ができる", empty.is_empty(), str(empty))
	check("2階のあるマップは、階ごとに分かれ、ないマップは1枚", not high.any(func(each: String) -> bool: return each in ["open", "lab", "twin", "small", "planks", "sand"]) and ["tower", "town", "office", "academy", "china", "brazil"].all(func(each: String) -> bool: return each in high), str(high))
	check("作るのに時間がかからない", slow < 400, "%d ms" % slow)


func _flight() -> void:
	check("PINGの初期キーはホイール押し", Settings.ACTIONS.ping[1] == [-MOUSE_BUTTON_MIDDLE] and "ping_at" in Net.RELAYED and "seen" in Net.RELAYED)
	await stand_at(Vector3(0, 0.01, 0), 0.0)
	var map: Control = main.minimap
	await get_tree().process_frame
	check("ミニマップは左上。自分が真ん中で、前が上", map.position.x < 40 and map.position.y < 40 and map.spot(player.global_position).is_equal_approx(map.size / 2) \
			and map.spot(player.global_position + Vector3(0, 0, -5)).y < map.size.y / 2 - 20)
	player.yaw = PI / 2
	await get_tree().process_frame
	await get_tree().process_frame
	check("向きを変えると、地図が回る", map.spot(player.global_position + Vector3(-5, 0, 0)).y < map.size.y / 2 - 20)
	player.yaw = 0.0

	# ---- UAV。練習ではいつでも
	uavs.press()
	check("練習では、いつでも飛ばせる", uavs.active() and uavs.mine().health == 500.0 and uavs.data.life_time == 30.0)
	var each: Node3D = uavs.mine()
	await ticks(60)
	check("着くまでは、ピンが立たない", uavs.pins.is_empty() and uavs.pin_age == INF)
	each.age = 3.0
	await ticks(3)
	var foes: Array = main.recon.foes()
	check("敵の数だけピンが立つ", not foes.is_empty() and uavs.pins.size() == foes.size(), "%d / %d" % [uavs.pins.size(), foes.size()])
	var before: Array = uavs.pins.duplicate()
	foes[0].global_position += Vector3(1.5, 0, 0)
	await ticks(60)
	check("ピンは動かない", uavs.pins == before)
	await ticks(240)
	check("ピンは3秒の間そのまま", uavs.pins == before)
	await ticks(66)
	check("3秒たつと、新しい位置に立ち直す", uavs.pins != before and uavs.pins[0].distance_to(foes[0].global_position) < 0.3)
	var lowest := INF
	var far := 0.0
	for i in 40:
		each.age = 3.0 + i * 0.6
		each._place()
		lowest = minf(lowest, each.global_position.y)
		far = maxf(far, Vector2(each.global_position.x, each.global_position.z).length())
	check("高い所を、マップの上で回る", lowest > 12.0 and far < minf(main.map.size.x, main.map.size.y) / 2, "%.1f %.1f" % [lowest, far])
	uavs.press()
	check("練習では、もう一度押すと戻る", not uavs.active())
	uavs.press()
	uavs.mine().age = 29.95
	await ticks(12)
	check("30秒で、いなくなる", not uavs.active())
	uavs.clear()

	# ---- PING
	await stand_at(Vector3(0, 0.01, 0), 0.0)
	player.pitch = -0.3
	Sfx.log.clear()
	player.ping_pressed.emit()
	var mine: Dictionary = main.pings.marks.get(Net.my_id(), {})
	var hit: Dictionary = player._ray(player.eye_position(), player.eye_position() + player.aim_basis() * Vector3.FORWARD * 90.0, 9)
	check("狙った所にPINGが立ち、音が鳴る", not mine.is_empty() and mine.at.distance_to(hit.position) < 0.2 and Sfx.log.any(func(row: Array) -> bool: return row[0] == "ping"))
	check("壁越しに見える", mine.root.get_children().all(func(part: GeometryInstance3D) -> bool: return part.no_depth_test if part is Label3D else part.mesh.material.no_depth_test))
	player.ping_pressed.emit()
	check("連打はできない", main.pings.marks[Net.my_id()].root == mine.root)
	await ticks(60)
	player.yaw = 1.0
	player.ping_pressed.emit()
	check("立て直すと、前の印は消える", main.pings.marks.size() == 1 and main.pings.marks[Net.my_id()].at != mine.at)
	await ticks(300)
	check("3秒以内は残る", main.pings.marks.size() == 1)
	await ticks(90)
	check("3秒で消える", main.pings.marks.is_empty())


func roster() -> void:
	var of := func(who: String, team: int) -> Dictionary: return {"name": who, "team": team, "away": false, "ready": true}
	Net.roster = {Net.my_id(): of.call("自分", 0), 2: of.call("相手", 1), 3: of.call("味方", 0), 4: of.call("相手2", 1)}
	main._on_roster()


func stand(id: int, at: Vector3) -> void:
	var each: RemotePlayer = main.remotes[id]
	each.playing = true
	each._out = false
	each._states.clear()
	for i in 2:
		var state := Snapshot.new()
		state.time = Net.now() + i * 0.02
		state.position = at
		state.life = each.life
		each._on_state(id, state.pack(i), state.time)
	each.set_process(false)
	each._show(each._states[0])


## 何もない所の上空に壁を1枚置き、見える人と見えない人を分ける
func _match() -> void:
	Net.set_process(false)
	main.game.set_physics_process(false)
	main.set_physics_process(false)
	roster()
	var game: Node = main.game
	game.phase = game.Phase.LIVE
	game.round_id = 1
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(4, 6, 0.3)
	wall.add_child(shape)
	add_child(wall)
	wall.global_position = Vector3(6, 62, -5)
	var ground := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new()
	slab.shape.size = Vector3(40, 1, 40)
	ground.add_child(slab)
	add_child(ground)
	ground.global_position = Vector3(0, 59.5, 0)
	await stand_at(Vector3(0, 60.01, 0), 0.0)
	stand(2, Vector3(0, 60, -9))
	stand(4, Vector3(10, 60, -8.5))
	stand(3, Vector3(3, 60, 6))
	await ticks(30)
	var a: Node = main.remotes[2]
	var b: Node = main.remotes[4]
	check("見えている敵だけが、ミニマップに出る", a in main.recon.seen() and not b in main.recon.seen(), str(main.recon.seen()))
	main.recon._on_event("seen", [1, PackedInt32Array([4, 3, 77])], 3)
	check("味方に見えている敵も出る", main.recon.seen().size() == 2 and b in main.recon.seen())
	await ticks(90)
	check("誰にも見えなくなると、消える", a in main.recon.seen() and not b in main.recon.seen())
	for bad: Array in [[[1, PackedInt32Array([4])], 2], [[7, PackedInt32Array([4])], 3], [[1, [4]], 3], [[1], 3], [["x", 3], 3]]:
		main.recon._on_event("seen", bad[0], bad[1])
	check("敵からの知らせや、壊れた知らせは使わない", not b in main.recon.seen())

	# ---- PINGの知らせ
	main.pings.clear()
	for bad: Array in [[[1, Vector3.ONE], 2], [[9, Vector3.ONE], 3], [[1, Vector3(NAN, 0, 0)], 3], [[1, 5], 3], [[], 3]]:
		main.pings._on_event("ping_at", bad[0], bad[1])
	check("敵のPINGと壊れた知らせは出ない", main.pings.marks.is_empty())
	main.pings._on_event("ping_at", [1, Vector3(3, 61, -4)], 3)
	check("味方のPINGが出る", main.pings.marks.has(3) and main.pings.marks[3].at == Vector3(3, 61, -4))
	main.pings.clear()

	# ---- UAV
	main.streaks.reset()
	said.clear()
	uavs.press()
	check("対戦では、4人倒すまで使えない", not uavs.active() and "あと4人" in said[-1][1], str(said))
	for i in 3:
		game.felled.emit(Net.my_id(), 2, "head", 0)
	check("3人ではまだ使えない", not uavs.held)
	game.felled.emit(Net.my_id(), 2, "head", 0)
	check("4人続けて倒すと使える", uavs.held)
	uavs.press()
	check("使うと飛び、使った分は消える", uavs.active() and not uavs.held)
	uavs.mine().age = 3.0
	await ticks(3)
	check("壁の向こうの敵にも、ピンが立つ", uavs.pins.size() == 2, str(uavs.pins))
	check("自分のUAVは撃てない", not uavs.mine().reachable())
	uavs._on_event("uav_hit", [1, Net.my_id(), 1, 200.0], 3)
	check("味方の弾では減らない", uavs.mine().health == 500.0)
	uavs._on_event("uav_hit", [1, Net.my_id(), uavs.mine().serial, 499.0], 2)
	check("499では落ちない", uavs.active())
	said.clear()
	uavs._on_event("uav_hit", [1, Net.my_id(), uavs.mine().serial, 1.0], 2)
	check("500削られると落ちる", not uavs.active() and "撃ち落とされた" in said[-1][1], str(said))
	uavs.clear()

	said.clear()
	uavs._on_event("uav", [1, 1], 2)
	check("敵のUAVは知らせが出る", uavs.flying.has(2) and uavs.flying[2].enemy and said == [[-1, "敵のUAVが上空を旋回中"]], str(said))
	uavs.flying[2].age = 3.0
	await ticks(3)
	check("敵のUAVでは、自分の地図にピンは立たない", uavs.pins.is_empty())
	var each: Node3D = uavs.flying[2]
	var gun: Resource = Loadout.PRIMARY[0]
	var eye: Vector3 = player.eye_position()
	var aim: Vector3 = (each.global_position - eye).normalized()
	eye = each.global_position - aim * 20.0  # 地面の箱より上から撃つ
	var shot: Dictionary = Ballistics.trace(player.get_world_3d().direct_space_state, [each], eye, aim, gun)
	check("銃で当たり、胸と同じダメージ", shot.get("target") == each and shot.part == "uav_body" and shot.damage > 5.0 and shot.damage <= gun.chest_damage, str(shot.get("damage")))
	var wide: Dictionary = Ballistics.trace(player.get_world_3d().direct_space_state, [each], eye + aim.cross(Vector3.UP).normalized() * 6.0, aim, gun)
	check("外れた弾は当たらない", not wide.has("target"))
	var shots := 0
	while uavs.flying.has(2) and shots < 200:
		shots += 1
		each.take_hit({"damage": shot.damage, "part": "uav_body"})
	check("撃ち続けると落とせる", not uavs.flying.has(2) and shots == ceili(500.0 / shot.damage) and "撃ち落とした" in said[-1][1], "%d発" % shots)
	uavs._on_event("uav_at", [1, 1, 5.0, 300.0], 2)
	check("落ちた機体は、遅れた知らせで戻らない", not uavs.flying.has(2))
	uavs._on_event("uav_at", [1, 2, 12.0, 300.0], 2)
	check("途中から見ても、位置と耐久が合う", uavs.flying.has(2) and absf(uavs.flying[2].age - 12.0) < 0.1 and uavs.flying[2].health == 300.0)
	for bad: Array in [[1, 3, NAN, 5.0], [1, 3], [1, "a", 1.0, 2.0], [2, 3, 1.0, 1.0]]:
		uavs._on_event("uav_at", bad, 4)
	check("壊れた知らせは使わない", not uavs.flying.has(4))
	uavs._on_event("uav_end", [1, 2], 2)
	check("時間切れの知らせで、いなくなる", not uavs.flying.has(2))
	uavs._on_event("uav", [1, 1], 3)
	uavs.flying[3].age = 3.0
	await ticks(3)
	check("味方のUAVでも、自分の地図にピンが立つ", uavs.pins.size() == 2)
	main.grenades.clear()
	check("ラウンドが変わると、全部消える", uavs.flying.is_empty() and uavs.pins.is_empty() and main.pings.marks.is_empty() and main.recon._seen.is_empty())

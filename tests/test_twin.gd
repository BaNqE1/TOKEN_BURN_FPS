extends "res://tests/test_movement.gd"
## キルストリークの2丁SMG、キルストリークを選ぶサークル、倒れた所に残るドクロの印。

const RemotePlayer := preload("res://scripts/net/remote_player.gd")
const Rules := preload("res://scripts/match/rules.gd")
const Modes := preload("res://scripts/match/modes.gd")
const Models := preload("res://scripts/weapons/gun_models.gd")
const Loadout := preload("res://scripts/weapons/loadout.gd")
const Snapshot := preload("res://scripts/net/snapshot.gd")
const KillInfo := preload("res://scripts/match/kill_info.gd")

var main: Node
var twins: Node
var wheel: Control
var shots := 0
var said := []


func _ready() -> void:
	Settings.read_only = true
	Settings.map = "open"
	Settings.shuffle = false
	Settings.tough = true
	Settings.health = 200
	Settings.primary = 0
	Settings.sidearm = 0
	Settings._held = true
	Settings.quiet = true  # マウスを捕まえずに、操作できる扱いにする
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	add_child(main)
	player = main.player
	c = player.config
	twins = main.streaks.twins
	wheel = main.streaks.wheel
	main.close_lobby()
	main.choose_map("range")
	Settings._held = true
	player.weapon.fired.connect(func(_s: Dictionary) -> void: shots += 1)
	twins.told.connect(func(text: String, kind: int) -> void: said.append([kind, text]))
	await _run()
	Rules.use(0)
	print("失敗: %d件" % failures)
	get_tree().quit(1 if failures else 0)


func _run() -> void:
	await _test_gun()
	await _test_lend()
	await _test_wheel()
	Net.set_process(false)  # 相手のいない名簿なので、送る側と、決着を決める側は止めておく
	main.game.set_physics_process(false)
	main.set_physics_process(false)
	await _test_match()
	await _test_skulls()
	_test_settings()


## その場所で、2丁SMGを構え終わった状態にする
func grab(at := Vector3(0, 0, 6.5), yaw := 0.0) -> void:
	await reset(at, yaw)
	twins.press()
	await seconds(0.6)


func _test_gun() -> void:
	await grab()
	var gun: Node = player.weapon
	var view: Node = player._view_model
	view._hold(Models.TOKI)  # テストでは画面の銃が自動では替わらない
	check("2丁SMGは24ダメージ、60発、体力200の胴に9発", gun.data.model == Models.TOKI and gun.ammo == 60 and gun.data.chest_damage == 24.0 and ceili(200.0 / gun.data.final_damage("chest", 5.0, 1.0) - 0.0001) == 9)
	check("相手にも2丁SMGと伝わる", Snapshot.unpack(player.snapshot().pack(1)).kind == Models.TOKI)
	await seconds(0.6)
	var hip: float = gun.spread(player)
	player.cmd.ads = true
	await seconds(0.4)
	var aimed: float = gun.spread(player)
	check("狙うと散りが半分に狭まるが、0にはならない", player.ads == 1.0 and is_equal_approx(aimed, hip * 0.5), "%.2f度 → %.2f度" % [hip, aimed])
	check("狙っても拡大しない", gun.data.ads_zoom == 1.0 and not gun.data.scope)
	var sides: Array[float] = []
	var spy := func(_s: Dictionary) -> void: sides.append(signf(view.model.muzzle.x))
	gun.fired.connect(spy)
	player.cmd.fire = true
	await seconds(1.0)
	player.cmd.fire = false
	gun.fired.disconnect(spy)
	var turns := range(1, sides.size()).all(func(i: int) -> bool: return sides[i] != 0.0 and sides[i] == -sides[i - 1])
	check("1秒に18発前後、左右交互に撃つ", sides.size() in [18, 19] and turns, "%d発" % sides.size())
	check("撃ち続けると少し広がる", gun.spread(player) > aimed)
	player.cmd.ads = false
	player.cmd.reload = true
	await ticks(1)
	player.cmd.reload = false
	await seconds(1.85)
	view.model.animate(0.01, 0.3)
	var fell: bool = view.model.mags.all(func(m: Node3D) -> bool: return m.position.y < -0.1)
	view.model.animate(0.01, -1.0)
	check("リロードで弾倉が落ち、60発と弾倉が戻る", fell and gun.ammo == 60 and view.model.mags.all(func(m: Node3D) -> bool: return m.visible and m.position == Vector3.ZERO))

	# 走りながら撃つ。前、横、斜め前は走れて、後ろは走れない
	var pace: float = player.config.sprint_speed * gun.data.move_scale
	for row: Array in [["前", Vector2(0, 1), true], ["右", Vector2(1, 0), true], ["左", Vector2(-1, 0), true], ["斜め前", Vector2(-0.7, 0.7), true], ["後ろ", Vector2(0, -1), false], ["斜め後ろ", Vector2(0.7, -0.7), false]]:
		await grab(Vector3(-11, 0, 6.5), atan2(-row[1].y, row[1].x))  # どの向きでも、東の空いた道へ進む
		player.cmd.move = row[1]
		player.cmd.sprint = true
		player.cmd.fire = true
		shots = 0
		await seconds(0.5)
		check("2丁SMGで%sへ走り撃ち" % row[0], player.sprinting == row[2] and shots >= 8 and (absf(player.horizontal_speed() - pace) < 0.1) == row[2],
				"%.1f m/s、%d発、散り%.2f度" % [player.horizontal_speed(), shots, gun.spread(player)])
		var most := 4.4 if row[2] else 3.3
		check("動きながらの散りは%.1f度まで(%s)" % [most, row[0]], gun.spread(player) <= most + 0.01 and (gun.spread(player) > 3.5) == row[2], "%.2f度" % gun.spread(player))
	player.cmd = player.Command.new()


## 借りている間の、ほかの装備との兼ね合い
func _test_lend() -> void:
	var gun: Node = player.weapon
	await reset(Vector3(0, 0, 6.5))
	gun.ammo = 11
	player.cmd.slot = 1
	await ticks(1)
	player.cmd.slot = -1
	twins.press()
	check("サブを持っていても、すぐ2丁SMGに替わる", gun.data == Loadout.TWIN and gun.slot == 0 and gun.ammo == 60 and twins.active())
	gun.ammo = 5
	player.choose(1, 1, true)
	check("途中で装備を選び直しても、2丁SMGのまま", gun.data == Loadout.TWIN and gun.ammo == 5 and gun.slots[1] == Loadout.SIDEARM[1])
	player.choose(0, 0, true)
	twins.press()
	check("練習中にもう一度押すと、元の銃が元の残弾で戻る", gun.data == Loadout.PRIMARY[0] and gun.ammo == 11 and not twins.active())
	twins.press()
	check("また手にすると、弾はいっぱい", gun.ammo == 60)
	player.respawn()
	check("次のラウンドや復活では、選んだ銃に戻る", gun.data == Loadout.PRIMARY[0] and player.lent == null)
	player.choose(2, 0, true)
	check("盾を構えている", player.guard >= 0.0)
	twins.press()
	check("盾の人が使うと、盾を下ろす", player.guard < 0.0 and gun.data == Loadout.TWIN)
	twins.press()
	check("戻すと、盾をまた構える", player.guard >= 0.0 and gun.data.shield)
	player.choose(0, 0, true)
	await seconds(0.5)
	main.mechs.press()
	said.clear()
	twins.press()
	check("メカに乗っている間は使えない", player.mech != null and player.lent == null and "降りて" in said[-1][1], str(said))
	main.mechs.press()
	twins.press()
	main.mechs.press()
	main.mechs.press()
	check("2丁SMGのままメカに乗り降りできる", player.mech == null and gun.data == Loadout.TWIN)
	main.grenades.clear()
	check("マップやラウンドが変わると戻る", player.lent == null and gun.data == Loadout.PRIMARY[0])
	check("選べる主武器には、もうない", not Loadout.TWIN in Loadout.PRIMARY and Loadout.PRIMARY.size() == 12)
	check("キルログに、名前と絵がある", KillInfo.weapon_name(Models.TOKI, "chest") == "2丁SMG" and KillInfo.icon(Models.TOKI, "chest") != null)


func key(down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_X
	event.pressed = down
	player._unhandled_input(event)


func mouse(by: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.screen_relative = by
	player._unhandled_input(event)


func click(button: int) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button as MouseButton
	event.pressed = true
	player._unhandled_input(event)


## キーとマウスの入力から、サークルで選んで使うまで
func _test_wheel() -> void:
	await reset(Vector3(0, 0, 5.5))
	player.local_input = true
	key(true)
	check("X でサークルが開く", wheel.visible and player.picking and wheel.chosen() == -1)
	var yaw: float = player.yaw
	mouse(Vector2(-80, 50))
	check("左下は2丁SMG。開いている間、視点は動かない", wheel.chosen() == 2 and player.yaw == yaw)
	mouse(Vector2(200, 0))
	check("右へ動かすと、メカに変わる", wheel.chosen() == 1)
	mouse(Vector2(-60, -200))
	check("上はドローン", wheel.chosen() == 0)
	mouse(Vector2(-90, 190))
	await seconds(0.3)
	key(false)
	check("離すと、選んだものを使う", not wheel.visible and not player.picking and player.lent == Loadout.TWIN and player.mech == null)
	mouse(Vector2(50, 0))
	check("閉じると、視点がまた動く", player.yaw != yaw)
	player.lend(null)
	key(true)
	await seconds(0.3)
	key(false)
	check("何も選ばずに離すと、閉じるだけ", not wheel.visible and player.lent == null and player.mech == null)
	key(true)
	key(false)
	check("短く押すと、開いたまま", wheel.visible)
	mouse(Vector2(-80, 50))
	click(MOUSE_BUTTON_RIGHT)
	check("右クリックで、使わずに閉じる", not wheel.visible and player.lent == null)
	key(true)
	key(false)
	mouse(Vector2(-80, 50))
	click(MOUSE_BUTTON_LEFT)
	check("左クリックで使う", not wheel.visible and player.lent == Loadout.TWIN)
	player.lend(null)
	key(true)
	key(false)
	key(true)
	check("もう一度キーで閉じる", not wheel.visible and player.lent == null)
	key(false)
	# 射撃キーを押したまま
	shots = 0
	key(true)
	Input.action_press("fire")
	await seconds(0.3)
	check("開いている間は撃たない", shots == 0)
	key(false)
	await seconds(0.3)
	check("閉じても、指を離すまで撃たない", shots == 0 and not wheel.visible)
	Input.action_release("fire")
	await seconds(0.05)
	Input.action_press("fire")
	await seconds(0.2)
	Input.action_release("fire")
	check("押し直すと撃てる", shots > 0)
	key(true)
	player.hurt(900.0, true, Vector3.ZERO)
	await ticks(3)
	check("倒れると閉じる", not wheel.visible and not player.picking)
	key(false)
	key(true)
	check("倒れている間は開かない", not wheel.visible)
	key(false)
	player.respawn()
	player.frozen = false
	key(true)
	Settings._held = false
	await ticks(3)
	check("メニューを開くと閉じる", not wheel.visible and not player.picking)
	Settings._held = true
	Rules.use(0)
	key(true)
	check("使えないルールでは開かず、理由が出る", not wheel.visible and main.streaks.get_parent().get_node("HUD") != null)
	key(false)
	Rules.use(200)
	player.local_input = false
	check("キーの一覧にあり、初期は X", Settings.ACTIONS.streak[1] == [KEY_X] and not Settings.ACTIONS.has("mech") and not Settings.ACTIONS.has("drone"))


func roster() -> void:
	var of := func(who: String, team: int) -> Dictionary: return {"name": who, "team": team, "away": false, "ready": true}
	Net.roster = {Net.my_id(): of.call("自分", 0), 2: of.call("相手", 1), 3: of.call("味方", 0)}
	main._on_roster()


func stand(id: int, at: Vector3, time: float) -> void:
	var each: RemotePlayer = main.remotes[id]
	each.playing = true
	each._out = false
	each._states.clear()
	for i in 2:
		var state := Snapshot.new()
		state.time = time + i * 0.02
		state.position = at
		state.life = each.life
		each._on_state(id, state.pack(i), time + i * 0.02)


func _test_match() -> void:
	await reset(Vector3(0, 0, 5.5))
	roster()
	var game: Node = main.game
	var me := Net.my_id()
	main.streaks.reset()
	game.phase = game.Phase.LIVE
	game.round_id = 1
	twins.press()
	check("対戦では、4人倒すまで使えない", player.lent == null and "あと4人" in said[-1][1], str(said[-1]))
	for i in 4:
		check("%d人目では、まだ" % i, not twins.held) if i > 0 else null
		game.felled.emit(me, 2, "head", 0)
	check("4人続けて倒すと使える", twins.held and main.streaks.count == 0 and twins.left == 4)
	twins.press()
	check("使うと、使った分は消える", player.lent == Loadout.TWIN and not twins.held)
	twins.press()
	check("対戦では、押し直しても手放さない", player.lent == Loadout.TWIN)
	game.felled.emit(me, 2, "head", Models.TOKI)
	check("2丁SMGで倒した分も、次の数に入る", main.streaks.count == 1)
	player.hurt(900.0, true, Vector3.ZERO)
	check("倒れると終わる", not twins.active())
	player.respawn()
	check("復活では、選んだ銃", player.weapon.data == Loadout.PRIMARY[0])
	said.clear()
	stand(2, Vector3(3, 0, 0), Net.now())
	twins._on_event("twin", [1], 2)
	twins._on_event("twin", [1], 9)
	twins._on_event("twin", [1, 5], 2)
	twins._on_event("twin", [7], 2)
	check("相手が使うと知らせが出る。壊れた知らせは無視する", said == [[-1, "敵がトキの2丁SMGを手にした"]], str(said))
	check("知らせの名前が、中継の一覧にある", main.streaks.list.all(func(each: Node) -> bool: return each.info.action in Net.RELAYED))
	check("どのキルストリークにも、サークルに出す絵がある", main.streaks.list.all(func(each: Node) -> bool: return wheel._icons[each] != null))


## 調べるときのための、印の一覧
func marks() -> String:
	return str(main.skulls.get_children().map(func(m: Node3D) -> Array: return [m.global_position, m.visible])) + " 体 %s" % main.remotes[2].global_position


func _test_skulls() -> void:
	var skulls: Node = main.skulls
	var game: Node = main.game
	skulls.clear()
	var foe: RemotePlayer = main.remotes[2]
	var friend: RemotePlayer = main.remotes[3]
	foe.revive()
	friend.revive()
	var t := Net.now() + 1.0
	stand(2, Vector3(3, 0, 1), t)
	stand(3, Vector3(-3, 1.2, 1), t)  # 宙にいるうちに倒れる
	await seconds(0.3)
	check("生きている間は、印がない", skulls.get_child_count() == 0 and foe._figure.visible and friend.tag.transparency == 0.0)
	foe.hurt(900.0)
	await seconds(0.2)
	check("倒れてすぐは、まだ体が見える", foe.visible and foe._figure.visible and skulls.get_child_count() == 0)
	await seconds(0.6)
	check("体と銃が消えて、倒れた所に印が1つ残る", not foe._figure.visible and not foe.gun.visible and skulls.get_child_count() == 1
			and skulls.get_child(0).global_position.distance_to(Vector3(3, 0, 1)) < 0.05 and not skulls.get_child(0).get_meta("friend"), marks())
	check("敵の印は、壁越しには見えず、名前も出ない", not skulls.get_child(0).get_child(0).no_depth_test and skulls.get_child(0).get_child_count() == 2)
	friend.hurt(900.0)
	await seconds(0.8)
	var mark: Node3D = skulls.get_child(1)
	check("宙で倒れても、印は床に落ちる", absf(mark.global_position.y) < 0.02, str(mark.global_position))
	check("味方の印は名前付きで、壁越しにも見える。頭の上の名前は消える", mark.get_child(0).no_depth_test and mark.get_child(2).text == "味方" and friend.tag.transparency == 1.0)
	check("印には当たり判定がない", mark.find_children("*", "CollisionObject3D", true, false).is_empty())
	player.hurt(900.0, true, Vector3.ZERO)
	player._camera.global_position = player.global_position + Vector3.UP * 0.3  # 操作していない体では、カメラが付いてこない
	await seconds(0.8)
	check("自分の印は、自分の目の前では隠れる", skulls.get_child_count() == 3 and not skulls.get_child(2).visible and mark.visible, marks())
	await seconds(1.0)
	check("同じ人の印は増えない", skulls.get_child_count() == 3)
	await seconds(skulls.STAY)
	check("1本勝負では、ラウンドの間ずっと残る", skulls.get_child_count() == 3)
	main.grenades.clear()
	check("次のラウンドで消える", skulls.get_child_count() == 0)
	for each: RemotePlayer in [foe, friend]:
		each.revive()
	player.respawn()
	await seconds(0.1)
	check("次のラウンドでは、体も元に戻る", foe._figure.visible and foe.gun.visible and is_equal_approx(foe.global_basis.get_scale().y, 1.0))
	Modes.use(Modes.DEATHMATCH, 0)
	skulls.clear()
	skulls.drop(Vector3(2, 0, 0), false, "相手")
	await seconds(skulls.STAY - 0.5)
	check("復活のあるモードでは、しばらく残って薄くなる", skulls.get_child_count() == 1 and skulls.get_child(0).get_child(0).transparency > 0.3)
	await seconds(0.7)
	check("12秒で消える", skulls.get_child_count() == 0)
	Modes.use(Modes.ROUNDS, 0)
	check("頭の上の名前は、前の3分の2より小さい", friend.tag.pixel_size <= 0.0011 * 0.67)
	game.phase = game.Phase.IDLE
	player.respawn()
	main.remotes.clear()
	foe.queue_free()
	friend.queue_free()
	Net.roster = {}


func _test_settings() -> void:
	check("前の番号から、同じ武器へ移る。2丁SMGはSMGになる", range(13).map(func(i: int) -> int: return Settings.without_twin(i)) == [0, 1, 2, 3, 4, 5, 6, 5, 7, 8, 9, 10, 11])
	Settings._take_streak_key([KEY_J, 0])
	check("メカのキーを変えていた人は、そのキーでサークルが開く", Settings.binds.streak == [KEY_J, 0])
	Settings.reset_binds()
	Settings._take_streak_key([0, 0])
	check("メカのキーが空なら、初期の X", Settings.binds.streak == [KEY_X, 0])
	Settings.bind_only("use", 0, KEY_X)
	Settings._take_streak_key(null)
	check("X をほかで使っていたら、奪わない", Settings.binds.streak == [0, 0] and Settings.binds.use[0] == KEY_X)
	Settings.reset_binds()

extends "res://tests/test_maps.gd"
## コンクエストとチームデスマッチ。確保の速さ、点、勝ち、復活、無敵、命ごとの数え方、マップの地点と復活場所。
## 通信はせず、ホストとして名簿と相手の人形だけを作る。

const Modes := preload("res://scripts/match/modes.gd")
const FlagSite := preload("res://scripts/match/flag_site.gd")
const RemotePlayer := preload("res://scripts/net/remote_player.gd")
const Rules := preload("res://scripts/match/rules.gd")
const Snapshot := preload("res://scripts/net/snapshot.gd")

var main: Node
var game: Node


## 送る相手がいないので、送ったふりをする
class Quiet extends MultiplayerAPIExtension:
	var alone := OfflineMultiplayerPeer.new()
	func _get_multiplayer_peer() -> MultiplayerPeer:
		return alone
	func _get_unique_id() -> int:
		return 1
	func _rpc(_peer: int, _object: Object, _method: StringName, _args: Array) -> Error:
		return OK


func _ready() -> void:
	get_tree().set_multiplayer(Quiet.new())
	Settings.read_only = true
	Settings.map = "open"
	Settings.shuffle = false
	Settings.tough = false
	Settings.handicap = 0
	Settings.primary = 0
	Settings.sidearm = 0
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	add_child(main)
	player = main.player
	c = player.config
	game = main.game
	_test_speed()
	_test_choice()
	await _test_practice()
	await _test_lives()
	await _test_conquest()
	await _test_mechs()
	await _test_real_maps()
	_test_messages()
	await _test_sites()
	Rules.use(0)
	Modes.use(0)
	print("失敗: %d件" % failures)
	get_tree().quit(1 if failures else 0)


## 何秒で持ち主が変わるか
func takes(site: FlagSite, a: int, b: int, most := 30.0) -> float:
	var time := 0.0
	while time < most:
		time += TICK
		if site.step(TICK, a, b):
			return time
	return INF


func _test_speed() -> void:
	for each: Array in [[1, 0, 1.0], [2, 0, 1.3], [3, 0, 1.6], [4, 0, 1.9], [3, 1, 1.3], [2, 1, 1.0], [4, 3, 1.0], [1, 3, 1.3]]:
		var site := FlagSite.new()
		add_child(site)
		var time := takes(site, each[0], each[1])
		check("%d対%d は %.1f倍 = %.2f秒で確保" % [each[0], each[1], each[2], 7.0 / each[2]], absf(time - 7.0 / each[2]) < 0.03 and site.owner_team == int(each[1] > each[0]), "%.3f" % time)
		site.free()
	var site := FlagSite.new()
	check("1対1と2対2は、いつまでも止まる", takes(site, 1, 1, 10.0) == INF and takes(site, 2, 2, 10.0) == INF and site.part == 0.0 and site.stopped())
	takes(site, 1, 0, 3.5)
	near("3.5秒で半分", site.part, 0.5, 0.01)
	takes(site, 1, 1, 2.0)
	near("相手が入っても、ゲージは減らずに止まる", site.part, 0.5, 0.01)
	takes(site, 0, 0, 3.5)
	near("誰もいないと、14秒かけて戻る速さ", site.part, 0.25, 0.01)
	takes(site, 1, 0, 1.75)
	near("相手の途中のゲージを消してから進む(3.5+7秒)", takes(site, 0, 1), 10.5, 0.1)
	check("取ったのは相手", site.owner_team == 1)
	takes(site, 1, 0, 6.9)
	check("奪い終わるまでは、相手の物のまま", site.owner_team == 1)
	takes(site, 1, 0, 0.2)
	check("7秒で、そのまま自分の物になる", site.owner_team == 0)
	takes(site, 0, 1, 3.5)
	takes(site, 1, 0, 3.6)
	check("持ち主が戻ると、相手のゲージを消して終わる", site.owner_team == 0 and site.part == 0.0)
	Rules.balance(2, 1, 2)
	near("人数差のハンデで、少ない側は半分の時間", takes(site, 0, 1) + takes(site, 1, 0), 10.5, 0.05)
	Rules.balance(0, 1, 1)
	site.half = 3.0
	add_child(site)
	site.position = Vector3(5, 3, 2)
	check("高さも見る", site.contains(Vector3(7.9, 3.01, 2)) and not site.contains(Vector3(5, 0, 2)) and not site.contains(Vector3(5, 5.7, 2)) and not site.contains(Vector3(8.1, 3, 2)))
	site.free()


func _test_choice() -> void:
	main.choose_mode(Modes.CONQUEST)
	check("コンクエストを選ぶと、使えるマップに移る", Modes.current == Modes.CONQUEST and main.map_name in Modes.maps(Modes.CONQUEST) and game.conquest.sites.size() == 2, main.map_name)
	main.choose_pool(["open"])
	check("使えないマップは選べない", not "open" in main.my_pool())
	main.choose_map("office")
	main.choose_mode(Modes.DEATHMATCH)
	check("チームデスマッチに変えると、マップも移る", Modes.current == Modes.DEATHMATCH and main.map_name in Modes.maps(Modes.DEATHMATCH) and game.conquest.sites.is_empty())
	main.choose_mode(Modes.CONQUEST)
	check("モードごとに、前のマップを覚えている", main.my_pool() == ["office"] and main.map_name == "office")
	main.choose_pool(["open", "town", "office"])
	check("モードで使えるものだけが残る", main.my_pool() == Maps.clean(["town", "office"]))
	main.choose_pool(["town"])
	main.choose_mode(Modes.ROUNDS)
	check("殲滅・制圧に戻すと、前のマップのまま", main.map_name == "open" and main.my_pool() == ["open"])
	check("知らないモードは選べない", not Modes.valid(3) and not Modes.valid(-1))
	var goals := [[1, 1], [2, 1], [1, 2], [2, 2], [3, 1], [3, 2], [3, 3], [4, 3], [4, 4]].map(func(n: Array) -> int: return Modes.kills_for(n[0], n[1]))
	check("目標のキル数は人数で決まる", goals == [10, 30, 30, 30, 40, 40, 40, 50, 50], str(goals))
	check("まだないマップは、モードの一覧に入らない", (Modes.maps(1) + Modes.maps(2)).all(func(k: String) -> bool: return Maps.LIST.has(k)))


func _test_practice() -> void:
	Settings.mode_pools = {}
	for pair: Array in [[Modes.CONQUEST, "brazil"], [Modes.DEATHMATCH, "park"]]:
		main.choose_mode(pair[0])
		check("%sの初めのマップは%s" % [Modes.NAMES[pair[0]], pair[1]], main.my_pool() == [pair[1]], str(main.my_pool()))
	main.choose_mode(Modes.CONQUEST)
	main.close_lobby()
	Settings.quiet = true
	Settings._held = true
	game.config.flag_goal = 3
	game.config.flag_time = 1.0
	player.global_position = main.map.flags[0] + Vector3.UP * 0.02
	await seconds(1.5)
	check("1人の練習でも確保できる", game.conquest.sites[0].owner_team == 0)
	await seconds(3.0)
	check("点が入り、目標で終わる", game.conquest.practice[0] == 3, str(game.conquest.practice))
	await seconds(2.5)
	check("少し待って、やり直し", game.conquest.practice == [0, 0] and game.conquest.sites[0].owner_team == -1)
	game.config.flag_time = 7.0
	game.config.flag_goal = 50
	Settings._held = false


## 1=自分(A) 2=敵(B) 3=味方(A) 4=敵(B)
func _match(mode: int, which: String) -> void:
	main.choose_mode(mode)
	main.choose_map(which)
	Settings.mode_pools[Modes.KEYS[mode]] = [which]
	Net.set_process(false)
	Net.is_host = true
	Net.roster = {}
	for id in range(1, 5):
		Net.roster[id] = {"name": "人%d" % id, "team": (id + 1) % 2, "ready": false, "away": false}
		if id > 1:
			var each := RemotePlayer.new()
			each.id = id
			each.can_hit = game.hittable_enemy
			each.on_hit = game.report_hit
			main.add_child(each)
			main.remotes[id] = each
	game.begin()
	_live()
	await ticks(2)


func _live() -> void:
	game._start_round(0.0)
	game.go_live()


func _leave() -> void:
	game.stop()
	for id: int in main.remotes:
		main.remotes[id].queue_free()
	main.remotes.clear()
	Net.roster = {}


## 人形を置く。位置の知らせが届いたことにする
func place(id: int, at: Vector3) -> void:
	var body: RemotePlayer = main.remotes[id]
	var state := Snapshot.new()
	state.time = Net.now()
	state.position = at
	state.life = body.life
	body._states.clear()
	body._on_state(id, state.pack(0), Net.now())
	body._show(state)


func _test_lives() -> void:
	game.config.kills_team = 4
	await _match(Modes.DEATHMATCH, "town")
	var foe: RemotePlayer = main.remotes[2]
	check("試合の初めは、全員が1つめの命。時間は10分。目標は人数から決まる", Modes.goal() == 4 and player.life == 1 and foe.life == 1 and game.time_left > 590.0)
	place(2, Vector3(6, 0, 10))
	check("位置が届くと見える", foe.visible and foe.reachable())
	foe.take_hit({"part": "chest", "damage": 30.0})
	game._on_event("hit", [1, 2, "chest", 30.0, false, 0, 1], 3)
	near("2人分のダメージ", foe.health, 40.0, 0.01)
	foe.take_hit({"part": "head", "damage": 200.0})
	check("倒すと1点。アシストも付く", foe.dead and game.score == [1, 0] and game.stats.of(1) == [1, 0, 0, 70] and game.stats.of(3)[2] == 1)
	await seconds(2.9)
	check("3秒たつまでは倒れたまま。戦いは続く", foe.dead and game.phase == game.Phase.LIVE)
	await seconds(0.2)
	check("3秒で復活。体力は満タンで、命の番号が進む", not foe.dead and foe.health == 100.0 and foe.life == 2 and not foe.visible)
	game._on_event("hit", [1, 2, "head", 200.0, true, 0, 1], 3)
	check("前の命に当たった弾は、効かない", foe.health == 100.0 and not foe.dead and game.score == [1, 0])
	var old := Snapshot.new()
	old.time = Net.now() + 1.0
	old.life = 1
	foe._on_state(2, old.pack(0), Net.now())
	check("倒れる前の位置の知らせでは現れない", foe._states.is_empty())
	place(2, Vector3(6, 0, 10))
	check("復活した直後は光に包まれ、弾が当たらない", foe.visible and not foe.reachable() and foe._bubble.visible and foe.raycast(Vector3(6, 1, 5), Vector3.BACK).is_empty())
	game.lives.receive("exposed", [1, 1], 2)
	check("前の命の「撃った」では切れない", foe.protect > 0.0)
	game.lives.receive("exposed", [1, 2], 2)
	check("撃つと、そこで切れる", foe.protect == 0.0 and foe.reachable())
	foe.take_hit({"part": "chest", "damage": 10.0})
	foe.take_hit({"part": "head", "damage": 200.0})
	check("同じ人の2回目も数え、アシストは数え直す", game.score == [2, 0] and game.stats.of(1)[0] == 2 and game.stats.of(2)[1] == 2 and game.stats.of(3)[2] == 1)

	# 自分
	game._on_event("hit", [1, 1, "chest", 60.0, false, 0, 1], 4)
	near("撃たれた", player.health, 40.0, 0.01)
	player.weapon.ammo = 3
	player.grenades = 0
	game.report_self(200.0, true, Vector3.ZERO)
	check("自爆は、デスだけで点は動かない", player.dead and game.score == [2, 0] and game.stats.of(1)[1] == 1 and game.stats.of(4)[2] == 1)
	near("自分の残り秒数", game.lives.left, 3.0, 0.05)
	await seconds(3.1)
	check("満タンで復活し、動ける", not player.dead and not player.frozen and player.health == 100.0 and player.life == 2
			and player.weapon.ammo == player.weapon.data.magazine and player.grenades == player.grenade.per_round)
	check("場所は respawns から", main.map.respawns.any(func(t: Transform3D) -> bool: return t.origin.distance_to(player.global_position) < 0.3))
	game.report_self(50.0, false, Vector3.ZERO)
	check("無敵の間は、自分の爆風も受けない", player.protect > 1.0 and player.health == 100.0)
	player.cmd.fire = true
	player.cmd.fire_pressed = true
	await seconds(0.4)
	player.cmd.fire = false
	player.cmd.fire_pressed = false
	check("撃つと無敵が切れる", player.protect == 0.0)
	player.protect = 0.5
	await seconds(0.55)
	check("撃たなくても、時間で切れる", player.protect == 0.0)

	# 場所の選び方
	place(2, Vector3(20, 0, -4))
	place(4, Vector3(14, 0, 13.5))
	place(3, main.map.respawns[3].origin)
	var bad := [0, 0, 0]
	for i in 40:
		var spot: Transform3D = game.lives.choose_spot(0)
		for enemy: Vector3 in main.places(1):
			bad[0] += int(game.lives.sees(enemy, spot.origin))
			bad[1] += int(enemy.distance_to(spot.origin) < 12.0)
		bad[2] += int(spot.origin.distance_to(main.remotes[3].global_position) < 2.0)
	check("敵から見えず、遠く、味方と重ならない所を選ぶ", bad == [0, 0, 0] and main.places(1).size() == 2, str(bad))
	var keep: Array[Transform3D] = main.map.respawns
	main.map.respawns = [] as Array[Transform3D]
	check("復活の場所がないマップでは、陣地から", absf(game.lives.choose_spot(0).origin.x) > 20.0)
	main.map.respawns = keep

	# 決着
	game.set_score(0, 3)
	await ticks(1)
	check("目標の手前では続く", game.phase == game.Phase.LIVE)
	game.time_left = 0.01
	await ticks(3)
	check("時間切れは、多いほうの勝ち", game.phase == game.Phase.DONE and game.last_winner == 1 and "敗北   0 - 3" in game.headline() and "時間切れ" in game.headline())
	game.rematch()
	check("もう一度、で0から", game.score == [0, 0] and game.round_id == 0 and game.phase == game.Phase.FREEZE)
	_live()
	game.set_score(4, 4)
	await ticks(2)
	check("同時に届いて同じ点なら、続ける", game.phase == game.Phase.LIVE)
	game.set_score(5, 4)
	await ticks(2)
	check("差がついたら決着", game.phase == game.Phase.DONE and game.last_winner == 0 and "勝利!   5 - 4" in game.headline())
	game.rematch()
	_live()
	game.time_left = 0.01
	await ticks(3)
	check("同じ点で時間切れなら引き分け", game.last_winner == -1 and "引き分け" in game.headline())
	_leave()


func _test_conquest() -> void:
	game.config.flag_goal = 4
	await _match(Modes.CONQUEST, "office")
	var sites: Array = game.conquest.sites
	check("地点は2つ。中央のエリアは出ない", sites.size() == 2 and not main.map.zone.visible)
	var a: Vector3 = main.map.flags[0] + Vector3.UP * 0.02
	player.global_position = a
	place(3, a + Vector3(1, 0, 0))
	place(2, a + Vector3(-1, 0, 0))
	place(4, main.map.flags[1] + Vector3.UP * 3.0)  # Bの真上の2階
	await seconds(1.0)
	near("2対1なら1倍", sites[0].part, 1.0 / 7.0, 0.02)
	check("2階にいる人は数えない", sites[1].part == 0.0 and sites[1].counts == [0, 0])
	main.remotes[3].hurt(200.0, true)
	await seconds(0.5)
	check("倒れた人は数えず、1対1で止まる", sites[0].stopped() and sites[0].part < 0.17, str(sites[0].counts))
	main.remotes[2].hurt(200.0, true)
	sites[0].part = 0.99
	await seconds(0.2)
	check("確保した", sites[0].owner_team == 0 and game.score == [0, 0])
	await seconds(0.95)
	check("1秒ごとに1点", game.score == [1, 0], str(game.score))
	sites[1].owner_team = 0
	await seconds(1.05)
	check("2つなら1秒で2点", game.score == [3, 0], str(game.score))
	sites[1].owner_team = -1
	await seconds(1.0)
	check("目標で勝ち", game.phase == game.Phase.DONE and game.last_winner == 0 and game.score == [4, 0], str(game.score))
	# 割れた窓は60秒ごとに戻る
	game.rematch()
	_live()
	await ticks(2)
	game.time_left = 500.0
	var far: Node3D = main.map.breakables[0]
	var close: Node3D = main.map.breakables[1]
	for each: Node3D in [far, close]:
		each.smash()
		each.broken_at -= 5000
	main.map.set_use(0, true)
	player.global_position = close.global_position - Vector3.UP * 0.9
	game.lives._restore = 0.01
	await ticks(3)
	check("割れた窓と落とし戸が戻る。人の近くは待つ。時計は戻らない", not far.broken and close.broken and not main.map.doors[0].is_open and main.map.time > 90.0)
	_leave()
	game.config.flag_goal = 50


## メカを呼べるまでの数え方。復活をまたいで、試合を通して数える
func _test_mechs() -> void:
	Settings.tough = true
	Settings.health = 200
	game.config.kills_team = 30
	await _match(Modes.DEATHMATCH, "park")
	var mechs: Node = main.mechs
	var kill := func(who: int) -> void:
		main.remotes[who].protect = 0.0
		main.remotes[who].dead = false
		main.remotes[who].health = 10.0
		place(who, Vector3(6, 0, 0))
		main.remotes[who].take_hit({"part": "chest", "damage": 30.0})
	var die := func() -> void:
		player.protect = 0.0
		game.report_self(900.0, true, Vector3.ZERO)
	check("体力200なら使える。初めは0人", Rules.streaks_allowed() and main.streaks.count == 0)
	kill.call(2)
	kill.call(4)
	check("2人倒した", main.streaks.count == 2, str(main.streaks.count))
	die.call()
	check("倒れると0から", player.dead and main.streaks.count == 0)
	await seconds(3.1)
	kill.call(2)
	kill.call(4)
	await seconds(3.1)
	kill.call(2)
	check("相手の復活をまたいで3人続けて倒すと、呼べる", mechs.held, str(main.streaks.count))
	die.call()
	await seconds(3.1)
	check("呼べるようになった分は、倒れて復活しても残る", not player.dead and mechs.held and player.health == 200.0)
	player.protect = 1.0
	mechs._board(player._dummy)
	await ticks(2)
	check("メカに乗ると、無敵は終わる", player.mech != null and player.protect == 0.0)
	player.mech.shield = 0.0
	mechs._leave(player._dummy, false)
	mechs._board(main.remotes[2])
	main.remotes[2].mech.shield = 1.0
	place(2, Vector3(6, 0, 0))
	for i in 2:  # 1発目はシールドが受ける
		main.remotes[2].take_hit({"part": "chest", "damage": 900.0})
	check("乗っている人を倒した", main.remotes[2].dead)
	await seconds(3.2)
	check("乗ったまま倒れた人は、メカなしで復活する", not main.remotes[2].dead and main.remotes[2].mech == null)
	game.time_left = 0.01
	await ticks(3)
	game.rematch()
	check("もう一度、では0人から", main.streaks.count == 0)
	_leave()
	Settings.tough = false


## ブラジルと遊園地を、本物の試合で
func _test_real_maps() -> void:
	await _match(Modes.CONQUEST, "brazil")
	var map: Node = main.map
	var sites: Array = game.conquest.sites
	check("brazil: 印は、地面の高さの地点に出る", range(2).all(func(i: int) -> bool: return sites[i].global_position.distance_to(map.flags[i]) < 0.1 and sites[i].half == map.flag_half))
	player.global_position = Vector3(-24, 0.02, 0)
	for high: float in [3.0, 4.5]:
		place(3, map.flags[0] + Vector3.UP * high)
		place(2, map.flags[1] + Vector3.UP * high)
		await ticks(3)
		check("brazil: 高さ%.1fm(水道橋、ゴンドラ)は地点に入らない" % high, sites[0].counts == [0, 0] and sites[1].counts == [0, 0])
	place(3, map.flags[0] + Vector3(2.9, 0.02, 2.9))
	place(2, map.flags[1] + Vector3(0, 1.05, 2.9))
	await ticks(3)
	check("brazil: 地点の隅と、山車の台の上は入る", sites[0].counts == [1, 0] and sites[1].counts == [0, 1], str([sites[0].counts, sites[1].counts]))
	await _spots("brazil", [Vector3(0, 0, -13), Vector3(20, 3, 8)])
	await _put_back("brazil")
	_leave()
	for which: String in ["park", "town"]:
		await _match(Modes.DEATHMATCH, which)
		check("%s: チームデスマッチに地点は出ない" % which, game.conquest.sites.is_empty() and not main.map.zone.visible)
		await _spots(which, [Vector3(0, 0, -7), Vector3(14, 0, 3)])
		await _put_back(which)
		_leave()


## 敵が2人いるとき、どちらのチームも見えない所に、ばらけて出る
func _spots(which: String, enemies: Array) -> void:
	for team in 2:
		var turn := Vector3.ONE if team == 0 else Vector3(-1, 1, -1)
		var foes := [2, 4] if team == 0 else [3, 1]
		for i in 2:
			if foes[i] == 1:
				player.global_position = enemies[i] * turn
			else:
				place(foes[i], enemies[i] * turn)
		var seen := 0
		var near_by := INF
		var kinds := {}
		for i in 30:
			var at: Vector3 = game.lives.choose_spot(team).origin
			kinds[at] = true
			for foe: Vector3 in main.places(1 - team):
				seen += int(game.lives.sees(foe, at))
				near_by = minf(near_by, foe.distance_to(at))
		check("%s: チーム%dは、敵から見えない、離れた所で復活する" % [which, team], seen == 0 and near_by > 10.0 and kinds.size() >= 2, "見える%d 最短%.1fm %d通り" % [seen, near_by, kinds.size()])


## 全部の仕掛けを動かし、全部の窓を割ってから、60秒ごとの戻しを呼ぶ
func _put_back(which: String) -> void:
	var map: Node = main.map
	var clock: float = map.time
	player.global_position = map.spawns[0].origin
	for id: int in main.remotes:
		place(id, map.spawns[0].origin + Vector3(0, 0, id * 0.8))
	for pane: Node in map.breakables:
		pane.smash()
		pane.broken_at -= 5000
	var used := range(map.uses.size()).filter(func(i: int) -> bool: return not map.uses[i].has("hold"))
	for i: int in used:
		map.set_use(i, not map.doors[map.uses[i].doors[0]].starts_open)
	game.lives._restore = 0.01
	await ticks(3)
	var broken: Array = map.breakables.filter(func(pane: Node) -> bool: return pane.broken)
	var moved := used.filter(func(i: int) -> bool: return game.lives._moved(i))
	check("%s: 60秒ごとに、窓と仕掛けが全部戻る。時計は続く" % which, broken.is_empty() and moved.is_empty() and map.time >= clock,
			"窓%d/%d 仕掛け%d/%d" % [broken.size(), map.breakables.size(), moved.size(), used.size()])


func _test_messages() -> void:
	main.choose_mode(Modes.CONQUEST)
	Net.is_host = false
	game.phase = game.Phase.LIVE
	game.round_id = 1
	game.conquest.restart()
	var row := [0, -1, 0.5, 1, 0]
	check("地点の知らせを映す", game.conquest.receive([1, 10, 3, 4, [row, row]]) and game.score == [3, 4])
	var used := 0
	for bad: Array in [[1, 9, 9, 9, [row, row]], [2, 11, 9, 9, [row, row]], [1, 11, 9, 9, [row]], [1, 11, 9, 9, [row, [0, -1, NAN, 1, 0]]], [1, 11, 9, 9, [row, [2, -1, 0.5, 1, 0]]],
			[1, 11, 9, 9, [row, [0, -1, 0.5, 1]]], [1, 11, "9", 9, [row, row]], [1, 11, 9, 9, [row, "x"]], []]:
		used += int(game.conquest.receive(bad))
	check("古い知らせや、おかしな知らせは使わない", used == 0 and game.score == [3, 4])
	var before: int = player.life
	for bad: Array in [[], ["x"], [1, 1, 2, Vector3.INF, 0.0], [1, 99, 2, Vector3.ZERO, 0.0], [1, 1, 2, "x", 0.0], [1, [1.5, "x", 9999], [-1, 9999]]]:
		for title: String in ["revive", "exposed", "restore", "balance", "enter"]:
			game.lives.receive(title, bad, 1)
	check("おかしな復活の知らせは使わない", player.life == before)
	check("始まりの知らせは、モードとマップの組を確かめる", game.start_fits([1, 1.0, 0, 0, "town", 0, 0, 1, 1, "arona", 1, 1, Rules.standard()])
			and not game.start_fits([1, 1.0, 0, 0, "open", 0, 0, 1, 1, "arona", 1, 1, Rules.standard()]) and not game.start_fits([1, 1.0, 0, 0, "town", 0, 0, 1, 1, "arona", 7, 1, Rules.standard()])
			and not game.start_fits([1, 1.0, 0, 0, "town", 0, 0, 1, 1, "arona", 1, 0, Rules.standard()])
			and not game.start_fits([1, 1.0, 0, 0, "town", 0, 0, 1, 1, "arona", 1, 1, [200, 60]]) and not game.start_fits([1, 1.0, 0, 0, "town", 0, 0, 1, 1, "arona", 1, 1, [99999, 60, 100, 100, 100, 100]]))
	game.phase = game.Phase.IDLE


## 途中で復活するモードで使う、全部のマップ
func _test_sites() -> void:
	main.choose_mode(Modes.ROUNDS)
	main.open_lobby()
	main.remove_child(main.map)  # 測るマップと重ならないように外す
	main.set_physics_process(false)
	main.get_node("HUD").set_process(false)
	for which: String in Maps.playable():
		var conquest: bool = which in Maps.CONQUEST
		if not conquest and not which in Maps.DEATHMATCH:
			continue
		arena = Maps.make(which)
		add_child(arena)
		await ticks(2)
		space = arena.get_world_3d().direct_space_state
		await _doors(true)
		var reach := _flood(arena.spawns[0].origin)
		var other := _flood(arena.spawns[1].origin)
		var wrong := []
		for spot: Transform3D in arena.respawns:
			var at: Vector3 = spot.origin
			if player._overlaps(player._probe, at + Vector3.UP * 0.75) or absf(_floor(at.x, at.y + 1.0, at.z) - at.y) > 0.05:
				wrong.append("立てない%s" % at)
			if _cost(reach, at) < 0.0 and _cost(other, at) < 0.0:
				wrong.append("行けない%s" % at)
			if not arena.respawns.any(func(t: Transform3D) -> bool: return t.origin.distance_to(at * Vector3(-1, 1, -1)) < 0.01 and t.basis.z.dot(spot.basis.z) < -0.99):
				wrong.append("対がない%s" % at)
			if not _clear(at + Vector3.UP * 1.6, at + Vector3.UP * 1.6 - spot.basis.z * 1.5):
				wrong.append("目の前が壁%s" % at)
		check("%s: 復活場所が16か所以上あり、全部立てて対になっている" % which, arena.respawns.size() >= 16 and wrong.is_empty(), "%d か所 %s" % [arena.respawns.size(), " ".join(wrong)])
		if conquest:
			var cost := [INF, INF, INF, INF]  # 西からA、西からB、東からA、東からB
			for i in 2:
				for cell: Vector3i in reach:
					var local: Vector3 = Vector3(cell.x * CELL, reach[cell][1], cell.z * CELL) - arena.flags[i]
					if absf(local.x) <= arena.flag_half and absf(local.z) <= arena.flag_half and absf(local.y) < 0.6:
						cost[i] = minf(cost[i], reach[cell][0])
						cost[2 + i] = minf(cost[2 + i], other[cell][0] if other.has(cell) else INF)
			check("%s: AとBは対で、両陣地からの道のりがほぼ同じ" % which, arena.flags.size() == 2 and arena.flags[0].distance_to(arena.flags[1] * Vector3(-1, 1, -1)) < 0.01
					and absf(cost[0] - cost[2]) < 4.0 and absf(cost[1] - cost[3]) < 4.0 and cost.max() < 40.0, str(cost))
		arena.free()
		await ticks(1)
	main.map.free()
	main.map = null
	main.queue_free()

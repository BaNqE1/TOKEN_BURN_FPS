extends "res://tests/test_modes.gd"
## ミチルのショットガン: 弾の種類の入れ替え、散弾とスラグの強さ、燃えるダメージ、印、キーの引き継ぎ。

const Loadout := preload("res://scripts/weapons/loadout.gd")
const Models := preload("res://scripts/weapons/gun_models.gd")
const Info := preload("res://scripts/match/kill_info.gd")
const Target := preload("res://scripts/map/target.gd")
const BUCK := preload("res://data/weapons/michiru.tres")
const SLUG := preload("res://data/weapons/michiru_slug.tres")

var gun: Node
var fires: Node


func _ready() -> void:
	get_tree().set_multiplayer(Quiet.new())
	Settings.read_only = true
	Settings.map = "open"
	Settings.shuffle = false
	Settings.tough = false
	Settings.handicap = 0
	Settings.primary = Loadout.PRIMARY.find(BUCK)
	Settings.sidearm = 0
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	add_child(main)
	player = main.player
	c = player.config
	game = main.game
	gun = player.weapon
	fires = main.fires
	main.close_lobby()
	main.choose_map("range")
	await _test_change()
	await _test_power()
	await _test_practice_fire()
	await _test_fire()
	await _test_two()
	await _test_mech()
	_test_marks()
	_test_keys()
	Rules.use(0)
	Modes.use(0, 1)
	print("失敗: %d件" % failures)
	get_tree().quit(1 if failures else 0)


func press() -> void:
	player.cmd.ammo = true
	await ticks(1)
	player.cmd.ammo = false


func _test_change() -> void:
	await reset(Vector3(0, 0, 6.5))
	check("散弾から始まる。6発", gun.data == BUCK and gun.ammo == 6)
	gun.ammo = 4
	await press()
	check("切り替え中は撃てない", gun.changing() and not player.can_fire() and gun.data == BUCK)
	player.cmd.fire_pressed = true
	await ticks(1)
	player.cmd.fire_pressed = false
	check("切り替え中に押しても弾は出ない", gun.ammo == 4)
	await seconds(0.45)
	check("0.5秒ではまだ", gun.data == BUCK)
	await seconds(0.2)
	check("約0.6秒でスラグになり、残弾は同じ", gun.data == SLUG and gun.ammo == 4 and player.can_fire())
	await reset(Vector3(0, 0, 6.5))
	check("復活しても、選んだ種類のまま", gun.data == SLUG and gun.ammo == 6)
	player.choose(0, 0, true)
	await seconds(0.6)
	await press()
	check("ほかの銃では何も起きない", not gun.changing() and gun.data == Loadout.PRIMARY[0])
	player.choose(Settings.primary, 0, true)
	check("持ち直しても、種類と残弾を覚えている", gun.data == SLUG and gun.ammo == 6)
	await press()
	check("持ち替え中は切り替えない", not gun.changing())
	await seconds(0.6)
	gun.ammo = 2
	gun.start_reload()
	await press()
	check("リロード中は切り替えない", not gun.changing() and gun.reloading())
	gun.reload_left = 0.0
	for each: String in ["melee", "grenade"]:
		await seconds(0.7)
		await press()
		await seconds(0.2)
		player.cmd.set(each, true)
		await ticks(1)
		player.cmd.set(each, false)
		await press()
		await seconds(0.9)
		check("途中で%sと、取りやめて元の弾のまま" % {"melee": "殴る", "grenade": "投げる"}[each], not gun.changing() and gun.data == SLUG)
	await press()
	player.cmd.slot = 1
	await ticks(1)
	player.cmd.slot = -1
	await seconds(0.7)
	check("持ち替えると取りやめ。拳銃では選べない", not gun.changing() and not gun.has_choice() and gun.slots[0] == SLUG)
	await reset(Vector3(0, 0, 6.5))
	player.frozen = true
	await press()
	await seconds(0.65)
	check("ラウンド開始前に止まっている間も選べる", gun.data == BUCK)
	player.frozen = false
	check("2種類で、番号と弾数が同じ", BUCK.model == SLUG.model and BUCK.magazine == SLUG.magazine and BUCK.reload_time == SLUG.reload_time and BUCK.display_name == SLUG.display_name)


func _test_power() -> void:
	var tsurugi: Resource = Loadout.PRIMARY[3]
	var full := func(data: Resource, at: float) -> float: return data.final_damage("chest", at, 1.0) * data.pellets
	check("散弾は14ダメージが12粒。ツルギより弱いが、近くで8粒当たれば1発", full.call(BUCK, 3.0) == 168.0 and full.call(BUCK, 3.0) < tsurugi.chest_damage * tsurugi.pellets and BUCK.final_damage("chest", 3.0, 1.0) * 8.0 >= 100.0, str(full.call(BUCK, 3.0)))
	check("ツルギより弾が多く速いが、1発と届く距離は下", BUCK.magazine > tsurugi.magazine and BUCK.rounds_per_minute > tsurugi.rounds_per_minute
			and full.call(BUCK, 3.0) < full.call(tsurugi, 3.0) and full.call(BUCK, 10.0) < full.call(tsurugi, 10.0))
	check("倒すまでは、ツルギの2発より速く1発より遅い", 60.0 / BUCK.rounds_per_minute < 60.0 / tsurugi.rounds_per_minute)
	var burn: float = fires.DAMAGE * fires.TIMES
	check("スラグは胸70前後と炎30。1発では、燃え尽きても倒れない", SLUG.chest_damage + burn < 100.0 and SLUG.chest_damage + burn > 90.0 and is_equal_approx(fires.EVERY * fires.TIMES, 3.0))
	check("スラグは2発で倒す。遠くても同じ", ceili((100.0 - fires.DAMAGE) / SLUG.final_damage("chest", 60.0, 1.0)) == 2)
	check("スラグの頭は胸の2倍で、即死の扱いにはしない", not SLUG.instant_head() and SLUG.final_damage("head", 10.0, 1.0) == SLUG.chest_damage * 2.0)
	check("狙えば散らない。1粒", SLUG.ads_spread == 0.0 and SLUG.pattern().size() == 1)


## 練習の的も燃える
func _test_practice_fire() -> void:
	if gun.data != SLUG:
		await reset(Vector3(0, 0, 6.5))
		await press()
		await seconds(0.7)
	var who := Target.new()
	who.body = Target.Body.PERSON
	add_child(who)
	who.global_position = player.global_position + Vector3(0, 0, -4)
	await ticks(2)
	player.cmd.ads = true
	await seconds(0.5)
	var to: Vector3 = who.parts.chest.global_position - player.eye_position()
	player.yaw = atan2(-to.x, -to.z)
	player.pitch = asin(to.normalized().y)
	Sfx.log.clear()
	player.cmd.fire_pressed = true
	await ticks(1)
	player.cmd.fire_pressed = false
	player.cmd.ads = false
	check("スラグの音が鳴る", Sfx.log.any(func(e: Array) -> bool: return e[0] == "slug"))
	check("的に当たり、火が付く", is_equal_approx(who.health, 36.0) and fires.burning(who), "%.1f" % who.health)
	await seconds(1.05)
	check("1秒で10減る", is_equal_approx(who.health, 26.0), "%.1f" % who.health)
	await seconds(2.1)
	check("3秒で30減って消える", is_equal_approx(who.health, 6.0) and not fires.burning(who), "%.1f" % who.health)
	fires.ignite(Net.my_id(), who)
	await ticks(1)
	who.free()
	await seconds(0.6)
	check("燃えている途中で消えても壊れない", fires._fires.is_empty())


func slug(foe: Node, part := "chest", damage := 64.0) -> void:
	var shot := {"target": foe, "part": part, "damage": damage, "kind": Models.MICHIRU, "fire": true, "walls": 0, "distance": 5.0}
	shot.killed = foe.take_hit(shot)
	fires._on_fired({"hits": [shot]})


func _test_fire() -> void:
	game.config.kill_goals = [20, 30, 50] as Array[int]
	await _match(Modes.DEATHMATCH, "town")
	var foe: RemotePlayer = main.remotes[2]
	var spot := Vector3(6, 0, 10)
	place(2, spot)
	slug(foe)
	check("スラグで燃える", foe.health == 36.0 and fires.burning(foe))
	await seconds(1.6)
	near("1.6秒で15減る", foe.health, 21.0, 0.01)
	slug(foe, "foot_l", 1.0)
	await seconds(1.6)
	near("重ねても倍にならない", foe.health, 5.0, 0.01)
	await seconds(0.5)
	check("時間が延び、燃え尽きて倒れる。キルは撃った人", foe.dead and game.score == [1, 0] and game.stats.of(1) == [1, 0, 0, 100] and not fires.burning(foe), str(game.stats.of(1)))
	game.lives._revive(2)
	place(2, spot)
	await seconds(1.0)
	check("復活した人は燃えていない", foe.health == 100.0 and not fires.burning(foe) and foe.life == 2)
	# 復活と火がすれ違っても、前の命の火は移らない
	foe.protect = 0.0
	slug(foe)
	foe.begin_life(3)
	place(2, spot)
	await seconds(0.7)
	check("前の命の火は消える", foe.health == 100.0 and not fires.burning(foe))
	foe.protect = 1.0
	fires.ignite(1, foe)
	check("無敵の間は火が付かない", not fires.burning(foe))
	foe.protect = 0.0
	for part: String in ["shield", "mech", "mech_head"]:
		check("%s に当たった弾では燃えない" % part, not Info.ignites(Models.MICHIRU | Info.FIRE, part))
	# 撃った自分が倒れても燃え続ける
	slug(foe, "chest", 10.0)
	player.hurt(200.0, true, Vector3.ZERO)
	await seconds(1.1)
	near("撃った人が倒れても燃え続ける", foe.health, 80.0, 0.01)
	game._end_round(0, "goal")
	check("終わると消える", fires._fires.is_empty())
	# 自分が燃やされる
	game.rematch()
	_live()
	await ticks(2)
	game._on_event("hit", [1, 1, "chest", 64.0, false, Models.MICHIRU | Info.FIRE, 1], 2)
	check("撃たれて燃える", player.health == 36.0 and fires.burning(player))
	await seconds(0.7)
	check("自分の画面だけで勝手には減らない", player.health == 36.0)
	main.get_node("HUD")._pain = 0.0
	game._on_event("hit", [1, 1, "burn", 5.0, false, Models.MICHIRU | Info.FIRE, 1], 2)
	check("届いた分だけ減り、撃たれた方向は出ない", player.health == 31.0 and main.get_node("HUD")._pain == 0.0)
	Net.roster.erase(2)
	await ticks(2)
	check("撃った人が抜けると消える", not fires.burning(player))
	_leave()
	await ticks(2)


## 2人で同じ人を燃やす
func _test_two() -> void:
	await _match(Modes.DEATHMATCH, "town")
	var foe: RemotePlayer = main.remotes[2]
	place(2, Vector3(6, 0, 10))
	game._on_event("hit", [1, 2, "chest", 10.0, false, Models.MICHIRU | Info.FIRE, 1], 3)
	await seconds(1.1)
	check("味方の火は、味方の知らせで減る", foe.health == 90.0 and fires.burning(foe))
	slug(foe, "chest", 10.0)
	await seconds(1.1)
	near("番号の小さい自分だけが与える", foe.health, 70.0, 0.01)
	_leave()
	await _match(Modes.DEATHMATCH, "town")
	foe = main.remotes[2]
	place(2, Vector3(6, 0, 10))
	Net.roster[0] = {"name": "人0", "team": 0, "ready": false, "away": false}  # 自分より番号の小さい味方
	fires.ignite(0, foe)
	slug(foe, "chest", 10.0)
	await seconds(1.1)
	near("相手の番号が小さければ、自分は与えない", foe.health, 90.0, 0.01)
	Net.roster.erase(0)
	await seconds(0.6)
	check("その人が抜けると、自分の火が続く", foe.health < 90.0 and foe.health >= 80.0, str(foe.health))
	_leave()
	await ticks(2)


func _test_mech() -> void:
	Rules.use(200)
	Settings.tough = true
	Settings.health = 200
	await _match(Modes.DEATHMATCH, "town")
	var foe: RemotePlayer = main.remotes[2]
	place(2, Vector3(6, 0, 10))
	main.mechs._board(foe)
	slug(foe, "mech")
	check("メカのシールドに当たると、シールドが減るだけで燃えない", foe.mech.shield == 436.0 and foe.health == 200.0 and not fires.burning(foe))
	main.mechs._leave(foe, false)
	slug(foe)
	main.mechs._board(foe)
	var full: float = foe.mech.shield
	await seconds(0.6)
	check("燃えたまま乗ると、シールドが受ける", foe.mech.shield == full - fires.DAMAGE and foe.health == 136.0, "%.0f %.0f" % [foe.mech.shield, foe.health])
	_leave()
	Settings.tough = false
	Rules.use(0)
	await ticks(2)


func _test_marks() -> void:
	var info: int = Info.of({"kind": Models.MICHIRU, "fire": true})
	check("炎の印が伝わる", Info.valid(info) and Info.marks(info, "burn") == ["fire"] and Info.words(info, "burn") == "炎上" and Info.weapon_name(info, "burn") == BUCK.display_name and Info.icon(info, "burn") != null)
	check("炎の印は、この銃だけ。ほかの大きい番号も受け取らない", not Info.valid(Models.AR | Info.FIRE) and not Info.valid(1 << 11) and not Info.valid(info | 1 << 11))
	check("散弾では燃えず、燃えた分でまた燃えない", not Info.ignites(Models.MICHIRU, "chest") and not Info.ignites(info, "burn") and Info.ignites(info, "chest"))
	check("相手の画面では、粒の数で種類を見分ける", Models.sound(Models.MICHIRU, 1) == "slug" and Models.sound(Models.MICHIRU, 12) == "blaster" and Models.sound(Models.AR, 1) == "gun" and not Models.fiery(Models.SNIPER, 1))


## B を弾の種類へ譲る
func _test_keys() -> void:
	var start := func(row: Dictionary) -> void:
		Settings.reset_binds()
		for action: String in row:
			for i in 2:
				Settings.bind_only(action, i, row[action][i])
		Settings._give_ammo_key()
		Settings._yield_key("ammo")
	var binds := Settings.binds
	start.call({"third_person": [KEY_B, 0]})
	check("前の初期設定: B は弾の種類、三人称は N", binds.ammo == [KEY_B, 0] and binds.third_person == [KEY_N, 0], str(binds.third_person))
	start.call({"third_person": [KEY_P, KEY_B]})
	check("2つめの欄の B も譲り、もう1つは残す", binds.ammo == [KEY_B, 0] and binds.third_person == [KEY_P, KEY_N])
	start.call({"third_person": [KEY_B, 0], "grenade": [KEY_N, 0]})
	check("N を使っていたら、三人称は空ける", binds.ammo == [KEY_B, 0] and binds.third_person == [0, 0] and binds.grenade[0] == KEY_N)
	start.call({"third_person": [KEY_P, 0], "melee": [KEY_B, 0]})
	check("自分で B に割り当てた操作からは奪わない", binds.melee[0] == KEY_B and binds.ammo == [0, 0] and binds.third_person == [KEY_P, 0])
	Settings.reset_binds()

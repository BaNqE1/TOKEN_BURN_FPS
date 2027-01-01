extends "res://tests/test_movement.gd"
## 成績の数え方と、届いた表の確かめ。通信はせず、名簿だけを作る。

const Stats := preload("res://scripts/match/stats.gd")
const RemotePlayer := preload("res://scripts/net/remote_player.gd")
const Rules := preload("res://scripts/match/rules.gd")

class Game extends Node:
	var on := true
	func running() -> bool:
		return on

var game := Game.new()
var stats: Stats


func _run() -> void:
	Settings.read_only = true
	Net.set_process(false)
	Net.is_host = true
	for id in range(1, 6):  # 1と3がA、2と4がB、5は観戦
		Net.roster[id] = {"name": "人%d" % id, "team": 2 if id == 5 else (id + 1) % 2, "ready": false, "away": false}
	Rules.use(0)
	Rules.balance(0, 2, 2)
	stats = Stats.new()  # 木に入れないので、送らない
	stats._game = game
	_test_count()
	_test_lost()
	_test_received()
	_test_key()
	Net.roster = {}
	Net.is_host = false
	stats.free()
	game.free()


func fresh() -> void:
	stats.clear()


func _test_count() -> void:
	fresh()
	stats.add(1, 2, 30.0, false)
	stats.add(3, 2, 70.0, true)
	check("倒した人にキル、削った人にアシスト", stats.of(1) == [0, 0, 1, 30] and stats.of(3) == [1, 0, 0, 70] and stats.of(2) == [0, 1, 0, 0])
	stats.add(1, 2, 0.0, true)
	check("同じ人を2人が同時に倒しても、先の1人だけ", stats.of(1) == [0, 0, 1, 30] and stats.of(2) == [0, 1, 0, 0])
	stats.add(2, 1, 100.0, true)
	check("倒れた人の弾でも、相打ちとして数える", stats.of(2) == [1, 1, 0, 100] and stats.of(1) == [0, 1, 1, 30])
	fresh()
	stats.add(1, 2, 19.0, false)
	stats.add(3, 2, 81.0, true)
	check("2割に届かなければアシストなし", stats.of(1) == [0, 0, 0, 19])
	fresh()
	stats.add(1, 2, 20.0, false)
	stats.add(1, 2, 80.0, true)
	check("自分で倒した相手にアシストは付かない", stats.of(1) == [1, 0, 0, 100])
	fresh()
	stats.add(1, 2, 12.0, false)
	stats.add(1, 2, 8.0, false)
	stats.add(2, 2, 80.0, true)
	check("自爆はデスだけ。削っていた人にはアシスト", stats.of(2) == [0, 1, 0, 0] and stats.of(1) == [0, 0, 1, 20])
	fresh()
	stats.add(1, 2, 50.0, false)
	stats._dealt.clear()  # start_round と同じ
	stats._down.clear()
	stats.add(3, 2, 100.0, true)
	check("前のラウンドの分はアシストにならず、成績は残る", stats.of(1) == [0, 0, 0, 50])
	fresh()
	stats.add(1, 2, 0.0, false)
	check("盾で止まった分は0", stats.of(1) == [0, 0, 0, 0])
	stats.add(1, 2, 0.0, false, 120.0)
	stats.add(3, 2, 100.0, true)
	check("乗り物の盾を減らした分は、ダメージだけに足す", stats.of(1) == [0, 0, 0, 120])
	Rules.balance(1, 2, 1)
	fresh()
	stats.add(1, 2, 30.0, false)
	stats.add(3, 2, 170.0, true)
	check("体力が増えるハンデでは、増えた体力の2割", stats.of(1)[2] == 0 and stats.of(3)[3] == 170)
	Rules.balance(0, 2, 2)
	fresh()
	stats.add(1, 2, 40.0, false)
	stats.add(3, 4, 60.0, false)
	check("ダメージの多い順。観戦の人は入らない", stats.ranking(0) == [3, 1] and stats.ranking(1) == [2, 4])
	game.on = false
	stats.add(1, 2, 40.0, false)
	game.on = true
	check("試合の外では数えない", stats.of(1)[3] == 40)


func _test_lost() -> void:
	var body := RemotePlayer.new()
	body.health = 100.0
	body.hurt(30.0)
	check("減った量は与えた量", body.lost == 30.0)
	body.hurt(200.0)
	check("頭の一撃200でも、残りの体力まで", body.lost == 70.0 and body.dead)
	body.hurt(50.0)
	check("倒れた後の弾は0", body.lost == 0.0)
	body.free()
	player.health = 100.0
	player.hurt(25.0, false, Vector3.ZERO)
	check("自分が受けた量も同じ", player.lost == 25.0)
	player.hurt(0.0, false, Vector3.ZERO)
	check("自分の盾で止めたら0", player.lost == 0.0)
	player.hurt(200.0, true, Vector3.ZERO)
	check("自分が倒れた一撃も、残りの体力まで", player.lost == 75.0)


func _test_received() -> void:
	Net.is_host = false
	fresh()
	stats._on_event("stats", [[[1, 2, 3, 4, 500], [9, 1, 1, 1, 1]]], 1)
	check("届いた表に替わる。名簿にいない人は捨てる", stats.of(1) == [2, 3, 4, 500] and stats._table.size() == 1)
	for bad: Array in [[], [1], [[[1, 2, 3, 4]]], [[[1, 2, 3, 4, 5.0]]], [[[1, -1, 0, 0, 0]]], [[[1, 0, 0, 0, Stats.MOST + 1]]],
			[["x"]], [[["a", 0, 0, 0, 0]]], [range(9).map(func(i: int) -> Array: return [i, 0, 0, 0, 0])]]:
		stats._on_event("stats", bad, 1)
	check("おかしな表は使わない", stats.of(1) == [2, 3, 4, 500])
	stats.add(1, 2, 50.0, true)
	check("参加者は自分では数えない", stats.of(1) == [2, 3, 4, 500])
	Net.is_host = true
	stats._on_event("stats", [[[1, 0, 0, 0, 0]]], 2)
	check("ホストは届いた表を使わない", stats.of(1) == [2, 3, 4, 500])


func _test_key() -> void:
	var tab := InputEventKey.new()
	tab.physical_keycode = KEY_TAB
	check("成績は TAB", tab.is_action("scores") and Settings.key_name("scores") == "Tab")
	Settings.bind_only("grenade", 0, KEY_TAB)
	Settings._yield_key("scores")
	check("TAB をほかで使っていたら、成績は空ける", Settings.binds.scores == [0, 0])
	Settings.reset_binds()

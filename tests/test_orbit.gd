extends "res://tests/test_park.gd"
## 軌道エレベーター: 自動ドア、調光ガラス、ホログラム、出入口、2階、復活できる場所。本体(main.tscn)を動かして調べる。

const AutoDoor := preload("res://scripts/map/orbit_door.gd")
const Holo := preload("res://scripts/map/orbit_holo.gd")


func _run() -> void:
	get_child(0).free()
	player.free()
	Settings.read_only = true
	Settings.map = "orbit"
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
	_respawns()
	await _auto_doors()
	await _tint()
	_holos()
	await _ways()
	await _drops()


func leaves() -> Array:
	return map.doors.filter(func(d: Node) -> bool: return d is AutoDoor)


func _auto_doors() -> void:
	var all := leaves()
	check("自動ドアは両側に4つずつ、2枚1組", all.size() == 16, str(all.size()))
	await stand(Vector3(-19.5, 0, -12.2), EAST)
	await seconds(1.0)
	check("だれもいなければ、全部閉まっている", all.all(func(d: Node) -> bool: return not d.is_open))
	check("閉まったドアは、向こうが見えない", not clear(Vector3(-18.5, 1.6, -12.2), Vector3(-15.5, 1.6, -12.2)))
	await stand(Vector3(-18.4, 0, -12.2), EAST)
	await seconds(0.5)
	var open := all.filter(func(d: Node) -> bool: return d.is_open)
	check("近づくと、そのドアの2枚だけが開く", open.size() == 2 and open[0].middle.is_equal_approx(Vector3(-17, 0, -12.2)), str(open.size()))
	check("開くと、向こうが見える", clear(Vector3(-18.5, 1.6, -12.2), Vector3(-15.5, 1.6, -12.2)))
	await walk(0.7)
	check("立ち止まらずに通り抜けられる", player.global_position.x > -16.3 and not buried(), str(player.global_position))
	await stand(Vector3(-19.8, 0, 0), EAST)
	await seconds(1.2)
	check("離れると、また閉まる", all.all(func(d: Node) -> bool: return not d.is_open))
	await stand(Vector3(-4.4, 3.0, -7.4), EAST)
	await seconds(0.5)
	check("真上の2階にいる人では、1階のドアは開かない", all.all(func(d: Node) -> bool: return not d.is_open))
	var fake := Node3D.new()
	add_child(fake)
	fake.position = Vector3(1, 2, 3)
	main.drones.flying[77] = fake
	var spots: Array = map.crowd.call()
	main.drones.flying.erase(77)
	fake.free()
	check("飛んでいるドローンにも反応する", Vector3(1, 2, 3) in spots and player.global_position in spots)
	await stand(Vector3(-18.6, 0, -12.2), EAST)
	player.cmd.move = Vector2(0, 1)
	player.cmd.sprint = true
	await seconds(0.55)
	player.cmd = Player.Command.new()
	check("ダッシュでも引っかからない", player.global_position.x > -16.2, str(player.global_position))


func _tint() -> void:
	var found := named("調光ガラス")
	check("調光ガラスの操作は、建物ごとに1つ", found.size() == 2)
	var mine: Node = map.doors[map.uses[found[0]].doors[0]]
	var other: Node = map.doors[map.uses[found[1]].doors[0]]
	check("窓の数は両側で同じ", mine.panes.size() == other.panes.size() and mine.panes.size() >= 10, "%d %d" % [mine.panes.size(), other.panes.size()])
	check("西の操作盤は、西の建物の窓だけ", mine.panes.all(func(p: Node3D) -> bool: return p.global_position.x < 3.2 and p.global_position.z < 0))
	var mist := func(t: Node) -> bool: return t.panes.all(func(p: Node) -> bool: return p._whole.material_override == t._mist)
	check("初めは、どちらもくもっている", mist.call(mine) and mist.call(other))
	for spot: Vector3 in [Vector3(-3.0, 0, -7.2), Vector3(-3.2, 3.0, -7.2)]:
		await stand(spot, PI)
		check("操作盤に手が届く", map.find_use(player.eye_position(), Vector3(0, 0, 1)) == found[0], str(spot))
	main._decide_use(found[0])
	check("使うと、その建物の窓だけが透明になる", mine.is_open and not mist.call(mine) and not other.is_open and mist.call(other))
	check("案内の文が変わる", map.use_name(found[0]).contains("くもらせる"))
	await seconds(11.0)
	check("しばらくは透明のまま", mine.is_open)
	await seconds(1.6)
	check("12秒で、くもりに戻る", not mine.is_open and mist.call(mine))
	var pane: Node = mine.panes[0]
	main.smash([pane.get_meta("breakable")])
	check("くもった窓も割れる", pane.broken)
	map.set_use(found[0], true)
	map.reset_doors()
	check("ラウンドの初めに、窓もくもりも元に戻る", not pane.broken and mist.call(mine))


func _holos() -> void:
	var all := map.get_children().filter(func(n: Node) -> bool: return n is Holo)
	check("ホログラムは3組", all.size() == 6)
	check("付いている9秒と、消えている5秒", Holo.shown(0.1) and Holo.shown(7.9) and not Holo.shown(9.1) and not Holo.shown(12.9) and Holo.shown(14.1))
	var even := true
	for i in range(0, all.size(), 2):
		even = even and all[i].phase == all[i + 1].phase and all[i].position.is_equal_approx(all[i + 1].position * Vector3(-1, 1, -1))
	check("両側で、同じ時に付いて消える", even)
	map.time = 1.0
	all[0]._process(0.0)
	var lit: bool = all[0]._sheet.visible
	map.time = 10.0
	all[0]._process(0.0)
	check("時刻どおりに見えたり消えたりする", lit and not all[0]._sheet.visible)
	check("人も弾も素通しする", clear(Vector3(6.9, 1.6, -9.0), Vector3(8.4, 1.6, -9.0)) and clear(Vector3(6.9, 0.5, -9.0), Vector3(8.4, 0.5, -9.0)))


func _ways() -> void:
	for way: Array in [
			[Vector3(-18.2, 0, -4.8), EAST, 0.8, "陣地→広場(北)", func(p: Vector3) -> bool: return p.x > -16.3],
			[Vector3(-18.2, 0, 2.8), EAST, 0.8, "陣地→広場(南)", func(p: Vector3) -> bool: return p.x > -16.3],
			[Vector3(-18.2, 0, 10.5), EAST, 0.8, "陣地→貨物デッキ", func(p: Vector3) -> bool: return p.x > -16.3],
			[Vector3(-13.8, 0, -7.2), PI, 0.8, "研究棟→広場", func(p: Vector3) -> bool: return p.z > -5.2],
			[Vector3(-4.4, 0, -7.2), PI, 0.8, "研究棟の自動ドア→広場", func(p: Vector3) -> bool: return p.z > -5.2],
			[Vector3(-8.2, 0, -9.6), EAST, 0.8, "研究棟の中の自動ドア", func(p: Vector3) -> bool: return p.x > -6.4],
			[Vector3(1.8, 0, -9.0), EAST, 0.8, "研究棟→貨物デッキ", func(p: Vector3) -> bool: return p.x > 3.6],
			[Vector3(6.2, 0, -7.2), PI, 0.8, "貨物デッキ→広場", func(p: Vector3) -> bool: return p.z > -5.2],
			[Vector3(-15.8, 0, -14.2), EAST, 2.2, "階段→2階", func(p: Vector3) -> bool: return p.x > -8.8 and p.y > 2.9],
			[Vector3(16.1, 0, -6.9), PI / 2, 2.2, "貨物デッキの階段→渡り廊下", func(p: Vector3) -> bool: return p.x < 9.2 and p.y > 2.9],
			[Vector3(4.6, 3.0, -6.9), PI / 2, 1.0, "渡り廊下→2階", func(p: Vector3) -> bool: return p.x < 2.4 and p.y > 2.9]]:
		await stand(way[0], way[1])
		await walk(way[2])
		check("通れる: " + way[3], way[4].call(player.global_position) and not buried(), str(player.global_position))


func _drops() -> void:
	for spot: Vector3 in [Vector3(-13.0, 3, -7.2), Vector3(-6.4, 3, -7.2), Vector3(0.0, 3, -7.2)]:
		map.reset_doors()
		await stand(spot, PI)
		main.smash_between(player.eye_position(), player.eye_position() + Vector3(0, -0.2, 2.5))
		await walk(1.1, false, true)
		check("2階の窓から、広場へ飛び降りられる %s" % spot, player.global_position.z > -5.6 and player.global_position.y < 0.1 and not buried(), str(player.global_position))

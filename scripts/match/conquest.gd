extends Node
## コンクエスト。地点の確保と点。決めるのはホスト(1人の練習では自分)で、参加側は届いた状態を映す。

const Modes := preload("res://scripts/match/modes.gd")
const FlagSite := preload("res://scripts/match/flag_site.gd")
const SEND_EVERY := 6  # 毎秒20回

signal told(text: String, kind: int)  # 画面に出す文。kind: 1=味方のこと -1=敵のこと 0=どちらでもない

var sites: Array[FlagSite] = []
var practice := [0, 0]   # 1人の練習での点
var _game: Node
var _tick := 0
var _last := -1          # 最後に使った知らせの番号。遅れて届いた古いものを使わない
var _ending := 0.0       # 練習で目標に届いてから、やり直すまで


func setup(game: Node) -> void:
	_game = game


## マップを作ったとき。コンクエストなら、地点の印を置く
func attach(map: Node3D) -> void:
	sites.clear()
	practice = [0, 0]
	_ending = 0.0
	if Modes.current != Modes.CONQUEST:
		return
	for i: int in map.flags.size():
		var site := FlagSite.new()
		site.letter = "AB"[i % 2]
		site.half = map.flag_half
		site.position = map.flags[i]
		map.add_child(site)
		sites.append(site)


func restart() -> void:
	practice = [0, 0]
	_ending = 0.0
	_tick = 0
	_last = -1
	for site in sites:
		site.restart()


## ゲージと点を進める。score に足す
func advance(delta: float, people: Array, score: Array) -> bool:
	var changed := false
	for site in sites:
		var old := site.owner_team
		var inside := people.map(func(list: Array) -> int: return list.filter(site.contains).size())
		var before := site.part
		if site.step(delta, inside[0], inside[1]):
			changed = true
			announce(site, old)
		elif site.owner_team >= 0:
			site.clock += delta
			if site.clock >= _game.config.flag_point_time:
				site.clock -= _game.config.flag_point_time
				score[site.owner_team] += 1
		_tap(site, before)
	return changed


## 自分が中にいる間、ゲージが進むたびに小さく鳴らす
func _tap(site: FlagSite, before: float) -> void:
	if floorf(before * 7.0) != floorf(site.part * 7.0) and site.part > before and inside_me() == site:
		Sfx.own("zone_tick", -8.0, 1.0 + site.part * 0.25)


func inside_me() -> FlagSite:
	var player: Node = _game._main.player
	for site in sites:
		if not player.dead and site.contains(player.global_position):
			return site
	return null


func host_tick(delta: float) -> void:
	_tick += 1
	var changed := advance(delta, [_game._main.places(0), _game._main.places(1)], _game.score)
	if changed or _tick % SEND_EVERY == 0:
		send(changed)


func send(sure := true) -> void:
	Net.send_event("flags", [_game.round_id, _tick, _game.score[0], _game.score[1], state()], sure)


## 地点ごとの [持ち主, ゲージのチーム, ゲージ, 人数, 人数]
func state() -> Array:
	return sites.map(func(each: FlagSite) -> Array: return [each.owner_team, each.by, each.part, each.counts[0], each.counts[1]])


func fits(rows: Variant) -> bool:
	return rows is Array and rows.size() == sites.size() and rows.all(func(row: Variant) -> bool:
		return row is Array and _game._fits(row, [TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_INT, TYPE_INT]) and row[0] in [-1, 0, 1] and row[1] in [-1, 0, 1] \
				and row[2] >= 0.0 and row[2] <= 1.0 and row[3] >= 0 and row[3] <= Net.MAX_PLAYERS and row[4] >= 0 and row[4] <= Net.MAX_PLAYERS)


## 参加側: ホストの状態を映す。quiet は、途中から入ったとき
func follow(rows: Array, quiet := false) -> void:
	for i in rows.size():
		var site := sites[i]
		var old := site.owner_team
		var before := site.part
		site.owner_team = rows[i][0]
		site.by = rows[i][1]
		site.part = rows[i][2]
		site.counts = [rows[i][3], rows[i][4]]
		if not quiet:
			_tap(site, before)
			if old != site.owner_team:
				announce(site, old)


## "flags" [ラウンド, 通し番号, 得点, 得点, 地点ごとの状態]。使ったら true
func receive(d: Array) -> bool:
	if not _game._fits(d, [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_ARRAY]) or d[0] != _game.round_id or d[1] <= _last or not fits(d[4]):
		return false
	_last = d[1]
	_game.set_score(d[2], d[3])
	follow(d[4])
	return true


func announce(site: FlagSite, old: int) -> void:
	var mine := site.owner_team == Net.side()
	if Net.spectating():
		told.emit("%sが %s を確保" % [_game.side_name(site.owner_team), site.letter], 1 if mine else -1)
	elif mine:
		told.emit("%s を確保した" % site.letter, 1)
	else:
		told.emit(("%s を奪われた" if old == Net.side() else "%s を敵が確保した") % site.letter, -1)
	if mine:
		Sfx.own("zone_done", -5.0)
	else:
		Sfx.own("zone_open", -3.0, 0.7)


## 1人の練習。目標に届いたら、少し待って最初から
func practice_tick(delta: float) -> void:
	if _ending > 0.0:
		_ending -= delta
		if _ending <= 0.0:
			_game._main.restart_practice()
		return
	advance(delta, [_game._main.places(0), []], practice)
	if practice[0] >= Modes.goal():
		_ending = 2.5
		told.emit("%d点! 最初からやり直します" % practice[0], 1)
		Sfx.own("zone_done", -4.0)

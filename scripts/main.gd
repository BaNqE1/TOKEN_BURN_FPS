extends Node3D
## 全体の進行。マップの切り替え、ほかの人の人形、自分の状態の送信。

const RemotePlayer := preload("res://scripts/net/remote_player.gd")
const Player := preload("res://scripts/player/player.gd")
const MapBase := preload("res://scripts/map/map_base.gd")
const Match := preload("res://scripts/match/match.gd")
const Lobby := preload("res://scripts/ui/lobby.gd")
const SEND_EVERY := 2  # 物理120Hzの2回に1回 = 60Hz
const Rules := preload("res://scripts/match/rules.gd")
const Characters := preload("res://scripts/player/characters.gd")
const Maps := preload("res://scripts/map/maps.gd")
const Grenades := preload("res://scripts/weapons/grenades.gd")
const Skulls := preload("res://scripts/match/skulls.gd")
const Streaks := preload("res://scripts/match/streaks.gd")
const Fires := preload("res://scripts/match/fires.gd")
const Recon := preload("res://scripts/match/recon.gd")
const Pings := preload("res://scripts/match/pings.gd")
const Minimap := preload("res://scripts/ui/minimap.gd")
const Modes := preload("res://scripts/match/modes.gd")
const ModeHud := preload("res://scripts/ui/mode_hud.gd")

@onready var player: Player = $Player
var _health_wait := Timer.new()
var map: MapBase
var map_name := ""
var pool: Array = []      # つないでいる部屋で使うマップ。1枚なら毎ラウンド同じ
var _bag: Array = []      # まだ出ていないマップ
var remotes := {}         # Net.roster の番号 -> 人形。自分は入らない
var remote: RemotePlayer: # 最初の敵。1対1なら相手
	get:
		for id: int in remotes:
			if Net.team_of(id) == 1 - Net.side():
				return remotes[id]
		return null
var _watch_wait := 0.0    # 倒れてから観戦へ移るまで
var game := Match.new()
var lobby := Lobby.new()
var grenades := Grenades.new()
var streaks := Streaks.new()
var mechs := streaks.mechs
var drones := streaks.drones
var fires := Fires.new()
var skulls := Skulls.new()
var recon := Recon.new()
var pings := Pings.new()
var minimap := Minimap.new()
var auto_ready := false   # true なら、つながったらすぐ準備OKにする(テスト用)
var play_matches := true  # false なら、つないでも試合を始めない(通信だけのテスト用)
var _fps_limit := 0
var _seq := 0
var _tick := 0


func _ready() -> void:
	add_child(game)
	game.setup(self)
	add_child(grenades)
	grenades.setup(self)
	grenades.hit.connect($HUD.show_hit)
	add_child(streaks)
	streaks.setup(self)
	add_child(fires)
	fires.setup(self)
	fires.hit.connect($HUD.show_hit)
	add_child(skulls)
	skulls.setup(self)
	add_child(recon)
	recon.setup(self)
	add_child(pings)
	pings.setup(self)
	$HUD.add_view(ModeHud.new(), game)
	$HUD.add_view(minimap, self)
	player.struck.connect($HUD.show_hit)
	game.felled.connect($HUD.show_kill)
	grenades.child_exiting_tree.connect(_refill)
	player.used.connect(_use)
	player.swung.connect(smash_between)
	player.crashed.connect(_crash_through)
	player.weapon.fired.connect(_break_by_shot)
	player.watch_next.connect(_watch_next)
	Net.roster_changed.connect(_on_roster)
	Net.opponent_joined.connect(_on_joined)
	Net.joined.connect(_on_someone)
	Net.opponent_left.connect(_on_left)
	player.weapon.fired.connect(func(shot: Dictionary) -> void:
		Net.send_shot(PackedVector3Array(shot.traces.map(func(t: Dictionary) -> Vector3: return t.end)), player.weapon.data.model))
	player.respawn_pressed.connect(func() -> void:
		if online():  # 対戦中に位置を戻せると不公平。試合後だけ「もう一度」になる
			game.rematch()
		else:
			restart_practice())
	Net.event_received.connect(_on_event)
	Rules.handicap = Settings.handicap
	_use_my_rule()
	Modes.use(mode())
	dress(Settings.character)
	apply_loadout()
	show_map(_my_map())
	add_child(lobby)
	lobby.character_chosen.connect(choose_character)
	lobby.loadout_changed.connect(apply_loadout)
	lobby.pool_chosen.connect(choose_pool)
	lobby.rule_chosen.connect(choose_rule)
	lobby.mode_chosen.connect(choose_mode)
	lobby.health_chosen.connect(choose_health)
	lobby.scales_chosen.connect(choose_scales)
	_health_wait.one_shot = true
	_health_wait.timeout.connect(func() -> void: choose_rule(Settings.tough))
	add_child(_health_wait)
	lobby.handicap_chosen.connect(choose_handicap)
	lobby.practice_pressed.connect(close_lobby)
	lobby.ready_pressed.connect(_say_ready)
	lobby.team_pressed.connect(_ask_team)
	lobby.seat_pressed.connect(_ask_seat)
	lobby.rejoin_pressed.connect(rejoin)
	lobby.settings_pressed.connect(func() -> void: $HUD.set_menu(true))
	_fps_limit = Engine.max_fps
	open_lobby()


## 自分が選んでいるマップ。知らない名前なら本番マップ
func _my_map() -> String:
	var choice := my_pool()
	if mode() != Modes.ROUNDS:
		return map_name if map_name in choice else choice[0]
	return Settings.map if Settings.map in choice else choice[0]


## 自分が選んでいる、試合で使うマップの一覧
func my_pool() -> Array:
	if mode() != Modes.ROUNDS:
		var usable := Modes.maps(mode())
		var chosen: Array = Maps.clean(Settings.mode_pools.get(Modes.KEYS[mode()])).filter(func(k: String) -> bool: return k in usable)
		if not chosen.is_empty():
			return chosen
		var wanted: Array = Maps.CONQUEST if mode() == Modes.CONQUEST else Maps.DEATHMATCH
		return wanted.filter(func(k: String) -> bool: return k in usable).slice(0, 1)  # 初めは、そのモードのためのマップ
	if not Settings.shuffle:
		return [Settings.map if Settings.map in Maps.playable() else "arena"]
	var out := Maps.clean(Settings.pool)
	return Maps.playable() if out.is_empty() else out


## 画面に出す一覧。参加した側では、部屋を作った人の選んだもの
func shown_pool() -> Array:
	return my_pool() if can_choose_map() or pool.is_empty() else pool


## 自分が選んでいるモード。使えるマップがまだないモードなら、いつもの対戦にする
func mode() -> int:
	return Settings.mode if Modes.valid(Settings.mode) else Modes.ROUNDS


## モードを選ぶ。選べる人と、変わる時はマップと同じ
func choose_mode(kind: int) -> void:
	if not Modes.valid(kind) or (online() and not Net.is_host):
		return
	Settings.mode = kind
	Settings.save()
	if _between_matches():
		var change := Modes.current != kind
		Modes.use(kind)
		if change:
			_bag.clear()
			show_map(_my_map())  # 地点の印を置き直す
		_tell_map()


## 装備の変更。試合中も、その場で替わる
func apply_loadout() -> void:
	player.choose(Settings.primary, Settings.sidearm, not lobby.visible)
	if lobby.visible:
		player.respawn()


## マップを選ぶ。対戦では部屋を作った側だけが選べて、相手にも伝わる。試合中なら次のラウンドから替わる
func choose_map(which: String) -> void:
	if not Maps.LIST.has(which) or (online() and (not Net.is_host or which == "range")):
		return
	if mode() != Modes.ROUNDS:
		if (online() or lobby.visible) and which in Modes.maps(mode()):
			Settings.mode_pools[Modes.KEYS[mode()]] = [which]
			Settings.save()
		elif online():
			return
	elif which != "range":
		Settings.map = which
		if online() or lobby.visible:  # 練習中に場所を替えただけなら、対戦の選び方は変えない
			Settings.shuffle = false
		Settings.save()
	if not _between_matches():
		return
	show_map(which)
	_tell_map()


## 試合で使うマップをまとめて選ぶ。2枚以上なら、その中からラウンドごとにランダムで変わる
func choose_pool(names: Array) -> void:
	names = Maps.clean(names).filter(func(k: String) -> bool: return k in Modes.maps(mode()))
	if names.is_empty() or (online() and not Net.is_host):
		return
	if names.size() == 1:
		choose_map(names[0])
		return
	if mode() != Modes.ROUNDS:
		Settings.mode_pools[Modes.KEYS[mode()]] = names
	else:
		Settings.shuffle = true
		Settings.pool = names
	Settings.save()
	_bag.clear()
	if _between_matches():
		if not map_name in names:
			show_map(_my_map())
		_tell_map()


## 体力のルールを選ぶ。選べる人と、変わる時はマップと同じ
func choose_rule(tough: bool) -> void:
	if online() and not Net.is_host:
		return
	Settings.tough = tough
	Settings.save()
	if _between_matches():
		_use_my_rule()
		show_map(map_name)  # 的と自分の体力を入れ直す
		_tell_map()


## 体力を選ぶルールの体力を選ぶ。矢印を続けて押す間は待ち、止まってからマップを作り直す
func choose_health(value: int) -> void:
	if online() and not Net.is_host:
		return
	Settings.health = value
	_health_wait.start(0.3)


## 体力を選ぶルールの、ダメージの倍率を選ぶ。試合中なら次のラウンドから変わる
func choose_scales(scales: Array) -> void:
	if not Rules.valid_scales(scales) or (online() and not Net.is_host):
		return
	Settings.scales = scales
	Settings.save()
	if _between_matches():
		_use_my_rule()
		_tell_map()


func _use_my_rule() -> void:
	Rules.use(Settings.rule())
	Rules.scales = Settings.scales.duplicate()


## 人数が少ない側へのハンデを選ぶ。試合中なら次のラウンドから変わる
func choose_handicap(kind: int) -> void:
	if online() and not Net.is_host:
		return
	Settings.handicap = kind
	Settings.save()
	if _between_matches():
		Rules.handicap = kind
		_tell_map()


## キャラを選ぶ。選べる人と、変わる時はマップと同じ。当たり判定も変わるので、必ず全員が同じになる
func choose_character(title: String) -> void:
	if not Characters.valid(title) or (online() and not Net.is_host):
		return
	Settings.character = title
	Settings.save()
	if _between_matches():
		dress(title)
		_tell_map()


## 自分、ほかの人、的、待機画面の全員を、このキャラにする
func dress(title: String) -> void:
	if title == Characters.current:
		return
	Characters.current = title
	for person: Node in get_tree().get_nodes_in_group("people"):
		person.rebuild()
	lobby.stage.show_character()


func can_choose_map() -> bool:
	return not online() or Net.is_host


func _between_matches() -> bool:
	return game.phase in [game.Phase.IDLE, game.Phase.DONE]


func _tell_map() -> void:
	pool = my_pool()
	if online():
		Net.send_event("map", _map_words())


func _map_words() -> Array:
	return [map_name, my_pool(), Settings.rule(), Settings.handicap, Settings.character, mode(), Settings.scales]


## 次のラウンドのマップ。ホストだけが決める。2枚以上選んであれば、全部を1回ずつ使い切るまで同じものは出ない
func next_map() -> String:
	if my_pool().size() == 1:
		return my_pool()[0]
	if _bag.is_empty():
		_bag = my_pool()
		_bag.shuffle()
		if _bag.back() == map_name:  # 続けて同じマップにしない
			_bag.push_front(_bag.pop_back())
	return _bag.pop_back()


# ---- ドアとスイッチ。開け閉めはホストが決める ----

func _use() -> void:
	if player.dead or player.frozen:
		return
	var i := map.find_use(player.eye_position(), player.aim_basis() * Vector3.FORWARD)
	if i < 0:
		return
	if online() and not Net.is_host:
		Net.send_event("use", [game.round_id, i])
	else:
		_decide_use(i)


func _decide_use(i: int) -> void:
	var people := places(0) + places(1)
	var before: bool = map.doors[map.uses[i].doors[0]].is_open
	var open := map.want_use(i, people)
	if open == before:
		Sfx.at("locked", map.uses[i].at[0], 6.0)
		return
	map.set_use(i, open)
	if online():
		Net.send_event("door", [game.round_id, i, open])


## 自分の弾の通り道にある窓と画面を割り、当たった落とし戸を開ける
func _break_by_shot(shot: Dictionary) -> void:
	var parts := {}
	var hatches := {}
	for each: Dictionary in shot.traces:
		for i: int in map.glass_between(each.from, each.end):
			parts[i] = true
		for wall: Object in each.struck:
			if wall.has_meta("breakable"):
				parts[wall.get_meta("breakable")] = true
			elif wall.has_meta("hatch"):
				hatches[wall.get_meta("hatch")] = true
	smash(parts.keys())
	for i: int in hatches:
		if online() and not Net.is_host:
			Net.send_event("knock", [game.round_id, i])
		else:
			_open_hatch(i)


## 撃つと動く仕掛け(uses の shoot)。落とし戸は開くだけで、閉じるのは F
func _open_hatch(i: int) -> void:
	if map.uses[i].get("shoot", false) and not map.doors[map.uses[i].doors[0]].is_open:
		map.set_use(i, true)
		if online():
			Net.send_event("door", [game.round_id, i, true])


func smash_between(from: Vector3, to: Vector3) -> void:
	smash(map.glass_between(from, to))


## 窓へ飛び込んだ。体の幅にかかるガラスを割る
func _crash_through(from: Vector3, to: Vector3) -> void:
	var side := (to - from).cross(Vector3.UP).normalized() * (Player.RADIUS - 0.02)
	var parts := {}
	for off: Vector3 in [Vector3.ZERO, side, -side]:
		for i: int in map.glass_between(from + off, to + off):
			parts[i] = true
	smash(parts.keys())


## 割る。自分の画面ですぐ割れ、試合中ならほかの全員にも伝える
func smash(parts: Array) -> void:
	var fresh := parts.filter(func(i: int) -> bool: return map.breakables[i].smash())
	if not fresh.is_empty() and online() and game.running():
		Net.send_event("smash", [game.round_id, fresh])


## 練習では、投げたグレネードが消えたら補充する
func _refill(_node: Node) -> void:
	if not online() and is_inside_tree():
		player.grenades = player.grenade.per_round


func open_lobby() -> void:
	lobby.show()
	lobby.refresh()
	get_viewport().disable_3d = true  # 隠れているマップは描かない
	Engine.max_fps = mini(_fps_limit, 144) if _fps_limit > 0 else 144
	$HUD.set_menu(false)


func close_lobby() -> void:
	lobby.hide()
	get_viewport().disable_3d = false
	Engine.max_fps = _fps_limit
	$HUD.set_menu(false)


## 試合や練習をやめて待機画面へ。通信は切らない。ホストなら全員で戻り、参加者なら自分だけ抜けて、後から戻れる
func back_to_lobby() -> void:
	if online() and Net.is_host and game.running():
		end_match()
	else:
		if online() and game.running():
			game.stop()
			grenades.clear()
			lobby.away = true
			Net.send_event("away", [true])
		open_lobby()


## 抜けていた試合に戻る。次のラウンドから入る
func rejoin() -> void:
	lobby.away = false
	lobby.waiting_next = true
	Net.send_event("away", [false])
	lobby.refresh()


## ホスト: 試合をやめて、全員を待機画面へ
func end_match() -> void:
	Net.send_event("stop", [])
	_stop_match()


func _stop_match() -> void:
	lobby.waiting_next = false
	lobby.away = false
	if game.running():
		game.stop()
		grenades.clear()
		open_lobby()
	if Net.is_host and online():
		Rules.handicap = Settings.handicap
		_use_my_rule()  # 試合中に選び直した分を、待機画面にも反映する
		dress(Settings.character)
		if (mode() != Modes.ROUNDS or not Settings.shuffle) and map_name != _my_map():
			show_map(_my_map())
		_tell_map()
		Net.clear_ready()
	lobby.refresh()


func _say_ready(on := true) -> void:
	if online():
		if Net.is_host:
			Net.set_member(1, "ready", on)
		else:
			Net.send_event("ready", [on])


func _ask_team() -> void:
	if Net.is_host:
		_change_team(1)
	else:
		Net.send_event("team", [])


## ホスト: チームを移す。移った人は、準備をやり直す
func _change_team(id: int) -> void:
	var to := 1 - Net.team_of(id)
	if not game.running() and to >= 0 and Net.members(to).size() < Net.TEAM_SIZE:
		Net.move_members({id: to})


## 観戦に回る、試合に出る、誰かと交代する。partner は交代する相手。0 なら自分だけ動く
func _ask_seat(partner: int) -> void:
	if Net.is_host:
		_change_seat(1, partner)
	else:
		Net.send_event("seat", [partner])


## ホスト: 交代は、片方が観戦、もう片方が試合に出ているときだけ
func _change_seat(id: int, partner: int) -> void:
	if game.running() or not Net.roster.has(id):
		return
	var from := Net.team_of(id)
	if partner != 0:
		if Net.roster.has(partner) and (from == Net.WATCH) != (Net.team_of(partner) == Net.WATCH):
			Net.move_members({id: Net.team_of(partner), partner: from})
	elif from != Net.WATCH:
		Net.move_members({id: Net.WATCH})
	elif Net.members(Net.smaller_team()).size() < Net.TEAM_SIZE:
		Net.move_members({id: Net.smaller_team()})


func _on_event(title: String, d: Array, who: int) -> void:
	if title == "map" and online() and not Net.is_host and d.size() == 7 and Rules.valid_scales(d[6]) and d[0] is String and d[5] is int and Modes.valid(d[5]) and d[0] in Modes.maps(d[5]) \
			and not Maps.clean(d[1]).is_empty() and d[2] is int and Rules.valid(d[2]) and d[3] is int and Characters.valid(d[4]) and _between_matches():
		pool = Maps.clean(d[1])
		Rules.use(d[2])
		Rules.scales = d[6]
		Rules.handicap = clampi(d[3], 0, Rules.HANDICAPS.size() - 1)
		dress(d[4])
		var change: bool = Modes.current != d[5]
		Modes.use(d[5])
		if change or d[0] != map_name:  # 作り直すと一瞬止まるので、同じなら何もしない
			show_map(d[0])
		lobby.refresh()
	elif title == "use" and online() and Net.is_host and d.size() == 2 and d[0] is int and d[1] is int \
			and d[0] == game.round_id and d[1] >= 0 and d[1] < map.uses.size():
		_decide_use(d[1])
	elif title == "door" and online() and not Net.is_host and d.size() == 3 and d[0] is int and d[1] is int and d[2] is bool \
			and d[0] == game.round_id and d[1] >= 0 and d[1] < map.uses.size():
		map.set_use(d[1], d[2])
	elif title == "knock" and online() and Net.is_host and d.size() == 2 and d[0] is int and d[1] is int \
			and d[0] == game.round_id and d[1] >= 0 and d[1] < map.uses.size():
		_open_hatch(d[1])
	elif title == "smash" and game.running() and d.size() == 2 and d[0] is int and d[1] is Array and d[0] == game.round_id:
		for i: Variant in d[1].slice(0, 64):
			if i is int and i >= 0 and i < map.breakables.size():
				map.breakables[i].smash()
	elif title == "ready" and Net.is_host:
		if not game.running() and d.size() == 1 and d[0] is bool:
			Net.set_member(who, "ready", d[0])
	elif title == "away" and Net.is_host:
		if game.running() and d.size() == 1 and d[0] is bool:
			Net.set_member(who, "away", d[0])
	elif title == "team" and Net.is_host:
		_change_team(who)
	elif title == "seat" and Net.is_host:
		if d.size() == 1 and d[0] is int:
			_change_seat(who, d[0])
	elif title == "begin" and not Net.is_host:
		enter_match()
	elif title == "stop" and not Net.is_host:
		_stop_match()
	elif title == "wait" and not Net.is_host:
		lobby.waiting_next = true
		lobby.refresh()


## 観戦する人のほかの全員の準備ができ、両チームに人がいれば始める。決めるのはホスト
func _check_ready() -> void:
	if not Net.is_host or not online() or game.running() or not play_matches \
			or Net.members(0).is_empty() or Net.members(1).is_empty() \
			or not Net.roster.values().all(func(each: Dictionary) -> bool: return each.ready or each.team == Net.WATCH):
		return
	Net.send_event("begin", [])
	enter_match()
	Net.clear_ready()


func enter_match() -> void:
	lobby.waiting_next = false
	lobby.away = false
	close_lobby()
	game.begin()


func show_map(which: String) -> void:
	if map:
		remove_child(map)
		map.queue_free()
	map_name = which
	map = Maps.make(which)
	map.crowd = func() -> Array: return places(0) + places(1) + drones.flying.values().map(func(each: Node3D) -> Vector3: return each.global_position)
	grenades.clear()
	player.clear_marks()
	add_child(map)
	if not online():
		map.add_practice_targets()
	if map.zone:
		map.zone.captured.connect(_on_captured)
		map.zone.mine = Net.side()
		map.zone.watched = Net.spectating()
		map.zone.duel = duel()
	game.conquest.attach(map)
	map.paint_sides(Net.side())
	player.spawn_at(map.spawn_spot(Net.side(), maxi(0, Net.members(Net.side()).find(Net.my_id()))))


## 部屋に自分以外の誰かがいるか
func online() -> bool:
	return not remotes.is_empty()


## 試合に出るのが2人までか
func duel() -> bool:
	return Net.members(0).size() + Net.members(1).size() <= 2


## チームの、まだ倒れていない人の足元の位置
func places(team: int) -> Array:
	var out := []
	if Net.my_team() == team and not player.dead:
		out.append(player.global_position)
	for id: int in remotes:
		var each: RemotePlayer = remotes[id]
		if Net.team_of(id) == team and each.playing and each.visible and not each.dead:
			out.append(each.global_position)
	return out


## チームの、まだ倒れていない人数
func living(team: int) -> int:
	var count := int(Net.my_team() == team and not player.dead)
	for id: int in remotes:
		count += int(Net.team_of(id) == team and remotes[id].playing and not remotes[id].dead)
	return count


## 名簿に合わせて、人形を増減する
func _on_roster() -> void:
	for id: int in remotes.keys():
		if not Net.roster.has(id):
			remotes[id].queue_free()
			remotes.erase(id)
	for id: int in Net.roster:
		if id != Net.my_id():
			if not remotes.has(id):
				var each := RemotePlayer.new()
				each.id = id
				each.can_hit = game.hittable_enemy
				each.on_hit = game.report_hit
				each.noise.connect(drones.heard.bind(id))
				remotes[id] = each
				add_child(each)
			remotes[id].tag.text = Net.name_of(id) + "\n▼"
			remotes[id].tag.visible = Net.spectating() or Net.team_of(id) == Net.my_team()
			remotes[id].tag.modulate = Color(0.45, 0.8, 1.0) if Net.team_of(id) == Net.side() else Color(1.0, 0.55, 0.5)
			remotes[id].paint(Net.team_of(id) != Net.side())
			if Net.roster[id].away or Net.team_of(id) == Net.WATCH:
				remotes[id].sit_out()
	if map and map.zone:
		map.zone.mine = Net.side()
		map.zone.watched = Net.spectating()
		map.zone.duel = duel()
	lobby.refresh()
	if Net.is_host and online():
		if game.running() and (Net.active_members(0).is_empty() or Net.active_members(1).is_empty()):
			end_match()  # 片方のチームに、試合に出る人がいなくなった
		_check_ready()


func _on_joined() -> void:
	player.can_third_person = false
	Modes.use(mode() if Net.is_host else Modes.ROUNDS)
	show_map(_my_map() if Net.is_host else "arena")
	if Net.is_host:
		Rules.handicap = Settings.handicap
		_use_my_rule()
		dress(Settings.character)
		_bag.clear()
		_tell_map()
	if not play_matches:
		close_lobby()
		return
	open_lobby()
	if auto_ready:
		_say_ready()


## 1人増えるたび。ホストは、いまのマップと、試合中ならそのことを伝える
func _on_someone(id: int) -> void:
	Sfx.own("zone_open", -4.0)
	if Net.is_host and remotes.size() > 1:  # 最初の1人には _on_joined で伝えてある
		Net.send_event_to(id, "map", _map_words())
		if game.running():
			Net.send_event_to(id, "wait", [])


func _on_left() -> void:
	game.stop()
	lobby.waiting_next = false
	lobby.away = false
	player.can_third_person = true
	Rules.handicap = Settings.handicap
	_use_my_rule()
	dress(Settings.character)
	Modes.use(mode())
	show_map(_my_map())
	open_lobby()


# ---- 観戦。倒れた後は味方を、観戦に回った人は両チームを見る ----

func _update_watch(delta: float) -> void:
	if not player.dead or not game.running():
		player.watching = null
		_watch_wait = 0.0 if Net.spectating() else 1.2  # 倒れる様子を見せてから
		return
	_watch_wait -= delta
	if _watch_wait <= 0.0 and (not is_instance_valid(player.watching) or player.watching.dead or not player.watching.playing):
		_watch_next()


func _watch_next() -> void:
	if _watch_wait > 0.0:
		return
	var friends := remotes.values().filter(func(each: RemotePlayer) -> bool:
		return (Net.spectating() or Net.team_of(each.id) == Net.my_team()) and each.playing and each.visible and not each.dead)
	if friends.is_empty():
		return  # 全滅。最後に見ていた所のまま
	player.watching = friends[(friends.find(player.watching) + 1) % friends.size()]


## 1人用: 少し待って最初から。対戦での勝敗は match.gd が決める
func _on_captured(_who: int) -> void:
	await get_tree().create_timer(2.0).timeout
	if not online() and map.zone and map.zone.winner >= 0:
		restart_practice()


func restart_practice() -> void:
	player.respawn()
	grenades.clear()
	map.reset_doors()
	game.conquest.restart()
	if map.zone:
		map.zone.restart()


func _physics_process(delta: float) -> void:
	_tick += 1
	_update_watch(delta)
	if online():
		var entering: bool = Modes.respawning() and game.running() and player.life == 0  # 途中から入る所。まだ体がない
		if _tick % SEND_EVERY == 0 and not lobby.visible and not Net.spectating() and not entering:
			_seq += 1
			Net.send_state(player.snapshot().pack(_seq))
	elif Settings.mouse_held():
		map.time += delta
		if Modes.respawning():
			game.conquest.practice_tick(delta)
		elif map.zone:
			map.zone.tick(delta, [player.global_position])
	if not online() or Net.is_host and game.hittable():
		for i: int in map.expired(delta):  # 時間がたつと元に戻る仕掛け
			if map.want_use(i, places(0) + places(1)) != map.doors[map.uses[i].doors[0]].is_open:
				_decide_use(i)

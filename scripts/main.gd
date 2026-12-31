extends Node3D
## 全体の進行。マップの切り替え、相手の人形、自分の状態の送信。

const RemotePlayer := preload("res://scripts/net/remote_player.gd")
const Player := preload("res://scripts/player/player.gd")
const MapBase := preload("res://scripts/map/map_base.gd")
const Match := preload("res://scripts/match/match.gd")
const Lobby := preload("res://scripts/ui/lobby.gd")
const SEND_EVERY := 2  # 物理120Hzの2回に1回 = 60Hz
const Rules := preload("res://scripts/match/rules.gd")
const Maps := preload("res://scripts/map/maps.gd")
const Grenades := preload("res://scripts/weapons/grenades.gd")

@onready var player: Player = $Player
var map: MapBase
var map_name := ""
var shuffle := false      # つないでいる部屋が、ラウンドごとにマップを変えるか
var _bag: Array = []      # まだ出ていないマップ
var remote: RemotePlayer
var game := Match.new()
var lobby := Lobby.new()
var grenades := Grenades.new()
var auto_ready := false   # true なら、つながったらすぐ準備OKにする(テスト用)
var play_matches := true  # false なら、つないでも試合を始めない(通信だけのテスト用)
var _ready_flags := [false, false]  # 自分、相手
var _fps_limit := 0
var _seq := 0
var _tick := 0


func _ready() -> void:
	add_child(game)
	game.setup(self)
	add_child(grenades)
	grenades.setup(self)
	grenades.hit.connect($HUD.show_hit)
	grenades.child_exiting_tree.connect(_refill)
	player.used.connect(_use)
	Net.opponent_joined.connect(_on_joined)
	Net.opponent_left.connect(_on_left)
	player.weapon.fired.connect(func(shot: Dictionary) -> void:
		Net.send_shot(PackedVector3Array(shot.traces.map(func(t: Dictionary) -> Vector3: return t.end)), player.weapon.data.model))
	player.respawn_pressed.connect(func() -> void:
		if remote:  # 対戦中に位置を戻せると不公平。試合後だけ「もう一度」になる
			game.rematch()
		else:
			restart_practice())
	Net.event_received.connect(_on_event)
	Rules.tough = Settings.tough
	apply_loadout()
	show_map(_my_map())
	add_child(lobby)
	lobby.loadout_changed.connect(apply_loadout)
	lobby.map_chosen.connect(choose_map)
	lobby.shuffle_chosen.connect(choose_shuffle)
	lobby.rule_chosen.connect(choose_rule)
	lobby.practice_pressed.connect(close_lobby)
	lobby.ready_pressed.connect(_say_ready)
	lobby.settings_pressed.connect(func() -> void: $HUD.set_menu(true))
	_fps_limit = Engine.max_fps
	open_lobby()


## 自分が選んでいるマップ。知らない名前なら本番マップ
func _my_map() -> String:
	return Settings.map if Settings.map in Maps.playable() else "arena"


## 装備の変更。試合中も、その場で替わる
func apply_loadout() -> void:
	player.choose(Settings.primary, Settings.sidearm, not lobby.visible)
	if lobby.visible:
		player.respawn()


## マップを選ぶ。対戦では部屋を作った側だけが選べて、相手にも伝わる。試合中なら次のラウンドから替わる
func choose_map(which: String) -> void:
	if not Maps.LIST.has(which) or (remote and (not Net.is_host or which == "range")):
		return
	if which != "range":
		Settings.map = which
		if remote or lobby.visible:  # 練習中に場所を替えただけなら、対戦の選び方は変えない
			Settings.shuffle = false
		Settings.save()
	if not _between_matches():
		return
	show_map(which)
	_tell_map()


## ラウンドごとにマップを変えるようにする
func choose_shuffle() -> void:
	if remote and not Net.is_host:
		return
	Settings.shuffle = true
	Settings.save()
	if _between_matches():
		_tell_map()


## 体力のルールを選ぶ。選べる人と、変わる時はマップと同じ
func choose_rule(tough: bool) -> void:
	if remote and not Net.is_host:
		return
	Settings.tough = tough
	Settings.save()
	if _between_matches():
		Rules.tough = tough
		show_map(map_name)  # 的と自分の体力を入れ直す
		_tell_map()


func can_choose_map() -> bool:
	return remote == null or Net.is_host


func _between_matches() -> bool:
	return game.phase in [game.Phase.IDLE, game.Phase.DONE]


func _tell_map() -> void:
	shuffle = Settings.shuffle
	if remote:
		Net.send_event("map", [map_name, shuffle, Settings.tough])


## 次のラウンドのマップ。ホストだけが決める。変える設定なら、全部を1回ずつ使い切るまで同じものは出ない
func next_map() -> String:
	if not Settings.shuffle:
		return _my_map()
	if _bag.is_empty():
		_bag = Maps.playable()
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
	if remote and not Net.is_host:
		Net.send_event("use", [game.round_id, i])
	else:
		_decide_use(i)


func _decide_use(i: int) -> void:
	var people := [player.global_position]
	if remote:
		people.append(remote.global_position)
	var before: bool = map.doors[map.uses[i].doors[0]].is_open
	var open := map.want_use(i, people)
	if open == before:
		Sfx.at("locked", map.uses[i].at[0], 6.0)
		return
	map.set_use(i, open)
	if remote:
		Net.send_event("door", [game.round_id, i, open])


## 練習では、投げたグレネードが消えたら補充する
func _refill(_node: Node) -> void:
	if not remote and is_inside_tree():
		player.grenades = player.grenade.per_round


func open_lobby() -> void:
	lobby.show()
	lobby.set_ready(_ready_flags[0], _ready_flags[1])
	get_viewport().disable_3d = true  # 隠れているマップは描かない
	Engine.max_fps = mini(_fps_limit, 144) if _fps_limit > 0 else 144
	$HUD.set_menu(false)


func close_lobby() -> void:
	lobby.hide()
	get_viewport().disable_3d = false
	Engine.max_fps = _fps_limit
	$HUD.set_menu(false)


## 試合や練習をやめて待機画面へ。対戦中なら接続も切る
func back_to_lobby() -> void:
	if remote:
		Net.leave()  # _on_left が待機画面を開く
	else:
		open_lobby()


func _say_ready() -> void:
	if not remote or _ready_flags[0]:
		return
	_ready_flags[0] = true
	Net.send_event("ready", [])
	_check_ready()


func _on_event(title: String, d: Array) -> void:
	if title == "map" and remote and not Net.is_host and d.size() == 3 and d[0] is String and d[0] in Maps.playable() \
			and d[1] is bool and d[2] is bool and _between_matches():
		shuffle = d[1]
		Rules.tough = d[2]
		show_map(d[0])
		lobby.refresh()
	elif title == "use" and remote and Net.is_host and d.size() == 2 and d[0] is int and d[1] is int \
			and d[0] == game.round_id and d[1] >= 0 and d[1] < map.uses.size():
		_decide_use(d[1])
	elif title == "door" and remote and not Net.is_host and d.size() == 3 and d[0] is int and d[1] is int and d[2] is bool \
			and d[0] == game.round_id and d[1] >= 0 and d[1] < map.uses.size():
		map.set_use(d[1], d[2])
	if title == "ready" and remote and not game.running():
		_ready_flags[1] = true
		_check_ready()


func _check_ready() -> void:
	lobby.set_ready(_ready_flags[0], _ready_flags[1])
	if _ready_flags[0] and _ready_flags[1]:
		close_lobby()
		game.begin()


func show_map(which: String) -> void:
	if map:
		remove_child(map)
		map.queue_free()
	map_name = which
	map = Maps.make(which)
	grenades.clear()
	add_child(map)
	if not remote:
		map.add_practice_targets()
	if map.zone:
		map.zone.captured.connect(_on_captured)
	player.spawn_at(map.spawns[1 if remote and not Net.is_host else 0])


func _on_joined() -> void:
	if remote:
		remote.queue_free()
	remote = RemotePlayer.new()
	remote.can_hit = game.hittable
	remote.on_hit = game.report_hit
	add_child(remote)
	player.can_third_person = false
	show_map(_my_map() if Net.is_host else "arena")
	if Net.is_host:
		Rules.tough = Settings.tough
		_bag.clear()
		_tell_map()
	_ready_flags = [false, false]
	if not play_matches:
		close_lobby()
		return
	open_lobby()
	Sfx.own("zone_open", -4.0)
	if auto_ready:
		_say_ready()


func _on_left() -> void:
	game.stop()
	if remote:
		remote.queue_free()
		remote = null
		player.can_third_person = true
		Rules.tough = Settings.tough
		show_map(_my_map())
		_ready_flags = [false, false]
		open_lobby()


## 1人用: 少し待って最初から。対戦での勝敗は match.gd が決める
func _on_captured(_who: int) -> void:
	await get_tree().create_timer(2.0).timeout
	if not remote and map.zone and map.zone.winner >= 0:
		restart_practice()


func restart_practice() -> void:
	player.respawn()
	grenades.clear()
	map.reset_doors()
	if map.zone:
		map.zone.restart()


func _physics_process(delta: float) -> void:
	_tick += 1
	if remote:
		if _tick % SEND_EVERY == 0:
			_seq += 1
			Net.send_state(player.snapshot().pack(_seq))
	elif map.zone and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		map.zone.tick(delta, [player.global_position])

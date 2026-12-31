extends Node3D
## 全体の進行。マップの切り替え、相手の人形、自分の状態の送信。

const RemotePlayer := preload("res://scripts/net/remote_player.gd")
const Player := preload("res://scripts/player/player.gd")
const MapBase := preload("res://scripts/map/map_base.gd")
const Match := preload("res://scripts/match/match.gd")
const Lobby := preload("res://scripts/ui/lobby.gd")
const SEND_EVERY := 2  # 物理120Hzの2回に1回 = 60Hz
const MAPS := {
	"range": "res://scenes/maps/test_room.tscn",
	"arena": "res://scenes/maps/arena_02.tscn",
	"small": "res://scenes/maps/arena_01.tscn",
}

@onready var player: Player = $Player
var map: MapBase
var map_name := ""
var remote: RemotePlayer
var game := Match.new()
var lobby := Lobby.new()
var auto_ready := false   # true なら、つながったらすぐ準備OKにする(テスト用)
var play_matches := true  # false なら、つないでも試合を始めない(通信だけのテスト用)
var _ready_flags := [false, false]  # 自分、相手
var _fps_limit := 0
var _seq := 0
var _tick := 0


func _ready() -> void:
	add_child(game)
	game.setup(self)
	Net.opponent_joined.connect(_on_joined)
	Net.opponent_left.connect(_on_left)
	player.weapon.fired.connect(func(shot: Dictionary) -> void: Net.send_shot(shot.end, player.weapon.slot))
	player.respawn_pressed.connect(func() -> void:
		if remote:  # 対戦中に位置を戻せると不公平。試合後だけ「もう一度」になる
			game.rematch()
		else:
			restart_practice())
	Net.event_received.connect(_on_event)
	show_map("arena")
	add_child(lobby)
	lobby.practice_pressed.connect(close_lobby)
	lobby.ready_pressed.connect(_say_ready)
	lobby.settings_pressed.connect(func() -> void: $HUD.set_menu(true))
	_fps_limit = Engine.max_fps
	open_lobby()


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


func _on_event(title: String, _data: Array) -> void:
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
	map = load(MAPS[which]).instantiate()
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
	show_map("arena")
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
		show_map(map_name)
		_ready_flags = [false, false]
		open_lobby()


## 1人用: 少し待って最初から。対戦での勝敗は match.gd が決める
func _on_captured(_who: int) -> void:
	await get_tree().create_timer(2.0).timeout
	if not remote and map.zone and map.zone.winner >= 0:
		restart_practice()


func restart_practice() -> void:
	player.respawn()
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

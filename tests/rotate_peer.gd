extends Node
## 2つのプロセスで、ラウンドごとのマップ変更が両方の画面で合うか調べる片方。rotate_check.py が起動する。
## 引数: 役(host/join) ポート 記録先。どのラウンドも時間切れで終わる。
## 1〜14:ラウンドごとに変わる 15〜16:ホストが試合中に「二階と窓」を選ぶ 17:また変わるようにする

var main: Node
var host := false
var log_file: FileAccess


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	host = a[0] == "host"
	log_file = FileAccess.open(a[2], FileAccess.WRITE)
	Net.sim_delay = 0.04
	Net.sim_jitter = 0.01
	Net.sim_loss = 0.03
	Settings.read_only = true
	Settings.primary = 0
	Settings.sidearm = 0
	Settings.map = "lab" if host else "open"
	Settings.shuffle = host
	var c: Resource = load("res://data/match.tres")
	c.round_time = 0.5
	c.first_freeze_time = 0.6
	c.map_freeze_time = 0.5
	c.freeze_time = 0.3
	c.round_end_time = 0.25
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	add_child(main)
	main.game.phase_changed.connect(_on_phase)
	if host:
		Net.host_ip(int(a[1]))
	else:
		Net.opponent_joined.connect(_lobby, CONNECT_DEFERRED)
		await get_tree().create_timer(0.5).timeout
		Net.join_ip("127.0.0.1", int(a[1]))
	if host:
		await Net.opponent_joined
		await get_tree().create_timer(0.3).timeout
		main._say_ready()
	get_tree().create_timer(38.0).timeout.connect(func() -> void: get_tree().quit(2))


func _lobby() -> void:
	await get_tree().create_timer(0.6).timeout
	line(["lobby", main.map_name, main.shuffle, main.lobby._map.get_item_text(main.lobby._map.selected)])
	main._say_ready()


func line(parts: Array) -> void:
	log_file.store_line(",".join(parts.map(func(v: Variant) -> String: return str(v))))
	log_file.flush()


func _on_phase(phase: int) -> void:
	var game: Node = main.game
	var id: int = game.round_id
	if phase == game.Phase.FREEZE and id > 0:
		var at: Vector3 = main.player.global_position
		line(["start", id, main.map_name, snappedf(at.x, 0.1), snappedf(at.z, 0.1), game.headline().contains(main.Maps.LIST[main.map_name][0])])
	elif phase == game.Phase.LIVE:
		line(["live", id, "%.4f" % Time.get_unix_time_from_system()])
		if id == 18:
			if not host:
				main.back_to_lobby()
			await get_tree().create_timer(0.8).timeout
			line(["back", main.map_name, main.lobby.visible])
			get_tree().quit()
		await get_tree().create_timer(0.15).timeout
		if host and id == 14:
			main.choose_map("tower")
		elif host and id == 16:
			main.choose_shuffle()
		elif not host and id == 3:
			main.choose_map("small")  # 参加側は変えられない
		line(["mid", id, main.map_name])

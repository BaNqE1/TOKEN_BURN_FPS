extends Node
## 2つのプロセスで、ラウンドごとのマップ変更が両方の画面で合うか調べる片方。rotate_check.py が起動する。
## 引数: 役(host/join) ポート 記録先。どのラウンドも時間切れで終わる。
## 1〜14:選んだ7枚の中でラウンドごとに変わる 15〜16:ホストが試合中に「本番マップ」と体力350を選び、15でショットガンを撃つ 17〜18:2枚を選び直す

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
	Settings.primary = 3 if host else 0
	Settings.sidearm = 0
	Settings.map = "lab" if host else "open"
	Settings.shuffle = host
	Settings.pool = ["town", "heli", "depot", "lab", "open", "twin", "small"]
	Settings.tough = false
	Settings.health = 350 if host else 300
	Settings.handicap = 0
	Settings.character = "miyu" if host else "arona"
	var c: Resource = load("res://data/match.tres")
	c.round_time = 0.5
	c.first_freeze_time = 0.6
	c.map_freeze_time = 0.5
	c.freeze_time = 0.3
	c.round_end_time = 0.25
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	add_child(main)
	Net.shot_received.connect(func(_who: int, ends: PackedVector3Array, kind: int) -> void: line(["shot", ends.size(), kind]))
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
	line(["lobby", main.map_name, main.pool.size(), main.lobby._map.text])
	line(["lobby_dress", main.Characters.current, main.lobby._character.disabled, main.lobby.stage._people[1]._figure.title])
	main._say_ready()


func line(parts: Array) -> void:
	log_file.store_line(",".join(parts.map(func(v: Variant) -> String: return str(v))))
	log_file.flush()


func _on_phase(phase: int) -> void:
	var game: Node = main.game
	var id: int = game.round_id
	if phase == game.Phase.FREEZE and id > 0:
		var at: Vector3 = main.player.global_position
		line(["start", id, main.map_name, snappedf(at.x, 0.1), snappedf(at.z, 0.1), game.headline().contains(main.Maps.LIST[main.map_name][0]),
				main.player.health, main.remote.health, main.player._effects._marks.size(),
				main.Characters.current, main.remote._figure.title, main.player._dummy._figure.title, main.remote._radius.head])
	elif phase == game.Phase.LIVE:
		line(["live", id, "%.4f" % Time.get_unix_time_from_system()])
		main.player._effects.show_shot({"marks": [[Vector3(0, 1, 0), Vector3.UP]], "end": Vector3.ZERO, "dir": Vector3.DOWN}, Vector3.UP)
		line(["marks", main.player._effects._marks.size()])
		if id == 18:
			if not host:
				Net.leave()
			await get_tree().create_timer(0.8).timeout
			line(["back", main.map_name, main.lobby.visible])
			line(["dress", main.Characters.current])
			get_tree().quit()
		load("res://data/match.tres").round_time = 1.6 if id == 14 else 0.5  # 撃ち合う15だけ長くする
		if id == 15:
			await _shotgun()
			return
		await get_tree().create_timer(0.15).timeout
		if host and id == 14:
			main.choose_map("arena")
			main.choose_rule(true)
			main.choose_character("saori")
		elif host and id == 16:
			main.choose_pool(["town", "heli", "nowhere"])
			main.choose_rule(false)
		elif not host and id == 3:
			main.choose_character("aru")
			main.choose_map("small")  # 参加側は変えられない
		line(["mid", id, main.map_name])


func _shotgun() -> void:
	var player: Node = main.player
	player.global_position = Vector3(-4.5 if host else 4.5, 0.01, 2.6)
	await get_tree().create_timer(0.5).timeout
	if host:
		player.cmd.ads = true
		var to: Vector3 = main.remote.parts.chest.global_position - player.eye_position()
		player.yaw = atan2(-to.x, -to.z)
		player.pitch = asin(to.normalized().y)
		await get_tree().create_timer(0.4).timeout
		player.cmd.fire_pressed = true
		await get_tree().physics_frame
		await get_tree().physics_frame
		player.cmd.fire_pressed = false
		player.cmd.ads = false
	else:
		await get_tree().create_timer(0.4).timeout
	await get_tree().create_timer(0.35).timeout
	line(["hurt", "%.2f" % (main.remote.health if host else player.health), player.dead or main.remote.dead])
	line(["mid", 15, main.map_name])

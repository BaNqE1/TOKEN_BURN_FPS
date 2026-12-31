extends "res://tests/team_peer.gd"
## 3人(2対1)で待機画面から始めるテストの1つ。odd_check.py が起動する。引数は team_peer.gd と同じ
## チームは選ばず、入った順に任せる。0と2がA、1がB
## 1:1人側が2人とも倒す 2:ハンデを付ける。体力が2倍の1人側を、2人側が頭の1発で倒す 3:1人側がエリアを取る


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	me = int(a[0])
	log_file = FileAccess.open(a[2], FileAccess.WRITE)
	Net.sim_delay = float(a[3]) / 1000.0
	Net.sim_jitter = float(a[4]) / 1000.0
	Net.sim_loss = float(a[5])
	var c: Resource = load("res://data/match.tres")
	c.round_time = 12.0
	c.first_freeze_time = 1.5
	c.freeze_time = 0.5
	c.round_end_time = 0.6
	c.zone_appear_time = 2.5
	c.zone_hold_time = 0.8
	Settings.read_only = true
	Settings.primary = 0
	Settings.sidearm = 0
	Settings.map = "arena"
	Settings.shuffle = false
	Settings.tough = false
	Settings.handicap = 0
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	add_child(main)
	game = main.game
	game.phase_changed.connect(_on_phase)
	game.round_ended.connect(func(winner: int, reason: String) -> void:
		line(["end", game.round_id, winner, reason, game.score[0], game.score[1]])
		if game.round_id == 1 and me == 0:
			main.choose_handicap(3)
		if game.round_id == 3:
			await wait(0.3)
			game.stop()
			line(["after", main.Rules.max_health(1), main.map.zone.hold_time(1)])
			await wait(1.0)
			get_tree().quit())
	get_tree().create_timer(28.0).timeout.connect(func() -> void: get_tree().quit(2))
	if me == 0:
		Net.host_ip(int(a[1]))
	else:
		await wait(0.6 * me)
		Net.join_ip("127.0.0.1", int(a[1]))
	while Net.roster.size() < 3:
		await wait(0.05)
	await wait(0.5)
	line(["teams", " ".join(Net.roster.values().map(func(m: Dictionary) -> String: return m.name + "AB"[m.team]))])
	main._say_ready()


func _on_phase(phase: int) -> void:
	if phase == game.Phase.FREEZE and game.round_id > 0:
		line(["start", game.round_id, main.living(0), main.living(1)])
		line(["help", game.round_id, healths(), "%.2f" % main.map.zone.hold_time(0), "%.2f" % main.map.zone.hold_time(1)])
	if phase != game.Phase.LIVE:
		return
	main.player.global_position = [Vector3(-4.5, 0.01, 2.6), Vector3(4.5, 0.01, 2.6), Vector3(-5.2, 0.01, 1.6)][me]
	match game.round_id:
		1:
			await wait(0.8)
			if me == 1:
				await shoot(0, "head", 1)
				await wait(0.8)
				line(["one", game.running(), main.living(0), main.living(1)])
				await shoot(2, "head", 1)
		2:
			await wait(0.8)
			if me == 0:
				await shoot(1, "chest", 1)  # 2発目は反動で頭に当たることがある
			await wait(0.8 if me != 0 else 0.2)
			line(["hurt", healths()])
			if me == 2:
				await shoot(1, "head", 1)
		3:
			if me == 1:
				main.player.global_position = Vector3(0, 0.01, 0)

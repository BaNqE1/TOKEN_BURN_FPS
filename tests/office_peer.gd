extends "res://tests/team_peer.gd"
## オフィスで、割れた窓と落とし戸が3人の画面で合うか調べる1つ。office_check.py が起動する。引数は team_peer.gd と同じ
## 1ラウンド目: 1が窓と画面を撃つ、2が落とし戸を撃って開ける、1が別の落とし戸を F で開ける、0が撃って勝つ
## 2ラウンド目: 全部元に戻っている


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	me = int(a[0])
	log_file = FileAccess.open(a[2], FileAccess.WRITE)
	Net.sim_delay = float(a[3]) / 1000.0
	Net.sim_jitter = float(a[4]) / 1000.0
	Net.sim_loss = float(a[5])
	var c: Resource = load("res://data/match.tres")
	c.round_time = 20.0
	c.first_freeze_time = 1.5
	c.freeze_time = 0.5
	c.round_end_time = 0.6
	c.zone_appear_time = 15.0
	Settings.read_only = true
	Settings.primary = 0
	Settings.sidearm = 0
	Settings.map = "office"
	Settings.shuffle = false
	Settings.tough = false
	Settings.handicap = 0
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	add_child(main)
	game = main.game
	game.phase_changed.connect(_on_phase)
	get_tree().create_timer(30.0).timeout.connect(func() -> void: get_tree().quit(2))
	if me == 0:
		Net.host_ip(int(a[1]))
	else:
		await wait(0.6 * me)
		Net.join_ip("127.0.0.1", int(a[1]))
	while Net.roster.size() < 3:
		await wait(0.05)
	await wait(0.8)
	main._say_ready()


func state(title: String) -> void:
	var map: Node3D = main.map
	line([title, main.map_name, " ".join(range(map.breakables.size()).filter(func(i: int) -> bool: return map.breakables[i].broken)),
			"".join(map.doors.map(func(d: Node) -> String: return "1" if d.is_open else "0"))])


func aim_fire(spot: Vector3) -> void:
	var player: Node = main.player
	var to: Vector3 = spot - player.eye_position()
	player.yaw = atan2(-to.x, -to.z)
	player.pitch = asin(to.normalized().y)
	await get_tree().physics_frame
	player.cmd.fire_pressed = true
	player.cmd.fire = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.cmd.fire_pressed = false
	player.cmd.fire = false


func _on_phase(phase: int) -> void:
	if phase != game.Phase.LIVE:
		return
	if game.round_id == 2:
		await wait(0.4)
		state("second")
		await wait(0.5)
		get_tree().quit()
		return
	if game.round_id != 1:
		return
	var player: Node = main.player
	player.global_position = [Vector3(-4.0, 0.01, 3.9), Vector3(-18.0, 0.01, -6.2), Vector3(9.8, 3.01, -5.4)][me]
	await wait(0.6)
	if me == 1:
		await aim_fire(Vector3(-16, 1.6, -6.2))
	elif me == 2:
		await aim_fire(Vector3(10.0, 2.97, -6.9))
	await wait(0.8)
	if me == 1:
		player.global_position = Vector3(-9.6, 3.01, -5.9)
		player.yaw = 0.0
		await wait(0.2)
		player.used.emit()
	else:
		await wait(0.2)
	await wait(0.9)
	state("first")
	player.global_position = [Vector3(-7.0, 3.01, 0.5), Vector3(-7.0, 3.01, -2.0), Vector3(7.0, 3.01, 0)][me]
	await wait(0.9)
	if me == 0:
		await shoot(1, "head", 1)

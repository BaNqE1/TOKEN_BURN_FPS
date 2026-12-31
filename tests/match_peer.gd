extends Node
## 2つのプロセスで試合を通すテストの片方。match_check.py が起動して記録を比べる。
## 引数: 役(host/join) ポート 記録先 遅延ms 揺れms 欠落率
## 1:ホストが頭 2:参加側が胴 3:同時に頭 4:1発当てて時間切れ 5:参加側が制圧 6:せめぎ合いの後ホストが制圧 7:ホストが頭で優勝 8:再戦

var main: Node
var game: Node
var log_file: FileAccess
var live_at := 0.0
var host := false
var shots := 0
var finished := false  # 1試合目が終わったか


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	host = a[0] == "host"
	log_file = FileAccess.open(a[2], FileAccess.WRITE)
	Net.sim_delay = float(a[3]) / 1000.0
	Net.sim_jitter = float(a[4]) / 1000.0
	Net.sim_loss = float(a[5])
	var c: Resource = load("res://data/match.tres")
	c.win_score = 3
	c.round_time = 3.0
	c.first_freeze_time = 1.5
	c.freeze_time = 0.5
	c.round_end_time = 0.5
	c.zone_appear_time = 0.6
	c.zone_hold_time = 0.6
	Settings.read_only = true  # 手元の設定に左右されず、書き換えもしない
	Settings.primary = 0
	Settings.sidearm = 0
	Settings.map = "arena"
	Settings.shuffle = false
	Settings.tough = false
	Settings.handicap = 0
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	main.auto_ready = not host
	if host:
		Net.opponent_joined.connect(_ready_late, CONNECT_DEFERRED)
	add_child(main)
	game = main.game
	game.phase_changed.connect(_on_phase)
	game.round_ended.connect(_on_end)
	game.felled.connect(func(who: int, victim: int, part: String, info: int) -> void:
		log_file.store_line("fell,%d,%d,%d,%s,%d" % [game.round_id, int(who == 1), int(victim == 1), part, info])
		log_file.flush())
	main.player.weapon.fired.connect(func(_s: Dictionary) -> void: shots += 1)
	if host:
		Net.host_ip(int(a[1]))
	else:
		await get_tree().create_timer(0.5).timeout
		Net.join_ip("127.0.0.1", int(a[1]))
	get_tree().create_timer(38.0).timeout.connect(func() -> void: get_tree().quit(2))


## 片方だけの準備では始まらない。ホストが遅れて準備すると始まる
func _ready_late() -> void:
	await get_tree().create_timer(0.7).timeout
	line(["wait", main.lobby.visible, game.running(), Net.roster[main.remote.id].ready])
	main._say_ready()


## 試合中に片方が待機画面へ戻ると、2人とも戻り、通信は切れない
func _leave_check() -> void:
	line(["play", main.lobby.visible])
	await get_tree().create_timer(0.4).timeout
	if not host:
		main.back_to_lobby()
	await get_tree().create_timer(0.8).timeout
	line(["back", main.lobby.visible, game.running(), main.remote == null, Net.active()])
	log_file.close()
	await get_tree().create_timer(1.0).timeout  # 先に終わると、相手の記録に「切れた」と写る
	get_tree().quit()


func line(parts: Array) -> void:
	log_file.store_line(",".join(parts.map(func(v: Variant) -> String: return str(v))))


func _on_phase(phase: int) -> void:
	if phase == game.Phase.FREEZE and game.round_id > 0:
		line(["start", game.round_id, game.score[0], game.score[1], snappedf(main.player.global_position.x, 0.1),
				main.player.health, main.remote.health, main.player.weapon.ammo])
	if phase == game.Phase.LIVE:
		live_at = Net.now()
		shots = 0
		line(["live", game.round_id, "%.4f" % Time.get_unix_time_from_system()])
		main.player.global_position = Vector3(-4.5 if host else 4.5, 0.01, 2.6)  # エリアの外で、間に壁がない所


func _on_end(winner: int, reason: String) -> void:
	line(["end", game.round_id, winner, reason, game.score[0], game.score[1], "%.2f" % main.player.health,
			"%.2f" % main.remote.health, main.player.dead, main.remote.dead, shots, game.phase == game.Phase.DONE,
			"%.2f" % main.map.zone.progress[0]])
	log_file.flush()
	if game.phase == game.Phase.DONE:
		finished = true
		await get_tree().create_timer(0.6).timeout
		if not host:
			main.player.respawn_pressed.emit()  # T を押したのと同じ


func _physics_process(_delta: float) -> void:
	if game.phase != game.Phase.LIVE or main.remote == null:
		return
	if finished:  # 再戦の1ラウンド目が始まった
		if log_file.is_open():
			log_file.flush()
			set_physics_process(false)
			_leave_check()
		return
	var t := Net.now() - live_at
	var player: Node = main.player
	var c: RefCounted = player.cmd
	c.fire = false
	c.fire_pressed = false
	c.ads = true
	c.move = Vector2.ZERO
	match game.round_id:
		1, 7:
			if host:
				shoot("head", t > 0.6 and shots == 0)
		2:
			if not host:
				shoot("belly", t > 0.6)
		3:
			shoot("head", t > 0.8 and shots == 0)
		4:
			if host:
				shoot("belly", t > 0.6 and shots == 0)
		5:
			if not host:
				player.global_position = Vector3(1.0, 0.01, 0)
		6:
			if host or t < 1.6:
				player.global_position = Vector3(-1.0 if host else 1.0, 0.01, 0)
			else:
				player.global_position = Vector3(4.5, 0.01, 0)


func shoot(part: String, fire: bool) -> void:
	var player: Node = main.player
	var goal: Vector3 = main.remote.parts[part].global_position
	var to: Vector3 = goal - player.eye_position()
	player.yaw = atan2(-to.x, -to.z)
	player.pitch = asin(to.normalized().y) - deg_to_rad(player.weapon.recoil.y)
	player.cmd.fire = fire

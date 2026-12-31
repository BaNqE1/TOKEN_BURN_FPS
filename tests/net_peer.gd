extends Node
## 2つのプロセスで動かす通信テストの片方。net_check.py が起動して記録を比べる。
## 引数: 役(host/join) ポート 記録先 遅延ms 揺れms 欠落率

const TIME := 7.0
var main: Node
var log_file: FileAccess
var began := -1.0
var left := false
var sent := 0
var got := 0
var steps := 0


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	log_file = FileAccess.open(a[2], FileAccess.WRITE)
	Net.sim_delay = float(a[3]) / 1000.0
	Net.sim_jitter = float(a[4]) / 1000.0
	Net.sim_loss = float(a[5])
	Settings.read_only = true
	Settings.primary = 0
	Settings.sidearm = 0
	Settings.map = "arena"
	Settings.shuffle = false
	Settings.tough = false
	Settings.handicap = 0
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	main.play_matches = false
	add_child(main)
	Net.opponent_joined.connect(func() -> void:
		# 動きを比べやすいように、障害物のない射撃場の端で動かす
		main.show_map("range")
		var side := -1.0 if Net.is_host else 1.0
		main.player.spawn_at(Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3(8 * side, 0.01, 6.5)))
		began = Net.now())
	main.get_node("Player").weapon.fired.connect(func(_s: Dictionary) -> void: sent += 1)
	Net.shot_received.connect(func(_who: int, _e: PackedVector3Array, _slot: int) -> void: got += 1)
	Net.opponent_left.connect(func() -> void: left = true)
	if a[0] == "host":
		Net.host_ip(int(a[1]))
	else:
		await get_tree().create_timer(0.5).timeout
		Net.join_ip("127.0.0.1", int(a[1]))
	get_tree().create_timer(20.0).timeout.connect(func() -> void: get_tree().quit(2))


func _write(kind: String, at: Vector3, yaw: float, eye: float, lean: float) -> void:
	log_file.store_line("%s,%.6f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.6f" % [kind,
			Time.get_unix_time_from_system(), at.x, at.y, at.z, yaw, eye, lean,
			Engine.get_physics_frames() / 120.0])


func _physics_process(_delta: float) -> void:
	if began < 0.0:
		return
	var player: Node = main.player
	var t := Net.now() - began
	# 切り返し、ダッシュ、スライディング、ジャンプ、リーンを混ぜる
	var c: RefCounted = player.cmd
	c.move = Vector2(1.0 if fmod(t, 0.8) < 0.4 else -1.0, 0.0) if t < 2.5 else Vector2(0, 1)
	c.lean = sin(t * 4.0) if t < 2.5 else 0.0
	c.sprint = t > 2.5
	c.fire = t > 0.5 and t < 1.2
	c.crouch = t > 3.1 and t < 3.9
	c.jump = t > 4.4 and t < 4.41
	if t > 2.5 and t < 6.0:
		player.yaw += 0.012
	_write("truth", player.global_position, player.yaw, player.eye_height, player.lean)


func _process(_delta: float) -> void:
	if began < 0.0:
		return
	var remote: Node3D = main.remote
	if remote and remote.visible:
		_write("seen", remote.global_position, remote.rotation.y, remote.pose.eye_height, remote.pose.lean)
	if Net.now() - began > TIME and not left:
		if Net.is_host:
			if Net.now() - began < TIME + 1.0:
				return  # 相手の退出に気づけるかを見る
			_finish(false)
		else:
			_finish(true)


## 相手の位置から鳴らした足音の数
func _remote_steps() -> int:
	return Sfx.log.filter(func(e: Array) -> bool: return e[0] == "step" and e[1] > 0.0).size()


func _finish(quitter: bool) -> void:
	began = -1.0
	log_file.store_line("end,%.2f,%.4f,%s,%d,%d,%d" % [Net.ping_ms, Net.loss, "quit" if quitter else "missed", sent, got, _remote_steps()])
	log_file.close()
	if quitter:
		Net.leave()
		await get_tree().create_timer(0.2).timeout
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PROCESS and left and log_file and log_file.is_open():
		log_file.store_line("end,%.2f,%.4f,noticed,%d,%d,%d" % [Net.ping_ms, Net.loss, sent, got, _remote_steps()])
		log_file.close()
		get_tree().quit()

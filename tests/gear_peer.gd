extends Node
## 2つのプロセスで、盾・グレネード・自爆・ドア・マップ選びが両方の画面で合うか調べる片方。
## gear_check.py が起動する。引数: 役(host/join) ポート 記録先 遅延ms 揺れms 欠落率
## ホストはAR、参加側は盾と拳銃。1:盾を撃つ→足を撃つ→グレネードで撃破 2:参加側が自爆

var main: Node
var host := false
var log_file: FileAccess


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	host = a[0] == "host"
	log_file = FileAccess.open(a[2], FileAccess.WRITE)
	Net.sim_delay = float(a[3]) / 1000.0
	Net.sim_jitter = float(a[4]) / 1000.0
	Net.sim_loss = float(a[5])
	Settings.read_only = true
	Settings.primary = 0 if host else 2
	Settings.sidearm = 0
	Settings.map = "lab" if host else "open"  # 参加側の選択は使われない
	Settings.shuffle = false
	Settings.tough = false
	Settings.handicap = 0
	var c: Resource = load("res://data/match.tres")
	c.first_freeze_time = 0.6
	c.freeze_time = 0.5
	c.round_end_time = 0.5
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	main.auto_ready = true
	add_child(main)
	main.game.phase_changed.connect(_on_phase)
	main.game.felled.connect(func(who: int, victim: int, part: String, info: int) -> void:
		if part == "melee":
			line(["cake", who == Net.my_id(), victim == Net.my_id()]))
	main.game.round_ended.connect(func(winner: int, reason: String) -> void:
		line(["end", main.game.round_id, winner, reason, main.game.score[0], main.game.score[1],
				main.player.dead, main.remote.dead]))
	if host:
		Net.host_ip(int(a[1]))
	else:
		await get_tree().create_timer(0.5).timeout
		Net.join_ip("127.0.0.1", int(a[1]))
	get_tree().create_timer(30.0).timeout.connect(func() -> void: get_tree().quit(2))


func line(parts: Array) -> void:
	log_file.store_line(",".join(parts.map(func(v: Variant) -> String: return str(v))))
	log_file.flush()


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _on_phase(phase: int) -> void:
	if phase != main.game.Phase.LIVE:
		return
	var player: Node = main.player
	var id: int = main.game.round_id
	if id == 1:
		line(["map", main.map_name, player.can_third_person, player.weapon.data.model])
		player.global_position = Vector3(-4.0, 0.01, 1.6) if host else Vector3(3.0, 0.01, 1.6)
		player.yaw = -PI / 2 if host else PI / 2
		await wait(0.6)
		line(["see", main.remote.gun_kind, snappedf(main.remote.guard, 0.01)])
		if host:
			await shoot("chest")
			await shoot("head")
			line(["shield", main.remote.health])
			await shoot("foot_l")
			await wait(0.3)
			line(["foot", main.remote.health < 100.0])
		else:
			await wait(1.5)
			main.player.global_position.x = 2.0  # ドアの確認の前に、盾を下げて拳銃へ
			player.cmd.slot = 1
			await wait(0.1)
			player.cmd.slot = -1
			line(["health", player.health])
		await wait(0.9 if host else 0.1)
		line(["see2", main.remote.gun_kind, snappedf(main.remote.guard, 0.01)])
		# 参加側が頼んだドアを、ホストが開け、両方で開く
		if not host:
			player.global_position = Vector3(8.6, 0.01, -2.6)
			player.yaw = 0.0
			player.yaw = Vector3.FORWARD.signed_angle_to(Vector3(6.15, 0, -3.75) - player.global_position, Vector3.UP)
			player.global_position = Vector3(6.6, 0.01, -2.6)
			player.yaw = 0.0
			await wait(0.2)
			player.used.emit()
		await wait(0.8)
		line(["doors", ",".join(main.map.doors.map(func(d: Node) -> String: return "1" if d.is_open else "0"))])
		if host:
			main.grenades._on_threw(main.remote.global_position + Vector3(0.0, 0.5, 0.6), Vector3.ZERO)
	elif id == 2:
		line(["doors2", ",".join(main.map.doors.map(func(d: Node) -> String: return "1" if d.is_open else "0"))])
		if not host:
			var c: Resource = main.player.grenade
			c.self_scale = 1.0
			main.grenades._on_threw(player.global_position + Vector3(0.0, 0.5, 0.5), Vector3.ZERO)
	else:
		# ロールケーキ: 盾を殴ってのけぞらせる
		player.global_position = Vector3(1.4 if host else 3.0, 0.01, 1.6)
		player.yaw = -PI / 2 if host else PI / 2
		player.pitch = 0.0
		await wait(0.5)
		if host:
			player.cmd.melee = true
			await get_tree().physics_frame
			await get_tree().physics_frame
			player.cmd.melee = false
			line(["swing", player.swing_progress() >= 0.0])
		else:
			var seen := false
			for i in 30:
				seen = seen or main.remote.swing >= 0.0
				await get_tree().process_frame
				await wait(0.01)
			line(["swing", seen])
		await wait(0.5 if host else 0.1)
		line(["knock", (main.remote.pose.knock if host else player.pose_knock()) > 0.9, player.health, main.remote.health])
		line(["done", main.game.score[0], main.game.score[1], player.health, main.remote.health])
		# 試合中に、ホストはSCARへ、参加側は盾をやめてショットガンへ
		Settings.primary = 4 if host else 3
		main.apply_loadout()
		await wait(1.0)
		line(["refit", player.weapon.data.model, main.remote.gun_kind, main.remote.guard < 0.0])
		await wait(0.3)
		if host:  # 盾をやめた相手を殴って倒す
			player.cmd.melee = true
			await get_tree().physics_frame
			await get_tree().physics_frame
			player.cmd.melee = false
		await wait(0.6)
		await wait(0.3)
		get_tree().quit()


func shoot(part: String) -> void:
	var player: Node = main.player
	player.cmd.ads = true
	await wait(0.4)
	var goal: Vector3 = main.remote.parts[part].global_position
	var to: Vector3 = goal - player.eye_position()
	player.yaw = atan2(-to.x, -to.z)
	player.pitch = asin(to.normalized().y) - deg_to_rad(player.weapon.recoil.y)
	player.cmd.fire_pressed = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.cmd.fire_pressed = false

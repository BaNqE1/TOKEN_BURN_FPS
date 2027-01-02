extends Node
## 5つのプロセスでチーム戦を通すテストの1つ。team_check.py が起動して記録を比べる。
## 引数: 番号(0=ホスト) ポート 記録先 遅延ms 揺れms 欠落率。0と2がA、1と3がB、4は1ラウンド目の途中で来る
## 1:0が1を倒し、0が味方の2を撃ち、2が3を倒す(全滅) 2:0と2が同時に1を撃つ→4が待機画面へ抜けて戻る→Bがエリアを取る 3:3が退出しても続き、1が待機画面へ戻ると全員が待機画面へ

const NAMES := ["ホスト", "プレイヤー2", "プレイヤー3", "プレイヤー4", "プレイヤー5"]
var main: Node
var game: Node
var log_file: FileAccess
var me := 0
var live_at := 0.0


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
	if me == 0:
		Settings.scales = [300, 60, 100, 100, 50, 100]
	Settings.handicap = 0
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	add_child(main)
	game = main.game
	game.phase_changed.connect(_on_phase)
	game.round_ended.connect(func(winner: int, reason: String) -> void:
		line(["end", game.round_id, winner, reason, game.score[0], game.score[1], healths()]))
	get_tree().create_timer(34.0).timeout.connect(func() -> void: get_tree().quit(2))
	if me == 0:
		Net.host_ip(int(a[1]))
	else:
		await wait([0.0, 0.6, 1.1, 1.6, 7.0][me])
		Net.join_ip("127.0.0.1", int(a[1]))
	if me == 4:
		await wait(1.0)
		line(["late", main.lobby.visible, main.lobby.waiting_next, game.running()])
		return
	while Net.roster.size() < 4:
		await wait(0.05)
	await wait(0.3)
	if me == 3:  # Aへ移り、戻る
		main._ask_team()
		await wait(0.5)
		line(["moved", Net.my_team(), Net.members(0).size()])
		main._ask_team()
	await wait(1.2 if me == 3 else 1.7)
	line(["roster", " ".join(Net.roster.values().map(func(m: Dictionary) -> String: return m.name + "AB"[m.team]))])
	if me == 0:
		await wait(0.4)
		line(["wait", game.running(), Net.roster.values().filter(func(m: Dictionary) -> bool: return m.ready).size()])
	main._say_ready()


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func line(parts: Array) -> void:
	log_file.store_line(",".join(parts.map(func(v: Variant) -> String: return str(v))))
	log_file.flush()


func body(i: int) -> Node:
	for id: int in main.remotes:
		if Net.name_of(id) == NAMES[i]:
			return main.remotes[id]
	return null


## 全員の体力。自分の分は自分の体力
func healths() -> String:
	var out := []
	for i in 5:
		var each: Node = main.player if i == me else body(i)
		out.append("%.1f" % each.health if each and (i == me or each.playing) else "-")
	return " ".join(out)


func _on_phase(phase: int) -> void:
	if phase == game.Phase.FREEZE and game.round_id > 0:
		var at: Vector3 = main.player.global_position
		line(["scales", game.round_id, "/".join(main.Rules.scales.map(str))])
		line(["start", game.round_id, snappedf(at.x, 0.1), snappedf(at.z, 0.1), main.living(0), main.living(1)])
	if phase != game.Phase.LIVE:
		return
	line(["live", game.round_id, "%.4f" % Time.get_unix_time_from_system()])
	main.player.global_position = [Vector3(-4.5, 0.01, 2.6), Vector3(4.5, 0.01, 2.6), Vector3(-5.2, 0.01, 2.6),
			Vector3(5.2, 0.01, 2.6), Vector3(-17.0, 0.01, 0)][me]
	match game.round_id:
		1:
			await wait(0.8)
			if me == 0:
				await shoot(1, "head", 1)
			await wait(0.5)
			if me == 1:
				await wait(1.8)
				line(["watch", main.player.dead, Net.name_of(main.player.watching.id) if main.player.watching else "なし"])
				return
			if me != 0:
				line(["alive", me, game.phase == game.Phase.LIVE, main.living(0), main.living(1)])
			if me == 0:
				await shoot(2, "head", 1)
			await wait(4.5 if me == 0 else 4.0 + 0.9)  # 遅れて来る人を待つ
			line(["friend", healths()])
			await wait(0.4)
			if me == 2:
				await shoot(3, "head", 1)
		2:
			await wait(0.8)
			if me in [0, 2]:
				await shoot(1, "arm", 1)
			await wait(0.6)
			line(["both", healths()])
			await wait(maxf(0.0, 2.6 - (game.config.round_time - game.time_left)))
			if me in [0, 1]:
				main.player.global_position = Vector3(1.0 if me == 1 else -1.0, 0.01, 0)
			await wait(1.2)
			line(["held", "%.1f" % main.map.zone.progress[0], "%.1f" % main.map.zone.progress[1], main.map.zone.contested()])
			if me == 0:
				main.player.global_position = Vector3(-4.5, 0.01, 2.6)
			if me == 4:  # 待機画面へ抜け、試合に戻る。次のラウンドから入る
				main.back_to_lobby()
				await wait(0.3)
				line(["away", main.lobby.visible, game.running(), Net.paired(), Net.roster[Net.my_id()].away])
				main.rejoin()
			else:
				await wait(0.2)
				# 抜ける前に送られた位置の知らせが、遅れて届いた場合
				var late := preload("res://scripts/net/snapshot.gd").new()
				late.time = Net.now() + 1.0
				Net.state_received.emit(body(4).id, late.pack(1), Net.now())
				await wait(0.05)
				line(["left", game.running(), main.living(0), main.living(1), body(4).visible])
		3:
			await wait(0.6)
			if me == 3:
				get_tree().quit()
				Net.leave()
				return
			await wait(0.9)
			line(["short", game.running(), Net.members(0).size(), Net.members(1).size(), main.living(1)])
			if me == 0:  # 試合中に選び直した分は、待機画面にも伝わる
				main.choose_map("small")
				main.choose_rule(true)
				main.choose_scales([150, 80, 100, 70, 40, 200])
			await wait(0.3)
			if me == 1:
				main.back_to_lobby()
			await wait(0.9)
			line(["back", main.lobby.visible, game.running(), Net.paired(), main.online(), main.map_name, main.Rules.tough, "/".join(main.Rules.scales.map(str))])
			await wait(0.3)
			get_tree().quit()


func shoot(at: int, part: String, count: int) -> void:
	var player: Node = main.player
	player.cmd.ads = true
	await wait(0.35)
	for i in count:
		var parts: Dictionary = body(at).parts
		var goal: Vector3 = parts[part if parts.has(part) else "belly"].global_position
		var to: Vector3 = goal - player.eye_position()
		player.yaw = atan2(-to.x, -to.z)
		player.pitch = asin(to.normalized().y) - deg_to_rad(player.weapon.recoil.y)
		player.cmd.fire_pressed = true
		player.cmd.fire = true
		await get_tree().physics_frame
		await get_tree().physics_frame
		player.cmd.fire_pressed = false
		player.cmd.fire = false
	player.cmd.ads = false

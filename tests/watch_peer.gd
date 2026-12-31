extends "res://tests/team_peer.gd"
## 3人の部屋で、1対1と観戦、交代を通すテストの1つ。watch_check.py が起動する。引数は team_peer.gd と同じ
## 1試合目: 2が観戦に回り、0が1を倒す。1が待機画面へ戻ると全員が戻る
## 2試合目: 2がホストの0と交代。1が2丁SMGで2を倒し、1本先取で決着。観戦のホストは「もう一度」を押せない

var kinds := []
var bout := 1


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
	c.zone_appear_time = 10.0
	Settings.read_only = true
	Settings.primary = 0
	Settings.sidearm = 0
	Settings.map = "arena"
	Settings.shuffle = false
	Settings.tough = false
	Settings.handicap = 3  # 1対1と観戦なら、人数差のハンデは付かない
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	add_child(main)
	game = main.game
	game.phase_changed.connect(_on_phase)
	Net.shot_received.connect(func(who: int, _ends: PackedVector3Array, kind: int) -> void: kinds.append([Net.name_of(who), kind]))
	game.round_ended.connect(func(winner: int, reason: String) -> void:
		line(["end", bout * 10 + game.round_id, winner, reason, game.score[0], game.score[1], healths()])
		line(["head", bout * 10 + game.round_id, game.headline().get_slice("\n", 0)]))
	get_tree().create_timer(30.0).timeout.connect(func() -> void: get_tree().quit(2))
	if me == 0:
		Net.host_ip(int(a[1]))
	else:
		await wait(0.6 * me)
		Net.join_ip("127.0.0.1", int(a[1]))
	while Net.roster.size() < 3:
		await wait(0.05)
	await wait(0.4)
	if me == 2:
		main._ask_seat(0)
	await wait(0.6)
	teams(1)
	if me != 2:  # 観戦する人は、準備を押さない
		main._say_ready()
	while bout == 1 and (game.running() or game.round_id < 2):
		await wait(0.05)
	bout = 2
	c.win_score = 1
	await wait(0.4)
	line(["lobby", main.lobby.visible, Net.paired(), Net.roster.size(), Net.spectating()])
	if me == 1:
		Settings.primary = 7
		main.apply_loadout()
	if me == 2:
		main._ask_seat(1)  # ホストと交代
	await wait(0.6)
	teams(2)
	line(["perspective", Net.side(), Net.my_team(), main.duel()])
	if me != 0:
		main._say_ready()


func teams(n: int) -> void:
	line(["teams", n, " ".join(Net.roster.values().map(func(m: Dictionary) -> String: return m.name + "ABW"[m.team]))])


func watched() -> String:
	var who: Node = main.player.watching
	return Net.name_of(who.id) if is_instance_valid(who) else "なし"


func _on_phase(phase: int) -> void:
	if phase == game.Phase.FREEZE and game.round_id > 0:
		line(["start", bout * 10 + game.round_id, main.living(0), main.living(1), main.Rules.max_health(0), main.Rules.max_health(1), main.duel()])
	if phase != game.Phase.LIVE:
		return
	main.player.global_position = [Vector3(-4.5, 0.01, 2.6), Vector3(4.5, 0.01, 2.6), Vector3(-4.5, 0.01, 2.6)][me]
	await wait(0.8)
	var out := 2 if bout == 1 else 0  # 観戦している人
	line(["body", bout * 10 + game.round_id, main.player.dead and main.player.frozen if me == out else body(out).visible or body(out).playing])
	if me == out:
		var seen := [watched()]
		main._watch_next()
		seen.append(watched())
		main._watch_next()
		seen.append(watched())
		line(["watch", bout * 10 + game.round_id] + seen)
		await get_tree().process_frame
		await get_tree().process_frame
		line(["hud", bout * 10 + game.round_id, main.get_node("HUD")._watch.visible, main.get_node("HUD")._watch.text.replace(",", " ")])
	if bout == 1 and game.round_id == 1 and me == 0:
		await shoot(1, "head", 1)
	elif bout == 1 and game.round_id == 2 and me == 1:
		await wait(0.4)
		main.back_to_lobby()
	elif bout == 2 and me == 1:
		await shoot(2, "chest", 60)
	if bout == 2:
		await wait(1.6 if me == 1 else 2.6)
		if me == 0:
			main.game.rematch()
		await wait(1.0)
		line(["done", game.phase == game.Phase.DONE, game.round_id])
		line(["kinds", str(kinds.filter(func(k: Array) -> bool: return k[0] == "プレイヤー2").map(func(k: Array) -> int: return k[1]).max()) if me != 1 else "-"])
		await wait(0.5)
		get_tree().quit()

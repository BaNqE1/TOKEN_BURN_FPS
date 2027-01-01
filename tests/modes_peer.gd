extends "res://tests/team_peer.gd"
## コンクエストとチームデスマッチを、4人で通すテストの1つ。modes_check.py が起動する。引数は team_peer.gd と同じで、最後にモード(1 か 2)
## 0と2がA、1と3がB。どちらも、途中で全員が乱れ撃ちをして、撃つのをやめた後に全員の画面を比べる
## 1=コンクエスト: 3は途中から来る。2対1で確保、1対1で停止、乱れ撃ち、目標まで
## 2=チームデスマッチ: 2人で同時に倒す、前の命への弾、自爆、2が待機画面へ抜けて戻る、乱れ撃ち、目標まで

const Modes := preload("res://scripts/match/modes.gd")
var mode := 0
var people := 4     # 始めるまでに待つ人数
var ended := false
var hold := []      # [地点の番号, ずらす量]。空なら動かさない


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	me = int(a[0])
	mode = int(a[6])
	people = mini(people, 4 if mode == 2 else 3)
	log_file = FileAccess.open(a[2], FileAccess.WRITE)
	Net.sim_delay = float(a[3]) / 1000.0
	Net.sim_jitter = float(a[4]) / 1000.0
	Net.sim_loss = float(a[5])
	seed(me + 1)
	var c: Resource = load("res://data/match.tres")
	c.first_freeze_time = 1.0
	c.respawn_time = 0.8
	c.protect_time = 0.3
	c.flag_time = 1.0
	c.flag_goal = 13
	c.kill_goals = [10, 30, 50] as Array[int]
	Settings.read_only = true
	Settings.primary = 0
	Settings.sidearm = 0
	Settings.tough = false
	Settings.handicap = 0
	if me == 0:
		Settings.mode = mode
		Settings.kill_goal = 0
		Settings.mode_pools = {"conquest": ["brazil"], "deathmatch": ["park"]}
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	add_child(main)
	game = main.game
	game.phase_changed.connect(_on_phase)
	game.round_ended.connect(_on_end)
	get_tree().create_timer(27.0).timeout.connect(func() -> void: get_tree().quit(2))
	if me == 0:
		Net.host_ip(int(a[1]))
	else:
		await wait(0.5 * me if mode == 2 or me != 3 else 5.5)
		Net.join_ip("127.0.0.1", int(a[1]))
		if mode == 1 and me == 3:
			return
	while Net.roster.size() < people:
		await wait(0.05)
	await wait(0.5)
	line(["lobby", main.map_name, Modes.current, main.lobby._mode.selected, game.conquest.sites.size()])
	main._say_ready()


## 全員の [命の番号/体力] と得点、地点の状態
func state() -> String:
	var out := []
	for i in 4:
		var each: Node = main.player if i == me else body(i)
		out.append("%d/%.1f%s" % [each.life, each.health, "x" if each.dead else ""] if each else "-")
	for site: Node in game.conquest.sites:
		out.append("%s:%d:%.2f" % [site.letter, site.owner_team, site.part])
	return " ".join(out)


func stats() -> String:
	var out := []
	for i in 4:
		for id: int in Net.roster:
			if Net.name_of(id) == NAMES[i]:
				out.append("/".join(game.stats.of(id).map(func(v: int) -> String: return str(v))))
	return " ".join(out)


func hit(at: int, damage: float) -> void:
	var target := body(at)
	if target and target.reachable():
		target.take_hit({"part": "chest", "damage": damage})


## 試合の時計で待つ。全員がほぼ同じ時刻に動ける
func until(s: float) -> void:
	while game.phase == game.Phase.LIVE and game.round_time() - game.time_left < s:
		await get_tree().physics_frame


func riot(to: float) -> void:
	while game.phase == game.Phase.LIVE and game.round_time() - game.time_left < to:
		await wait(randf_range(0.04, 0.1))
		if main.player.dead or game.phase != game.Phase.LIVE:
			continue
		if randf() < 0.04:
			game.report_self(45.0, main.player.health <= 45.0, Vector3.ZERO)
		else:
			hit([1, 3, 0, 2][me % 2 * 2 + randi() % 2], [20.0, 34.0, 60.0].pick_random())


func _physics_process(_delta: float) -> void:
	if not hold.is_empty() and game.phase == game.Phase.LIVE and not main.player.dead:
		main.player.global_position = main.map.flags[hold[0]] + Vector3(hold[1], 0.02, 0)


func _on_phase(phase: int) -> void:
	if phase != game.Phase.LIVE or ended:
		return
	line(["live", main.map_name, Modes.current, main.lobby.visible])
	if mode == 1:
		await _conquest()
	else:
		await _deathmatch()


func _conquest() -> void:
	if me != 3:
		hold = [[0, 0.5], [0, -0.5], [0, 1.0]][me]  # Aで 2対1
		await until(2.0)
		line(["taken", state(), stats()])
		if me == 2:
			hold = [0, 20.0]  # 外へ。1対1で止まる
		await until(2.3)
		if me == 1:
			hold = [1, 0.0]  # Bを取る途中で、0が来て止まる
		await until(2.75)
		if me == 0:
			hold = [1, 0.5]
		await until(3.3)
		line(["stopped", state(), " ".join(game.conquest.sites.map(func(each: Node) -> String: return str(each.stopped())))])
		hold = []
	else:
		line(["joined", main.player.dead, game.round_time() - game.time_left > 1.0])
	await until(7.5)
	await riot(10.0)
	hold = []
	main.player.global_position = main.map.spawns[me % 2].origin + Vector3(0, 0, me)
	await until(12.3)
	line(["riot", state(), stats()])
	await wait(0.4)  # 少し遅れて書く人の画面に、次の命中が混ざらないように
	hold = [1, 0.5] if me in [0, 2] and not ended else []
	riot(60.0)


func _deathmatch() -> void:
	if game.round_time() - game.time_left < 1.0:
		await until(0.5)
		if me in [0, 2]:
			hit(1, 200.0)  # 2人で同時に倒す
		await until(0.9)
		line(["both", state(), " ".join(game.score.map(str))])
		await until(2.0)
		line(["back", state()])
		if me in [0, 2]:  # 前の命に当てた弾が、復活の後に届く
			Net.send_event("hit", [game.round_id, Net.roster.keys().filter(func(id: int) -> bool: return Net.name_of(id) == NAMES[1])[0], "head", 200.0, true, 0, 1])
		await until(2.4)
		if me == 3:
			game.report_self(200.0, true, Vector3.ZERO)
		await until(2.6)
		if me == 2:
			main.back_to_lobby()
			await wait(1.0)
			main.rejoin()
			return  # 入り直すと、もう一度ここへ来る
		line(["self", state().split(" ").slice(0, 2), stats(), " ".join(game.score.map(str))])
	await until(5.0)
	line(["rejoined", state(), stats()])
	await riot(7.5)
	await until(9.3)
	line(["riot", state(), stats(), " ".join(game.score.map(str))])
	await wait(0.4)  # 少し遅れて書く人の画面に、次の命中が混ざらないように
	riot(60.0)


func _on_end(winner: int, reason: String) -> void:
	hold = []
	ended = true
	await wait(0.7)
	line(["end", winner, reason, " ".join(game.score.map(str)), stats(), game.phase == game.Phase.DONE])
	line(["last", state().substr(state().find("A:"))])  # 決着の後に届いた命中は数えないので、体力は比べない
	if me == 1:
		game.rematch()
	await wait(2.0)
	line(["again", " ".join(game.score.map(str)), stats(), game.phase == game.Phase.DONE])
	await wait([1.3, 0.3, 0.6, 0.9][me])  # 1人ずつ抜ける。ホストは最後
	get_tree().quit()

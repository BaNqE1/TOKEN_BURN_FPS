extends "res://tests/team_peer.gd"
## 3人でメカを呼び、シールドの残り、壊れたこと、撃破が全員の画面で合うか調べる1つ。mech_check.py が起動する。引数は team_peer.gd と同じ
## 0と2がA、1がB。1が呼び、0と2が同時に撃つ → 壊れて体力は元のまま → 1が降りた後に倒される
## 2ラウンド目: 0が呼んで、榴弾で1を倒す。 3ラウンド目: 誰も乗っていない


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	me = int(a[0])
	log_file = FileAccess.open(a[2], FileAccess.WRITE)
	Net.sim_delay = float(a[3]) / 1000.0
	Net.sim_jitter = float(a[4]) / 1000.0
	Net.sim_loss = float(a[5])
	var c: Resource = load("res://data/match.tres")
	c.round_time = 20.0
	c.first_freeze_time = 1.2
	c.freeze_time = 0.5
	c.round_end_time = 0.6
	c.zone_appear_time = 18.0
	Settings.read_only = true
	Settings.primary = 0
	Settings.sidearm = 0
	Settings.map = "open"
	Settings.shuffle = false
	Settings.tough = true  # 200以上のルールでだけ使える
	Settings.health = 200
	Settings.handicap = 0
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	add_child(main)
	game = main.game
	game.phase_changed.connect(_on_phase)
	game.felled.connect(func(who: int, victim: int, part: String, _info: int) -> void:
		line(["felled%d" % game.round_id, NAMES.find(Net.name_of(who)), NAMES.find(Net.name_of(victim)), part]))
	for each: Node in [main.mechs, main.streaks.twins]:
		each.told.connect(func(text: String, kind: int) -> void:
			line(["told%d" % game.round_id, kind, text]))
	get_tree().create_timer(31.0).timeout.connect(func() -> void: get_tree().quit(2))
	if me == 0:
		Net.host_ip(int(a[1]))
	else:
		await wait(0.6 * me)
		Net.join_ip("127.0.0.1", int(a[1]))
	while Net.roster.size() < 3:
		await wait(0.05)
	await wait(0.6)
	main._say_ready()


## 全員の [メカのシールド, 体力]。乗っていなければ -
func shields() -> String:
	var out := []
	for i in 3:
		var each: Node = main.player if i == me else body(i)
		out.append("%s/%.1f" % ["%.1f" % each.mech.shield if each.mech else "-", each.health])
	return " ".join(out)


func face(i: int) -> void:
	var player: Node = main.player
	var to: Vector3 = body(i).global_position + Vector3.UP * 1.35 - player.eye_position()
	player.yaw = atan2(-to.x, -to.z)
	player.pitch = asin(to.normalized().y) - deg_to_rad(player.weapon.recoil.y)


## 離すまで、i の胸を撃ち続ける
func spray(i: int, time: float, only_mech := false) -> void:
	var player: Node = main.player
	var until := Time.get_ticks_msec() + time * 1000.0
	while Time.get_ticks_msec() < until and (not only_mech or body(i).mech):  # only_mech: 壊れたらすぐやめる。降りた体に当てない
		face(i)
		player.cmd.fire = true
		await get_tree().physics_frame
	player.cmd.fire = false


func _on_phase(phase: int) -> void:
	if phase != game.Phase.LIVE:
		return
	var player: Node = main.player
	var mechs: Node = main.mechs
	player.global_position = [Vector3(-3.0, 0.01, 8.0), Vector3(3.0, 0.01, 8.0), Vector3(-3.0, 0.01, 9.5)][me]
	player.yaw = PI / 2 if me == 1 else -PI / 2
	match game.round_id:
		1:
			await wait(0.5)
			if me == 1:
				mechs.press()  # まだ呼べない
				mechs.held = true
				mechs.press()
			await wait(1.4)
			line(["called", shields(), player.eye_height > 1.8 if me == 1 else body(1).pose.eye_height > 1.8])
			if me != 1:
				await spray(1, 0.3)
			else:
				await wait(0.5)
			await wait(0.5)
			line(["hurt", shields()])
			if me == 0:  # 頭を撃っても倒れない
				await shoot(1, "head", 2)
			else:
				await wait(0.45)
			await wait(0.5)
			line(["head", shields()])
			await wait(0.5)  # 全員が書き終わるまで、次を撃たない
			for i in 60:  # 壊れるまで、2人で撃つ
				if me != 1 and body(1).mech and not player.weapon.reloading():
					await spray(1, 0.05, true)
				else:
					await wait(0.05)
			await wait(0.5)
			line(["broke", shields(), player.can_fire() if me == 1 else body(1).gun.visible])
			if me == 0:
				player.weapon.ammo = 30
				for i in 4:
					await shoot(1, "head", 1)
		2:
			await wait(0.5)
			if me == 0:
				mechs.held = true
				mechs.press()
			await wait(1.5)
			if me == 0:
				face(1)
				player.cmd.fire = true
			await wait(0.6)
			line(["shell", shields(), mechs.ammo if me == 0 else 3])
			await wait(0.9)
			player.cmd.fire = false
		3:
			await wait(0.4)
			line(["clean", shields(), main.streaks.count if me == 0 else 2])
			var ids := Net.roster.keys()
			ids.sort()
			line(["damage", " ".join(ids.map(func(id: int) -> String: return str(game.stats.of(id)[3]))), ids.reduce(func(sum: int, id: int) -> int: return sum + game.stats.of(id)[3], 0)])
			if me == 1:
				main.streaks.twins.held = true
				main.streaks.twins.press()
			await wait(0.5)
			line(["twin", player.weapon.data.model if me == 1 else body(1).gun_kind])
			await wait(0.3)
			get_tree().quit()

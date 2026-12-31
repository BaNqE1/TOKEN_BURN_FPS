extends Node
## 実行: tests/run.bat   実際の部屋で本物の移動コードを動かして測る。

const Player := preload("res://scripts/player/player.gd")
const TICK := 1.0 / 120.0

var player: Player
var c: Player.MovementConfig
var failures := 0


func _ready() -> void:
	add_child(load("res://scenes/maps/test_room.tscn").instantiate())
	player = load("res://scenes/player.tscn").instantiate()
	player.local_input = false
	add_child(player)
	c = player.config
	await _run()
	print("失敗: %d件" % failures)
	get_tree().quit(1 if failures else 0)


func check(title: String, ok: bool, detail := "") -> void:
	print("%s %s  %s" % ["OK  " if ok else "FAIL", title, detail])
	if not ok:
		failures += 1


func near(title: String, value: float, want: float, tolerance: float) -> void:
	check(title, absf(value - want) <= tolerance, "%.3f (目標 %.3f)" % [value, want])


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		await get_tree().process_frame


func seconds(s: float) -> void:
	await ticks(roundi(s / TICK))


## yaw=0 は -Z 向き、-PI/2 は +X 向き
func reset(at: Vector3, yaw := 0.0) -> void:
	player.cmd = Player.Command.new()
	player._spawn = Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * 0.01)
	player.respawn()
	await seconds(0.3)


func sprint() -> void:
	player.cmd.move = Vector2(0, 1)
	player.cmd.sprint = true


func jump() -> void:
	player.cmd.jump = true
	await ticks(1)
	player.cmd.jump = false


func _run() -> void:
	var lane := Vector3(-11, 0, 6.5)
	var east := -PI / 2

	await reset(lane, east)
	player.cmd.move = Vector2(0, 1)
	await seconds(0.12)
	near("歩きは約0.1秒で最高速", player.horizontal_speed(), c.walk_speed, 0.05)
	player.cmd.move = Vector2(1, 1).normalized()
	await seconds(0.2)
	near("斜めは前と横の中間の速さ", player.horizontal_speed(),
			c.walk_speed * sqrt((1.0 + c.strafe_scale ** 2) / 2.0), 0.05)
	await reset(Vector3(0, 0, 6.5))
	for row in [["歩き", false, false, c.walk_speed], ["ADS", true, false, c.ads_speed], ["しゃがみ", false, true, c.crouch_speed]]:
		player.cmd.move = Vector2(1, 0)
		player.cmd.ads = row[1]
		player.cmd.crouch = row[2]
		await seconds(0.3)
		near("左右の速さ: " + row[0], player.horizontal_speed(), row[3] * c.strafe_scale, 0.05)
	player.cmd.ads = false
	player.cmd.crouch = false
	player.cmd.move = Vector2.ZERO
	await seconds(0.1)
	near("離すとすぐ止まる", player.horizontal_speed(), 0, 0.05)

	await reset(lane, east)
	sprint()
	await seconds(0.4)
	near("ダッシュ速度", player.horizontal_speed(), c.sprint_speed, 0.05)
	check("ダッシュ中は撃てない", not player.can_fire())
	player.cmd.sprint = false
	await seconds(c.sprint_to_fire - 0.04)
	check("ダッシュ直後はまだ撃てない", not player.can_fire())
	await seconds(0.08)
	check("0.18秒後に撃てる", player.can_fire())

	player.cmd.crouch = true
	await seconds(0.3)
	near("しゃがみ速度", player.horizontal_speed(), c.crouch_speed, 0.05)
	near("しゃがみの目の高さ", player.eye_height, c.crouch_eye, 0.01)
	player.cmd.crouch = false
	player.cmd.ads = true
	await seconds(0.3)
	near("ADS速度", player.horizontal_speed(), c.ads_speed, 0.05)
	near("ADS完了", player.ads, 1.0, 0.001)

	# スライディング
	await reset(lane, east)
	sprint()
	await seconds(0.4)
	player.cmd.crouch = true
	await ticks(2)
	check("ダッシュ中のしゃがみでスライディング", player.state == Player.State.SLIDE)
	check("滑り始めは撃てない", not player.can_fire())
	var from := player.global_position.x
	var n := 0
	while player.state == Player.State.SLIDE and n < 200:
		await ticks(1)
		n += 1
	near("スライディング時間", n * TICK, c.slide_time, 0.03)
	near("スライディング距離", player.global_position.x - from,
			(c.slide_start_speed + c.slide_end_speed) * 0.5 * c.slide_time, 0.2)
	player.cmd.crouch = false
	await seconds(0.5)
	player.cmd.crouch = true
	await ticks(3)
	check("1.2秒以内は連発できない", player.state != Player.State.SLIDE)
	await reset(lane, east)
	sprint()
	await seconds(0.4)
	player.cmd.crouch = true
	await seconds(0.05)
	await jump()
	check("スライドジャンプで加速しない", player.horizontal_speed() <= c.sprint_speed + 0.01,
			"%.2f m/s" % player.horizontal_speed())

	# ジャンプ
	await reset(lane, east)
	await jump()
	var peak := 0.0
	for i in 40:
		await ticks(1)
		peak = maxf(peak, player.global_position.y)
	near("ジャンプの高さ", peak, c.jump_height, 0.05)
	await reset(lane, east)
	sprint()
	await seconds(0.4)
	await jump()
	player.cmd.move = Vector2(1, 0)
	await seconds(0.3)
	check("空中でほぼ曲がれない", absf(player.velocity.z) < 1.0, "横 %.2f m/s" % player.velocity.z)
	player.cmd.move = Vector2(0, 1)
	while player.state == Player.State.AIR:
		await ticks(1)
	await seconds(0.1)
	check("着地で減速", player.horizontal_speed() < c.walk_speed, "%.2f m/s" % player.horizontal_speed())

	# リーン
	await reset(Vector3(0, 0, 6.5))
	player.cmd.lean = 1.0
	await seconds(c.lean_time + 0.02)
	near("リーンにかかる時間内に傾き切る", player.lean, 1.0, 0.001)
	var eye := player.eye_position() - player.global_position
	check("右リーンで頭が右へ出る", eye.x > 0.5 and eye.x < 0.6, "%.2f m" % eye.x)
	await reset(Vector3(11.65, 0, 6))
	player.cmd.lean = 1.0
	await seconds(0.3)
	check("リーンで壁に頭が入らない", player.eye_position().x < 11.87, "x=%.2f 壁=12" % player.eye_position().x)

	# トグル式リーン
	await reset(Vector3(0, 0, 6.5))
	Settings.lean_toggle = true
	var seen := [player._lean_command(false, true, 1.0), player._lean_command(false, false, 0.0),
			player._lean_command(true, false, -1.0), player._lean_command(true, false, -1.0)]
	check("トグル: 押す→保つ→逆で反対→同じで戻る", seen == [1.0, 1.0, -1.0, 0.0], str(seen))
	player._lean_command(false, true, 1.0)
	player.sprinting = true
	player._lean_command(false, false, 0.0)
	player.sprinting = false
	check("トグル: ダッシュで解除", player._lean_command(false, false, 0.0) == 0.0)
	Settings.lean_toggle = false
	check("長押し: 離すと戻る", player._lean_command(false, true, 1.0) == 1.0
			and player._lean_command(false, false, 0.0) == 0.0)

	# トグル式のダッシュ
	player.cmd = player.Command.new()
	var go := func(pressed: bool, move: Vector2, ticks_on := 1) -> bool:
		player.cmd.move = move
		var on := false
		for i in ticks_on:
			on = player._sprint_command(pressed and i == 0, pressed, TICK)
		return on
	check("長押し式ダッシュ: 押している間だけ", go.call(true, Vector2(0, 1)) and not go.call(false, Vector2(0, 1)))
	Settings.sprint_toggle = true
	check("トグル式ダッシュ: 離しても走り続ける", go.call(true, Vector2(0, 1)) and go.call(false, Vector2(0, 1), 240))
	check("トグル式ダッシュ: もう1回押すと止まる", not go.call(true, Vector2(0, 1)) and not go.call(false, Vector2(0, 1)))
	check("トグル式ダッシュ: 移動キーより少し先に押してもよい", go.call(true, Vector2.ZERO) and go.call(false, Vector2.ZERO, 20) and go.call(false, Vector2(0, 1)))
	check("トグル式ダッシュ: 一瞬離すだけなら続く", go.call(false, Vector2.ZERO, 10) and go.call(false, Vector2(0, 1)))
	check("トグル式ダッシュ: 止まると解ける", not go.call(false, Vector2.ZERO, 60) and not go.call(false, Vector2(0, 1)))
	for key: String in ["ads", "crouch", "fire"]:
		go.call(true, Vector2(0, 1))
		player.cmd.set(key, true)
		var off: bool = not go.call(false, Vector2(0, 1))
		player.cmd.set(key, false)
		check("トグル式ダッシュ: %s で解ける" % key, off and not go.call(false, Vector2(0, 1)))
	Settings.sprint_toggle = false
	player.cmd = player.Command.new()

	# 乗り越え
	for item in [["薄い遮蔽", 0.0, 3.0, 0.3], ["中くらいの遮蔽", 5.0, 3.0, 0.7]]:
		await reset(Vector3(item[1], 0, item[2] + item[3] / 2 + 0.6))
		player.cmd.move = Vector2(0, 1)
		await jump()
		check(item[0] + "を乗り越え始める", player.state == Player.State.VAULT and not player.can_fire())
		n = 0
		while player.state == Player.State.VAULT and n < 200:
			await ticks(1)
			n += 1
		near("  かかる時間", n * TICK, c.vault_time, 0.03)
		check("  反対側に出る", player.global_position.z < item[2] - item[3] / 2 - 0.25,
				"z=%.2f" % player.global_position.z)
		player.cmd.move = Vector2.ZERO
		await seconds(0.3)
		near("  床に立つ", player.global_position.y, 0.0, 0.03)
	await reset(Vector3(-6, 0, 4.6))
	player.cmd.move = Vector2(0, 1)
	await jump()
	await seconds(c.vault_time)
	player.cmd.move = Vector2.ZERO
	await seconds(0.3)
	near("厚い箱には上に乗る", player.global_position.y, 1.0, 0.03)
	await reset(Vector3(-1, 0, -1.4))
	player.cmd.move = Vector2(0, 1)
	await jump()
	check("高い壁は越えられない", player.state != Player.State.VAULT)

	# 斜めの乗り越え
	for along: bool in [true, false]:
		Settings.vault_along_movement = along
		await reset(Vector3(0.5, 0, 3.8), deg_to_rad(35))
		player.cmd.move = Vector2(0, 1)
		await jump()
		var began := player._vault_from
		check("斜めでも乗り越え始める", player.state == Player.State.VAULT)
		while player.state == Player.State.VAULT:
			await ticks(1)
		var moved := player.global_position - began
		near("  越える角度 (進行方向%s)" % ("オン" if along else "オフ"),
				rad_to_deg(atan2(-moved.x, -moved.z)), 35.0 if along else 0.0, 1.0)
		check("  反対側に出る", player.global_position.z < 2.6, "z=%.2f" % player.global_position.z)
	Settings.vault_along_movement = true
	await reset(Vector3(-1.03, 0, 3.8), deg_to_rad(35))
	player.cmd.move = Vector2(0, 1)
	await jump()
	check("遮蔽の端ではまっすぐ越える", player.state == Player.State.VAULT
			and absf(player._vault_to.x - player._vault_from.x) < 0.01)

	# ジャンプで登れる段差
	for gap: float in [0.1, 0.4, 0.8, 1.2, 1.6]:
		await reset(Vector3(-9.5, 0, 5))
		sprint()
		while player.global_position.z > 1.0 + Player.RADIUS + gap:
			await ticks(1)
		await jump()
		var jumped := player.state == Player.State.AIR
		await seconds(0.3)
		player.cmd.move = Vector2.ZERO
		await seconds(0.5)
		check("走って段差に登る (%.1fm手前)" % gap, jumped and player.global_position.y > 0.37,
				"y=%.2f z=%.2f" % [player.global_position.y, player.global_position.z])
	await reset(Vector3(-9.5, 0, 1.33))
	player.cmd.move = Vector2(0, 1)
	await seconds(0.2)
	near("押すだけでは登らない", player.global_position.y, 0.0, 0.03)
	await jump()
	await seconds(0.5)
	player.cmd.move = Vector2.ZERO
	await seconds(0.3)
	near("段差に密着した状態からでも登る", player.global_position.y, 0.4, 0.03)
	player.cmd.move = Vector2(0, 1)
	await seconds(0.6)
	await jump()
	await seconds(0.5)
	player.cmd.move = Vector2.ZERO
	await seconds(0.3)
	near("続けて2段目に登る", player.global_position.y, 0.8, 0.03)

	# 早めに押して押しっぱなし(実際の起動で見つけた失敗の再発防止)
	await reset(Vector3(0, 0, 6.5))
	sprint()
	await seconds(0.3)
	player.cmd.jump_held = true
	await jump()
	check("遠めで押すとまずジャンプ", player.state == Player.State.AIR)
	await seconds(1.0)
	check("押しっぱなしなら届いた時に乗り越える", player.global_position.z < 2.6, "z=%.2f" % player.global_position.z)

	# 梁の下
	await reset(Vector3(9.5, 0, 2))
	player.cmd.crouch = true
	player.cmd.move = Vector2(0, 1)
	await seconds(1.0)
	player.cmd.move = Vector2.ZERO
	player.cmd.crouch = false
	await seconds(0.3)
	check("梁の下では立ち上がらない", player.crouched, "z=%.2f" % player.global_position.z)
	player.cmd.move = Vector2(0, 1)
	await seconds(1.0)
	check("抜けると立つ", not player.crouched, "z=%.2f" % player.global_position.z)

	# 視点とダミーの頭
	for lean: float in [-1.0, 0.0, 1.0]:
		await reset(Vector3(0, 0, 6.5))
		player.cmd.lean = lean
		await seconds(0.3)
		var head: Vector3 = player._dummy.parts["head"].global_position
		check("ダミーの頭と視点が一致 (リーン %d)" % lean, head.distance_to(player.eye_position()) < 0.01)

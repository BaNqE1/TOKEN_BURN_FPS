extends "res://tests/test_movement.gd"
## 狙撃銃、消音拳銃、盾、グレネード、キー割り当て、ドア、階段。

const Dummy := preload("res://scripts/player/dummy.gd")
const Target := preload("res://scripts/map/target.gd")
const Grenades := preload("res://scripts/weapons/grenades.gd")
const Grenade := preload("res://scripts/weapons/grenade.gd")
const Models := preload("res://scripts/weapons/gun_models.gd")
const Snapshot := preload("res://scripts/net/snapshot.gd")
const Loadout := preload("res://scripts/weapons/loadout.gd")
const Maps := preload("res://scripts/map/maps.gd")

var shots := 0


func _run() -> void:
	Settings.read_only = true
	player.weapon.fired.connect(func(_s: Dictionary) -> void: shots += 1)
	await _test_guns()
	await _test_new_guns()
	await _test_refit()
	await _test_shield()
	await _test_grenade()
	_test_binds()
	await _test_maps()


func equip(primary: int, sidearm: int) -> void:
	player.choose(primary, sidearm)
	await reset(Vector3(0, 0, 6.5))


func pick(slot: int) -> void:
	player.cmd.slot = slot
	await ticks(1)
	player.cmd.slot = -1


func _test_guns() -> void:
	await equip(1, 1)
	var gun: Node = player.weapon
	var data: Resource = gun.data
	check("狙撃銃を持つ", data.model == Models.SNIPER and gun.ammo == 5)
	check("狙撃銃は胸でも1発、腹と手足は1発では倒れない", data.final_damage("chest", 30.0, 1.0) >= 100.0
			and data.final_damage("belly", 5.0, 1.0) < 100.0 and data.final_damage("thigh_l", 5.0, 1.0) < 100.0)
	shots = 0
	for i in 200:
		player.cmd.fire_pressed = i % 4 == 0
		await ticks(1)
	player.cmd.fire_pressed = false
	check("狙撃銃は連打しても1発ずつ", shots == 2, "1.7秒に%d発" % shots)
	player.cmd.ads = true
	await seconds(0.5)
	check("狙撃銃は狙えば散らない", player.ads == 1.0 and gun.spread(player) == 0.0)
	player.cmd.ads = false
	await seconds(0.5)
	check("腰だめでは大きく散る", gun.spread(player) >= 5.0)
	player.cmd.move = Vector2(0, 1)
	await seconds(0.5)
	near("狙撃銃は歩きが遅い", player.horizontal_speed(), c.walk_speed * 0.92, 0.05)
	await reset(Vector3(0, 0, 6.5))
	await pick(1)
	check("消音拳銃に替わる", gun.data.model == Models.SILENCED and Models.REACH[Models.SILENCED] < 15.0)
	await equip(0, 2)
	await pick(1)
	check("ホシノの拳銃は胸に3発", gun.data.model == Models.HOSHINO and gun.data.chest_damage * 3.0 >= 100.0
			and gun.data.chest_damage * 2.0 < 100.0)


func _test_new_guns() -> void:
	const Rules := preload("res://scripts/match/rules.gd")
	await equip(3, 3)
	var gun: Node = player.weapon
	check("ショットガンは4発", gun.data.model == Models.TSURUGI and gun.ammo == 4 and gun.data.pattern().size() == 12)
	check("散り方は毎回同じ", gun.data.pattern() == gun.data.pattern())
	var who := Target.new()
	who.body = Dummy.Body.ARONA
	add_child(who)
	for each: Array in [[4.0, true], [9.0, true], [16.0, false]]:
		var kills := 0
		for i in 5:
			var from := Vector3(0, 21.65, 7.0)  # 壁に邪魔されない空中
			who.global_position = from + Vector3(0, -1.65, -each[0])
			who.rotation.y = PI
			who.visible = true
			who.health = Rules.max_health()
			who.apply_pose()
			player.global_position = Vector3(0, 20.01, 7.0)
			gun.reset()
			player.ads = 1.0
			var to: Vector3 = who.parts.chest.global_position - player.eye_position() + Vector3((i - 2) * 0.05, 0, 0)
			player.yaw = atan2(-to.x, -to.z)
			player.pitch = asin(to.normalized().y)
			var wall := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(player.eye_position(), player.eye_position() + to, 1))
			if not wall.is_empty():
				check("試験の射線が空いている %.0fm" % each[0], false)
			gun._fire(player)
			kills += int(not who.visible)
			check("1発で弾は1つ減る", gun.ammo == 3) if i == 0 else null
		check("ショットガン %.0fm: %s" % [each[0], "胴に1発で倒す" if each[1] else "1発では倒せない"], kills == (5 if each[1] else 0), "%d/5" % kills)
	# 体力300: 頭は1発にならず、胸の2倍
	for id in Loadout.PRIMARY.size() + Loadout.SIDEARM.size():
		var data: Resource = (Loadout.PRIMARY + Loadout.SIDEARM)[id]
		if data.shield:
			continue
		Rules.tough = true
		near("体力300 %s: 頭は胸の2倍" % data.display_name, data.final_damage("head", 5.0, 1.0), data.final_damage("chest", 5.0, 1.0) * 2.0, 0.001)
		Rules.tough = false
		check("通常 %s: 頭は%s" % [data.display_name, "1発" if data.head_kills else "1粒2倍"],
				data.final_damage("head", 30.0, 0.5) >= 100.0 if data.head_kills else data.final_damage("head", 5.0, 1.0) == data.chest_damage * 2.0)
	Rules.tough = true
	await reset(Vector3(0, 0, 6.5))
	check("体力300で始まる", player.health == 300.0)
	player.hurt(200.0, false, Vector3.ZERO)
	check("200受けても倒れない", player.health == 100.0 and not player.dead)
	Rules.tough = false
	who.free()
	await equip(0, 3)
	await pick(1)
	check("リオの拳銃は胸に2発、7発入り", gun.data.model == Models.RIO and gun.ammo == 7
			and gun.data.chest_damage * 2.0 >= 100.0 and gun.data.chest_damage < 100.0)
	shots = 0
	await seconds(0.5)
	for i in 240:
		player.cmd.fire_pressed = i % 4 == 0
		await ticks(1)
	player.cmd.fire_pressed = false
	check("リオの拳銃は連打しても遅い", shots in [4, 5], "2秒に%d発" % shots)
	for row: Array in [[0, 2, 1, 100, 100, 1.0], [1, 2, 1, 100, 200, 1.0], [2, 2, 1, 100, 100, 0.5], [3, 1, 2, 200, 100, 0.5],
			[1, 3, 2, 100, 150, 1.0], [3, 5, 1, 100, 200, 0.5], [3, 2, 2, 100, 100, 1.0], [3, 2, 0, 100, 100, 1.0]]:
		Rules.balance(row[0], row[1], row[2])
		check("ハンデ「%s」 %d対%d" % [Rules.HANDICAPS[row[0]], row[1], row[2]], Rules.max_health(0) == row[3] and Rules.max_health(1) == row[4]
				and minf(Rules.hold_scale(0), Rules.hold_scale(1)) == row[5], "体力 %.0f/%.0f" % [Rules.max_health(0), Rules.max_health(1)])
	check("体力が2倍でも、頭は1発", Loadout.PRIMARY[0].final_damage("head", 30.0, 1.0) >= 200.0)
	Rules.balance(0, 1, 1)
	await equip(5, 4)
	check("SMGは24ダメージ、50発", gun.data.model == Models.KISAKI and gun.ammo == 50 and gun.data.chest_damage == 24.0)
	check("SMGは近くの胴に5発", ceili(100.0 / gun.data.final_damage("chest", 8.0, 1.0)) == 5)
	shots = 0
	player.cmd.fire = true
	await seconds(1.0)
	player.cmd.fire = false
	check("SMGは1秒に15発前後", shots in [15, 16], "%d発" % shots)
	check("SMGは最も連射が速く、ARより反動が小さい", Loadout.PRIMARY.all(func(d): return d.shield or d.rounds_per_minute <= gun.data.rounds_per_minute)
			and _climb(gun.data) < _climb(Loadout.PRIMARY[0]) * 0.6, "1秒の跳ね %.1f / AR %.1f" % [_climb(gun.data), _climb(Loadout.PRIMARY[0])])
	await pick(1)
	check("ルガーは8発入り", gun.data.model == Models.AKO and gun.ammo == 8)
	for each: Resource in Loadout.SIDEARM:
		var far := ceili(100.0 / each.final_damage("chest", 40.0, 1.0))
		check("40m先の胸: %s は%d発" % [each.display_name, far], far == 3 if each == gun.data else far >= 3)
	check("ルガーは近くでも3発", ceili(100.0 / gun.data.final_damage("chest", 3.0, 1.0)) == 3)
	shots = 0
	await seconds(0.5)
	for i in 120:
		player.cmd.fire_pressed = i % 4 == 0
		await ticks(1)
	player.cmd.fire_pressed = false
	check("ルガーは1秒に4〜5発", shots in [4, 5], "%d発" % shots)
	check("見た目、音、届く距離の数がそろっている", Models.MODELS.size() == Models.SOUNDS.size() and Models.MODELS.size() == Models.REACH.size())
	for data: Resource in Loadout.PRIMARY + Loadout.SIDEARM:
		check("鳴らす音がある: " + data.display_name, Sfx.streams.has(Models.SOUNDS[data.model]))
	check("名前の数が装備と同じ", Loadout.PRIMARY_NAMES.size() == Loadout.PRIMARY.size() and Loadout.SIDEARM_NAMES.size() == Loadout.SIDEARM.size())


## 撃ち続けたとき、1秒で上へ跳ねる角度
func _climb(data: Resource) -> float:
	return data.recoil_pattern[6].y * data.recoil_scale * data.rounds_per_minute / 60.0


## SCAR と、その場での装備変更
func _test_refit() -> void:
	await equip(4, 1)
	var gun: Node = player.weapon
	check("SCARは44ダメージ、26発", gun.data.model == Models.SCAR and gun.ammo == 26 and gun.data.chest_damage == 44.0)
	check("SCARは胴に3発", ceili(100.0 / gun.data.final_damage("chest", 12.0, 1.0)) == 3)
	check("SCARはARより連射が遅い", gun.data.rounds_per_minute < Loadout.PRIMARY[0].rounds_per_minute)
	shots = 0
	player.cmd.fire = true
	await seconds(1.0)
	player.cmd.fire = false
	check("SCARは1秒に7〜8発", shots in [7, 8], "%d発" % shots)
	var left: int = gun.ammo
	player.global_position.x += 1.0
	player.hurt(30.0, false, Vector3.ZERO)
	player.grenades = 0
	var at: Vector3 = player.global_position
	player.choose(0, 1, true)
	check("その場でARに替わる", gun.data.model == Models.AR and gun.ammo == 30 and gun.switching() and not player.can_fire())
	await seconds(0.6)
	check("持ち替えの時間が過ぎれば撃てる", player.can_fire())
	check("場所、体力、グレネードはそのまま", player.global_position.distance_to(at) < 0.05 and player.health == 70.0 and player.grenades == 0)
	player.choose(4, 1, true)
	check("前の銃に戻しても弾は回復しない", gun.ammo == left, "%d発" % gun.ammo)
	await seconds(0.6)
	gun.start_reload()
	await seconds(0.3)
	player.choose(4, 2, true)
	check("サブだけ替えても、手の銃とリロードはそのまま", gun.data.model == Models.SCAR and gun.reloading() and gun.slots[1].model == Models.HOSHINO)
	for sidearm in Loadout.SIDEARM.size():
		player.choose(2, sidearm, true)
		check("盾のサブはホシノの拳銃(%d)" % sidearm, gun.slots[1].model == Models.HOSHINO)
	check("盾は下げた所から構える", player.guard == 0.0)
	await seconds(0.6)
	check("盾を構え終わる", player.guard == 1.0 and gun.data.shield)
	player.choose(0, 3, true)
	check("盾をやめると、選んでいたサブに戻る", player.guard < 0.0 and gun.slots[1].model == Models.RIO)
	player.hurt(100.0, true, Vector3.ZERO)
	player.choose(1, 1, true)
	check("倒れている間は替わらない", gun.data.model == Models.AR)
	player.frozen = false
	await reset(Vector3(0, 0, 6.5))
	check("次のラウンドで替わる", gun.data.model == Models.SNIPER and gun.ammo == 5)


## 盾を持つ人を、正面・横・後ろから部位ごとに撃つ
func _test_shield() -> void:
	var who := Target.new()
	who.body = Dummy.Body.ARONA
	who.position = Vector3(-4, 0, 6.5)
	who.guard = 1.0
	add_child(who)  # 前は -Z
	await ticks(1)
	who.apply_pose()
	var part := func(eye: Vector3, goal: String) -> String:
		var to: Vector3 = who.parts[goal].global_position - eye
		return who.raycast(eye, to.normalized()).get("part", "")
	var front := Vector3(-4, 1.65, 0.0)
	var blocked := ["head", "chest", "belly", "upper_arm_l", "upper_arm_r", "forearm_l", "forearm_r"]
	check("構えると、正面からは頭から腰まで当たらない", blocked.all(func(p: String) -> bool: return part.call(front, p) == "shield"))
	check("構えていても、すねと足には当たる", part.call(front, "shin_l") == "shin_l" and part.call(front, "foot_r") == "foot_r")
	check("横からは頭に当たる", part.call(Vector3(-9, 1.65, 6.5), "head") == "head" and part.call(Vector3(1, 1.65, 6.5), "head") == "head")
	check("後ろからは頭に当たる", part.call(Vector3(-4, 1.65, 12.0), "head") == "head")
	who.pose.set_stance(c.crouch_eye, c)
	who.apply_pose()
	check("しゃがんで構えても、足先は出る", part.call(front, "head") == "shield" and part.call(front, "foot_l") == "foot_l",
			"%s %s" % [part.call(front, "head"), part.call(front, "foot_l")])
	who.pose.set_stance(c.stand_eye, c)
	who.guard = 0.0
	who.hold(Models.PISTOL)
	who.apply_pose()
	check("拳銃を出すと頭に当たる", part.call(front, "head") == "head")
	check("拳銃を出しても、胸と腹は隠れる", part.call(front, "chest") == "shield" and part.call(front, "belly") == "shield")
	# 顔の下端まで見えているか: 頭の球の下側を狙う
	var chin: Vector3 = who.parts.head.global_position + Vector3(0, -0.13, 0)
	check("あごまで見えている", who.raycast(front, (chin - front).normalized()).get("part", "") == "head")
	who.free()

	await equip(2, 0)
	check("盾を構えて始まる", player.guard == 1.0 and player.weapon.data.shield)
	shots = 0
	player.cmd.fire = true
	player.cmd.fire_pressed = true
	player.cmd.ads = true
	await seconds(0.4)
	check("盾では撃てず、狙えない", shots == 0 and player.ads == 0.0 and not player.weapon.reloading())
	player.cmd = Player.Command.new()
	player.cmd.move = Vector2(0, 1)
	await seconds(0.5)
	near("盾を持つと遅い", player.horizontal_speed(), c.walk_speed * 0.82, 0.05)
	player.cmd = Player.Command.new()
	await pick(1)
	await seconds(0.27)
	check("撃てるようになる時には、もう頭が出ている", player.guard == 0.0, "%.2f" % player.guard)
	await seconds(0.1)
	player.cmd.fire_pressed = true
	await ticks(2)
	check("盾を持ったまま拳銃を撃てる", shots == 1)
	player.cmd = Player.Command.new()
	var sent := player.snapshot()
	var got: RefCounted = Snapshot.unpack(sent.pack(1))
	check("武器と盾が相手に伝わる", got.kind == Models.HOSHINO and got.guard == 0.0)
	await pick(0)
	await seconds(0.4)
	check("盾に戻すと構え直す", player.guard == 1.0 and Snapshot.unpack(player.snapshot().pack(2)).guard == 1.0)
	await equip(0, 0)
	check("盾を外すと消える", player.guard < 0.0 and Snapshot.unpack(player.snapshot().pack(3)).guard < 0.0)


func _test_grenade() -> void:
	await reset(Vector3(0, 0, 6.5))
	var thrown: Array = []
	player.threw.connect(func(from: Vector3, v: Vector3) -> void: thrown.append([from, v]))
	player.cmd.grenade = true
	await ticks(1)
	player.cmd.grenade = false
	check("投げている間は撃てない", not player.can_fire() and player.grenades == 0)
	await seconds(0.7)
	check("1回だけ投げる", thrown.size() == 1 and player.can_fire())
	player.cmd.grenade = true
	await ticks(2)
	player.cmd.grenade = false
	await seconds(0.7)
	check("持っていなければ投げられない", thrown.size() == 1)
	player.respawn()
	check("次のラウンドで1個に戻る", player.grenades == 1)

	# 跳ねて、部屋の中に止まる
	var ball := Grenade.new()
	ball.data = player.grenade
	ball.fuse = 2.0
	ball.velocity = thrown[0][1]
	var ends: Array = []
	ball.burst.connect(func(at: Vector3) -> void:
		ends.append(at)
		ball.queue_free())
	add_child(ball)
	ball.global_position = thrown[0][0]
	var low := 9.0
	for i in 260:
		if is_instance_valid(ball) and ends.is_empty():
			low = minf(low, ball.global_position.y)
		await ticks(1)
	check("床を抜けずに2秒で爆発", ends.size() == 1 and low > 0.05 and absf(ends[0].x) < 12.0 and absf(ends[0].z) < 8.0, str(ends))
	for i in 40:  # いろいろな向きと強さで投げても、壁や床を抜けない
		var each := Grenade.new()
		each.data = player.grenade
		each.mine = false
		each.fuse = 30.0
		each.velocity = Vector3.FORWARD.rotated(Vector3.UP, i * 0.7) * (8.0 + i * 0.3) + Vector3.UP * (i % 9 - 3)
		each.name = "try%d" % i
		add_child(each)
		each.global_position = Vector3(8.5, 1.5, 5.5) if i % 2 else Vector3(0, 1.5, 6.0)
	await seconds(2.5)
	var out := 0
	for i in 40:
		var each: Node3D = get_node("try%d" % i)
		var p := each.global_position
		out += int(p.y < 0.03 or absf(p.x) > 12.0 or absf(p.z) > 8.0)
		each.free()
	check("壁も床も抜けない", out == 0, "40個中%d個" % out)

	var space := player.get_world_3d().direct_space_state
	var data: Resource = player.grenade
	await reset(Vector3(-8, 0, 6.0))
	var body: Array = player.parts_in_world()
	var at := player.global_position
	var near_damage := Grenades.blast(space, at + Vector3(0.6, 0.07, 0), body, [], data)
	var mid := Grenades.blast(space, at + Vector3(3.0, 0.07, 0), body, [], data)
	var far := Grenades.blast(space, at + Vector3(5.5, 0.07, 0), body, [], data)
	check("近いほど痛い", near_damage >= 99.0 and mid > 25.0 and mid < 80.0 and far == 0.0, "%.0f %.0f %.0f" % [near_damage, mid, far])
	var front := at + Vector3(0, 0.07, -2.0)
	var open := Grenades.blast(space, front, body, [], data)
	await equip(2, 0)
	await reset(Vector3(-8, 0, 6.0))
	var guarded := Grenades.blast(space, front, player.parts_in_world(), player.shield_plate(), data)
	var behind := Grenades.blast(space, at + Vector3(0, 0.07, 1.6), player.parts_in_world(), player.shield_plate(), data)
	check("盾は正面の爆風を減らすが、後ろは守れない", guarded < open * 0.8 and guarded > 0.0 and behind > guarded,
			"盾なし%.0f 盾の前%.0f 後ろ%.0f" % [open, guarded, behind])
	await equip(0, 0)
	# 壁の裏: 高さ3mの壁をはさむ
	await reset(Vector3(-5.2, 0, -5.0))
	check("壁の向こうの爆発は届かない", Grenades.blast(space, Vector3(-3.0, 0.07, -5.0), player.parts_in_world(), [], data) == 0.0)


func _test_binds() -> void:
	var before: Dictionary = Settings.binds.duplicate(true)
	Settings.bind("jump", 1, -MOUSE_BUTTON_XBUTTON1)
	var side := InputEventMouseButton.new()
	side.button_index = MOUSE_BUTTON_XBUTTON1
	side.pressed = true
	check("サイドボタンを割り当てられる", side.is_action("jump") and Settings.code_of(side) == -MOUSE_BUTTON_XBUTTON1)
	check("前に使っていた操作からは外れる", not side.is_action("grenade") and Settings.binds.grenade[1] == 0)
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	space.pressed = true
	check("もう1つの割り当ては残る", space.is_action("jump"))
	Settings.bind("jump", 0, 0)
	check("空にできる", not space.is_action("jump"))
	Settings.reset_binds()
	check("初期設定に戻る", space.is_action("jump") and side.is_action("grenade") and Settings.binds == before)
	var used := {}
	var twice := 0
	for action: String in Settings.ACTIONS:
		for code: int in Settings.ACTIONS[action][1]:
			twice += int(used.has(code))
			used[code] = true
	check("初期設定に重なりがない", twice == 0)
	player.third_person = true
	player.can_third_person = false
	check("試合が始まると三人称は解除される", not player.third_person)
	player.can_third_person = true


func _test_maps() -> void:
	get_child(0).free()
	# ---- ドアと、せり上がる壁
	var lab: Node3D = Maps.make("lab")
	add_child(lab)
	await ticks(2)
	await reset(Vector3(-13.4, 0, 1.8), -PI / 2)
	var use: int = lab.find_use(player.eye_position(), Vector3.RIGHT)
	check("目の前のドアを見つける", use >= 0 and lab.use_name(use) == "ドアを開ける")
	check("後ろを向くと見つからない", lab.find_use(player.eye_position(), Vector3.LEFT) != use)
	player.cmd.move = Vector2(0, 1)
	await seconds(0.8)
	check("閉じたドアは通れない", player.global_position.x < -12.7, "%.2f" % player.global_position.x)
	lab.set_use(use, lab.want_use(use, [player.global_position]))
	await seconds(0.9)
	check("開けると通れる", player.global_position.x > -11.8, "%.2f" % player.global_position.x)
	check("人がいる間は閉まらない", lab.want_use(use, [Vector3(-12.45, 0, 1.8)]) and not lab.want_use(use, [Vector3(0, 0, 0)]))
	lab.reset_doors()
	check("次のラウンドで閉まっている", not lab.doors[lab.uses[use].doors[0]].is_open)
	var riser: int = -1
	for i in lab.uses.size():
		if lab.uses[i].name == "壁":
			riser = i
	player.cmd = Player.Command.new()
	var space := player.get_world_3d().direct_space_state
	var line := PhysicsRayQueryParameters3D.create(Vector3(-3, 1.0, -0.5), Vector3(0, 1.0, -0.5), 1)
	var flat := space.intersect_ray(line).is_empty()
	lab.set_use(riser, false)
	await seconds(0.5)
	check("スイッチで遮蔽がせり上がる", flat and not space.intersect_ray(line).is_empty())
	lab.free()

	# ---- 二階と窓: 階段を上がり、橋を渡り、窓から飛び降りる
	var tower: Node3D = Maps.make("tower")
	add_child(tower)
	await ticks(2)
	await reset(Vector3(-11.9, 0, 5.2), 0.0)
	var air := 0
	for i in 200:
		player.cmd.move = Vector2(0, 1)
		player.cmd.sprint = true
		await ticks(1)
		air += int(player.state == player.State.AIR)
	near("階段で2階に上がれる", player.global_position.y, 2.7, 0.04)
	check("階段で浮かない", air == 0, "%d回 %s" % [air, player.global_position])
	await reset(Vector3(-7.6, 2.7, 0.0), -PI / 2)
	player.cmd.move = Vector2(0, 1)
	player.cmd.sprint = true
	await seconds(2.5)
	check("橋で向かいの2階へ渡れる", player.global_position.x > 6.8 and absf(player.global_position.y - 2.7) < 0.05, str(player.global_position))
	check("橋の上はエリアに入らない", not tower.zone.contains(Vector3(0, 2.7, 0)))
	await reset(Vector3(-7.3, 2.7, -3.8), -PI / 2)
	player.cmd.move = Vector2(0, 1)
	player.cmd.jump = true
	await ticks(1)
	player.cmd.jump = false
	await seconds(1.4)
	check("2階の窓から通りへ飛び降りられる", player.global_position.x > -6.2 and player.global_position.y < 0.05, str(player.global_position))
	tower.free()

	# ---- 複数のエリア
	var twin: Node3D = Maps.make("twin")
	add_child(twin)
	var zone: Node3D = twin.zone
	var north := Vector3(0, 0, -4.6)
	var south := Vector3(0, 0, 4.6)
	zone.tick(15.0, [Vector3(9, 0, 9)])
	zone.tick(1.0, [north, south])
	check("別々の庭なら2人とも進む", zone.progress[0] > 0.9 and zone.progress[1] > 0.9)
	var was: Array = zone.progress.duplicate()
	zone.tick(1.0, [north, north])
	check("同じ庭にいると止まる", zone.progress == was)
	twin.free()
	var point: Node3D = Maps.make("point")
	add_child(point)
	zone = point.zone
	zone.tick(15.0, [Vector3(9, 0, 9)])
	zone.tick(1.0, [Vector3.ZERO, Vector3(0, 0, -8.6)])
	check("開いている場所だけが進む", zone.progress[0] > 0.9 and zone.progress[1] == 0.0 and zone.active() == 0)
	zone.tick(7.1, [Vector3(9, 0, 9)])
	zone.tick(1.0, [Vector3.ZERO, Vector3(0, 0, -8.6)])
	check("8秒で次の場所へ移る", zone.active() == 1 and zone.progress[1] == 1.0)
	point.free()
	await ticks(1)

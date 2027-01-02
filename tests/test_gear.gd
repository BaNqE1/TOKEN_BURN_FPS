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
	await _test_new_two()
	await _test_smg()
	_test_balance()
	await _test_kill_info()
	await _test_shield()
	await _test_melee()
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
	check("狙撃銃は140ダメージ。胴は1発、手足は1発では倒れない", data.chest_damage == 140.0 and data.final_damage("chest", 30.0, 1.0) >= 100.0
			and data.final_damage("belly", 5.0, 1.0) >= 100.0 and data.final_damage("shin_l", 5.0, 1.0) < 100.0 and data.final_damage("thigh_l", 5.0, 1.0) < 100.0)
	shots = 0
	for i in 200:
		player.cmd.fire_pressed = i % 4 == 0
		await ticks(1)
	player.cmd.fire_pressed = false
	check("狙撃銃は連打しても1発ずつ", shots == 2, "1.7秒に%d発" % shots)
	player.cmd.ads = true
	await seconds(0.45)
	check("狙撃銃は、構え終わるまで0.6秒かかる", player.ads < 0.8)
	await seconds(0.25)
	check("狙撃銃は狙えば散らない", player.ads == 1.0 and gun.spread(player) == 0.0)
	player.cmd.ads = false
	await seconds(0.7)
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
	who.body = Dummy.Body.PERSON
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
	Rules.use(300)
	await reset(Vector3(0, 0, 6.5))
	check("体力300で始まる", player.health == 300.0)
	player.hurt(200.0, false, Vector3.ZERO)
	check("200受けても倒れない", player.health == 100.0 and not player.dead)
	for hp: int in [100, 650, 1000]:
		Rules.use(hp)
		await reset(Vector3(0, 0, 6.5))
		check("体力%dで始まり、頭は一撃にならない" % hp, player.health == hp and not Loadout.PRIMARY[1].instant_head())
	_test_scales()
	check("おかしな体力は受け取らない", Rules.valid(0) and Rules.valid(450) and not Rules.valid(-5) and not Rules.valid(50) and not Rules.valid(5000))
	Rules.use(0)
	await reset(Vector3(0, 0, 6.5))
	check("頭が一撃のルールは体力100", player.health == 100.0)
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
	check("リオの拳銃は連打しても遅い", shots in [5, 6], "2秒に%d発" % shots)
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
	check("選べる銃では、SMGがいちばん連射が速く、初弾の跳ねも連射の跳ねもARより大きい", Loadout.PRIMARY.all(func(d): return d.shield or d.rounds_per_minute <= gun.data.rounds_per_minute)
			and _first(gun.data) > _first(Loadout.PRIMARY[0]) * 3.0 and _first(gun.data) > gun.data.recoil_pattern[1].y * gun.data.recoil_scale * 1.5
			and _climb(gun.data) > _climb(Loadout.PRIMARY[0]) * 1.5, "1秒の跳ね %.1f / AR %.1f" % [_climb(gun.data), _climb(Loadout.PRIMARY[0])])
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


## キルログに載せる、武器と倒し方
func _test_kill_info() -> void:
	const Info := preload("res://scripts/match/kill_info.gd")
	await equip(1, 5)
	var gun: Node = player.weapon
	var got: Array[Dictionary] = []
	var see := func(shot: Dictionary) -> void: got.append(shot)
	gun.fired.connect(see)
	for ads: bool in [false, true]:
		await reset(Vector3(0, 0, 6.5))
		await seconds(0.8)
		player.cmd.ads = ads
		await seconds(0.7)
		var who := Target.new()
		add_child(who)
		who.global_position = player.global_position + Vector3(0, 0, -0.9)  # のぞかない弾は散るので、外れない近さ
		player.pitch = -0.35
		await ticks(2)
		got.clear()
		player.cmd.fire_pressed = true
		await ticks(1)
		player.cmd.fire_pressed = false
		var info: int = Info.of(got[0]) if not got.is_empty() else -1
		check("スナイパー %s: 武器とノースコープが伝わる" % ("のぞく" if ads else "のぞかない"), not got.is_empty() and got[0].has("target") and info & 0xFF == Models.SNIPER
				and bool(info & Info.NOSCOPE) != ads and not info & Info.WALL, str(info))
		await seconds(0.2)  # 光った部位が元に戻るのを待つ
		who.free()
	player.cmd.ads = false
	gun.fired.disconnect(see)
	var all: int = Info.of({"kind": Models.SNIPER, "noscope": true, "walls": 2})
	check("印は3つとも出る", Info.marks(all, "head") == ["noscope", "wall", "head"] and Info.words(all, "head") == "ノースコープ 壁抜き ヘッドショット")
	check("グレネードには銃の印が付かない", Info.marks(all, "grenade").is_empty() and Info.weapon_name(all, "grenade") == "グレネード")
	check("おかしな番号は受け取らない", Info.valid(all) and not Info.valid(-1) and not Info.valid(1 << 10) and not Info.valid(Models.MODELS.size()))
	for data: Resource in Loadout.PRIMARY + Loadout.SIDEARM:
		if not data.shield:
			check("ログの絵と名前がある: " + data.display_name, Info.icon(data.model, "chest") != null and Info.weapon_name(data.model, "chest") == data.display_name)
	check("ログの絵がある: グレネードとロールケーキ", Info.icon(0, "grenade") != null and Info.icon(0, "melee") != null)


## 強さのそろい方。胸に当て続けて倒すまでの秒数と、火力と連射の釣り合い
func _test_balance() -> void:
	for data: Resource in Loadout.PRIMARY + Loadout.SIDEARM:
		if data.shield or data.bolt_action:
			continue
		var took := func(at: float) -> float: return (ceilf(100.0 / data.final_damage("chest", at, 1.0) - 0.0001) - 1.0) * 60.0 / data.rounds_per_minute
		var side: bool = data in Loadout.SIDEARM
		var near_by: float = took.call(5.0)
		var quick: float = 0.19 if data.model == Models.SCAR else 0.13 if data.model == Models.HINA else 0.22 if data.model == Models.YUKINO else 0.36 if side else 0.23  # SCARは、わざと速い。ヒナのLMGは注文の数値(44ダメージ、毎分900発)で、反動と重さで釣り合わせる(test_hina.gd)
		check("5mで倒すまで: %s" % data.display_name, near_by >= quick and near_by <= (0.47 if side else 0.31 if data.model == Models.MIKA else 0.28), "%.2f秒 / 25mなら%.2f秒" % [near_by, took.call(25.0)])
	var guns := Loadout.SIDEARM.duplicate()
	guns.erase(Loadout.SIDEARM[1])  # 消音拳銃は、静かな分だけ遅い
	guns.sort_custom(func(a: Resource, b: Resource) -> bool: return a.chest_damage < b.chest_damage)
	var falling := true
	for i in guns.size() - 1:
		falling = falling and guns[i].rounds_per_minute > guns[i + 1].rounds_per_minute
	check("サブは、1発が重いほど連射が遅い", falling, str(guns.map(func(d: Resource) -> String: return "%d→%d" % [d.chest_damage, d.rounds_per_minute])))
	check("消音拳銃は拳銃より遅い", Loadout.SIDEARM[1].rounds_per_minute < Loadout.SIDEARM[0].rounds_per_minute)
	# 新しいマップの薄い板。まっすぐ撃って、何発で倒せるか
	for row: Array in [[0, 5], [1, 1], [4, 3], [6, 3]]:
		var data: Resource = Loadout.PRIMARY[row[0]]
		var need := ceili(100.0 / data.final_damage("chest", 8.0, data.wall_factor(5.0, 1.0)) - 0.0001)
		check("薄い板越しの胸: %s は%d発" % [data.display_name, row[1]], need == row[1], "%d発" % need)


func _first(data: Resource) -> float:
	return data.recoil_pattern[0].y * data.recoil_scale


## 撃ち続けたとき、1秒で上へ跳ねる角度
func _climb(data: Resource) -> float:
	return data.recoil_pattern[6].y * data.recoil_scale * data.rounds_per_minute / 60.0


## SCAR と、その場での装備変更
func _test_refit() -> void:
	await equip(4, 1)
	var gun: Node = player.weapon
	check("SCARは48ダメージ、26発", gun.data.model == Models.SCAR and gun.ammo == 26 and gun.data.chest_damage == 48.0)
	check("SCARは胴に3発", ceili(100.0 / gun.data.final_damage("chest", 12.0, 1.0)) == 3)
	check("SCARはARより連射が遅い", gun.data.rounds_per_minute < Loadout.PRIMARY[0].rounds_per_minute)
	shots = 0
	player.cmd.fire = true
	await seconds(1.0)
	player.cmd.fire = false
	check("SCARは1秒に9発", shots in [9, 10], "%d発" % shots)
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


## 走れる向きと、体力が多いときのSMGの反動
func _test_smg() -> void:
	const Rules := preload("res://scripts/match/rules.gd")
	var gun: Node = player.weapon
	await equip(0, 0)
	player.cmd.move = Vector2(1, 0)
	player.cmd.sprint = true
	await seconds(0.3)
	check("ほかの銃では横へ走れない", not player.sprinting)
	for row: Array in [[0, 1.0], [5, 1.05]]:
		await equip(row[0], 0)
		await reset(Vector3(-11, 0, 6.5), -PI / 2)
		player.cmd.move = Vector2(0, 1)
		await seconds(0.4)
		check("歩く速さ: " + player.weapon.data.display_name, is_equal_approx(snappedf(player.horizontal_speed(), 0.01), player.config.walk_speed * row[1]), "%.2f" % player.horizontal_speed())
	player.cmd = player.Command.new()

	# キサキのSMGだけ、頭が2倍で体力200以上のとき反動が半分になる
	var smg: Resource = Loadout.PRIMARY[5]
	var base: float = smg.recoil_scale
	for row: Array in [[0, 1.0], [100, 1.0], [150, 1.0], [200, 0.5], [1000, 0.5]]:
		Rules.use(row[0])
		check("SMGの反動 %s" % ("頭は一撃" if row[0] == 0 else "体力%d" % row[0]), is_equal_approx(smg.recoil(), base * row[1]))
	check("ほかの銃の反動は変わらない", (Loadout.PRIMARY + Loadout.SIDEARM).all(func(d): return d == smg or d.recoil() == d.recoil_scale))
	await equip(5, 0)
	gun.add_recoil()
	check("実際の跳ねも半分", is_equal_approx(gun._kick.y, smg.recoil_pattern[0].y * base * 0.5), "%.2f度" % gun._kick.y)
	Rules.use(0)


## DMR とリボルバー
func _test_new_two() -> void:
	await equip(6, 5)
	var gun: Node = player.weapon
	check("DMRは60ダメージ、20発、のぞくとスコープ", gun.data.model == Models.MIDORI and gun.ammo == 20 and gun.data.chest_damage == 60.0 and gun.data.scope)
	check("DMRはどの距離でも胴に2発", ceili(100.0 / gun.data.final_damage("chest", 50.0, 1.0)) == 2 and ceili(100.0 / gun.data.final_damage("belly", 5.0, 1.0)) == 2)
	shots = 0
	player.cmd.fire = true
	player.cmd.fire_pressed = true
	await ticks(1)
	player.cmd.fire_pressed = false
	await seconds(0.8)
	player.cmd.fire = false
	check("DMRは押しっぱなしでは1発だけ", shots == 1, "%d発" % shots)
	shots = 0
	for i in 120:
		player.cmd.fire_pressed = i % 4 == 0
		await ticks(1)
	player.cmd.fire_pressed = false
	check("DMRは連打で1秒に5発前後", shots in [5, 6], "%d発" % shots)
	check("DMRの1発の跳ねはSCARより大きい", _first(gun.data) > _first(Loadout.PRIMARY[4]) * 2.0)
	await pick(1)
	check("リボルバーは60ダメージ、6発", gun.data.model == Models.HIMARI and gun.ammo == 6 and gun.data.chest_damage == 60.0)
	check("リボルバーはサブの中で連射がいちばん遅い", Loadout.SIDEARM.all(func(d): return d == gun.data or d.rounds_per_minute > gun.data.rounds_per_minute))
	await seconds(0.5)
	shots = 0
	for i in 240:
		player.cmd.fire_pressed = i % 4 == 0
		await ticks(1)
	player.cmd.fire_pressed = false
	check("リボルバーの反動は、対戦車ライフルを除く全武器で最大", (Loadout.PRIMARY + Loadout.SIDEARM).all(func(d): return d == gun.data or d.model == Models.KARIN or _first(d) < _first(gun.data)))
	check("リボルバーは2秒に4〜5発", shots in [4, 5], "%d発" % shots)
	check("いちばん新しい銃も、相手に正しく伝わる", Snapshot.unpack(player.snapshot().pack(1)).kind == Models.HIMARI
			and Models.MODELS.size() - 1 == Models.MIKA)
	var ar: Resource = Loadout.PRIMARY[0]
	var scar: Resource = Loadout.PRIMARY[4]
	var smg: Resource = Loadout.PRIMARY[5]
	var yukino: Resource = Loadout.PRIMARY[10]
	var mika: Resource = Loadout.PRIMARY[11]
	check("ユキノのARは、ARとSCARの間", yukino.model == Models.YUKINO and ["chest_damage", "rounds_per_minute", "magazine", "recoil_scale", "move_scale", "ads_time", "reload_time"].all(
			func(k: String) -> bool: return yukino.get(k) > minf(ar.get(k), scar.get(k)) and yukino.get(k) < maxf(ar.get(k), scar.get(k))))
	var climb := func(o: Resource) -> float:
		var sum := 0.0
		for shot in int(o.rounds_per_minute / 60.0):
			sum += o.recoil_pattern[mini(shot, o.recoil_pattern.size() - 1)].length() * o.recoil_scale
		return sum
	check("ミカのSMGは、キサキのより安定して火力は控えめ", mika.model == Models.MIKA and climb.call(mika) < climb.call(smg) * 0.5 and mika.hip_spread < smg.hip_spread
			and mika.chest_damage * mika.rounds_per_minute < smg.chest_damage * smg.rounds_per_minute, "1秒の跳ね %.1f度 / %.1f度" % [climb.call(mika), climb.call(smg)])
	var fake := Snapshot.new()
	fake.kind = Models.MODELS.size() - 1
	check("武器の番号の上限が、武器の数と合っている", Snapshot.unpack(fake.pack(1)).kind == Models.MODELS.size() - 1)


func swing() -> void:
	player.cmd.melee = true
	await ticks(1)
	player.cmd.melee = false


## ロールケーキ: 届く距離、向き、壁、盾
func _test_melee() -> void:
	var data: Resource = player.melee
	var hits: Array = []
	player.struck.connect(func(s: Dictionary) -> void: hits.append(s))
	var who := Target.new()
	who.body = Dummy.Body.PERSON
	add_child(who)
	var lane := Vector3(-8, 0, 6.5)
	for row: Array in [["正面1.5m", Vector3(0, 0, -1.5), true], ["正面1.9m", Vector3(0, 0, -1.9), true], ["3m", Vector3(0, 0, -3.0), false],
			["真横", Vector3(1.4, 0, 0), false], ["後ろ", Vector3(0, 0, 1.2), false], ["少し斜め", Vector3(0.6, 0, -1.3), true]]:
		await equip(0, 0)
		await reset(lane)
		who.global_position = lane + row[1]
		who.health = 100.0
		who.visible = true
		who.apply_pose()
		hits.clear()
		await swing()
		check("押した瞬間に振り始める", player.swing_progress() >= 0.0 and not player.can_fire()) if row[0] == "正面1.5m" else null
		await seconds(data.hit_time + 0.02)
		check("ロールケーキ %s: %s" % [row[0], "当たる" if row[2] else "当たらない"], hits.size() == int(row[2]))
		if row[2] and hits.size() == 1:
			check("  1発100ダメージで倒れる", hits[0].damage == 100.0 and hits[0].killed and not who.visible)
	await seconds(data.swing_time)
	check("振り終わると撃てる", player.can_fire())
	# リロードと持ち替えの途中でも振れる
	await reset(lane)
	player.weapon.ammo = 3
	player.weapon.start_reload()
	await seconds(0.3)
	await swing()
	check("リロードをやめてすぐ振る", player.swing_progress() >= 0.0 and not player.weapon.reloading() and player.weapon.ammo == 3)
	await seconds(data.swing_time + 0.05)
	hits.clear()
	player.cmd.melee = true
	await seconds(data.swing_time * 0.5)
	check("押し続けても、振り終わるまで次は出ない", player.swing_progress() > 0.3)
	player.cmd.melee = false
	# 壁越し: 射撃場の壁(x=-4、厚さ0.4)をはさむ
	await reset(Vector3(-4.7, 0, -5.0), -PI / 2)
	who.global_position = Vector3(-3.3, 0, -5.0)
	who.health = 100.0
	who.visible = true
	who.apply_pose()
	hits.clear()
	await swing()
	await seconds(0.3)
	check("壁の向こうには当たらない", hits.is_empty())
	# 盾
	await reset(lane)
	who.guard = 1.0
	for front: bool in [true, false]:
		who.global_position = lane + Vector3(0, 0, -1.6)
		who.rotation.y = PI if front else 0.0
		who.health = 100.0
		who.visible = true
		who.apply_pose()
		hits.clear()
		await swing()
		await seconds(data.hit_time + 0.15)
		if front:
			var eye := player.eye_position()
			var shot := func() -> String: return who.raycast(eye, (who.parts.chest.global_position - eye).normalized()).get("part", "")
			check("正面の盾は、のけぞるだけで倒れない", hits.size() == 1 and hits[0].part == "shield_break" and who.health == 100.0)
			check("のけぞった盾は、胸を守れない", shot.call() not in ["shield", ""], shot.call())
			await seconds(data.shield_stagger - 0.6)
			check("その間は開いたまま", shot.call() not in ["shield", ""], shot.call())
			await seconds(0.7)
			check("時間が過ぎると構え直す", shot.call() == "shield" and who.pose.knock == 0.0)
		else:
			check("後ろからなら盾があっても倒れる", hits.size() == 1 and hits[0].killed)
	who.free()
	# 殴られた側
	await equip(2, 0)
	player.knock_shield()
	await seconds(0.2)
	player.cmd.slot = 1
	await ticks(1)
	player.cmd.slot = -1
	await seconds(0.5)
	check("のけぞっている間は、拳銃に替えても撃てない", not player.can_fire() and player.pose_knock() > 0.9)
	var got: RefCounted = Snapshot.unpack(player.snapshot().pack(1))
	check("のけぞりが相手に伝わる", got.knock > 0.9 and got.swing < 0.0)
	await seconds(data.shield_stagger - 0.6)
	check("時間が過ぎると撃てる", player.can_fire() and player.pose_knock() == 0.0)
	await swing()
	await seconds(0.2)
	got = Snapshot.unpack(player.snapshot().pack(1))
	check("振っている動きが相手に伝わる", got.swing > 0.2 and got.swing < 0.6, "%.2f" % got.swing)
	# 何かの途中でも、やめさせてのけぞらせる
	await equip(2, 0)
	await swing()
	hits.clear()
	who = Target.new()
	who.body = Dummy.Body.PERSON
	add_child(who)
	who.global_position = player.global_position + Vector3(0, 0, -1.5)
	player.knock_shield()
	await seconds(data.hit_time + 0.1)
	check("殴りかけていても、当てる前に止まる", player.swing_progress() < 0.0 and hits.is_empty() and player.pose_knock() > 0.9)
	who.free()
	await equip(2, 0)
	var thrown: Array = []
	var see := func(_a: Vector3, _b: Vector3) -> void: thrown.append(1)
	player.threw.connect(see)
	player.cmd.grenade = true
	await ticks(1)
	player.cmd.grenade = false
	check("投げ始めた", player.throw_progress() >= 0.0 and player.grenades == 0)
	player.knock_shield()
	await ticks(1)
	check("投げる途中で止まり、グレネードは戻る", player.throw_progress() < 0.0 and player.grenades == 1)
	player.cmd.grenade = true
	await seconds(1.0)
	player.cmd.grenade = false
	check("のけぞっている間は投げられない", thrown.is_empty() and player.grenades == 1)
	player.threw.disconnect(see)
	await equip(2, 0)
	await pick(1)
	await seconds(0.5)
	player.weapon.ammo = 2
	player.weapon.start_reload()
	player.knock_shield()
	player.cmd.reload = true
	await seconds(0.3)
	player.cmd.reload = false
	check("リロードも止まり、のけぞっている間は始められない", not player.weapon.reloading() and player.weapon.ammo == 2)
	# 殴る、投げるの途中で盾が下がっている相手を正面から殴る
	await equip(0, 0)
	await reset(lane)
	who = Target.new()
	who.body = Dummy.Body.PERSON
	add_child(who)
	for low: float in [0.0, 0.5]:
		who.guard = low
		who.pose.knock = 0.0
		who._knock_left = 0.0
		who.global_position = lane + Vector3(0, 0, -1.6)
		who.rotation.y = PI
		who.health = 100.0
		who.swing = 0.3
		who.apply_pose()
		hits.clear()
		await swing()
		await seconds(data.swing_time + 0.05)
		check("殴っている途中の盾(構え%.1f)を殴っても、のけぞる" % low, hits.size() == 1 and hits[0].part == "shield_break", str(hits.map(func(h: Dictionary) -> String: return h.part)))
	who.free()
	await equip(0, 0)
	player.knock_shield()
	check("盾を持っていなければ、のけぞらない", player.pose_knock() == 0.0 and player.can_fire())


## 盾を持つ人を、正面・横・後ろから部位ごとに撃つ
func _test_shield() -> void:
	var who := Target.new()
	who.body = Dummy.Body.PERSON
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
		each.velocity = Vector3.FORWARD.rotated(Vector3.UP, i * 0.7) * (8.0 + i * 0.45) + Vector3.UP * (i % 9 - 3)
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
	await _blast_walls(space, data)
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
	Settings.bind_only("grenade", 0, KEY_M)
	Settings._yield_key("music")
	check("M をほかで使っていたら、BGMの切り替えは空ける", Settings.binds.music == [0, 0] and Settings.binds.grenade[0] == KEY_M)
	Settings.reset_binds()
	# 近接攻撃がなかった頃の設定を引き継ぐ
	Settings.bind_only("melee", 0, 0)
	Settings.bind_only("melee", 1, 0)
	Settings.bind_only("third_person", 0, KEY_V)
	Settings.bind_only("use", 1, -MOUSE_BUTTON_XBUTTON2)
	Settings._make_room()
	check("前の設定からでも、V とサイドボタンで殴れる", Settings.binds == before, str(Settings.binds.melee))
	Settings.bind_only("melee", 0, 0)
	Settings.bind_only("melee", 1, 0)
	Settings.bind_only("third_person", 0, 0)
	Settings.bind_only("grenade", 0, KEY_V)
	Settings._make_room()
	check("自分で V に割り当てた操作は奪わない", Settings.binds.grenade[0] == KEY_V and Settings.binds.melee[0] == 0)
	Settings.reset_binds()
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


## 薄い床と薄い壁を空中に作り、爆風とグレネードが抜けないか
func _blast_walls(space: PhysicsDirectSpaceState3D, data: Resource) -> void:
	var slab := StaticBody3D.new()
	for each: Array in [[Vector3(0, 0, 0), Vector3(8, 0.2, 8)], [Vector3(0, 1.1, 0), Vector3(8, 2, 0.04)], [Vector3(20, 0, 0), Vector3(8, 0.03, 8)]]:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = each[1]
		shape.position = each[0]
		slab.add_child(shape)
	add_child(slab)
	slab.global_position = Vector3(0, 60, 0)
	await ticks(2)
	var feet := Vector3(0, 60.1, 1.5)
	var body := [feet + Vector3(0, 0.1, 0), feet + Vector3(0, 1.0, 0), feet + Vector3(0, 1.6, 0)]
	check("天井のすぐ下の爆発は、上の階に届かない", Grenades.blast(space, Vector3(0, 59.85, 1.5), body, [], data) == 0.0 and Grenades.blast(space, Vector3(0, 59.83, 1.5), body, [], data) == 0.0)
	check("同じ階なら届く", Grenades.blast(space, Vector3(1, 60.17, 1.5), body, [], data) > 100.0)
	var close := Vector3(0, 60.1, 0.34)  # 薄い壁に密着し、腕だけが向こうへ出ている
	check("壁の向こうへ出た腕だけでは受けない", Grenades.blast(space, Vector3(0, 61.2, -0.8), [close + Vector3.UP, close + Vector3.UP * 1.5, close + Vector3(0, 1.2, -0.5)], [], data) == 0.0)
	var up: Node3D = preload("res://scripts/weapons/grenade.gd").new()
	up.data = data
	add_child(up)
	up.set_physics_process(false)
	var highest := -INF
	for i in 20:
		up.fuse = 2.0
		up.global_position = Vector3(20, 59.6, 0)
		up.velocity = Vector3(3, 4 + i, 1)
		for k in 40:
			up._physics_process(1.0 / 120)
			highest = maxf(highest, up.global_position.y)
	check("薄い屋根を、グレネードが下から抜けない", highest < 60.0, "%.2f" % highest)
	up.free()
	var bombs: Node3D = Grenades.new()
	add_child(bombs)
	var ball: ArrayMesh = bombs._ball(Vector3(0, 61, 0.5), 1.05)
	check("爆発の見た目も、壁の手前で止まる", ball.get_aabb().position.z * 1.05 > -0.5 and ball.get_aabb().end.z > 0.95 and ball.get_aabb().position.y * 1.05 > -0.9, str(ball.get_aabb()))
	bombs.free()
	slab.free()


## 体力を選ぶルールの、ダメージの倍率
func _test_scales() -> void:
	const Rules := preload("res://scripts/match/rules.gd")
	var grenades: Node = Grenades.new()
	var shells: Node = preload("res://scripts/weapons/shells.gd").new()
	var guns := (Loadout.PRIMARY + Loadout.SIDEARM + [Loadout.TWIN, Loadout.PRIMARY[7].other_ammo]).filter(func(d: Resource) -> bool: return not d.shield)
	var took := func(d: Resource) -> Array: return ["chest", "belly", "head", "shin_l"].map(func(p: String) -> float: return d.final_damage(p, 5.0, 1.0))
	Rules.use(200)
	check("標準の倍率は、頭2倍、手足0.6倍", guns.all(func(d: Resource) -> bool: return took.call(d) == [d.chest_damage, d.belly_damage, d.chest_damage * 2.0, d.chest_damage * 0.6]))
	check("ショットガンは3種類、連射は7種類に分かれる", guns.filter(func(d: Resource) -> bool: return d.shotgun).size() == 3 and guns.filter(func(d: Resource) -> bool: return d.automatic).size() == 7,
			str(guns.filter(func(d: Resource) -> bool: return d.automatic).map(func(d: Resource) -> String: return d.display_name)))
	Rules.scales = [300, 100, 150, 80, 50, 200]
	check("種類ごとの威力と、頭と手足の倍率が効く", guns.all(func(d: Resource) -> bool:
		var power := 0.5 if d.shotgun else 1.5 if d.automatic else 0.8
		var got: Array = took.call(d)
		return is_equal_approx(got[0], d.chest_damage * power) and is_equal_approx(got[1], d.belly_damage * power) and is_equal_approx(got[2], got[0] * 3.0) and is_equal_approx(got[3], got[0])))
	check("グレネードとメカの榴弾にも、別の倍率が効く", grenades._power() == 2.0 and is_equal_approx(shells._power(), shells.mech.power() * 2.0))
	Rules.use(0)
	check("頭が一撃のルールでは、倍率は効かない", guns.all(func(d: Resource) -> bool: return d.power() == 1.0) and Loadout.PRIMARY[3].final_damage("head", 3.0, 1.0) == Loadout.PRIMARY[3].chest_damage * 2.0 and grenades._power() == 1.0)
	check("おかしな倍率は受け取らない", Rules.valid_scales([200, 60, 100, 100, 100, 100]) and not Rules.valid_scales([200, 60, 100]) and not Rules.valid_scales([200, 60, 100, 100, 100, 0])
			and not Rules.valid_scales([200.0, 60, 100, 100, 100, 100]) and not Rules.valid_scales(5))
	check("変えた所だけを短く出す", Rules.scale_words(Rules.standard()) == "標準" and Rules.scale_words([250, 60, 100, 100, 50, 100]) == "頭2.5 散弾0.5")
	Rules.scales = Rules.standard()
	grenades.free()
	shells.free()

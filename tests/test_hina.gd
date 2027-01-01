extends "res://tests/test_movement.gd"
## ヒナのLMG。強さ(44ダメージ、毎分900発)と、その代わりの弱点(遅さ、反動、散り、長いリロード)。

const Loadout := preload("res://scripts/weapons/loadout.gd")
const Models := preload("res://scripts/weapons/gun_models.gd")
const Rules := preload("res://scripts/match/rules.gd")
const Snapshot := preload("res://scripts/net/snapshot.gd")
const Dummy := preload("res://scripts/player/dummy.gd")
const LMG := 9
const LANE := Vector3(-11, 0, 6.5)

var gun: Node
var d: Resource
var others := (Loadout.PRIMARY + Loadout.SIDEARM).filter(func(o: Resource) -> bool: return o.model not in [Models.HINA, Models.KARIN])
var shots: Array[Dictionary] = []


func _run() -> void:
	Settings.read_only = true
	gun = player.weapon
	gun.fired.connect(func(s: Dictionary) -> void: shots.append(s))
	await equip(LMG)
	d = gun.data
	_test_power()
	await _test_slow()
	await _test_recoil()
	await _test_reload()
	await _test_model()


func equip(primary: int) -> void:
	player.choose(primary, 0)
	await reset(LANE, -PI / 2)


func _test_power() -> void:
	check("LMGは胸も腹も44ダメージ、毎分900発、75発", d.model == Models.HINA and d.chest_damage == 44.0 and d.belly_damage == 44.0
			and d.rounds_per_minute == 900.0 and gun.ammo == 75)
	check("胴にはどの距離でも3発", [3.0, 15.0, 25.0, 60.0].all(func(m: float) -> bool: return ceili(100.0 / d.final_damage("belly", m, 1.0) - 0.0001) == 3))
	check("頭は、一撃のルールなら1発", d.final_damage("head", 40.0, 0.5) >= 100.0)
	Rules.use(300)
	check("体力300では頭が2倍で88、胴は7発", d.final_damage("head", 5.0, 1.0) == 88.0 and ceili(300.0 / d.final_damage("chest", 5.0, 1.0)) == 7)
	check("メカのシールドにも44ずつ", d.final_damage("mech", 5.0, 1.0) == 44.0)
	Rules.use(0)
	var wall := func(o: Resource) -> float: return o.wall_factor(15.0, 1.0)
	check("壁抜きはARより強く、スナイパーより弱い", wall.call(d) > wall.call(Loadout.PRIMARY[0]) and wall.call(d) < wall.call(Loadout.PRIMARY[1]),
			"15cmの板で %.2f" % wall.call(d))
	check("相手にもLMGと伝わる", Snapshot.unpack(player.snapshot().pack(1)).kind == Models.HINA)


func _test_slow() -> void:
	check("持つと全武器でいちばん遅い", others.all(func(o: Resource) -> bool: return o.move_scale > d.move_scale))
	check("持ち替えとリロードも、いちばん長い", others.all(func(o: Resource) -> bool: return o.draw_time < d.draw_time and o.reload_time < d.reload_time))
	check("のぞくのは、スコープの銃の次に遅い", others.all(func(o: Resource) -> bool: return o.scope or o.ads_time < d.ads_time))
	player.cmd.move = Vector2(0, 1)
	await seconds(0.5)
	near("歩く速さは0.72倍", player.horizontal_speed(), c.walk_speed * 0.72, 0.03)
	player.cmd.sprint = true
	await seconds(0.5)
	near("走る速さも0.72倍", player.horizontal_speed(), c.sprint_speed * 0.72, 0.03)
	shots.clear()
	player.cmd.fire = true
	var n := 0
	while shots.is_empty() and n < 100:
		await ticks(1)
		n += 1
	near("走ってから撃つまで、ほかの銃より長い", n * TICK, c.sprint_to_fire + d.sprint_delay, 0.02)
	check("ほかの銃は変わらない", others.all(func(o: Resource) -> bool: return o.sprint_delay == 0.0 and o.crouch_recoil == 1.0 and o.reload_extra.is_empty()))
	await equip(LMG)
	gun.select(1)
	await seconds(0.5)
	gun.select(0)
	await seconds(0.8)
	check("持ち替えて0.8秒では撃てない", not player.can_fire())
	await seconds(0.15)
	check("0.9秒を過ぎると撃てる", player.can_fire())


## 1秒撃ち続けた弾の向き。狙いから外れた角度(度)の組で返す
func spray(crouch: bool, time := 1.0) -> Array:
	await reset(LANE, -PI / 2)
	player.cmd.ads = true
	player.cmd.crouch = crouch
	await seconds(d.ads_time + 0.3)
	gun.rng.seed = 3
	shots.clear()
	player.cmd.fire = true
	await seconds(time)
	player.cmd.fire = false
	return shots.map(func(s: Dictionary) -> Vector2: return Vector2(rad_to_deg(atan2(s.dir.z, s.dir.x)), rad_to_deg(asin(s.dir.y))))


func _test_recoil() -> void:
	var first := func(o: Resource) -> float: return o.recoil_pattern[0].y * o.recoil_scale
	check("初弾の跳ねは、SMGやリボルバーより小さい", first.call(d) < first.call(Loadout.PRIMARY[5]) and first.call(d) < first.call(Loadout.SIDEARM[5]) * 0.3)
	var aims: Array = await spray(false)
	check("1秒に15発", aims.size() in [15, 16], "%d発" % aims.size())
	near("狙えば初弾は照準どおり", aims[0].length(), 0.0, 0.01)
	check("5発で上に5度、横に1度より大きく跳ねる", aims[4].y > 5.0 and absf(aims[4].x) > 1.0, str(aims[4]))
	var side: Array = aims.map(func(a: Vector2) -> float: return a.x)
	check("横にも大きく振れる", side.max() - side.min() > 4.0, "%.1f度" % (side.max() - side.min()))
	var up: float = aims[14].y
	var low: Array = await spray(true)
	near("しゃがむと反動が3〜4割減る", low[14].y / up, d.crouch_recoil, 0.08)
	check("しゃがみの倍率", d.crouch_recoil >= 0.6 and d.crouch_recoil <= 0.7)
	var climbs := {}
	for id in Loadout.PRIMARY.size():  # 跳ねは、どの銃でも同じやり方で測る
		var o: Resource = Loadout.PRIMARY[id]
		if o.shield or o.bolt_action or o.model == Models.KARIN:
			continue
		var total := Vector2.ZERO
		for i in int(o.rounds_per_minute / 60.0):
			total += o.recoil_pattern[mini(i, o.recoil_pattern.size() - 1)].abs() * o.recoil_scale
		climbs[o.display_name] = total
	check("1秒の跳ねは、ARの2.5倍以上", climbs.LMG.y >= climbs.AR.y * 2.5, "%.1f度 / AR %.1f度" % [climbs.LMG.y, climbs.AR.y])
	check("上も横も、全武器でいちばん暴れる", climbs.values().all(func(v: Vector2) -> bool: return v.y <= climbs.LMG.y and v.x <= climbs.LMG.x), str(climbs))
	# 3発ずつ区切れば、照準はほとんど戻る
	await reset(LANE, -PI / 2)
	player.cmd.ads = true
	await seconds(d.ads_time + 0.1)
	shots.clear()
	for i in 2:
		player.cmd.fire = true
		await seconds(0.15)
		player.cmd.fire = false
		await seconds(0.45)
	check("3発で区切ると、次も狙いの近くから始まる", shots.size() == 6 and rad_to_deg(shots[3].dir.angle_to(shots[0].dir)) < 0.5,
			"%d発 ずれ%.2f度" % [shots.size(), rad_to_deg(shots[3].dir.angle_to(shots[0].dir)) if shots.size() > 3 else 99.0])
	# 腰だめ
	await equip(LMG)
	var still: float = gun.spread(player)
	check("腰だめの散りは、狙撃銃のほかでいちばん大きい", others.all(func(o: Resource) -> bool: return o.scope or o.hip_spread < still), "%.1f度" % still)
	player.cmd.fire = true
	await seconds(1.0)
	player.cmd.fire = false
	check("撃ち続けると、さらに広がる", gun.spread(player) > still * 1.7, "%.1f度" % gun.spread(player))


func _test_reload() -> void:
	await equip(LMG)
	gun.ammo = 10
	Sfx.log.clear()
	player.cmd.reload = true
	await ticks(1)
	player.cmd.reload = false
	await seconds(4.3)
	check("リロードは4.5秒", gun.reloading() and gun.ammo == 10)
	await seconds(0.25)
	check("終わると75発", not gun.reloading() and gun.ammo == 75)
	check("ふた、箱、弾帯、ふた、ボルトの順に鳴る", Sfx.log.map(func(e: Array) -> String: return e[0]) == ["cover", "mag_out", "belt", "mag_in", "cover", "bolt"], str(Sfx.log))
	gun.ammo = 10
	gun.start_reload()
	await seconds(2.0)
	gun.select(1)
	await seconds(0.4)
	gun.select(0)
	check("途中で持ち替えると、弾は戻らない", gun.ammo == 10 and not gun.reloading())


func _test_model() -> void:
	var view := Models.create(Models.HINA)
	view.first_person = true
	add_child(view)
	view.animate(0.01, 0.4)
	var opened: float = view.cover.rotation.x
	view.animate(0.01, -1.0)
	check("リロードの間だけ、ふたが開く", opened < -0.8 and view.cover.rotation.x == 0.0)
	check("弾の箱と弾帯は、弾倉として動く", view.mag.get_child_count() >= 10)
	view.free()
	# 人形が持ち、ほかの銃へ持ち替えても壊れない
	var who := Dummy.new()
	who.body = Dummy.Body.PERSON
	add_child(who)
	for kind in [Models.HINA, Models.AR, Models.HINA]:
		who.hold(kind)
		who.apply_pose()
		await ticks(1)
	check("人形も持てる", who.gun.find_children("*", "MeshInstance3D", true, false).size() > 10)
	who.free()

extends "res://tests/test_mech.gd"
## キルストリークのドローン。飛ぶ道、見回り、見つける、聞く、撃つ、撃ち落とす、通信の受け取り。

const Drone := preload("res://scripts/match/drone.gd")
const Paths := preload("res://scripts/match/drone_paths.gd")

var drones: Node
var said := []


func _run() -> void:
	drones = main.drones
	if not OS.get_cmdline_user_args().is_empty():
		await _test_every_map()
		return
	drones.told.connect(func(text: String, kind: int) -> void: said.append([kind, text]))
	await _test_practice()
	await _test_sight()
	await _test_hearing()
	await _test_fire()
	await _test_shot_down()
	await _test_events()


## マップを替え、練習用の的をどける
func stage(which: String) -> void:
	main.show_map(which)
	for each: Node in get_tree().get_nodes_in_group("targets"):
		if each != foe:
			each.remove_from_group("targets")


func launch() -> Drone:
	drones.clear()
	await ticks(4)
	drones._blocked()
	drones._begin()
	while not drones.paths.ready:
		await ticks(1)
	return drones.mine()


## ドローンを、決めた所に決めた向きで止める
func put(at: Vector3, yaw := 0.0) -> void:
	var each: Drone = drones.mine()
	each.global_position = at
	each.yaw = yaw
	each.velocity = Vector3.ZERO
	drones.brain.foe = null
	drones.brain.lost = INF
	drones.brain.lock = 0.0
	drones.brain._way.clear()


func _test_practice() -> void:
	stage("open")
	await reset(Vector3(0, 0, 8.0))
	await ticks(4)
	drones.press()
	var each: Drone = drones.mine()
	check("練習中はキーですぐ出せる。目の前に出る", each != null and each.global_position.distance_to(player.eye_position()) < 1.2)
	await seconds(2.0)
	check("2秒以内に道を調べ終わって動き出す", drones.paths.ready and each.velocity.length() > 1.0, str(each.velocity))
	check("残りの時間が減り、画面に出る", absf(each.left - 38.0) < 0.1 and ("残り38秒" in drones.status() or "残り39秒" in drones.status()) and "耐久150" in drones.status(), drones.status())
	var size: Vector3 = (each._body.mesh as Mesh).get_aabb().size
	check("本体は横0.95m、高さ0.54m、奥行0.68mくらい。人の頭の4倍近い幅", size.x > 0.85 and size.x < 1.05 and size.y > 0.45 and size.z > 0.6, str(size))
	drones.press()
	await ticks(2)
	check("もう一度押すと消える", drones.mine() == null and get_tree().get_nodes_in_group("targets").all(func(t: Node) -> bool: return not t is Drone))
	Rules.use(150)
	said.clear()
	drones.press()
	check("体力200未満のルールでは出せない", drones.mine() == null and said == [[0, "このルールではシロコのドローンは使えません(体力200以上のルールで使えます)"]], str(said))
	Rules.use(200)
	each = await launch()
	each.left = 0.02
	await ticks(5)
	check("40秒たつと消える", drones.mine() == null)
	check("キルログの名前と絵がある", KillInfo.weapon_name(0, "drone") == "シロコのドローン" and KillInfo.icon(0, "drone") != null and KillInfo.marks(0, "drone").is_empty())


func begin_match() -> void:
	main.game.phase = main.game.Phase.LIVE
	main.game.round_id = 1
	main.game.time_left = 60.0


func end_match() -> void:
	main.game.phase = main.game.Phase.IDLE
	drones.clear()
	main.streaks.reset()
	main.remotes.clear()
	foe.queue_free()
	Net.roster = {}


func _test_sight() -> void:
	stage("open")
	await reset(Vector3(-14, 0, 9))
	_make_foe()
	foe.can_hit = main.game.hittable_enemy
	begin_match()
	_stand(Vector3(0, 0, -9))
	var each := await launch()
	put(Vector3(0, 1.9, -1.0), PI)
	await ticks(15)
	check("背中側の相手には気づかない", drones.brain.foe == null and each.mode == Drone.PATROL)
	put(Vector3(0, 1.9, -1.0), 0.0)
	await ticks(15)
	check("正面の相手を見つけて、追い始める", drones.brain.foe == foe and each.mode == Drone.LOCK)
	foe.protect = 1.0
	await ticks(14)
	check("復活した直後の無敵の人は狙わない", drones.brain.foe == null)
	foe.protect = 0.0
	# 壁の向こう
	stage("arena")
	await ticks(4)
	each = await launch()
	var space := player.get_world_3d().direct_space_state
	var hidden := Vector3.INF
	for id: int in drones.paths.ids:
		var at: Vector3 = drones.paths.spot(id)
		if at.distance_to(Vector3(0, 1.9, 0)) < 12.0 and at.y < 2.0 and not space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 1.9, 0), at, 9)).is_empty() \
				and not space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 1.9, 0), at + Vector3.DOWN * 1.2, 9)).is_empty():
			hidden = at
			break
	_stand(hidden - Vector3.UP * 1.9)
	put(Vector3(0, 1.9, 0), atan2(-hidden.x, -hidden.z))
	drones.brain._search([foe])
	check("壁の向こうの相手は見えない", hidden != Vector3.INF and drones.brain.foe == null)
	# 見失う
	put(Vector3(0, 1.9, 0), 0.0)
	drones.brain.place = hidden
	drones.brain.lost = 0.0
	_stand(Vector3(100, 0, 100))
	await seconds(1.0)
	check("見失っても、少しの間は最後の場所を探す", each.mode == Drone.CHASE)
	await seconds(3.3)
	check("4秒見つからなければ、見回りに戻る", each.mode == Drone.PATROL)
	end_match()


func _test_hearing() -> void:
	stage("open")
	await reset(Vector3(-14, 0, 9))
	_make_foe()
	foe.can_hit = main.game.hittable_enemy
	foe.noise.connect(drones.heard.bind(2))
	begin_match()
	var each := await launch()
	_stand(Vector3(100, 0, 0))
	var heard_at := func(reach: float, far: float) -> bool:
		put(Vector3(0, 1.9, 0))
		drones.heard(Vector3(far, 0, 0), reach, 2)
		return drones.brain.lost == 0.0
	check("走る足音は11mなら聞こえる。14mでは聞こえない", heard_at.call(20.0, 11.0) and not heard_at.call(20.0, 14.0))
	check("歩く足音は6mなら聞こえる。9mでは聞こえない", heard_at.call(12.0, 6.0) and not heard_at.call(12.0, 9.0))
	check("しゃがみ歩きは3mでも聞こえない", not heard_at.call(3.0, 3.0))
	put(Vector3(0, 1.9, 0))
	Net.roster[3] = {"name": "味方", "team": 0, "away": false, "ready": true}
	drones.heard(Vector3(3, 0, 0), 20.0, 3)
	check("味方の足音は追わない", drones.brain.lost == INF)
	Net.roster.erase(3)
	# 本物の足音から
	put(Vector3(0, 1.9, 0))
	each.yaw = PI
	var step := Snapshot.new()
	step.position = Vector3(-3, 0, -4)
	step.velocity = Vector3(6.2, 0, 0)
	step.eye_height = 1.65
	foe._states = [step]
	drones.data.sight = 0.1  # 目をつぶらせて、耳だけで
	var turned := false
	for i in 90:
		await ticks(1)
		turned = turned or each.mode == Drone.CHASE
	drones.data.sight = 30.0
	check("後ろを走る人の足音で追い始める", turned)
	end_match()


func _test_fire() -> void:
	stage("open")
	await reset(Vector3(-14, 0, 9))
	_make_foe()
	foe.can_hit = main.game.hittable_enemy
	begin_match()
	Rules.use(1000)  # 倒れずに測り続けられるように
	foe.revive()
	_stand(Vector3(0, 0, -9))
	var each := await launch()
	put(Vector3(0, 1.9, -3.0))
	heard.clear()
	Sfx.log.clear()
	await seconds(0.6)
	check("見つけてから0.7秒は撃たない。先に狙いの音が鳴る", heard.is_empty() and Sfx.log.any(func(s: Array) -> bool: return s[0] == "drone_lock"))
	await seconds(10.0)
	var sum: float = heard.reduce(func(a: float, h: Array) -> float: return a + h[1], 0.0)
	check("止まっている相手には、毎秒10くらい", sum / 9.9 > 8.0 and sum / 9.9 < 11.5, "%.1f" % (sum / 9.9))
	check("部位は drone で、1発5", heard.all(func(h: Array) -> bool: return h[0] == "drone" and h[1] == 5.0), str(heard.slice(0, 2)))
	check("見えている相手には寄りすぎず、近くにいる", each.global_position.distance_to(foe.global_position) > 2.5 and each.global_position.distance_to(foe.global_position) < 11.0)
	check("追っている間は、ピコピコと速く鳴る", Sfx.log.filter(func(s: Array) -> bool: return s[0] == "drone_beep").size() >= 15)
	var goal: Vector3 = drones.brain.aim_at(foe)
	heard.clear()
	foe.guard = 1.0
	_stand(foe.global_position)
	var state: Snapshot = foe._states[0]
	state.guard = 1.0
	state.yaw = atan2(-(each.global_position - foe.global_position).x, -(each.global_position - foe.global_position).z)
	foe._show(state)
	var blocked: bool = foe.raycast(each.global_position, each.global_position.direction_to(goal)).get("part") == "shield"
	check("正面の盾で防げる", blocked)
	# 倒す
	Rules.use(200)
	foe.revive()
	state.guard = -1.0
	foe._show(state)
	foe.health = 4.0
	main.streaks.reset()
	await seconds(2.0)
	check("倒せる。倒した分は、キルストリークの数に入らない", foe.dead and heard[-1][2] and main.streaks.count == 0, str(heard.slice(-1)))
	await ticks(15)
	check("倒した後は見回りに戻る", each.mode == Drone.PATROL)
	end_match()


func _test_shot_down() -> void:
	stage("open")
	await reset(Vector3(0, 0, 9))
	_make_foe()
	begin_match()
	_stand(Vector3(12, 0, -9))
	drones._on_event("drone", [1, 1, Vector3(0, 2.2, -1), PI], 2)
	var each: Drone = drones.flying.get(2)
	check("相手の知らせで現れ、大きく知らせる", each != null and each.enemy and said[-1] == [-1, "相手のシロコのドローンが作動"], str(said[-1]))
	await seconds(0.7)  # 出た直後は小さく、だんだん開く
	var hit := each.raycast(Vector3(0, 2.2, 9), Vector3.FORWARD)
	check("機体の真ん中に当たる", hit.get("part") == "drone_body" and absf(hit.distance - 9.7) < 0.5, str(hit))
	check("ポッドにも当たり、何もない所には当たらない", not each.raycast(Vector3(0.34, 2.2, 9), Vector3.FORWARD).is_empty() and each.raycast(Vector3(0.7, 2.2, 9), Vector3.FORWARD).is_empty()
			and each.raycast(Vector3(0, 2.75, 9), Vector3.FORWARD).is_empty())
	var ar: Resource = load("res://data/weapons/ar.tres")
	check("ARなら5発くらいで落ちる", ceili(drones.data.health / ar.final_damage("drone_body", 10.0, 1.0)) in [4, 5, 6], str(ar.final_damage("drone_body", 10.0, 1.0)))
	# 本物の銃で
	var seat := Vector3(0, 2.2, 4.5)
	each.follow(seat, PI, Vector3.ZERO, Drone.PATROL)
	player.cmd.ads = true
	await seconds(0.4)
	check("射線に遮蔽がない", player._ray(player.eye_position(), seat, 9).is_empty())
	var shots := 0
	for i in 400:
		if not drones.flying.has(2):
			break
		var to: Vector3 = each.global_position - player.eye_position()
		player.yaw = atan2(-to.x, -to.z) + deg_to_rad(player.weapon.recoil.x)
		player.pitch = asin(to.normalized().y) - deg_to_rad(player.weapon.recoil.y)
		player.cmd.fire = true
		each.follow(seat, PI, Vector3.ZERO, Drone.PATROL)
		await ticks(1)
		shots = player.weapon.data.magazine - player.weapon.ammo
	player.cmd.fire = false
	player.cmd.ads = false
	check("銃で撃ち落とせる", not drones.flying.has(2) and shots <= 8 and said[-1] == [1, "ドローンを撃ち落とした"], "%d発 %s" % [shots, str(said[-1])])
	check("人を倒した数には入らない", main.streaks.count == 0)
	# 遅れて届いた知らせ
	drones._on_event("drone_at", [1, 1, Vector3(0, 2, 0), 0.0, Vector3.ZERO, 0, 50.0], 2)
	check("落ちた後に届いた位置では、現れない", not drones.flying.has(2))
	drones._on_event("drone_at", [1, 2, Vector3(0, 2, 0), 0.0, Vector3.ZERO, 0, 50.0], 2)
	check("途中から入った人には、位置の知らせで現れ、体力も合う", drones.flying.has(2) and drones.flying[2].health == 50.0)
	main.grenades._explode(drones.flying[2].global_position + Vector3(0, -0.5, 0))
	check("グレネードでも落とせる", not drones.flying.has(2))
	# 近接
	drones._on_event("drone", [1, 3, player.eye_position() + Vector3(0, 0, -1.2), PI], 2)
	each = drones.flying[2]
	each.follow(each.global_position, PI, Vector3.ZERO, 0)
	player.yaw = 0.0
	player.pitch = 0.0
	await ticks(2)
	var cake := _cake_hit()
	check("近くなら、ロールケーキでも当たる", cake.get("target") == each, str(cake))
	end_match()


func _cake_hit() -> Dictionary:
	return preload("res://scripts/weapons/melee.gd").strike(player.get_world_3d().direct_space_state, get_tree().get_nodes_in_group("targets"), player.eye_position(), player.aim_basis() * Vector3.FORWARD, player.melee)


func _test_events() -> void:
	stage("open")
	await reset(Vector3(0, 0, 9))
	_make_foe()
	begin_match()
	_stand(Vector3(12, 0, -9))
	for bad: Array in [[1], [1, 1], [1, "x", Vector3.ZERO, 0.0], [1, 1, Vector3(NAN, 0, 0), 0.0], [9, 1, Vector3.ZERO, 0.0]]:
		drones._on_event("drone", bad, 2)
	drones._on_event("drone", [1, 1, Vector3(0, 2, 0), 0.0], 9)
	drones._on_event("drone_at", [1, 1, Vector3(0, 2, 0), INF, Vector3.ZERO, 0, 50.0], 2)
	drones._on_event("drone_at", [1, 1, Vector3(0, 2, 0), 0.0, Vector3.ZERO, 7, 50.0], 2)
	check("壊れた知らせと、知らない人は無視する", drones.flying.is_empty())
	# 自分のドローンが撃たれる
	main.streaks.reset()
	drones.press()
	check("2人倒すまで出せない", drones.mine() == null and "あと2人" in said[-1][1], str(said[-1]))
	drones.held = true
	drones.press()
	var own: Drone = drones.mine()
	check("出すと、使った分は消える", own != null and not drones.held)
	drones.press()
	check("対戦では、押し直しても消えない", drones.mine() == own)
	check("自分と味方の弾は当たらない", own.raycast(own.global_position + Vector3(0, 0, 5), Vector3.FORWARD).is_empty())
	drones._on_event("drone_hit", [1, Net.my_id(), own.serial + 1, 50.0], 2)
	drones._on_event("drone_hit", [1, Net.my_id(), own.serial, NAN], 2)
	check("違う機体や、数でないダメージは無視する", own.health == 150.0)
	drones._on_event("drone_hit", [1, Net.my_id(), own.serial, 60.0], 2)
	check("敵の弾で減る", own.health == 90.0)
	drones._on_event("drone_hit", [1, Net.my_id(), own.serial, 9999.0], 2)
	check("撃ち落とされると、知らせが出る", drones.mine() == null and said[-1] == [0, "ドローンが撃ち落とされた"], str(said[-1]))
	# 自分が倒れても飛び続け、ラウンドが変わると消える
	drones.held = true
	drones.press()
	player.hurt(900.0, true, Vector3.ZERO)
	await ticks(5)
	check("出した人が倒れても、ドローンは残る", drones.mine() != null and player.dead)
	main.grenades.clear()
	check("ラウンドが変わると消える", drones.mine() == null)
	player.frozen = false
	# 相手が抜けた
	drones._on_event("drone", [1, 5, Vector3(0, 2, 0), 0.0], 2)
	Net.roster[2].away = true
	await ticks(2)
	check("出した人が抜けると消える", drones.flying.is_empty())
	end_match()
	main.restart_practice()


## 全部のマップで、道ができ、壁に埋まらず、広く見回れるか
func _test_every_map() -> void:
	var names: Array = main.Maps.playable()
	var only := OS.get_cmdline_user_args()
	var part := int(only[0])  # 重いので、run.sh が5つに分けて動かす。0〜4。マップの名前なら、それだけを調べる
	names = names.filter(func(k: String) -> bool: return names.find(k) % 5 == part) if only[0].is_valid_int() else Array(only[0].split("+"))
	for which: String in names:
		stage(which)  # 的を撃たず、見回りだけを見る
		await reset(main.map.spawn_spot(0).origin)
		await ticks(4)
		var spent := Time.get_ticks_msec()
		var each := await launch()
		spent = Time.get_ticks_msec() - spent
		var net: Paths = drones.paths
		var cut := []
		for spawn: Transform3D in main.map.spawns + main.map.respawns:
			if net.route(main.map.spawns[0].origin + Vector3.UP * 1.9, spawn.origin + Vector3.UP * 1.9).is_empty():
				cut.append(spawn.origin)
		var cells := {}
		var inside := 0
		var still := 0.0
		var worst := 0.0
		each.left = 100.0
		var open := {}  # ドローンが通れる区画。小さいマップでは少ないので、見回る広さはこの4割で足りる
		for id: int in net.ids:
			var at := net.spot(id)
			open[Vector2i(floori(at.x / 6.0), floori(at.z / 6.0))] = true
		var all := open.size()
		var wide := mini(9, int(all * 0.4))
		for i in 120 * 90:  # 行き先は運で決まるので、36秒で足りなければ、90秒まで待つ
			if i >= 120 * 36 and cells.size() >= wide:
				break
			await get_tree().physics_frame
			if i % 12 == 0:
				var at := each.global_position
				cells[Vector2i(floori(at.x / 6.0), floori(at.z / 6.0))] = true
				var ball := PhysicsShapeQueryParameters3D.new()
				ball.shape = SphereShape3D.new()
				ball.shape.radius = 0.3
				ball.transform.origin = at
				ball.collision_mask = 1
				inside += int(not player.get_world_3d().direct_space_state.intersect_shape(ball, 1).is_empty())
				still = still + 0.1 if each.velocity.length() < 0.4 else 0.0
				worst = maxf(worst, still)
		check("%s: 道ができ、広く見回り、壁に埋まらず、止まらない" % which, cut.is_empty() and net.ids.size() > 200 and cells.size() >= wide and inside <= 2 and worst < 2.5,
				"点%d 調べる時間%dms 行った区画%d/%d 埋まり%d 止まり%.1f秒 行けない所%s" % [net.ids.size(), spent, cells.size(), all, inside, worst, str(cut)])

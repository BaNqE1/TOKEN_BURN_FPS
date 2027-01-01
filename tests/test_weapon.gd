extends "res://tests/test_movement.gd"
## 銃のテスト。道具(reset, ticks など)は移動のテストと共通。

const Target := preload("res://scripts/map/target.gd")
const Ballistics := preload("res://scripts/weapons/ballistics.gd")

var d: Player.Weapon.WeaponData
var target: Target
var shots: Array[Dictionary] = []


func _run() -> void:
	d = player.weapon.data
	player.weapon.fired.connect(func(s: Dictionary) -> void: shots.append(s))
	for old in get_tree().get_nodes_in_group("targets"):
		old.free()
	target = Target.new()
	target.rotation.y = PI
	add_child(target)
	target.set_process(false)

	_test_damage()
	_test_hit_shapes()
	await _test_walls()
	await _test_firing()
	await _test_recoil()
	await _test_empty()


func trace(from: Vector3, to: Vector3) -> Dictionary:
	return Ballistics.trace(player.get_world_3d().direct_space_state, [target], from, (to - from).normalized(), d)


func bullets(part: String, distance: float, wall := 1.0) -> int:
	return ceili(100.0 / d.final_damage(part, distance, wall) - 0.0001)


func _test_damage() -> void:
	for row in [["head", 1, 1], ["chest", 4, 5], ["belly", 4, 5], ["thigh_l", 6, 7], ["forearm_r", 6, 7]]:
		var got := [bullets(row[0], 5), bullets(row[0], 25)]
		check("必要弾数 %s 近/25m" % row[0], got == [row[1], row[2]], str(got))
	near("腕と脚は胴体の0.6倍", d.part_damage("shin_l") / d.part_damage("chest"), 0.6, 0.001)
	near("12mまでは減らない", d.falloff(12.0), 1.0, 0.001)
	near("中間はなだらか", d.falloff(18.5), 0.875, 0.001)


## 命中計算を、画面に見えているメッシュの形と突き合わせる
func _test_hit_shapes() -> void:
	target.position = Vector3(0, 50, 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for item in [["立ち", 1.65, 0.0, 0.0, 0.0], ["しゃがみ", 1.05, 1.0, 0.0, 0.0],
			["リーン", 1.65, 0.0, 0.0, 1.0], ["スライディング", 0.85, 1.0, 1.0, 0.0]]:
		target.pose.eye_height = item[1]
		target.pose.crouch = item[2]
		target.pose.slide = item[3]
		target.pose.lean = item[4]
		target.apply_pose()
		var wrong := 0
		var hits := 0
		for i in 1500:
			var from := target.position + Vector3(rng.randf_range(-1, 1), rng.randf_range(0, 2), 0).normalized() * 0.5 \
					+ Vector3(rng.randf_range(-4, 4), rng.randf_range(0, 2), 4)
			var to := target.position + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0, 1.8), rng.randf_range(-0.6, 0.4))
			var dir := (to - from).normalized()
			# 見えているメッシュの位置と大きさから、別の方法で最短距離を求める
			var want := ""
			var best := INF
			for part_name: String in target.parts:
				var part: MeshInstance3D = target.parts[part_name]
				var mesh: CapsuleMesh = part.mesh
				var half := part.global_basis.y * (mesh.height * 0.5 - mesh.radius)
				var t := _march(from, dir, part.global_position - half, part.global_position + half, mesh.radius)
				if t < best:
					best = t
					want = part_name
			var got := target.raycast(from, dir)
			if want != "":
				hits += 1
			if got.is_empty() != (want == "") or (want != "" and absf(got.distance - best) > 0.005):
				if not _grazing(from, dir):
					wrong += 1
		check("見た目と当たり判定が一致: %s" % item[0], wrong == 0 and hits > 200, "%d/1500 不一致, 命中 %d" % [wrong, hits])
	target.pose = Target.BodyPose.new()
	target.apply_pose()
	var front := target.raycast(target.position + Vector3(0, 1.3, 5), Vector3.FORWARD)
	check("構えた腕が胸の中心を隠さない", front.get("part") == "chest", str(front))
	front = target.raycast(target.position + Vector3(0, 1.65, 5), Vector3.FORWARD)
	check("正面から頭に当たる", front.get("part") == "head")


## 弾道が表面をかすめるだけ(0.5mm以内)なら、探索側の誤差なので数えない
func _grazing(from: Vector3, dir: Vector3) -> bool:
	for part_name: String in target.parts:
		var part: MeshInstance3D = target.parts[part_name]
		var mesh: CapsuleMesh = part.mesh
		var half := part.global_basis.y * (mesh.height * 0.5 - mesh.radius)
		var near_points := Geometry3D.get_closest_points_between_segments(from, from + dir * 12,
				part.global_position - half, part.global_position + half)
		if absf(near_points[0].distance_to(near_points[1]) - mesh.radius) < 0.0005:
			return true
	return false


## 少しずつ進めて当たりを探す(式とは独立した確かめ方)
func _march(o: Vector3, dir: Vector3, a: Vector3, b: Vector3, r: float) -> float:
	var t := 0.0
	for i in 200:
		var p := o + dir * t
		var gap := p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b)) - r
		if gap < 0.0002:
			return t
		t += gap
		if t > 12.0:
			break
	return INF


func _test_walls() -> void:
	await ticks(2)
	var x := 7.0
	for row in [[5, 0.7], [10, 0.6], [20, 0.4]]:
		target.position = Vector3(x, 0, -6)
		var s := trace(Vector3(x, 1.3, -2), Vector3(x, 1.3, -6))
		near("木 %dcm で残る威力" % row[0], s.wall, row[1], 0.001)
		near("  胸へのダメージ", s.get("damage", 0.0), 32.0 * row[1], 0.01)
		s = trace(Vector3(x, 1.65, -2), Vector3(x, 1.65, -6))
		check("  壁越しでも頭は一発", s.get("part") == "head" and s.damage >= 100.0)
		x += 1.7
	target.position = Vector3(8.7, 0, -5.2)
	var straight := trace(Vector3(8.7, 1.3, -3), Vector3(8.7, 1.3, -5.2))
	var slanted := trace(Vector3(10.0, 1.3, -3.5), Vector3(8.7, 1.3, -5.2))
	check("斜めに抜くと威力がさらに落ちる", slanted.walls == 1 and slanted.wall < straight.wall, "%.2f < %.2f" % [slanted.wall, straight.wall])
	target.position = Vector3(5, 0, -6)
	var blocked := trace(Vector3(5, 1.65, -2), Vector3(5, 1.65, -6))
	check("コンクリートは抜けない", not blocked.has("target") and blocked.walls == 0)
	target.position = Vector3(7, 0, -6)
	var room := get_child(0)
	room._box(Vector3(7, 1.1, -5), Vector3(1.3, 2.2, 0.05), Color.WHITE, true, 1.0)
	await ticks(2)
	check("2枚目の壁で止まる", not trace(Vector3(7, 1.65, -2), Vector3(7, 1.65, -6)).has("target"))


func fire_for(s: float) -> void:
	player.cmd.fire = true
	await seconds(s)
	player.cmd.fire = false


func _test_firing() -> void:
	target.position = Vector3(0, 50, 0)
	await reset(Vector3(-11, 0, 6.5), -PI / 2)
	shots.clear()
	player.cmd.fire = true
	var n := 0
	while player.weapon.ammo > 0 and n < 1000:
		await ticks(1)
		n += 1
	near("30発を撃ち切る時間", n * TICK, 29 * 60.0 / 700.0, 0.03)
	check("弾数は30", shots.size() == 30, str(shots.size()))
	n = 0
	while player.weapon.ammo == 0 and n < 1000:
		await ticks(1)
		n += 1
	near("空になると自動リロード", n * TICK, d.reload_time + 60.0 / 700.0, 0.04)
	player.cmd.fire = false

	# 腰だめ
	var widest := 0.0
	var total := 0.0
	await reset(Vector3(-11, 0, 6.5), -PI / 2)
	for i in 60:
		player.weapon.reset()
		shots.clear()
		await fire_for(TICK)
		var angle := rad_to_deg(shots[0].dir.angle_to(Vector3.RIGHT))
		widest = maxf(widest, angle)
		total += angle
	check("腰だめは散る", total / 60.0 > 0.8 and widest <= d.hip_spread + 0.01, "平均 %.2f度 最大 %.2f度" % [total / 60.0, widest])
	near("静止した腰だめの拡散", player.weapon.spread(player), d.hip_spread + d.hip_spread_per_shot, 0.01)
	player.cmd.move = Vector2(0, 1)
	await seconds(0.4)
	check("動くと広がる", player.weapon.spread(player) > d.hip_spread + 1.0, "%.2f度" % player.weapon.spread(player))

	# ADS
	await reset(Vector3(-11, 0, 6.5), -PI / 2)
	player.cmd.ads = true
	await seconds(d.ads_time + 0.03)
	shots.clear()
	await fire_for(TICK)
	near("ADS初弾は照準どおり", rad_to_deg(shots[0].dir.angle_to(Vector3.RIGHT)), 0.0, 0.001)
	player.weapon.reset()
	player.cmd.move = Vector2(1, 0)
	await seconds(0.2)
	near("ADSなら動いても散らない", player.weapon.spread(player), 0.0, 0.001)
	player.cmd.reload = true
	player.weapon.ammo = 10
	await ticks(1)
	player.cmd.reload = false
	await seconds(0.3)
	check("リロード中はADSが解ける", player.ads == 0.0)

	# ダッシュから
	await reset(Vector3(-11, 0, 6.5), -PI / 2)
	sprint()
	await seconds(0.4)
	shots.clear()
	player.cmd.fire = true
	n = 0
	while shots.is_empty() and n < 100:
		await ticks(1)
		n += 1
	near("ダッシュから撃つまで", n * TICK, c.sprint_to_fire, 0.02)
	check("撃つとダッシュが解ける", not player.sprinting)
	await reset(Vector3(0, 0, 3.8))
	player.cmd.move = Vector2(0, 1)
	await jump()
	shots.clear()
	player.cmd.fire = true
	await seconds(0.3)
	check("乗り越え中は撃てない", shots.is_empty())


func _test_recoil() -> void:
	var runs: Array = []
	for run in 3:
		await reset(Vector3(-11, 0, 6.5), -PI / 2)
		player.cmd.ads = true
		await seconds(0.3)
		shots.clear()
		await fire_for(1.0)
		runs.append(shots.map(func(s: Dictionary) -> Vector3: return s.dir))
	check("反動: 最初の3発は毎回同じ軌道", range(3).all(func(i: int) -> bool:
		return runs[0][i].is_equal_approx(runs[1][i]) and runs[0][i].is_equal_approx(runs[2][i])))
	check("反動: 連射が続いても、ほぼ同じ軌道", rad_to_deg(runs[0][9].angle_to(runs[1][9])) < 1.0
			and rad_to_deg(runs[0][9].angle_to(runs[2][9])) < 1.0)
	var climb := rad_to_deg(asin(runs[0][9].y))
	check("反動: 10発の連射で、最初の頃(約4度)より少し大きく跳ねる", climb > 4.5 and climb < 7.5, "%.1f度" % climb)
	# 単発なら、間を0.4秒あければ照準は元の場所に戻っている
	await reset(Vector3(-11, 0, 6.5), -PI / 2)
	player.cmd.ads = true
	await seconds(0.3)
	shots.clear()
	for i in 3:
		await fire_for(0.03)
		await seconds(0.37)
	check("反動: 単発なら照準が戻る", shots.size() == 3 and rad_to_deg(shots[0].dir.angle_to(shots[2].dir)) < 0.15,
			"%d発 ずれ%.2f度" % [shots.size(), rad_to_deg(shots[0].dir.angle_to(shots[-1].dir))])
	await fire_for(0.5)
	var up := player.weapon.recoil.y
	await seconds(0.8)
	check("撃ち終わると照準が戻る", up > 2.0 and absf(player.weapon.recoil.y) < 0.05, "%.2f度→%.2f度" % [up, player.weapon.recoil.y])
	player.weapon.recoil = Vector2(0, 3)
	var rest := player.weapon.absorb(Vector2(0, -4))
	check("抑えた分だけ反動が消える", is_equal_approx(rest.y, -1.0) and is_zero_approx(player.weapon.recoil.y))


## 空で射撃を押すと、どの銃でもリロードが始まる
func _test_empty() -> void:
	const Loadout := preload("res://scripts/weapons/loadout.gd")
	var gun: Node = player.weapon
	var bad := []
	for slot in 2:
		for data: Resource in [Loadout.PRIMARY, Loadout.SIDEARM][slot]:
			if data.shield:
				continue
			await reset(Vector3(-11, 0, 6.5), -PI / 2)
			gun.setup(data if slot == 0 else Loadout.PRIMARY[0], Loadout.SIDEARM[0] if slot == 0 else data)
			if slot == 1:
				gun.select(1)
				await seconds(data.draw_time + 0.05)
			gun.ammo = 1
			await click()
			var calm: bool = gun.ammo == 0 and not gun.reloading()
			await seconds(0.1)
			calm = calm and not gun.reloading()  # 押さなければ始まらない
			await click()  # 次の1発を待つ間でもよい
			var began: bool = gun.reloading()
			await seconds(data.reload_time + 0.05)
			if not calm or not began or gun.ammo != data.magazine:
				bad.append("%s %s %s %d" % [data.display_name, calm, began, gun.ammo])
			gun.ammo = 1  # 撃ち切っても押し続ける
			player.cmd.fire = true
			player.cmd.fire_pressed = true
			await ticks(1)
			player.cmd.fire_pressed = false
			await seconds(60.0 / data.rounds_per_minute + 0.1)
			if not gun.reloading():
				bad.append("%s 押しっぱなし" % data.display_name)
			player.cmd.fire = false
	check("どの銃も、空で射撃を押すか、押し続けると、リロードが始まる", bad.is_empty(), str(bad))

	gun.setup(Loadout.PRIMARY[1], Loadout.SIDEARM[0])
	await reset(Vector3(-11, 0, 6.5), -PI / 2)
	gun.ammo = 0
	sprint()
	await seconds(0.4)
	await click()
	check("走っていても、押せば始まる", gun.reloading())
	await reset(Vector3(-11, 0, 6.5), -PI / 2)
	gun.ammo = 0
	gun.select(1)
	gun.ammo = 0
	await click()
	check("持ち替え中は始まらない", not gun.reloading() and gun.switching())
	await seconds(0.6)
	player.cmd.melee = true
	await ticks(1)
	player.cmd.melee = false
	player.cmd.fire = true
	await ticks(5)
	check("殴っている間は始まらない", not gun.reloading() and player.swing_progress() >= 0.0)
	await seconds(1.0)
	check("殴り終わると始まる", gun.reloading())
	player.cmd.fire = false
	gun.reload_left = 0.0
	player._knock_left = 0.3
	await click()
	check("盾を弾かれている間は始まらない", not gun.reloading())
	await seconds(0.5)
	player.frozen = true
	await click()
	check("開始前は始まらない", not gun.reloading())
	player.frozen = false
	gun.setup(Loadout.PRIMARY[2], Loadout.SIDEARM[0])
	await click()
	check("盾では何も起きない", not gun.reloading())


func click() -> void:
	player.cmd.fire = true
	player.cmd.fire_pressed = true
	await ticks(1)
	player.cmd.fire = false
	player.cmd.fire_pressed = false

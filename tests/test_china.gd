extends "res://tests/test_movement.gd"
## 龍門楼: 銅鑼と影壁、爆竹の煙、空を回る龍、橋の落とし戸、格子窓。本体(main.tscn)を動かし、実際に撃って調べる。

const Ballistics := preload("res://scripts/weapons/ballistics.gd")
const Dragons := preload("res://scripts/map/dragons.gd")
const UP := 3.0
var main: Node
var map: Node3D


func _run() -> void:
	get_child(0).free()
	player.free()
	Settings.read_only = true
	Settings.map = "china"
	Settings.shuffle = false
	Settings.tough = false
	Settings.primary = 0
	main = load("res://scenes/main.tscn").instantiate()
	main.get_node("Player").local_input = false
	add_child(main)
	main.close_lobby()
	player = main.player
	player.local_input = false
	map = main.map
	for each: Node in get_tree().get_nodes_in_group("targets"):
		each.free()
	await ticks(3)
	await _windows()
	await _ways()
	await _hatches()
	await _gong()
	await _crackers()
	await _dragons()
	await _doorways()


func stand(at: Vector3, yaw: float) -> void:
	await reset(at, yaw)
	player.pitch = 0.0
	await seconds(0.3)


func shoot(spot: Vector3) -> void:
	var to: Vector3 = spot - player.eye_position()
	player.yaw = atan2(-to.x, -to.z)
	player.pitch = asin(to.normalized().y)
	player.cmd.ads = true  # 腰だめだと、ばらつきで外れることがある
	await seconds(0.4)
	player.cmd.fire = true
	player.cmd.fire_pressed = true
	await ticks(1)
	player.cmd = Player.Command.new()
	await ticks(3)


func leap(time: float) -> void:
	player.cmd.move = Vector2(0, 1)
	await seconds(0.3)
	player.cmd.jump = true
	await ticks(1)
	player.cmd.jump = false
	await seconds(time)
	player.cmd = Player.Command.new()


func broken() -> int:
	return map.breakables.filter(func(b: Node) -> bool: return b.broken).size()


func named(title: String) -> Array:
	return range(map.uses.size()).filter(func(i: int) -> bool: return map.uses[i].name == title)


func _windows() -> void:
	check("格子窓がたくさんある", map.breakables.size() > 40, "%d" % map.breakables.size())
	check("番号が並びと合っている", range(map.breakables.size()).all(func(i: int) -> bool: return map.breakables[i].get_meta("breakable") == i))
	for spot: Array in [[Vector3(-14.0, UP, -6.4), PI / 2, "西(前庭)"], [Vector3(-12.2, UP, -5.5), PI, "南(前庭)"], [Vector3(-8.2, UP, -5.5), PI, "南(中庭)"],
			[Vector3(1.6, UP, -6.6), -PI / 2, "東(池の庭)"], [Vector3(-4.2, UP, -11.5), 0.0, "北(裏路地)"]]:
		await stand(spot[0], spot[1])
		await leap(2.0)
		var at: Vector3 = player.global_position
		check("2階の%sの窓から飛び降りられる" % spot[2], at.y < 0.1 and broken() > 0 and (at.x < -15.0 or at.x > 2.5 or at.z < -12.5 or at.z > -4.5), str(at))
		map.reset_doors()
	check("次のラウンドで、窓は元に戻る", broken() == 0)
	await stand(Vector3(-16.5, 0, -10.4), -PI / 2)
	var last := {}
	var spy := func(shot: Dictionary) -> void: last.merge(shot, true)
	player.weapon.fired.connect(spy)
	await shoot(Vector3(-14.9, 1.6, -10.4))
	player.weapon.fired.disconnect(spy)
	check("撃つと格子ごと割れ、弾は中へ通る", broken() in [1, 2] and last.end.x > -14.0 and last.walls == 0, "%d %s" % [broken(), last.end])
	map.reset_doors()


func _ways() -> void:
	await stand(Vector3(-14.2, 0, -11.5), -PI / 2)
	player.cmd.move = Vector2(0, 1)
	player.cmd.sprint = true
	await seconds(1.5)
	player.cmd = Player.Command.new()
	check("階段をダッシュで上がれる", player.global_position.x > -7.4 and absf(player.global_position.y - UP) < 0.05, str(player.global_position))
	await stand(Vector3(0.8, UP, 0.9), -PI / 2)
	await leap(1.2)
	check("橋の欄干を越えて、エリアへ飛び降りられる", player.global_position.y < 0.05 and player.global_position.x > 1.6, str(player.global_position))
	await stand(Vector3(-9.0 - 3.2, 0, 1.8), -PI / 2)
	player.cmd.move = Vector2(0, 1)
	await seconds(1.0)
	player.cmd = Player.Command.new()
	check("円い門を歩いて通れる", player.global_position.x > -9.8 and player.global_position.y < 0.05, str(player.global_position))
	await stand(Vector3(-16.0, 0, 9.6), -PI / 2)
	player.cmd.move = Vector2(0, 1)
	var top := 0.0
	for i in 260:
		await ticks(1)
		top = maxf(top, player.global_position.y)
	player.cmd = Player.Command.new()
	check("太鼓橋を歩いて渡れる", top > 0.85 and player.global_position.x > -8.5 and player.global_position.y < 0.1, "%.2f %s" % [top, player.global_position])


func _hatches() -> void:
	var all := named("落とし戸")
	check("落とし戸が4つある", all.size() == 4)
	for each: Array in [[all[0], Vector3(-10.6, UP, -7.4), "楼の2階"], [all[2], Vector3(0, UP, -2.6), "橋の上"]]:
		var door: Node = map.doors[map.uses[each[0]].doors[0]]
		await stand(each[1], 0.0)
		check("%sの落とし戸に立てる" % each[2], absf(player.global_position.y - UP) < 0.03 and map.find_use(player.eye_position(), Vector3.FORWARD) == each[0])
		player.used.emit()
		await seconds(0.9)
		check("%sの落とし戸が開いて、1階へ落ちる" % each[2], door.is_open and player.global_position.y < 0.05, "%.2f" % player.global_position.y)
		map.reset_doors()
		await shoot(each[1] + Vector3(0.3, 0, 0))
		check("%sの落とし戸は、下から撃っても開く" % each[2], door.is_open)
		map.reset_doors()
		check("%sの落とし戸は、次のラウンドで閉じている" % each[2], not door.is_open)
	check("橋の落とし戸の下は、制圧エリアの中", map.zone.contains(Vector3(0, 0, -2.6)))


func _gong() -> void:
	var use: int = named("銅鑼")[0]
	var walls: Array = map.uses[use].doors.slice(0, 2).map(func(i: int) -> Node: return map.doors[i])
	var see := func() -> bool: return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-9, 1.5, 1.6), Vector3(-3.6, 1.5, 1.6), Ballistics.WORLD_MASK)).is_empty()
	check("初めは影壁が立っていて、向こうが見えない", walls.all(func(w: Node) -> bool: return absf(w.position.y - 1.2) < 0.01) and not see.call())
	await stand(Vector3(-3.0, 0, -3.0), 0.0)
	check("銅鑼に F の案内が出る", map.find_use(player.eye_position(), Vector3.FORWARD) == use and map.use_name(use).begins_with("銅鑼を鳴らす"))
	await stand(Vector3(-9.3, 0, -2.2), 0.0)
	await shoot(Vector3(-3.0, 1.24, -3.9))
	await seconds(0.5)
	check("銅鑼を遠くから撃つと、影壁が2枚とも沈み、射線が通る", walls.all(func(w: Node) -> bool: return w.position.y < -1.2) and see.call())
	await stand(Vector3(-5.6, 0, 1.2), 0.0)
	await seconds(9.0)
	check("沈んだ壁の上に人がいる間は、上がらない", walls[0].is_open and player.global_position.y < 0.05)
	await stand(Vector3(-8, 0, 1.2), 0.0)
	await seconds(0.6)
	check("どくと、せり上がる", walls.all(func(w: Node) -> bool: return not w.is_open and absf(w.position.y - 1.2) < 0.01))
	player.global_position = Vector3(3.0, 0, 3.0)
	player.yaw = PI
	await ticks(5)
	player.used.emit()
	await seconds(0.5)
	check("反対側の銅鑼は F でも鳴る", walls[1].is_open)
	map.reset_doors()
	check("次のラウンドで、影壁は立っている", not walls[0].is_open and absf(walls[0].position.y - 1.2) < 0.01)


func _crackers() -> void:
	var all := named("爆竹")
	check("爆竹が4つある", all.size() == 4)
	for use: int in all:
		var it: Node3D = map.doors[map.uses[use].doors[0]]
		var string: Vector3 = it._string.global_position + Vector3.DOWN * 0.8
		var from: Vector3 = it.to_global(it.smoke_at)
		await stand(from * Vector3(1, 0, 1), 0.0)
		await shoot(string)
		check("爆竹を撃つと爆ぜて、煙が出る", it.is_open and it.smoking() and it._smoke.visible and not it._string.visible, str(it.closed_at))
		map.reset_doors()
		check("次のラウンドで、煙は消えて爆竹が下がっている", not it.smoking() and not it._smoke.visible and it._string.visible)
	var use: int = all[0]
	var it: Node3D = map.doors[map.uses[use].doors[0]]
	main._decide_use(use)
	await seconds(1.5)
	main._decide_use(use)
	check("煙の間に F を押しても、消えない", it.is_open and it.smoking())
	await seconds(it.SMOKE)
	check("煙は時間がたつと晴れる", not it.smoking() and not it._smoke.visible and it.is_open)
	await seconds(it.REARM - it.SMOKE - 1.0)
	check("しばらくすると、次の爆竹が下がる", not it.is_open and it._string.visible)
	map.reset_doors()


func _dragons() -> void:
	var ring: Node3D = map.get_children().filter(func(n: Node) -> bool: return n is Dragons)[0]
	var even := true
	var low := INF
	var clear := true  # 橋の中を通り抜けない
	for step in 160:
		for i in ring.JOINTS:
			var a: Vector3 = ring.spot(step * 0.1, 0, i)
			even = even and (a * Vector3(-1, 1, -1)).distance_to(ring.spot(step * 0.1, 1, i)) < 0.06
			low = minf(low, a.y)
			clear = clear and (absf(a.x) > 2.5 or a.y > 6.0)
	check("二頭の龍は、いつも180度回した位置にいる", even)
	check("龍は、下の人に届かない高さを飛び、橋の屋根を越える", low - 0.4 > 2.9 and clear, "%.2f" % low)
	var solid: Array = ring.find_children("*", "StaticBody3D", true, false)
	check("龍は弾だけを止め、人にはぶつからない", solid.size() == ring.JOINTS * 2 and solid.all(func(b: Node) -> bool: return b.collision_layer == 8))
	map.time = 5.0
	await ticks(3)
	var now := player.get_world_3d().direct_space_state
	var body: Vector3 = ring.spot(5.0, 0, 5)
	var line := func() -> Dictionary: return now.intersect_ray(PhysicsRayQueryParameters3D.create(body + Vector3.UP * 2.0, body + Vector3.DOWN * 1.0, Ballistics.WORLD_MASK))
	check("龍の胴は弾を止める", not line.call().is_empty() and line.call().position.distance_to(body) < 0.6)
	map.time = 9.0
	await ticks(3)
	check("龍が通り過ぎると、射線が通る", line.call().is_empty())
	map.reset_doors()
	await ticks(2)
	check("次のラウンドで、龍は初めの位置に戻る", ring._parts[0][0].position.distance_to(ring.spot(0.0, 0, 0)) < 0.01)


## 出入口の前に物がなく、幅のどこからでもまっすぐ通れる
func _doorways() -> void:
	var bad := []
	for side: int in [1, -1]:
		for x: float in [-5.1, -4.7, -4.3]:
			for y: float in [0.0]:
				await stand(Vector3(x * side, y, -5.6 * side), PI + (0.0 if side == 1 else PI))
				player.cmd.move = Vector2(0, 1)
				await seconds(0.7)
				if absf(player.global_position.z - -5.6 * side) < 2.0:
					bad.append("%s %s" % [Vector3(x * side, y, 0), player.global_position])
	player.cmd = Player.Command.new()
	check("楼から中庭への出入口を、銅鑼に引っかからず通れる", bad.is_empty(), str(bad))

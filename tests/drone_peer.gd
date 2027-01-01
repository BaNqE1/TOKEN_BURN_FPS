extends "res://tests/mech_peer.gd"
## 3人でドローンを出し、位置、撃たれた分、落ちたこと、人に当たった分が全員の画面で合うか調べる1つ。drone_check.py が起動する。
## 0と2がA、1がB。1ラウンド目: 1(参加者)が出し、0と2が同時に撃って落とす。1が倒される。
## 2ラウンド目: 2(参加者)が出し、ドローンが1を撃つ。1が倒される。 3ラウンド目: 何も飛んでいない


## who のドローン。位置は、人の位置と同じく少し遅れて見えるので、止めてから比べる
func drone(who: int) -> Node:
	return main.drones.flying.get(Net.my_id() if who == me else body(who).id)


func seen(who: int) -> String:
	var each := drone(who)
	return "%.1f %.1f %.1f/%.0f" % [each.global_position.x, each.global_position.y, each.global_position.z, each.health] if each else "-"


## 自分のドローンを、その場に止める
func hold(at: Vector3) -> void:
	drone(me).global_position = at
	drone(me).velocity = Vector3.ZERO
	main.drones.data.patrol_speed = 0.0
	main.drones.data.chase_speed = 0.0


func aim_drone(who: int) -> void:
	var player: Node = main.player
	var to: Vector3 = drone(who).global_position - player.eye_position()
	player.yaw = atan2(-to.x, -to.z) + deg_to_rad(player.weapon.recoil.x)
	player.pitch = asin(to.normalized().y) - deg_to_rad(player.weapon.recoil.y)


func _on_phase(phase: int) -> void:
	if phase != game.Phase.LIVE:
		return
	var player: Node = main.player
	var drones: Node = main.drones
	player.global_position = [Vector3(-3.0, 0.01, 8.0), Vector3(3.0, 0.01, 8.0), Vector3(-3.0, 0.01, 9.5)][me]
	player.yaw = PI / 2 if me == 1 else -PI / 2
	match game.round_id:
		1:
			drones.told.connect(func(text: String, kind: int) -> void: line(["told%d" % game.round_id, kind, text]))
			await wait(0.4)
			if me == 1:
				drones.press()  # まだ出せない
				drones.held = true
				drones.data.sight = 0.1  # このラウンドでは撃たない
				drones.press()
				hold(Vector3(0, 2.2, 8.0))
			await wait(1.4)
			line(["out", seen(1), drone(1).enemy if drone(1) else "なし"])
			await wait(0.3)
			if me != 1:
				player.cmd.ads = true
				await wait(0.3)
				for i in 2:  # 2人が同時に2発ずつ
					aim_drone(1)
					player.cmd.fire = true
					await get_tree().physics_frame
					await get_tree().physics_frame
					player.cmd.fire = false
					await wait(0.25)
			else:
				await wait(0.8)
			await wait(0.5)
			line(["hurt", seen(1).get_slice("/", 1)])
			await wait(0.4)
			if me == 2:
				for i in 60:
					if drone(1) == null:
						break
					aim_drone(1)
					player.cmd.fire = true
					await get_tree().physics_frame
				player.cmd.fire = false
				player.cmd.ads = false
			else:
				await wait(0.6)
			await wait(0.6)
			line(["down", seen(1), main.streaks.count])
			if me == 0:
				player.weapon.ammo = 30
				for i in 4:
					await shoot(1, "head", 1)
		2:
			await wait(0.4)
			if me == 2:
				drones.held = true
				drones.press()
				hold(Vector3(0, 2.2, 8.0))
			if me == 1:
				Sfx.log.clear()
			await wait(4.6)
			if me == 2:
				drones.data.sight = 0.1  # 撃つのをやめる
			await wait(0.6)
			line(["shot", healths(), seen(2)])
			if me == 1:
				line(["sound", Sfx.log.any(func(s: Array) -> bool: return s[0] == "drone_lock"), Sfx.log.any(func(s: Array) -> bool: return s[0] == "drone_gun"),
						Sfx.log.any(func(s: Array) -> bool: return s[0] == "drone_beep")])
			await wait(0.5)
			if me == 0:
				player.weapon.ammo = 30
				for i in 4:
					await shoot(1, "head", 1)
		3:
			await wait(0.5)
			line(["clean", main.drones.flying.size()])
			var ids := Net.roster.keys()
			ids.sort()
			line(["damage", " ".join(ids.map(func(id: int) -> String: return str(game.stats.of(id)[3]))), " ".join(ids.map(func(id: int) -> String: return str(game.stats.of(id)[0])))])
			await wait(0.4)
			get_tree().quit()

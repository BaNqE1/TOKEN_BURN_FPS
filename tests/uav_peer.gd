extends "res://tests/mech_peer.gd"
## 3人でUAVとPINGと視認の共有を使い、全員の画面で合うか調べる1つ。uav_check.py が起動する。0と2がA、1がB。
## 1ラウンド目: 1がUAVを出し、0と2が同時に撃つ。2だけが1を見る。2がPINGを立てる。1が倒される。
## 2ラウンド目: 何も残っていない。2がUAVを出すと、0の地図にピンが立つ


func uav(who: int) -> Node:
	return main.streaks.uavs.flying.get(Net.my_id() if who == me else body(who).id)


func seen(who: int) -> String:
	var each := uav(who)
	return "%.1f %.1f %.1f/%.0f" % [each.global_position.x, each.global_position.y, each.global_position.z, each.health] if each else "-"


func _on_phase(phase: int) -> void:
	if phase != game.Phase.LIVE:
		return
	var player: Node = main.player
	var uavs: Node = main.streaks.uavs
	player.global_position = [Vector3(-3.0, 0.01, 8.0), Vector3(3.0, 0.01, 8.0), Vector3(-3.0, 0.01, 9.5)][me]
	player.yaw = PI / 2 if me != 2 else -PI / 2  # 0は背を向け、2だけが1を見る。1も2人を見る
	match game.round_id:
		1:
			uavs.told.connect(func(text: String, kind: int) -> void: line(["told%d" % game.round_id, kind, text]))
			await wait(0.5)
			line(["sight", main.recon.seen().size()])
			if me == 1:
				uavs.press()  # まだ出せない
				uavs.held = true
				uavs.press()
			await wait(0.3)
			if me == 2:
				player.ping_pressed.emit()
			await wait(0.5)
			line(["ping", main.pings.marks.size(), Sfx.log.any(func(s: Array) -> bool: return s[0] == "ping")])
			await wait(2.6)
			var each := uav(1)
			line(["out", each.age if each else -1.0, each.enemy if each else "なし", uavs.pins.size()])
			if me != 1 and each:
				for i in 3:  # 2人が同時に3発ずつ
					each.take_hit({"damage": 40.0, "part": "uav_body"})
					await wait(0.1)
			else:
				await wait(0.3)
			await wait(0.5)
			line(["hurt", seen(1).get_slice("/", 1)])
			line(["gone", main.pings.marks.size()])
			if me == 2 and uav(1):
				uav(1).take_hit({"damage": 400.0, "part": "uav_body"})
			await wait(0.6)
			line(["down", seen(1)])
			if me == 0:
				player.weapon.ammo = 30
				for i in 4:
					await shoot(1, "head", 1)
		2:
			await wait(0.3)
			line(["clean", uavs.flying.size() + uavs.pins.size() + main.pings.marks.size()])
			if me == 2:
				uavs.held = true
				uavs.press()
			await wait(3.2)
			line(["ally", uavs.pins.size(), uav(2).enemy if uav(2) else "なし"])
			await wait(0.4)
			get_tree().quit()

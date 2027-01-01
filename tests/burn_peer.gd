extends "res://tests/modes_peer.gd"
## 炎上スラグを、3人のチームデスマッチで通すテストの1つ。burn_check.py が起動する。引数は modes_peer.gd と同じ。0と2がA、1がB
## 0が1を本物のスラグで燃やす → 2も1を燃やす → 1が0を倒す → それでも1は燃え尽きて倒れる → 復活
## → 2が1を燃やしたまま退出 → 0が1を燃やし、1が自爆して復活

const Info := preload("res://scripts/match/kill_info.gd")
const MICHIRU := 14
var felled := []


func _ready() -> void:
	people = 3
	super()
	Settings.primary = 7 if me != 1 else 0
	main.apply_loadout()
	game.felled.connect(func(who: int, victim: int, part: String, info: int) -> void:
		felled.append("%s>%s:%s%s" % [who_is(who), who_is(victim), part, "+炎" if "fire" in Info.marks(info, part) else ""]))


## この番号の人の、この試験での番号
func who_is(id: int) -> String:
	return str(NAMES.find(Net.name_of(id)))


func state() -> String:
	var out := []
	for i in 3:
		var each: Node = main.player if i == me else body(i)
		out.append("%d/%.0f%s%s" % [each.life, each.health, "x" if each.dead else "", "*" if main.fires.burning(each) else ""] if each else "-")
	return " ".join(out)


func slug(at: int, damage: float) -> void:
	var target := body(at)
	if target and target.reachable():
		var shot := {"target": target, "part": "chest", "damage": damage, "kind": MICHIRU, "fire": true}
		shot.killed = target.take_hit(shot)
		main.fires._on_fired({"hits": [shot]})


func note(title: String) -> void:
	line([title, state(), stats(), " ".join(game.score.map(str)), " ".join(felled)])


func _deathmatch() -> void:
	var player: Node = main.player
	var base: Vector3 = main.map.spawns[0].origin + Vector3.UP * 0.02
	player.global_position = base + [Vector3.ZERO, Vector3(0, 0, -3), Vector3(1.5, 0, 0)][me]
	if me == 0:
		player.cmd.ammo = true
		await get_tree().physics_frame
		await get_tree().physics_frame
		player.cmd.ammo = false
	await until(1.0)
	if me == 0:
		await fire_slug()
	await until(1.35)
	line(["lit", state(), me == 0 or Sfx.log.any(func(e: Array) -> bool: return e[0] == "slug")])
	await until(1.6)
	if me == 2:
		slug(1, 10.0)
	await until(1.9)
	if me == 1:
		hit(0, 200.0)
	await until(3.45)
	note("burnt")
	await until(6.0)
	note("back")
	await until(6.2)
	if me == 2:
		slug(1, 10.0)
	await until(6.95)
	if me == 2:
		Net.leave()
		get_tree().quit()
		return
	await until(8.5)
	note("left")
	if me == 0:
		slug(1, 30.0)
	await until(8.75)
	if me == 1:
		game.report_self(200.0, true, Vector3.ZERO)
	await until(11.0)
	note("again")
	if me == 0:
		slug(1, 20.0)
	await until(11.8)
	if me == 0:
		game.score = [10, 0]  # 燃えている途中で決着
	await wait(1.5)
	line(["end", game.phase == game.Phase.DONE, main.fires._fires.size()])
	await wait(0.5 if me else 1.0)
	get_tree().quit()


## 目の前の1の胸を、狙って撃つ
func fire_slug() -> void:
	var player: Node = main.player
	player.cmd.ads = true
	var until_ready := 0
	while (player.ads < 1.0 or not player.can_fire()) and until_ready < 120:
		until_ready += 1
		await get_tree().physics_frame
	var to: Vector3 = body(1).parts.chest.global_position - player.eye_position()
	player.yaw = atan2(-to.x, -to.z)
	player.pitch = asin(to.normalized().y)
	player.cmd.fire_pressed = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.cmd.fire_pressed = false


func _on_end(_winner: int, _reason: String) -> void:
	pass

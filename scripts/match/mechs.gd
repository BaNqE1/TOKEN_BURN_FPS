extends Node
## キルストリークのメカ。呼べるかの判断、乗り降り、榴弾を撃つ操作、ほかの人への知らせ。
## 使えるのは、体力が200以上のルールだけ(Rules.mechs_allowed)。続けて倒した数は、それぞれの人が自分の分だけ数える。シールドは、体力と同じく全員が同じ命中の知らせで減らす。
## 部位の名前が mech の命中はシールドだけ、ほかは体だけに効くので、知らせの届く順が入れ替わっても全員で合う。

const Mech := preload("res://scripts/player/mech.gd")
const Shells := preload("res://scripts/weapons/shells.gd")
const MechView := preload("res://scripts/player/mech_view.gd")
const MechHud := preload("res://scripts/ui/mech_hud.gd")
const Dummy := preload("res://scripts/player/dummy.gd")
const Player := preload("res://scripts/player/player.gd")
const Rules := preload("res://scripts/match/rules.gd")

signal told(text: String, kind: int)  # 画面に出す文。kind: 0=案内 1=味方のこと -1=敵のこと

var data: Mech.MechData = preload("res://data/mech.tres")
var count := 0            # 倒れずに続けて倒した数。data.kills_needed で止まり、使うか試合が始まると0
var ammo := 0
var cooldown := 0.0
var reload_left := 0.0
var shells := Shells.new()
var view := MechView.new()
var _main: Node


func setup(main: Node) -> void:
	_main = main
	add_child(shells)
	shells.setup(main)
	shells.hit.connect(main.get_node("HUD").show_hit)
	main.player._camera.add_child(view)
	view.setup(main.player)
	main.get_node("HUD").add_mech(MechHud.new(), self)
	main.grenades.cleared.connect(clear)
	main.player.mech_pressed.connect(press)
	main.game.felled.connect(_on_felled)
	main.game.phase_changed.connect(func(phase: int) -> void:
		if phase == main.game.Phase.FREEZE and main.game.round_id == 0:
			count = 0)
	Net.event_received.connect(_on_event)


## ラウンドやマップが変わった
func clear() -> void:
	shells.clear()
	for body in _bodies():
		_leave(body, false)


func _bodies() -> Array:
	return [_main.player._dummy] + _main.remotes.values()


func _body(id: int) -> Dummy:
	return _main.player._dummy if id == Net.my_id() else _main.remotes.get(id)


# ---- 呼ぶ ----

func _on_felled(who: int, victim: int, _part: String, _info: int) -> void:
	if victim == Net.my_id():
		count = count if ready_to_call() else 0  # 呼べるようになった分は、倒れても残る
	elif who == Net.my_id():
		count = mini(count + 1, data.kills_needed)


func ready_to_call() -> bool:
	return count >= data.kills_needed


## いま呼べない理由。呼べるなら空
func why_not() -> String:
	if not Rules.mechs_allowed():
		return "このルールではメカは使えません(体力%d以上のルールで使えます)" % Rules.TOUGH_HEALTH
	var player: Player = _main.player
	if _main.online():
		if not ready_to_call():
			return "メカを呼ぶには、倒れずにあと%d人" % (data.kills_needed - count)
		if _main.game.phase != _main.game.Phase.LIVE:
			return "メカは撃ち合いの間だけ呼べます"
	if player.state != Player.State.GROUND or not player.is_on_floor():
		return "地面に立ってから呼んでください"
	if player.throw_progress() >= 0.0 or player.swing_progress() >= 0.0 or player.staggered():
		return "いまは手がふさがっています"
	var tall := CapsuleShape3D.new()
	tall.radius = Player.RADIUS - 0.02
	tall.height = data.height + 0.1
	if player._overlaps(tall, player.global_position + Vector3.UP * (tall.height * 0.5 + 0.03)):
		return "天井が低くて、メカが入りません"
	var wide := CylinderShape3D.new()
	wide.radius = data.room
	wide.height = 0.7
	if player._overlaps(wide, player.global_position + Vector3.UP * 1.7):  # 低い遮蔽の横なら呼べる
		return "周りが狭くて、メカが入りません"
	return ""


func press() -> void:
	var player: Player = _main.player
	if player.dead or Net.spectating():
		return
	if player.mech:
		if not _main.online():  # 練習中は、もう一度押すと降りる
			_leave(player._dummy, true)
		return
	var reason := why_not()
	if reason != "":
		told.emit(reason, 0)
		Sfx.own("locked", -6.0)
		return
	if _main.online():
		count = 0
		Net.send_event("mech", [_main.game.round_id])
	_board(player._dummy)


func _board(body: Dummy) -> void:
	var mech := Mech.new()
	body.mech = mech
	body.add_child(mech)
	var own: bool = body == _main.player._dummy
	var at: Vector3 = _main.player.global_position if own else body.global_position
	var roof := body.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, at + Vector3.UP * 8.0, Player.WORLD_MASK))
	mech.fall = 6.0 if roof.is_empty() else clampf(roof.position.y - at.y - 1.9, 0.4, 6.0)
	mech.broken.connect(func() -> void: _leave(body, true))
	mech.hurt.connect(func(_from: Vector3) -> void:
		if own:
			Sfx.own("shield", -4.0)
		else:
			Sfx.at("shield", body.global_position + Vector3.UP * 1.4, 22.0))
	if own:
		ammo = data.clip
		cooldown = 0.0
		reload_left = 0.0
		var player: Player = _main.player
		player.guard = -1.0
		player.weapon.reload_left = 0.0
		Sfx.own("mech_call", -4.0)
	else:
		mech.set_enemy(Net.team_of(body.id) != Net.side())
		Sfx.at("mech_call", at + Vector3.UP * 3.0, 70.0, 2.0)
	body.apply_pose()


## 降りる。壊れたときは、部品が飛び散る
func _leave(body: Dummy, wreck: bool) -> void:
	var mech := body.mech
	if mech == null:
		return
	body.mech = null
	body.pose.boots = 0.0
	if wreck:
		_scatter(body, mech)
	body.remove_child(mech)
	mech.queue_free()
	if body == _main.player._dummy:
		var player: Player = _main.player
		player.guard = 0.0 if player.weapon_data.shield else -1.0
		player._fire_block = 0.25
		if wreck:
			Sfx.own("shield_break", -2.0)
			if _main.online():
				told.emit("メカが壊れた", 0)
	elif wreck:
		Sfx.at("shield_break", body.global_position + Vector3.UP * 1.4, 60.0, 2.0)


func _scatter(body: Dummy, mech: Mech) -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_transform = body.global_transform
	for title: String in mech.parts:
		var part := MeshInstance3D.new()
		part.mesh = mech.parts[title].mesh
		part.material_override = mech.paint
		part.transform = mech.parts[title].transform
		root.add_child(part)
		var out := part.mesh.get_aabb().get_center() * Vector3(1, 0, 1)
		var to: Vector3 = part.position + out.normalized() * randf_range(0.7, 1.4) + Vector3.UP * randf_range(-0.5, 0.1)
		var fly := root.create_tween().set_parallel()
		fly.tween_property(part, "position", to, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		fly.tween_property(part, "rotation", Vector3(randf_range(-0.7, 0.7), randf_range(-0.7, 0.7), randf_range(-0.7, 0.7)), 0.6)
		fly.tween_property(part, "scale", Vector3.ONE * 0.01, 0.35).set_delay(0.45)
	var flash := Node3D.new()
	root.add_child(flash)
	flash.position = Mech.BUBBLE_AT
	shells._puff(flash, 1.0, Color(1, 0.95, 0.85, 0.5), Vector3.ZERO, Vector3.ONE * 0.9, 0.22)
	root.create_tween().tween_callback(root.queue_free).set_delay(0.85)


# ---- 撃つ ----

func _physics_process(delta: float) -> void:
	for body in _bodies():
		if body.mech and (_main.player.dead if body == _main.player._dummy else body.dead or not body.playing):
			_leave(body, true)
	var player: Player = _main.player
	if player.mech == null:
		return
	cooldown = maxf(0.0, cooldown - delta)
	if reload_left > 0.0:
		reload_left -= delta
		if reload_left <= 0.0:
			reload_left = 0.0
			ammo = data.clip
			Sfx.own("bolt", -3.0)
	elif ammo <= 0 or player.order.reload and ammo < data.clip:
		reload_left = data.reload_time
		Sfx.own("mag_out", -3.0)
	elif player.order.fire and cooldown <= 0.0 and player.mech.boarding <= 0.0 and not player.frozen:
		_shoot(player)


func _shoot(player: Player) -> void:
	ammo -= 1
	cooldown = data.interval
	var eye := player.eye_position()
	var look := player.aim_basis()
	var from := eye + look * Vector3(0.3 * player.mech.side, -0.25, -0.55)
	var wall := player._ray(eye, from, Shells.Shell.WORLD_MASK)
	if not wall.is_empty():  # 壁に密着しているとき、向こう側へ抜けない
		from = eye + (wall.position - eye) * 0.5
	var seen: Vector3 = player.mech.muzzle() if player.third_person or not player.local_input else view.muzzle(player.mech.side)
	shells.fire(from, aim(from, eye, look, _sight(player, eye, look * Vector3.FORWARD)) * data.shell.throw_speed, seen - from)
	player.mech.shoot()
	view.shoot(-player.mech.side)
	Sfx.own("shell", -3.0)


## 画面の中心にある物までの距離
func _sight(player: Player, eye: Vector3, way: Vector3) -> float:
	var wall := player._ray(eye, eye + way * 40.0, Shells.Shell.WORLD_MASK)
	var out := 40.0 if wall.is_empty() else eye.distance_to(wall.position)
	for target in get_tree().get_nodes_in_group("targets"):
		out = minf(out, target.raycast(eye, way).get("distance", INF))
	return maxf(out, 2.0)


## 撃ち出す向き。腕は体の横にあるので、画面の中心の meters 先へ寄せる
func aim(from: Vector3, eye: Vector3, look: Basis, meters: float) -> Vector3:
	var lifted := look * Basis(Vector3.RIGHT, deg_to_rad(data.shell.throw_lift_deg))
	return (eye + lifted * Vector3.FORWARD * meters - from).normalized()


# ---- 当たった分と、ほかの人からの知らせ ----

## メカに乗っていれば、シールドが受けて true
func soak(id: int, damage: float, from: Vector3) -> bool:
	var body := _body(id)
	if body == null:
		return false
	body.soaked = 0.0
	if body.mech == null:
		return false
	var mech := body.mech  # 壊れると、外れて null になる
	var before := mech.shield
	mech.take(damage, from)
	body.soaked = before - mech.shield
	return true


func soaked(id: int) -> float:
	var body := _body(id)
	return body.soaked if body else 0.0


func _on_event(title: String, d: Array, who: int) -> void:
	if title != "mech" or d.size() != 1 or not d[0] is int or d[0] != _main.game.round_id or not _main.game.running() or not Rules.mechs_allowed():
		return
	var body := _body(who)
	if body == null or body.mech or body.dead or not body.playing or Net.team_of(who) == Net.WATCH:
		return
	_board(body)
	var enemy := Net.team_of(who) != Net.side()
	Sfx.own("mech_alarm" if enemy else "zone_open", -5.0)
	var name_: String = Net.name_of(who) if Net.spectating() else "敵" if enemy else "味方"
	told.emit("%sがメカを呼んだ" % name_, -1 if enemy else 1)

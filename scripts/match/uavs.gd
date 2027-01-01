extends "res://scripts/match/streak.gd"
## キルストリークのUAV。飛んでいる間、3秒ごとに敵のいる所へピンを立て、味方全員のミニマップに出す。
## ピンは立てた時の位置のまま動かない。どこに敵がいるかは全員の画面が知っているので、ピンは送らず、それぞれの画面で立てる。
## UAVへの命中は、当てた人が全員に知らせ、全員が同じ分を引く(ドローンと同じ)。

const Uav := preload("res://scripts/match/uav.gd")
const SEND_EVERY := 120    # 物理120Hz = 毎秒1回。途中から入った人と、ずれた分のため
const SILENT := 5.0        # これだけ知らせが来なければ、消えたとみなす(秒)

var data: Uav.UavData = preload("res://data/uav.tres")
var flying := {}           # 飛ばした人の番号 -> Uav
var pins: Array[Vector3] = []
var pin_age := INF         # いまのピンを立ててからの秒数
var _ended := {}           # 飛ばした人 -> もう落ちた機体の通し番号
var _serial := 0
var _tick := 0


func _init() -> void:
	info = data


func clear() -> void:
	for who: int in flying.keys():
		_remove(who)
	_ended.clear()
	pins.clear()
	pin_age = INF


func mine() -> Uav:
	return flying.get(Net.my_id())


func active() -> bool:
	return mine() != null


func status() -> String:
	var each := mine()
	return "%s  残り%d秒  耐久%d" % [info.title, ceili(each.left()), ceili(each.health)] if each else ""


func _words() -> Array:
	_serial += 1
	return [_serial]


func _begin() -> void:
	_spawn(Net.my_id(), _serial)
	Sfx.own("zone_open", -5.0)
	if _main.online():
		told.emit("アヤネのUAVが上空に到着 敵の位置を地図に出します", 1)


func _cancel() -> void:
	_remove(Net.my_id())


func _arrive(d: Array, who: int) -> bool:
	if d.size() != 1 or not d[0] is int or d[0] <= _ended.get(who, 0):
		return false
	if not flying.has(who) or flying[who].serial != d[0]:
		_spawn(who, d[0])
	return true


func _spawn(who: int, serial: int) -> Uav:
	_remove(who)
	var each := Uav.new()
	each.data = data
	each.owner_id = who
	each.serial = serial
	each.health = data.health
	each.mine = who == Net.my_id()
	each.enemy = not each.mine and Net.team_of(who) != Net.side()
	each.radius = minf(_main.map.size.x, _main.map.size.y) * 0.5 * data.circle
	each.start = PI * maxi(0, Net.team_of(who)) + 0.55 * maxi(0, Net.members(Net.team_of(who)).find(who))  # 何機か飛んでも、同じ所に重ならない
	each.can_hit = func() -> bool: return not each.mine and _main.game.hittable_enemy(who)
	each.hurt.connect(_on_hit.bind(who))
	flying[who] = each
	add_child(each)
	return each


func _remove(who: int) -> void:
	var each: Uav = flying.get(who)
	if each == null:
		return
	flying.erase(who)
	_ended[who] = maxi(_ended.get(who, 0), each.serial)
	each.remove_from_group("targets")
	each.queue_free()


## いなくなる。by: 落とした人。時間切れなら 0 で、高く飛び去る
func _leave(who: int, by := 0) -> void:
	var each: Uav = flying.get(who)
	if each == null:
		return
	var enemy := each.enemy
	_wreck(each, by != 0)
	_remove(who)
	if Net.spectating():
		return
	if by == Net.my_id() and enemy:
		told.emit("UAVを撃ち落とした", 1)
	elif by != 0:
		told.emit("敵のUAVが落ちた" if enemy else "味方のUAVが撃ち落とされた" if who != Net.my_id() else "UAVが撃ち落とされた", 1 if enemy else -1)
	elif who == Net.my_id():
		told.emit("UAVの時間が切れた", 0)


## 落ちる、または飛び去る姿だけの残り。当たり判定も音もない
func _wreck(from: Uav, broken: bool) -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_transform = from.global_transform
	for part: Node3D in from._parts.values():
		root.add_child(part.duplicate())
	var way := -from.global_basis.z * 8.0
	var move := root.create_tween().set_parallel()
	if broken:
		_boom(root.global_position, 2.2)
		move.tween_property(root, "position", root.position + way * 0.6 + Vector3.DOWN * (data.altitude - 5.5), 1.1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		move.tween_property(root, "rotation", root.rotation + Vector3(-0.5, 5.0, 0.7), 1.1).set_ease(Tween.EASE_IN)
		move.chain().tween_callback(func() -> void:
			_boom(root.global_position, 3.4)
			root.queue_free())
	else:
		move.tween_property(root, "position", root.position + way * 3.0 + Vector3.UP * 26.0, 2.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		move.chain().tween_callback(root.queue_free)


func _boom(at: Vector3, wide: float) -> void:
	Sfx.at("uav_fall", at, 70.0, 1.0)
	var root := Node3D.new()
	add_child(root)
	root.global_position = at
	_main.mechs.shells._puff(root, 1.0, Color(1, 0.75, 0.35, 0.85), Vector3.ZERO, Vector3.ONE * wide, 0.35)
	for i in 18:
		var away := Vector3(randf_range(-1, 1), randf_range(-1, 0.7), randf_range(-1, 1)).normalized() * randf_range(1.5, 4.5)
		_main.mechs.shells._puff(root, randf_range(0.08, 0.2), [Color(1, 0.6, 0.2), Color(0.25, 0.25, 0.3), Color(0.5, 0.75, 1.0)][i % 3], away, Vector3.ONE * 0.3, 0.8)
	root.create_tween().tween_callback(root.queue_free).set_delay(1.0)


# ---- 毎フレーム ----

func _physics_process(delta: float) -> void:
	_tick += 1
	pin_age += delta
	if flying.is_empty():
		return
	if not _main.online() and _main.lobby.visible:  # 練習をやめて、待機画面へ戻った
		clear()
		return
	for who: int in flying.keys():
		var each: Uav = flying[who]
		if not each.mine and (not Net.roster.has(who) or Net.roster[who].away or each.quiet > SILENT):
			_remove(who)
	if flying.values().any(func(each: Uav) -> bool: return not each.enemy and each.age >= Uav.ARRIVE) and pin_age >= data.sweep and not Net.spectating():
		_sweep()
	var own := mine()
	if own == null:
		return
	if own.left() <= 0.0:
		_finish(0)
	elif _main.online() and _tick % SEND_EVERY == 0:
		Net.send_event("uav_at", [_main.game.round_id, own.serial, own.age, own.health], false)


## いまの敵の位置に、ピンを立て直す
func _sweep() -> void:
	pin_age = 0.0
	pins.assign(_main.recon.foes().map(func(each: Node3D) -> Vector3: return each.global_position))
	if not pins.is_empty():
		Sfx.own("uav_sweep", -17.0, 1.0)


func _finish(by: int) -> void:
	if _main.online():
		Net.send_event("uav_end", [_main.game.round_id, mine().serial])
	_leave(Net.my_id(), by)


# ---- 撃たれる ----

func _on_hit(damage: float, who: int) -> void:
	if not is_finite(damage) or damage <= 0.0:
		return
	Net.send_event("uav_hit", [_main.game.round_id, who, flying[who].serial, damage])
	_take(who, damage, Net.my_id())


func _take(who: int, damage: float, by: int) -> void:
	var each: Uav = flying[who]
	var before := each.health
	var down := each.take(damage)
	_main.game.stats.add(by, who, 0.0, false, before - each.health)
	if down:
		if each.mine:
			_finish(by)
		else:
			_leave(who, by)


func _on_event(title: String, d: Array, who: int) -> void:
	super(title, d, who)
	if not title.begins_with("uav_") or d.size() < 2 or not d[0] is int or not d[1] is int or d[0] != _main.game.round_id or not _main.game.running() or not Rules.streaks_allowed():
		return
	match title:
		"uav_at":  # [ラウンド, 通し番号, 飛び始めてからの秒数, 体力]
			if not _main.game._fits(d, [TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_FLOAT]) or not is_finite(d[2]) or not is_finite(d[3]) or d[1] <= _ended.get(who, 0) \
					or not Net.team_of(who) in [0, 1]:
				return
			if not flying.has(who) or flying[who].serial < d[1]:  # 途中から入った人は、ここで初めて見る
				_spawn(who, d[1]).health = clampf(d[3], 1.0, data.health)
				flying[who].age = clampf(d[2], 0.0, data.life_time)
			var each: Uav = flying[who]
			if each.serial == d[1]:
				each.quiet = 0.0
				if absf(each.age - d[2]) > 0.4:
					each.age = clampf(d[2], 0.0, data.life_time)
		"uav_hit":  # [ラウンド, 飛ばした人, 通し番号, ダメージ]
			if _main.game._fits(d, [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_FLOAT]) and is_finite(d[3]) and d[3] > 0.0 and flying.has(d[1]) and flying[d[1]].serial == d[2] \
					and Net.team_of(who) == 1 - Net.team_of(d[1]):
				_take(d[1], d[3], who)
		"uav_end":  # [ラウンド, 通し番号]
			if flying.has(who) and flying[who].serial == d[1]:
				_leave(who)
			_ended[who] = maxi(_ended.get(who, 0), d[1])

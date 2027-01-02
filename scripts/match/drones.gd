extends "res://scripts/match/streak.gd"
## キルストリークのドローン。出す、飛ばす、撃つ、撃ち落とされるまでと、その通信。
## 考えて動かすのは出した人の画面だけで、位置を毎秒20回送る。ドローンの弾が人に当たったかも、そこで決める(銃と同じ)。
## ドローンへの命中は、当てた人が全員に知らせ、全員が同じ分を引く。

const Drone := preload("res://scripts/match/drone.gd")
const Brain := preload("res://scripts/match/drone_brain.gd")
const Paths := preload("res://scripts/match/drone_paths.gd")
const Dummy := preload("res://scripts/player/dummy.gd")
const Effects := preload("res://scripts/weapons/effects.gd")
const SEND_EVERY := 6          # 物理120Hzの6回に1回 = 20Hz
const BUILD_USEC := 1500       # 道を調べるのに、1回の物理フレームで使う時間
const SILENT := 4.0            # これだけ知らせが来なければ、消えたとみなす(秒)
const WORLD_MASK := 1 | 8

signal hit(shot: Dictionary)   # 自分のドローンが誰かを倒した

var data: Drone.DroneData = preload("res://data/drone.tres")
var flying := {}               # 出した人の番号 -> Drone
var brain: Brain               # 自分のドローンの分
var paths := Paths.new()
var _ended := {}               # 出した人 -> もう落ちた機体の通し番号。遅れて届いた位置で、また現れないようにする
var _serial := 0
var _tick := 0
var _settle := 3               # マップを作った直後は、当たり判定がまだそろっていない
var _launch := Vector3.ZERO
var _effects := Effects.new()
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	info = data


func setup(main: Node) -> void:
	super(main)
	add_child(_effects)
	hit.connect(main.get_node("HUD").show_hit)


func clear() -> void:
	for who: int in flying.keys():
		_remove(who)
	_ended.clear()
	paths = Paths.new()
	_settle = 3


func mine() -> Drone:
	return flying.get(Net.my_id())


# ---- 出す ----

func active() -> bool:
	return mine() != null


func status() -> String:
	var each := mine()
	return "%s  残り%d秒  耐久%d" % [info.title, ceili(each.left), ceili(each.health)] if each else ""


func _blocked() -> String:
	var player: Player = _main.player
	_prepare()
	var eye := player.eye_position()
	var look := Basis(Vector3.UP, player.yaw)
	for off: Vector3 in [Vector3(0, 0.45, -0.9), Vector3(0, 0.1, -1.0), Vector3(0.9, 0.2, 0), Vector3(-0.9, 0.2, 0), Vector3(0, 0.2, 0.9), Vector3(0, 0.7, 0)]:
		var at := eye + look * off
		if paths.vacant(at) and player._ray(eye, at, Paths.MASK).is_empty():
			_launch = at
			return ""
	return "周りが狭くて、ドローンを出せません"


func _words() -> Array:
	_serial += 1
	return [_serial, _launch, _main.player.yaw]


func _begin() -> void:
	_spawn(Net.my_id(), _serial, _launch, _main.player.yaw)
	Sfx.own("drone_up", -4.0)
	if _main.online():
		told.emit("シロコのドローンが出動した", 1)


## 練習中は、もう一度押すと戻す
func _cancel() -> void:
	_remove(Net.my_id())


func _arrive(d: Array, who: int) -> bool:
	if d.size() != 3 or not d[0] is int or not d[1] is Vector3 or not d[2] is float or not d[1].is_finite() or not is_finite(d[2]) or d[0] <= _ended.get(who, 0):
		return false
	if not flying.has(who) or flying[who].serial != d[0]:  # 位置の知らせのほうが先に届いて、もういることもある
		_spawn(who, d[0], d[1], d[2])
	Sfx.at("drone_up", d[1], 30.0)
	return true


func _spawn(who: int, serial: int, at: Vector3, yaw: float) -> Drone:
	if flying.has(who):
		_remove(who)
	var each := Drone.new()
	each.data = data
	each.owner_id = who
	each.serial = serial
	each.health = data.health
	each.left = data.life_time
	each.mine = who == Net.my_id()
	each.enemy = not each.mine and Net.team_of(who) != Net.side()
	each.yaw = yaw
	each.position = at
	each.can_hit = func() -> bool: return not each.mine and _main.game.hittable_enemy(who)
	each.hurt.connect(_on_hit.bind(who))
	flying[who] = each
	add_child(each)
	if each.mine:
		_prepare()
		brain = Brain.new()
		brain.setup(each, paths)
		brain.shoot.connect(_shoot)
	return each


func _remove(who: int) -> void:
	var each: Drone = flying.get(who)
	if each == null:
		return
	flying.erase(who)
	_ended[who] = maxi(_ended.get(who, 0), each.serial)
	each.remove_from_group("targets")
	each.queue_free()
	if each.mine:
		brain = null


## 壊れて落ちる。by: 落とした人。時間切れなら 0
func _crash(who: int, by := 0) -> void:
	var each: Drone = flying.get(who)
	if each == null:
		return
	var at := each.global_position
	var enemy := each.enemy
	_remove(who)
	Sfx.at("drone_fall", at, 40.0, 1.0)
	var root := Node3D.new()
	add_child(root)
	root.global_position = at
	_main.mechs.shells._puff(root, 1.0, Color(1, 0.8, 0.45, 0.8), Vector3.ZERO, Vector3.ONE * 0.6, 0.25)
	for i in 14:
		var away := Vector3(randf_range(-1, 1), randf_range(-1.2, 0.6), randf_range(-1, 1)).normalized() * randf_range(0.6, 1.6)
		_main.mechs.shells._puff(root, randf_range(0.03, 0.08), [Color(0.85, 0.9, 0.95), Color(0.3, 0.85, 0.95), Color(0.2, 0.2, 0.25)][i % 3], away, Vector3.ONE * 0.3, 0.6)
	root.create_tween().tween_callback(root.queue_free).set_delay(0.8)
	if by == Net.my_id() and enemy:
		told.emit("ドローンを撃ち落とした", 1)
	elif who == Net.my_id():
		told.emit("ドローンが撃ち落とされた" if by != 0 else "ドローンの時間が切れた", 0)


# ---- 動かす ----

func _prepare() -> void:
	if not paths.for_map(_main.map):
		paths = Paths.new()
		paths.begin(_main.map)


func _physics_process(delta: float) -> void:
	_tick += 1
	_settle = maxi(0, _settle - 1)
	for who: int in flying.keys():
		var each: Drone = flying[who]
		if not each.mine and (not Net.roster.has(who) or Net.roster[who].away or each.quiet > SILENT):
			_remove(who)
	var own := mine()
	if own == null and not (_main.online() and held):
		return
	if not _main.online() and _main.lobby.visible:  # 練習をやめて、待機画面へ戻った
		clear()
		return
	if _settle > 0:
		return
	_prepare()  # 呼べるようになった時から調べ始め、出した時にはすぐ動けるようにする
	paths.work(BUILD_USEC)
	if own == null:
		return
	own.left -= delta
	if own.left <= 0.0:
		_finish(0)
		return
	brain.tick(delta, _foes())
	if _main.online() and _tick % SEND_EVERY == 0:
		Net.send_event("drone_at", [_main.game.round_id, own.serial, own.global_position, own.yaw, own.velocity, own.mode, own.health], false)


## 自分のドローンがなくなったことを、遅れて来た人の画面にも伝える
func _finish(by: int) -> void:
	if _main.online():
		Net.send_event("drone_end", [_main.game.round_id, mine().serial])
	_crash(Net.my_id(), by)


func _foes() -> Array:
	return get_tree().get_nodes_in_group("targets").filter(func(each: Node) -> bool: return each is Dummy and each.reachable())


## ほかの人の足音。main がつなぐ
func heard(at: Vector3, reach: float, who: int) -> void:
	if brain and _main.game.hittable_enemy(who):
		brain.hear(at, reach)


# ---- 撃つ ----

func _shoot(target: Dummy) -> void:
	var own := mine()
	var goal := brain.aim_at(target)
	if goal == Vector3.INF:
		return
	var from := own.global_position  # 見えた所から撃つ。見た目の線だけ、左右の砲口から出す
	var off := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * tan(deg_to_rad(data.spread))
	var aim := Basis.looking_at(goal - from, Vector3.UP if absf((goal - from).normalized().y) < 0.99 else Vector3.RIGHT)
	var dir := (aim * Vector3(off.x, off.y, -1)).normalized()
	var wall := own.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 60.0, WORLD_MASK))
	var far: float = 60.0 if wall.is_empty() else from.distance_to(wall.position)
	var best := {}
	for each: Dummy in _foes():
		var body := each.raycast(from, dir)
		if not body.is_empty() and body.distance < far:
			far = body.distance
			best = body
			best.target = each
	var end := from + dir * far
	_main.smash_between(from, end)
	_show_shot(own, end)
	if _main.online():
		Net.send_event("drone_shot", [_main.game.round_id, own.serial, end], false)
	if best.is_empty() or best.part == "shield":  # 盾は、いつもどおり止める
		return
	var shot := {"target": best.target, "part": info.kill_part, "damage": data.damage * Rules.scale(Rules.OTHER), "walls": 0, "wall": 1.0, "end": end, "distance": best.distance}
	shot.killed = best.target.take_hit(shot)
	if shot.killed:
		hit.emit(shot)


func _show_shot(each: Drone, end: Vector3) -> void:
	var muzzle := each.muzzle()
	_effects.show_shot({"marks": [], "end": end, "dir": (end - muzzle).normalized()}, muzzle)
	Sfx.at("drone_gun", muzzle, 45.0, -1.0)


# ---- 撃たれる ----

## 自分の弾や爆風が、who のドローンに当たった
func _on_hit(damage: float, who: int) -> void:
	if not is_finite(damage) or damage <= 0.0:
		return
	Net.send_event("drone_hit", [_main.game.round_id, who, flying[who].serial, damage])
	_take(who, damage, Net.my_id())


func _take(who: int, damage: float, by: int) -> void:
	var each: Drone = flying[who]
	var before := each.health
	var down := each.take(damage)
	_main.game.stats.add(by, who, 0.0, false, before - each.health)
	if down:
		if each.mine:
			_finish(by)
		else:
			_crash(who, by)


## 出した人のドローンのいる所。撃たれた向きの表示に使う
func place_of(who: int) -> Vector3:
	return flying[who].global_position if flying.has(who) else _main.remotes[who].global_position if _main.remotes.has(who) else Vector3.ZERO


func _on_event(title: String, d: Array, who: int) -> void:
	super(title, d, who)
	if not title.begins_with("drone_") or d.size() < 2 or not d[0] is int or not d[1] is int or d[0] != _main.game.round_id or not _main.game.running() or not Rules.streaks_allowed():
		return
	match title:
		"drone_at":  # [ラウンド, 通し番号, 位置, 向き, 速度, 状態, 体力]
			if not _main.game._fits(d, [TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_FLOAT, TYPE_VECTOR3, TYPE_INT, TYPE_FLOAT]) or not d[2].is_finite() or not is_finite(d[3]) \
					or not d[4].is_finite() or not d[5] in [Drone.PATROL, Drone.CHASE, Drone.LOCK] or not is_finite(d[6]) or d[1] <= _ended.get(who, 0) \
					or Net.team_of(who) not in [0, 1]:
				return
			if not flying.has(who) or flying[who].serial < d[1]:  # 途中から入った人は、ここで初めて見る
				_spawn(who, d[1], d[2], d[3]).health = clampf(d[6], 1.0, data.health)
			if flying[who].serial == d[1]:
				flying[who].follow(d[2], d[3], d[4].limit_length(20.0), d[5])
		"drone_shot":  # [ラウンド, 通し番号, 届いた所]
			if d.size() == 3 and d[2] is Vector3 and d[2].is_finite() and flying.has(who) and flying[who].serial == d[1]:
				_show_shot(flying[who], d[2])
		"drone_hit":  # [ラウンド, 出した人, 通し番号, ダメージ]
			if _main.game._fits(d, [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_FLOAT]) and is_finite(d[3]) and d[3] > 0.0 and flying.has(d[1]) and flying[d[1]].serial == d[2] \
					and Net.team_of(who) == 1 - Net.team_of(d[1]):
				_take(d[1], d[3], who)
		"drone_end":  # [ラウンド, 通し番号]
			if flying.has(who) and flying[who].serial == d[1]:
				_crash(who)
			_ended[who] = maxi(_ended.get(who, 0), d[1])

extends Node
## 途中で復活するモードの、復活と途中参加。決めるのはホスト。
## 体力は全員が同じ命中の知らせで減らすので、命ごとに番号を付ける。命中は、撃った側の画面で当たった命にだけ効く。
## ホストからの知らせは順番どおりに届くため、復活の前後で全員の画面がそろう。

const Modes := preload("res://scripts/match/modes.gd")
const Rules := preload("res://scripts/match/rules.gd")
const NEAR_FRIEND := 2.0    # 味方とこれより近い所には出さない(m)
const EYES := [1.6, 0.7]    # 敵から見えるかを調べる、体の高さ
const FAR := 22.0           # これより遠ければ、どこも同じ。1か所に決まって待ち伏せされないように
const SEEN := 1000.0        # 場所の点数: 敵から見える所は、ほかに無いときだけ

var left := 0.0          # 自分が復活するまでの残り秒数
var _game: Node
var _main: Node
var _in := {}            # ホスト: 試合に入っている人の番号
var _wait := {}          # ホスト: 番号 -> 復活までの残り秒数
var _count := {}         # ホスト: 番号 -> 命の番号
var _sizes := [0, 0]     # ホスト: ハンデを決めたときの人数
var _used: Array = []    # ホスト: 少し前に使った場所 [位置, 残り秒数]
var _restore := 0.0


func setup(game: Node, main: Node) -> void:
	_game = game
	_main = main
	game.stats.downed.connect(_on_downed)
	game.felled.connect(func(_who: int, victim: int, _part: String, _info: int) -> void:
		if victim == Net.my_id() and Modes.respawning():
			left = game.config.respawn_time)
	main.player.weapon.fired.connect(func(_shot: Dictionary) -> void: expose())


## 試合の初め。ROUNDS では、命の番号はずっと0
func start() -> void:
	var first := int(Modes.respawning())
	left = 0.0
	_main.player.life = first
	_main.player.protect = 0.0
	for each: Node in _main.remotes.values():
		each.protect = 0.0
		if first == 1 and each.playing:
			each.begin_life(1)
		each.life = first
	_in.clear()
	_wait.clear()
	_count.clear()
	_used.clear()
	_restore = _game.config.restore_time
	_sizes = [Net.active_members(0).size(), Net.active_members(1).size()]
	for id: int in Net.roster:
		if not Net.roster[id].away:
			_in[id] = true
			_count[id] = 1


func life_of(id: int) -> int:
	return _main.player.life if id == Net.my_id() else _main.remotes[id].life if _main.remotes.has(id) else -1


func _on_downed(_who: int, victim: int) -> void:
	if Modes.respawning():
		_wait[victim] = _game.config.respawn_time


# ---- ホスト ----

func host_tick(delta: float) -> void:
	for id: int in _in.keys():
		if not Net.roster.has(id) or Net.roster[id].away:
			_in.erase(id)
			_wait.erase(id)
	var sizes := [Net.active_members(0).size(), Net.active_members(1).size()]
	if sizes != _sizes:  # 人数が変わったら、ハンデを決め直す。体力は次の復活から
		_sizes = sizes
		var data := [_game.round_id, sizes[0], sizes[1]]
		Net.send_event("balance", data)
		_game.balance(sizes[0], sizes[1])
	for id: int in Net.roster:
		if not _in.has(id) and not Net.roster[id].away:
			_admit(id)
	for spot: Array in _used:
		spot[1] -= delta
	_used = _used.filter(func(spot: Array) -> bool: return spot[1] > 0.0)
	for id: int in _wait.keys():
		_wait[id] -= delta
		if _wait[id] <= 0.0:
			_wait.erase(id)
			_revive(id)
	_restore -= delta
	if _restore <= 0.0:
		_restore = _game.config.restore_time
		_restore_map()


## 途中から来た人と、待機画面から戻った人を入れる。いまの全部を伝えてから、復活させる
func _admit(id: int) -> void:
	_in[id] = true
	var people := []
	for other: int in Net.roster:
		var body: Node = _main.player if other == Net.my_id() else _main.remotes.get(other)
		if body and other != id and Net.team_of(other) != Net.WATCH and _in.has(other):
			people.append([other, body.life, body.health, body.dead, maxf(0.0, body.protect), body.mech.shield if body.mech else -1.0])
	var map: Node = _main.map
	var broken := range(map.breakables.size()).filter(func(i: int) -> bool: return map.breakables[i].broken)
	var moved := range(map.uses.size()).filter(func(i: int) -> bool: return _moved(i))
	Net.send_event_to(id, "enter", [_game.start_data(0.0), _game.time_left, people, _game.conquest.state(), broken, moved])
	_game.stats.send()
	if Net.team_of(id) != Net.WATCH:
		_revive(id)


func _moved(i: int) -> bool:
	var door: Node = _main.map.doors[_main.map.uses[i].doors[0]]
	return door.is_open != door.starts_open


func _revive(id: int) -> void:
	_count[id] = _count.get(id, 0) + 1
	var spot := choose_spot(Net.team_of(id))
	_used.append([spot.origin, 2.0])
	Net.send_event("revive", [_game.round_id, id, _count[id], spot.origin, spot.basis.get_euler().y])
	_apply_revive(id, _count[id], spot)


## 敵から見えず、敵から遠く、味方に近すぎない所。いつも同じ所にならないよう、少しだけ揺らす
func choose_spot(team: int) -> Transform3D:
	var map: Node = _main.map
	var spots: Array = map.respawns
	if spots.is_empty():
		var side: int = (team + _game.round_id + 1) % 2
		spots = range(map.spread.size()).map(func(i: int) -> Transform3D: return map.spawn_spot(side, i))
	var enemies: Array = _main.places(1 - team)
	var taken: Array = _main.places(team) + _used.map(func(spot: Array) -> Vector3: return spot[0])
	var best: Transform3D = spots[0]
	var top := -INF
	for spot: Transform3D in spots:
		var score := randf() * 4.0
		var near := FAR
		for at: Vector3 in enemies:
			near = minf(near, at.distance_to(spot.origin))
			if sees(at, spot.origin):
				score -= SEEN
		score += near
		if taken.any(func(at: Vector3) -> bool: return at.distance_to(spot.origin) < NEAR_FRIEND):
			score -= SEEN * 10.0  # 重なると動けないので、見える所よりも避ける
		if score > top:
			top = score
			best = spot
	return best


func sees(enemy: Vector3, spot: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = _main.map.get_world_3d().direct_space_state
	return EYES.any(func(high: float) -> bool:
		return space.intersect_ray(PhysicsRayQueryParameters3D.create(enemy + Vector3.UP * 1.6, spot + Vector3.UP * high, 1 | 8)).is_empty())


## 割れた窓と、開いたままの戸を戻す。近くに人がいる所は、次の回まで待つ。
## いま割れたばかりの物は残す。戻す知らせと割った知らせがすれ違っても、全員で同じになる
func _restore_map() -> void:
	var map: Node = _main.map
	var people: Array = _main.places(0) + _main.places(1)
	var panes := range(map.breakables.size()).filter(func(i: int) -> bool:
		var pane: Node3D = map.breakables[i]
		return pane.broken and not _fresh(pane, 2000) and not people.any(func(at: Vector3) -> bool: return at.distance_to(pane.global_position - Vector3.UP * 0.9) < 1.6))
	var moved := range(map.uses.size()).filter(func(i: int) -> bool:
		return _moved(i) and not map.uses[i].has("hold") and map.want_use(i, people) != map.doors[map.uses[i].doors[0]].is_open)
	if panes.is_empty() and moved.is_empty():
		return
	Net.send_event("restore", [_game.round_id, panes, moved])
	_apply_restore(panes, moved)


func _fresh(pane: Node, time: int) -> bool:
	return Time.get_ticks_msec() - pane.broken_at < time


# ---- 全員 ----

func _apply_restore(panes: Array, moved: Array) -> void:
	var map: Node = _main.map
	for i: Variant in panes:
		if i is int and i >= 0 and i < map.breakables.size() and not _fresh(map.breakables[i], 1000):
			map.breakables[i].reset()
	for i: Variant in moved:
		if i is int and i >= 0 and i < map.uses.size():
			map.set_use(i, map.doors[map.uses[i].doors[0]].starts_open)


func _apply_revive(id: int, life: int, spot: Transform3D) -> void:
	_game.stats.reborn(id)
	var body: Node = _main.player if id == Net.my_id() else _main.remotes.get(id)
	if body == null:
		return
	if id == Net.my_id():
		left = 0.0
		body.life = life
		body.spawn_at(spot)
		body.frozen = false
		Sfx.own("draw", -4.0)
	else:
		body.begin_life(life)
	body.protect = _game.config.protect_time


## 撃つ、殴る、投げる、メカを呼ぶと、無敵はそこで終わる
func expose() -> void:
	if _main.player.protect > 0.0:
		_main.player.protect = 0.0
		Net.send_event("exposed", [_game.round_id, _main.player.life])


func _physics_process(delta: float) -> void:
	if not Modes.respawning() or not _game.running():
		return
	left = maxf(0.0, left - delta)
	for each: Node in _main.remotes.values():
		each.protect = maxf(0.0, each.protect - delta)
	var player: Node = _main.player
	if player.protect > 0.0:
		player.protect = maxf(0.0, player.protect - delta)
		if player.swing_progress() >= 0.0 or player.throw_progress() >= 0.0 or player.mech:
			expose()


## ほかの人からの知らせ。match.gd から来る
func receive(title: String, d: Array, who: int) -> void:
	if title == "exposed":
		if _game._fits(d, [TYPE_INT, TYPE_INT]) and d[0] == _game.round_id and _main.remotes.has(who) and _main.remotes[who].life == d[1]:
			_main.remotes[who].protect = 0.0
	elif Net.is_host:
		return
	elif title == "enter":
		_enter(d)
	elif d.is_empty() or not d[0] is int or d[0] != _game.round_id or not Modes.respawning():
		return
	elif title == "revive" and _game._fits(d, [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_FLOAT]) and d[3].is_finite() and is_finite(d[4]) and _game.phase == _game.Phase.LIVE:
		if Net.roster.has(d[1]) and Net.team_of(d[1]) != Net.WATCH:
			_apply_revive(d[1], d[2], Transform3D(Basis(Vector3.UP, d[4]), d[3]))
	elif title == "restore" and _game._fits(d, [TYPE_INT, TYPE_ARRAY, TYPE_ARRAY]):
		_apply_restore(d[1], d[2])
	elif title == "balance" and _game._fits(d, [TYPE_INT, TYPE_INT, TYPE_INT]):
		_game.balance(d[1], d[2])


## 途中から入る。[start と同じもの, 残り時間, 人ごとの状態, 地点の状態, 割れた物, 動いた戸]
func _enter(d: Array) -> void:
	if not _game._fits(d, [TYPE_ARRAY, TYPE_FLOAT, TYPE_ARRAY, TYPE_ARRAY, TYPE_ARRAY, TYPE_ARRAY]) or not _game.start_fits(d[0]) or not is_finite(d[1]) \
			or _main.lobby.away or not Net.roster.has(Net.my_id()) or Net.roster[Net.my_id()].away or _game.phase != _game.Phase.IDLE:
		return
	_main.enter_match()
	_game.apply_start_data(d[0])
	if not Modes.respawning():
		return
	_game.time_left = clampf(d[1] - Net.one_way(), 0.0, _game.round_time())
	_main.player.sit_out()  # 続けて届く "revive" で動けるようになる
	_main.player.life = 0
	for row: Variant in d[2]:
		if not row is Array or not _game._fits(row, [TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_FLOAT, TYPE_FLOAT]) or not _main.remotes.has(row[0]) \
				or not (is_finite(row[2]) and is_finite(row[4]) and is_finite(row[5])):
			continue
		var body: Node = _main.remotes[row[0]]
		body.begin_life(row[1])
		body.health = clampf(row[2], 0.0, Rules.HEALTH_MAX * Rules.HANDICAP_MAX)
		body.dead = row[3]
		body.protect = clampf(row[4], 0.0, _game.config.protect_time)
		if row[5] > 0.0 and not body.dead:
			_main.mechs._board(body)
			body.mech.shield = minf(row[5], body.mech.data.shield)
	for i: Variant in d[4]:
		if i is int and i >= 0 and i < _main.map.breakables.size():
			_main.map.breakables[i].smash()
	for i: Variant in d[5]:
		if i is int and i >= 0 and i < _main.map.uses.size():
			_main.map.set_use(i, not _main.map.doors[_main.map.uses[i].doors[0]].starts_open)
	if _game.conquest.fits(d[3]):
		_game.conquest.follow(d[3], true)
	_game.go_live()

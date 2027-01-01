extends RefCounted
## ドローンの考え方。出した人の画面だけで動く。
## 見回る → 見えるか、はっきりした足音を聞くと追う → 見えている間、狙いを付けてから撃つ → 見失うと、最後にいた所を探して見回りに戻る。

const Drone := preload("res://scripts/match/drone.gd")
const Dummy := preload("res://scripts/player/dummy.gd")
const Paths := preload("res://scripts/match/drone_paths.gd")
const SIGHT_MASK := 1 | 8       # 弾と同じ。窓ガラスの向こうは見える
const LOOK_EVERY := 0.1         # 見回す間隔(秒)
const PUSH := 9.0               # 加速(m/秒の2乗)

signal shoot(target: Dummy)

var drone: Drone
var paths: Paths
var foe: Dummy                  # 見えている相手。いなければ null
var place := Vector3.ZERO       # 最後に見たか聞いた、相手の足元
var lost := INF                 # 見失ってからの秒数
var lock := 0.0                 # 狙いの進み(秒)
var _way := PackedVector3Array()
var _at := 0
var _look := 0.0
var _wait := 0.0                # 次に撃てるまで
var _shots := 0                 # この回で残っている弾
var _stuck := 0.0
var _replan := 0.0
var _been: Array[Vector3] = []  # 最近見回った所
var _rng := RandomNumberGenerator.new()


func setup(body: Drone, net: Paths) -> void:
	drone = body
	paths = net
	_rng.randomize()


func chasing() -> bool:
	return foe != null or lost < drone.data.give_up


## foes: いま攻撃できる相手
func tick(delta: float, foes: Array) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = LOOK_EVERY
		_search(foes)
	if foe and (not is_instance_valid(foe) or not foe.reachable()):
		foe = null
		lost = INF  # 倒した。見回りに戻る
		_way.clear()
	if foe:
		lost = 0.0
		lock += delta
	else:
		lost += delta
		lock = maxf(0.0, lock - delta * 2.0)
		_shots = 0
	_fly(delta)
	_aim(delta)
	drone.set_mode(Drone.LOCK if foe else Drone.CHASE if chasing() else Drone.PATROL)


# ---- 見る、聞く ----

func _search(foes: Array) -> void:
	var best := INF
	var found: Dummy = null
	var ahead := Basis(Vector3.UP, drone.yaw) * Vector3.FORWARD
	for each: Dummy in foes:
		var to := each.global_position + Vector3.UP - drone.global_position
		var far := to.length()
		if far > drone.data.sight or not chasing() and absf(rad_to_deg(Vector2(ahead.x, ahead.z).angle_to(Vector2(to.x, to.z)))) > drone.data.sight_angle:
			continue
		far -= 3.0 if each == foe else 0.0  # 同じくらいの距離なら、いまの相手を追い続ける
		if far < best and sees(each):
			best = far
			found = each
	if found != foe:
		lock = 0.0
		_shots = 0
	foe = found
	if foe:
		place = foe.global_position


## 頭か胸か腰のどれかが見えるか
func sees(each: Dummy) -> bool:
	return aim_at(each) != Vector3.INF


## 狙う所。見えている部位のうち、胸に近いもの。見えなければ INF
func aim_at(each: Dummy) -> Vector3:
	var space := drone.get_world_3d().direct_space_state
	for high: float in [0.72, 0.95, 0.5]:
		var goal: Vector3 = each.global_position + Vector3.UP * each.pose.eye_height * high
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(drone.global_position, goal, SIGHT_MASK)).is_empty():
			return goal
	return Vector3.INF


## 敵の足音。reach はその音が人に届く距離で、その中でも近くて、はっきり聞こえたときだけ気づく
func hear(at: Vector3, reach: float) -> void:
	if foe:
		return
	var clear := reach * drone.data.hearing
	var space := drone.get_world_3d().direct_space_state
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(drone.global_position, at + Vector3.UP, SIGHT_MASK)).is_empty():
		clear *= drone.data.hearing_wall
	if drone.global_position.distance_to(at) <= clear:
		if lost == INF or place.distance_to(at) > 1.0:
			_replan = 0.0
		place = at
		lost = 0.0


# ---- 飛ぶ ----

func _fly(delta: float) -> void:
	var at := drone.global_position
	var want := Vector3.ZERO
	var speed: float = drone.data.chase_speed if chasing() else drone.data.patrol_speed
	_replan -= delta
	if not paths.ready:
		pass  # 道を調べ終わるまで、その場で待つ
	elif foe and at.distance_to(foe.global_position + Vector3.UP * 1.5) <= drone.data.keep:
		_way.clear()
		# 同じ所に止まらず、相手の周りをゆっくり横へ動く
		var side := (foe.global_position - at).cross(Vector3.UP).normalized() * (1.0 if sin(drone.left * 1.3) > 0.0 else -1.0)
		if paths.clear(at, at + side * 0.6):
			want = side * 1.1
	else:
		if chasing():
			if _replan <= 0.0:
				_replan = 0.5
				_go(place)
		elif _way.is_empty():
			_go(_pick())
		want = _follow(at) * speed
	drone.velocity = drone.velocity.move_toward(want, PUSH * delta)
	_move(delta, want)


func _go(to: Vector3) -> void:
	_way = paths.route(drone.global_position, to + Vector3.UP * (1.9 if chasing() else 0.0))
	_at = 0


## 見回る所。最近行った所から遠い点を選ぶので、マップ全体を回る
func _pick() -> Vector3:
	var best := -1.0
	var out := drone.global_position
	for i in 14:
		var spot := paths.spot(paths.ids[_rng.randi() % paths.ids.size()])
		var near := minf(drone.global_position.distance_to(spot), 25.0)
		for old in _been:
			near = minf(near, old.distance_to(spot))
		if near > best:
			best = near
			out = spot
	_been.append(out)
	if _been.size() > 7:
		_been.pop_front()
	return out


## 道の先へ向かう向き。まっすぐ行ける所までは、角を省く
func _follow(at: Vector3) -> Vector3:
	while _at < _way.size() and at.distance_to(_way[_at]) < 0.35:
		_at += 1
	if _at >= _way.size():
		_way.clear()
		return Vector3.ZERO
	for i in range(mini(_way.size() - 1, _at + 4), _at, -1):
		if paths.clear(at, _way[i]):
			_at = i
			break
	return at.direction_to(_way[_at])


## 壁に当たったら、沿って滑る。進めないままなら、別の道を探す
func _move(delta: float, want: Vector3) -> void:
	var before := drone.global_position
	var step := drone.velocity * delta
	if not paths.vacant(before):  # 壁に触れた、または動く物が当たってきた。壁から離れる
		step += paths.away(before) * 1.5 * delta
		if not paths.core_clear(before, before + step):
			step = paths.away(before) * 1.5 * delta
	elif not paths.clear(before, before + step):
		step = Vector3.ZERO
		for axis: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3.BACK]:
			var part := axis * drone.velocity.dot(axis) * delta
			if paths.clear(before + step, before + step + part):
				step += part
	drone.global_position = before + step
	_stuck = _stuck + delta if want.length() > 0.5 and step.length() < want.length() * delta * 0.25 else maxf(0.0, _stuck - delta)
	if _stuck > 0.6:
		_stuck = 0.0
		if _at < _way.size():
			paths.shut(_way[_at])
		_way.clear()
		_replan = 0.0


# ---- 狙う、撃つ ----

func _aim(delta: float) -> void:
	var to := drone.velocity
	if foe:
		to = foe.global_position - drone.global_position
	elif chasing() and drone.velocity.length() < 0.8:
		to = Basis(Vector3.UP, drone.yaw + 0.6) * Vector3.FORWARD  # 見失った所で、ぐるりと見回す
	to.y = 0.0
	var off := 0.0
	if to.length() > 0.3:
		var goal := atan2(-to.x, -to.z)
		drone.yaw = rotate_toward(drone.yaw, goal, deg_to_rad(drone.data.turn_speed) * delta)
		off = absf(angle_difference(drone.yaw, goal))
	_wait = maxf(_wait - delta, -delta)
	if foe == null or lock < drone.data.lock_time or off > deg_to_rad(15.0) or _wait > 0.0 \
			or drone.global_position.distance_to(foe.global_position) > drone.data.reach:
		return
	if _shots <= 0:
		_shots = drone.data.burst
	_shots -= 1
	_wait += drone.data.gap if _shots > 0 else drone.data.every - drone.data.gap * (drone.data.burst - 1)
	shoot.emit(foe)


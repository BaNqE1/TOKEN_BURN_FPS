extends "res://scripts/player/dummy.gd"
## 相手の人形。届いた状態を少しだけ溜め、間をつないで滑らかに動かす。

const Snapshot := preload("res://scripts/net/snapshot.gd")
const BodySounds := preload("res://scripts/audio/body_sounds.gd")
const Effects := preload("res://scripts/weapons/effects.gd")
const MovementConfig := preload("res://scripts/player/movement_config.gd")

const BASE_DELAY := 0.034    # 60Hzで2回分。1つ欠けるか、1回分遅れても途切れない
const INTERVAL := 1.0 / 60.0
const MAX_DELAY := 0.12
const MAX_PREDICT := 0.06    # 途切れたとき、速度で先を補う上限
const TELEPORT := 2.0        # これ以上離れたら、滑らせずに瞬間移動させる

var config: MovementConfig = preload("res://data/movement.tres")
const Rules := preload("res://scripts/match/rules.gd")

var health := Rules.max_health()          # 撃った側が数える。相手にダメージを与えるのは自分だけなので、ずれない
var dead := false
var can_hit := func() -> bool: return true  # main が、撃ち合いの間だけ true にする
var on_hit := func(_part: String, _damage: float, _killed: bool) -> void: pass
var _fall := 0.0
var _states: Array = []
var _sounds := BodySounds.new()
var _effects := Effects.new()
var _flash := 0.0
var _gaps: Array[float] = []  # 直近2秒ぶんの「届いた時刻 - 相手が送った時刻」
var _want_behind := 0.0      # 目標の、相手の時計との差
var _behind := INF           # いま実際に使っている差
var _settling := 0.0         # 残り秒数。つないだ直後は、最初の1個の遅れを引きずらないよう素早く合わせる


func _ready() -> void:
	body = Body.ARONA
	super()
	visible = false
	add_to_group("targets")
	add_child(_effects)
	Net.state_received.connect(_on_state)
	Net.shot_received.connect(_on_shot)


func revive() -> void:
	health = Rules.max_health()
	dead = false
	_fall = 0.0


## 倒したら true
func take_hit(shot: Dictionary) -> bool:
	health = maxf(0.0, health - shot.damage)
	dead = health <= 0.001
	on_hit.call(shot.part, shot.damage, dead)
	return dead


func reachable() -> bool:
	return visible and not dead and can_hit.call()


func raycast(from: Vector3, dir: Vector3) -> Dictionary:
	return super(from, dir) if reachable() else {}


func _on_state(data: PackedByteArray, at: float) -> void:
	var state: Snapshot = Snapshot.unpack(data)
	if state == null or (not _states.is_empty() and state.time <= _states[-1].time):
		return
	# 遅く届いたもの(遅いほうから4番目)に間に合うように溜める。たまの1回は速度で補う
	_gaps.append(at - state.time)
	if _gaps.size() > 120:
		_gaps.pop_front()
	var sorted := _gaps.duplicate()
	sorted.sort()
	var fastest: float = sorted[0]
	var slow: float = sorted[maxi(0, sorted.size() - 4)]
	_want_behind = clampf(slow + INTERVAL + 0.004, fastest + BASE_DELAY, fastest + MAX_DELAY)
	if absf(_behind - _want_behind) > 0.25:  # 最初、または長く止まった後
		_behind = _want_behind
		_settling = 1.0
	_states.append(state)
	if _states.size() > 60:
		_states.pop_front()


func _process(delta: float) -> void:
	if _states.is_empty():
		return
	# 増やすのは速く、減らすのはゆっくり。相手の動きの速さが揺れて見えないようにする
	_settling -= delta
	var speed := 0.2 if _settling > 0.0 else (0.05 if _want_behind > _behind else 0.008)
	_behind = move_toward(_behind, _want_behind, delta * speed)
	var want := Net.now() - _behind
	while _states.size() > 2 and _states[1].time <= want:
		_states.pop_front()
	var state := _sample(want)
	_fall = move_toward(_fall, 1.0 if dead else 0.0, delta / 0.35)
	_show(state)
	for sound: Array in _sounds.update(delta, state.velocity, state.state, state.eye_height):
		Sfx.at(sound[0], state.position + Vector3.UP * 0.1, sound[1])
	_flash = maxf(0.0, _flash - delta)
	gun.flash.visible = _flash > 0.0


## 相手が撃った。命中の判定は、撃った側の画面で済んでいる
func _on_shot(ends: PackedVector3Array, kind: int) -> void:
	if not visible:
		return
	var muzzle := gun.to_global(gun.muzzle)
	if not gun.quiet:  # 消音拳銃は、光も弾の線も出ない
		_flash = 0.03
		for end in ends:
			_effects.show_shot({"marks": [], "end": end, "dir": (end - muzzle).normalized()}, muzzle)
	Sfx.at(GunModels.SOUNDS[kind], muzzle, GunModels.REACH[kind], 2.0)


func _sample(want: float) -> Snapshot:
	var a: Snapshot = _states[0]
	if _states.size() > 1:
		var b: Snapshot = _states[1]
		if want <= b.time:
			if a.position.distance_to(b.position) > TELEPORT:
				return b
			return a.mixed(b, clampf(inverse_lerp(a.time, b.time, want), 0.0, 1.0))
		a = b
	var ahead := clampf(want - a.time, 0.0, MAX_PREDICT)
	var out: Snapshot = a.mixed(a, 0.0)
	out.position += a.velocity * ahead
	return out


func _show(state: Snapshot) -> void:
	visible = true
	var turn := Basis(Vector3.UP, state.yaw) * Basis(Vector3.RIGHT, _fall * _fall * PI / 2)  # 倒れたら後ろへ
	global_transform = Transform3D(turn, state.position + Vector3.UP * 0.17 * _fall)
	pose.set_stance(state.eye_height, config)
	pose.lean = state.lean
	pose.pitch = state.pitch
	pose.phase = state.phase
	pose.set_walk(state.velocity, state.yaw, state.state == BodySounds.GROUND)
	hold(state.kind)
	guard = state.guard if not dead else -1.0
	apply_pose()
	if dead:
		_arona.halo.visible = false

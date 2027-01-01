extends "res://scripts/player/dummy.gd"
## 相手と味方の人形。届いた状態を少しだけ溜め、間をつないで滑らかに動かす。

const KillInfo := preload("res://scripts/match/kill_info.gd")
const Snapshot := preload("res://scripts/net/snapshot.gd")
const BodySounds := preload("res://scripts/audio/body_sounds.gd")
const Effects := preload("res://scripts/weapons/effects.gd")
const MovementConfig := preload("res://scripts/player/movement_config.gd")

const BASE_DELAY := 0.034    # 60Hzで2回分。1つ欠けるか、1回分遅れても途切れない
const INTERVAL := 1.0 / 60.0
const MAX_DELAY := 0.12
const MAX_PREDICT := 0.06    # 途切れたとき、速度で先を補う上限
const START_SKIP := 12
const TAG_SIZE := 0.0007     # 名前の大きさ
const VANISH := 0.15         # 倒れ込んだ体が消えるまで。跡には skulls.gd の印が残る
const TELEPORT := 2.0        # これ以上離れたら、滑らせずに瞬間移動させる

var config: MovementConfig = preload("res://data/movement.tres")
const Rules := preload("res://scripts/match/rules.gd")

signal noise(at: Vector3, reach: float)  # 足音などを立てた。reach は聞こえる距離

var id := 0                  # Net.roster の番号
var health := Rules.max_health()  # 当たった知らせを全員が同じように引くので、誰の画面でも合う
var lost := 0.0              # 直前の hurt で、実際に減った体力。成績に使う
var dead := false
var life := 0                # 何回目の命か(lives.gd)。合わない位置の知らせと命中は使わない
var protect := 0.0           # 復活した直後の、弾が当たらない残り秒数
var playing := false         # このラウンドに参加しているか。途中から来た人は、次のラウンドまで false
var can_hit := func(_id: int) -> bool: return true  # main が、撃ち合いの間の敵だけ true にする
var on_hit := func(_id: int, _part: String, _damage: float, _killed: bool, _info: int) -> void: pass
var tag := Label3D.new()     # 味方の名前。壁越しにも見える
var _bubble: MeshInstance3D  # protect の間、体を包む光
var _fall := 0.0
var _gone := 0.0             # 倒れた体が消えた度合い 0..1
var _states: Array = []
var _sounds := BodySounds.new()
var _effects := Effects.new()
var _out := false            # 待機画面へ抜けた。遅れて届いた位置の知らせで、また現れないようにする
var _flash := 0.0
var _gaps: Array[float] = []  # 直近2秒ぶんの「届いた時刻 - 相手が送った時刻」
var _arrived := 0            # 届いた数
var _want_behind := 0.0      # 目標の、相手の時計との差
var _behind := INF           # いま実際に使っている差
var _settling := 0.0         # 残り秒数。つないだ直後は、最初の1個の遅れを引きずらないよう素早く合わせる


func _ready() -> void:
	body = Body.PERSON
	super()
	visible = false
	add_to_group("targets")
	add_child(_effects)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.fixed_size = true
	tag.pixel_size = TAG_SIZE
	tag.font_size = 38
	tag.outline_size = 12
	tag.modulate = Color(0.45, 0.8, 1.0)
	tag.visible = false
	add_child(tag)
	Net.state_received.connect(_on_state)
	Net.shot_received.connect(_on_shot)


func revive() -> void:
	health = Rules.max_health(Net.team_of(id))
	dead = false
	playing = true
	_out = false
	_fall = 0.0
	_gone = 0.0


## 途中で復活した。新しい位置の知らせが届くまでは、倒れた所に立って見えないように隠す
func begin_life(number: int) -> void:
	revive()
	life = number
	visible = false
	_states.clear()


## 試合を抜けて待機画面へ行った
func sit_out() -> void:
	playing = false
	_out = true
	visible = false
	_states.clear()


## 倒したら true
func take_hit(shot: Dictionary) -> bool:
	if soak(shot):  # 倒した扱いにはならない
		on_hit.call(id, shot.part, shot.damage, false, KillInfo.of(shot))
		return false
	hurt(shot.damage)
	on_hit.call(id, shot.part, shot.damage, dead, KillInfo.of(shot))
	return dead


## killed: 撃った側の画面で倒れていた
func hurt(damage: float, killed := false) -> void:
	var before := health
	health = 0.0 if killed else maxf(0.0, health - damage)
	lost = minf(damage, before - health)
	dead = health <= 0.001


func reachable() -> bool:
	return visible and not dead and protect <= 0.0 and can_hit.call(id)


func raycast(from: Vector3, dir: Vector3) -> Dictionary:
	return super(from, dir) if reachable() else {}


func _on_state(who: int, data: PackedByteArray, at: float) -> void:
	if who != id or _out:
		return
	var state: Snapshot = Snapshot.unpack(data)
	if state == null or state.life != life & 0xff or (not _states.is_empty() and state.time <= _states[-1].time):
		return
	# 遅く届いたもの(遅いほうから4番目)に間に合うように溜める。たまの1回は速度で補う
	# 接続した直後は、相手のPCがマップを作る間に溜まった分がまとめて届く。これを通信の遅れに数えない
	_arrived += 1
	if _arrived == START_SKIP:
		_gaps.clear()
		_settling = 1.0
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
	_gone = move_toward(_gone, 1.0, delta / VANISH) if _fall >= 1.0 else 0.0
	_show(state)
	for sound: Array in _sounds.update(delta, state.velocity, state.state, state.eye_height):
		if mech == null or sound[0] != "step":
			Sfx.at(sound[0], state.position + Vector3.UP * 0.1, sound[1])
			noise.emit(state.position, sound[1])
	if mech and mech.stepped(pose.phase, pose.stride):
		Sfx.at("mech_step", state.position, 24.0)
		noise.emit(state.position, 24.0)
	_flash = maxf(0.0, _flash - delta)
	gun.flash.visible = _flash > 0.0


## 相手が撃った。命中の判定は、撃った側の画面で済んでいる
func _on_shot(who: int, ends: PackedVector3Array, kind: int) -> void:
	if who != id or not visible:
		return
	gun.shoot()
	var muzzle := gun.to_global(gun.muzzle)
	if not gun.quiet:  # 消音拳銃は、光も弾の線も出ない
		_flash = 0.03
		for end in ends:
			_effects.show_shot({"marks": [], "end": end, "dir": (end - muzzle).normalized()}, muzzle, GunModels.fiery(kind, ends.size()))
	Sfx.at(GunModels.sound(kind, ends.size()), muzzle, GunModels.REACH[kind], 2.0)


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
	global_transform = Transform3D(turn.scaled_local(Vector3.ONE * (1.0 - 0.9 * _gone)), state.position + Vector3.UP * 0.17 * _fall)
	tag.position.y = state.eye_height + 0.62  # 輪より上
	tag.transparency = 1.0 if dead else 0.0
	pose.set_stance(state.eye_height, config)
	pose.lean = state.lean
	pose.pitch = state.pitch
	pose.phase = state.phase
	pose.set_walk(state.velocity, state.yaw, state.state == BodySounds.GROUND)
	hold(state.kind)
	guard = state.guard if not dead else -1.0
	pose.knock = state.knock
	if swing < 0.0 and state.swing >= 0.0 and not dead:
		Sfx.at("swing", state.position + Vector3.UP * 1.3, 14.0)
	swing = state.swing if not dead else -1.0
	apply_pose()
	_figure.visible = _gone < 1.0
	if _gone >= 1.0:
		gun.visible = false
	if dead:
		_figure.show_halo(false)
	if protect > 0.0 and _bubble == null:
		_bubble = _make_bubble()
	if _bubble:
		_bubble.visible = protect > 0.0 and not dead


func _make_bubble() -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.75, 0.95, 1.0, 0.3)
	material.rim_enabled = true
	var out := MeshInstance3D.new()
	out.mesh = CapsuleMesh.new()
	out.mesh.radius = 0.55
	out.mesh.height = 2.1
	out.material_override = material
	out.position.y = 0.95
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(out)
	return out

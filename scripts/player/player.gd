extends CharacterBody3D
## 移動本体。入力は `cmd` に集約してあり、テストからも同じ経路で動かせる。

const MovementConfig := preload("res://scripts/player/movement_config.gd")
const BodyPose := preload("res://scripts/player/body_pose.gd")
const Snapshot := preload("res://scripts/net/snapshot.gd")
const Dummy := preload("res://scripts/player/dummy.gd")
const Weapon := preload("res://scripts/weapons/weapon.gd")
const ViewModel := preload("res://scripts/weapons/view_model.gd")
const GunModels := preload("res://scripts/weapons/gun_models.gd")
const BodySounds := preload("res://scripts/audio/body_sounds.gd")
const Loadout := preload("res://scripts/weapons/loadout.gd")
const GrenadeData := preload("res://scripts/weapons/grenade_data.gd")
const Rules := preload("res://scripts/match/rules.gd")
const Effects := preload("res://scripts/weapons/effects.gd")
const Melee := preload("res://scripts/weapons/melee.gd")
const Mech := preload("res://scripts/player/mech.gd")

signal respawn_pressed
signal used
signal threw(from: Vector3, velocity: Vector3)
signal watch_next
signal ping_pressed
signal streak_key(down: bool)  # キルストリークを選ぶキー
signal pick_moved(by: Vector2)  # 選んでいる間のマウスの動き
signal pick_clicked(use: bool)
signal swung(from: Vector3, to: Vector3)  # ロールケーキが届く範囲。窓を割る
signal crashed(from: Vector3, to: Vector3)  # 割れていない窓へ飛び込んだ。体が通る範囲
signal struck(shot: Dictionary)  # ロールケーキが誰かに当たった
signal was_hurt(damage: float, from: Vector3)

const THROW_TIME := 0.6       # 投げ始めてから銃を構え直すまで
const THROW_AT := 0.5         # そのうち、手を離れる割合

enum State { GROUND, AIR, SLIDE, VAULT }

const RADIUS := 0.32
const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.2
const WORLD_MASK := 1 | 4 | 16  # 壁と、乗り物の大まかな形(map_base.gd の ROUGH)と、割れていないガラス(breakable.gd)


const SOLID_MASK := 1 | 4      # 乗り越えの判定用。ガラスは割って通れる


class Command:
	var move := Vector2.ZERO  # x=右, y=前
	var jump := false         # 押した瞬間だけ true
	var jump_held := false    # 押している間。早めに押しても遮蔽に届いたら乗り越える
	var sprint := false
	var crouch := false
	var ads := false
	var fire := false
	var fire_pressed := false
	var reload := false
	var ammo := false         # 弾の種類を変える
	var slot := -1            # 持ち替える先。-1 はそのまま
	var lean := 0.0
	var grenade := false
	var melee := false


@export var config: MovementConfig
@export var weapon_data: Weapon.WeaponData
var lent: Weapon.WeaponData   # キルストリークで手にした主武器。倒れるか、次のラウンドまで
@export var sidearm_data: Weapon.WeaponData = preload("res://data/weapons/pistol.tres")
@export var local_input := true

var cmd := Command.new()
var yaw := 0.0
var pitch := 0.0
var state := State.GROUND
var crouched := false
var sprinting := false
var lean := 0.0
var ads := 0.0
var ads_refused := false  # 止まっていないと狙えない銃で、動きながら狙おうとしている
var eye_height := 1.65
var third_person := false
var can_third_person := true:  # 試合中は false。壁の向こうをのぞけてしまうため
	set(value):
		can_third_person = value
		third_person = third_person and value
var guard := -1.0             # 盾の構え。1=構える 0=下げて頭を出す。負なら盾なし
var grenade: GrenadeData = preload("res://data/weapons/grenade.tres")
var grenades := 1
var melee: Melee.MeleeData = preload("res://data/weapons/melee.tres")
var mech: Mech:               # 乗っているメカ。いなければ null。付け外しは mechs.gd
	get:
		return _dummy.mech
var order := Command.new()    # メカに乗っている間の、削る前の操作。榴弾を撃つのに使う
var _swing := 0.0             # 殴っている間の残り秒数
var _knock_left := 0.0        # 盾がのけぞっている残り秒数
var _knock_time := 1.0        # そののけぞりの長さ
var _throw := 0.0             # 投げている間の残り秒数
var _bolt := 0.0              # 狙撃銃のボルトの音まで
var _own_shield: Node3D       # 自分の画面の、透けて見える盾
var health := Rules.max_health()
var lost := 0.0           # 直前の hurt で、実際に減った体力。成績に使う
var dead := false
var life := 0             # 何回目の命か。途中で復活するモードだけ数える(lives.gd)
var protect := 0.0        # 復活した直後の、弾が当たらない残り秒数
var frozen := false  # ラウンド開始前と、倒れている間。視点だけ動かせる
var _fall := 0.0
var watching: Node3D  # 倒れた後に見ている味方。main が決める
var weapon := Weapon.new()

var _shape := CapsuleShape3D.new()
var _probe := CapsuleShape3D.new()
var _collider := CollisionShape3D.new()
var _camera := Camera3D.new()
var _dummy := Dummy.new()
var _view_model := ViewModel.new()
var _effects := Effects.new()
var _sounds := BodySounds.new()
var _spawn: Transform3D

var _want_slot := -1
var _crouch_was_held := false
var _slide_left := 0.0
var _slide_wait := 0.0
var _slide_dir := Vector3.ZERO
var _air_time := 0.0
var _ground_y := 0.0  # 最後に立っていた床の高さ
var _land_slow := 0.0
var _fire_block := 0.0
var _vault_t := 0.0
var _vault_from := Vector3.ZERO
var _vault_to := Vector3.ZERO
var _vault_top := 0.0
var _vault_time := 0.4
var _vault_shift := Vector3.ZERO  # 窓の桟などをよけて、横へずれる分
var _phase := 0.0
var picking := false        # キルストリークを選ぶサークル(streak_wheel.gd)を開いている
var _hush := false          # サークルを閉じた後、射撃と狙うキーから指が離れるまで
var _sprint_latch := false  # トグル式のとき、走り続けているか
var _sprint_grace := 0.0    # 走れない向きになっても、これだけは待つ(左右の切り返しで止まらない)
var _lean_latch := 0.0  # トグル式のとき、傾いたままの向き

# 描画用に、直前と現在の物理フレームの値を持つ
var _prev_pos := Vector3.ZERO
var _prev_eye := 1.65
var _prev_lean := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = WORLD_MASK
	floor_snap_length = 0.15
	_shape.radius = RADIUS
	_collider.shape = _shape
	add_child(_collider)
	_set_height(STAND_HEIGHT)
	_probe.radius = RADIUS - 0.02
	_probe.height = CROUCH_HEIGHT - 0.04

	_dummy.top_level = true
	_dummy.body = Dummy.Body.PERSON
	add_child(_dummy)
	_camera.top_level = true
	_camera.near = 0.03
	_camera.current = local_input
	add_child(_camera)
	_camera.add_child(_view_model)
	_view_model.visible = local_input
	add_child(_effects)
	add_child(weapon)
	weapon.setup(weapon_data, sidearm_data)
	weapon.fired.connect(_view_model.on_fired)
	weapon.fired.connect(_on_fired)
	weapon.reload_step.connect(func(sound: String) -> void: Sfx.own(sound, -5.0))

	weapon.switched.connect(func(_slot: int) -> void: Sfx.own("draw", -8.0))

	_spawn = global_transform
	respawn()


## 装備を選ぶ。now なら、いる場所のまま持ち替える。そうでなければ、次に位置へ戻ったときに替わる
func choose(primary: int, sidearm: int, now := false) -> void:
	weapon_data = Loadout.PRIMARY[primary]
	sidearm_data = Loadout.SIDEARM[Loadout.sidearm_for(primary, sidearm)]
	if not now or dead:
		return
	_refit()


## いま持つ主武器
func main_gun() -> Weapon.WeaponData:
	return lent if lent else weapon_data


## 主武器を、しばらくこの銃に替える。null なら選んだ銃に戻す
func lend(gun: Weapon.WeaponData) -> void:
	if lent == gun:
		return
	lent = gun
	if dead:
		return
	if gun:
		weapon.forget(gun)
	_refit()
	if gun:
		weapon.select(0)


func _refit() -> void:
	weapon.refit(main_gun(), sidearm_data)
	if not main_gun().shield:
		guard = -1.0
	elif guard < 0.0 and mech == null:
		guard = 0.0  # 下げた所から構える


func spawn_at(at: Transform3D) -> void:
	_spawn = at
	respawn()


## 観戦に回る。体は出さず、誰かの肩越しに見るだけ
func sit_out() -> void:
	dead = true
	frozen = true
	health = 0.0


## 相手に送る、いまの体の状態
func snapshot() -> Snapshot:
	var out := Snapshot.new()
	# 実時刻ではなく物理の時刻。fpsが低くても等間隔になり、相手の画面でがたつかない
	out.time = Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
	out.position = global_position
	out.velocity = velocity if state != State.VAULT else (_vault_to - _vault_from) / _vault_time
	out.yaw = yaw
	out.pitch = pitch + deg_to_rad(weapon.recoil.y)
	out.eye_height = eye_height
	out.lean = lean
	out.phase = _phase
	out.state = state
	out.kind = weapon.data.model
	out.guard = guard
	out.swing = swing_progress()
	out.knock = pose_knock()
	out.life = life
	return out


func respawn() -> void:
	global_position = _spawn.origin
	_ground_y = _spawn.origin.y
	lent = null
	weapon.setup(weapon_data, sidearm_data)
	guard = 1.0 if weapon_data.shield and mech == null else -1.0
	grenades = grenade.per_round
	_throw = 0.0
	_swing = 0.0
	_knock_left = 0.0
	_bolt = 0.0
	health = Rules.max_health(Net.side())
	dead = false
	_fall = 0.0
	yaw = _spawn.basis.get_euler().y
	rotation = Vector3.ZERO
	pitch = 0.0
	velocity = Vector3.ZERO
	state = State.GROUND
	crouched = false
	sprinting = false
	lean = 0.0
	ads = 0.0
	eye_height = config.stand_eye
	_slide_left = 0.0
	_slide_wait = 0.0
	_air_time = 0.0
	_land_slow = 0.0
	_fire_block = 0.0
	_crouch_was_held = false
	_lean_latch = 0.0
	_sprint_latch = false
	_set_height(STAND_HEIGHT)
	_store_previous()


func _on_fired(shot: Dictionary) -> void:
	for each: Dictionary in shot.traces:
		_effects.show_shot(each, _view_model.muzzle(), weapon.data.burns)
	Sfx.own(GunModels.sound(weapon.data.model, shot.traces.size()), -4.0)
	_bolt = weapon.data.bolt_time * 0.47 if weapon.data.bolt_action else 0.0
	if shot.has("target") and shot.part == "shield":
		Sfx.own("clang", -3.0)
	elif shot.has("target"):
		Sfx.own("head" if shot.part == "head" else "hit", -1.0)
		shot.target.flash_part(shot.part)
	if shot.walls > 0:
		Sfx.at("pierce", shot.marks[0][0] + shot.marks[0][1] * 0.05, 25.0, -3.0)
	elif not shot.has("target") and not shot.marks.is_empty():
		Sfx.at("impact", shot.marks[-1][0] + shot.marks[-1][1] * 0.05, 14.0, -8.0)


func clear_marks() -> void:
	_effects.clear()


## 相手の弾が当たった。倒れたかどうかは、撃った側の判定に従う
## burning: 燃えている分。撃たれた方向は出さない
func hurt(damage: float, killed: bool, from: Vector3, burning := false) -> void:
	lost = 0.0
	if dead:
		return
	if damage <= 0.0 and not killed:  # 盾で止めた
		Sfx.own("clang", -1.0)
		return
	var before := health
	health = 0.0 if killed else maxf(1.0, health - damage)
	lost = minf(damage, before - health)
	if burning:
		Sfx.own("burn", -6.0)
	else:
		was_hurt.emit(damage, from)
		Sfx.own("hit", -3.0)
	if killed:
		dead = true
		frozen = true
		Sfx.own("land", -4.0)


func can_fire() -> bool:
	return mech == null and not frozen and state != State.VAULT and _fire_block <= 0.0 and not weapon.reloading() and not weapon.switching() and not weapon.changing() \
			and _throw <= 0.0 and _swing <= 0.0 and _knock_left <= 0.0


## 弾の種類を入れ替えてよいか。ラウンド開始前に止まっている間も選べる
func can_change_ammo() -> bool:
	return mech == null and not dead and state != State.VAULT and _throw <= 0.0 and _swing <= 0.0 and _knock_left <= 0.0


## 空の銃で撃とうとしたとき、リロードを始めてよいか。can_fire と違い、走った直後の撃てない間でもよい
func can_reload_empty() -> bool:
	return mech == null and not frozen and state != State.VAULT and not weapon.data.shield \
			and _throw <= 0.0 and _swing <= 0.0 and _knock_left <= 0.0


## 0..1。投げていなければ -1
func throw_progress() -> float:
	return 1.0 - _throw / THROW_TIME if _throw > 0.0 else -1.0


## 0..1。殴っていなければ -1
func swing_progress() -> float:
	return 1.0 - _swing / melee.swing_time if _swing > 0.0 else -1.0


## 自分の盾がのけぞっている度合い 0..1
func pose_knock() -> float:
	return Melee.knock(_knock_left, _knock_time)


## 盾を殴られた(seconds を渡すと、その長さ)。しばらく横へ弾かれ、守れず、撃てない。
## 殴り、投げ、リロード、スライディングの途中でも、やめさせる
func knock_shield(seconds := melee.shield_stagger) -> void:
	if guard < 0.0 or dead or seconds <= _knock_left:
		return
	_knock_time = seconds + (0.08 if _knock_left > 0.0 else 0.0)  # もう開いている盾を、閉じ直さない
	_knock_left = seconds
	_swing = 0.0
	if _throw > 0.0 and throw_progress() < THROW_AT:  # まだ手を離れていないグレネードは戻る
		grenades += 1
	_throw = 0.0
	_slide_left = 0.0
	weapon.reload_left = 0.0


func staggered() -> bool:
	return _knock_left > 0.0


## 押したらすぐ振る。リロードと持ち替えは待たず、リロードは取りやめになる
func _update_melee(delta: float) -> void:
	if cmd.melee and _swing <= 0.0 and _throw <= 0.0 and _knock_left <= 0.0 and state != State.VAULT:
		_swing = melee.swing_time
		weapon.reload_left = 0.0
		Sfx.own("swing", -5.0)
	if _swing <= 0.0:
		return
	var before := melee.swing_time - _swing
	_swing = maxf(0.0, _swing - delta)
	if before < melee.hit_time and melee.swing_time - _swing >= melee.hit_time:
		var eye := eye_position()
		swung.emit(eye, eye + aim_basis() * Vector3.FORWARD * melee.reach)
		var shot := Melee.strike(get_world_3d().direct_space_state, get_tree().get_nodes_in_group("targets"),
				eye_position(), aim_basis() * Vector3.FORWARD, melee)
		if shot.is_empty():
			return
		shot.killed = shot.target.take_hit(shot)
		Sfx.own("clang" if shot.part == Melee.BLOCKED else "cake", -1.0)
		struck.emit(shot)


func parts_in_world() -> Array:
	var body := Transform3D(Basis(Vector3.UP, yaw), global_position)
	return _make_pose(eye_height, lean).segments().values().map(
			func(s: Array) -> Vector3: return body * ((s[0] + s[1]) * 0.5))


func shield_plate() -> Array:
	if guard < 0.0:
		return []
	var body := Transform3D(Basis(Vector3.UP, yaw), global_position)
	return [body * _make_pose(eye_height, lean).shield(guard), BodyPose.SHIELD]


func _update_throw(delta: float) -> void:
	if cmd.grenade and grenades > 0 and _throw <= 0.0 and _swing <= 0.0 and _knock_left <= 0.0 and state != State.VAULT:
		_throw = THROW_TIME
		grenades -= 1
		weapon.reload_left = 0.0
		Sfx.own("pin", -6.0)
	if _throw <= 0.0:
		return
	var before := throw_progress()
	_throw = maxf(0.0, _throw - delta)
	if before < THROW_AT and (_throw <= 0.0 or throw_progress() >= THROW_AT):
		var eye := eye_position()
		var look := aim_basis()
		var from := eye + look * Vector3(-0.1, -0.02, -0.3)
		var hit := _ray(eye, from)
		if not hit.is_empty():  # 壁に密着しているとき、向こう側へ抜けない
			from = eye + (hit.position - eye) * 0.5
		var dir := look * Basis(Vector3.RIGHT, deg_to_rad(grenade.throw_lift_deg)) * Vector3.FORWARD
		threw.emit(from, dir * grenade.throw_speed + velocity * 0.5)
		Sfx.own("throw", -6.0)


## 弾の飛ぶ向き。反動込みの、画面の中心
func aim_basis() -> Basis:
	return Basis(Vector3.UP, yaw - deg_to_rad(weapon.recoil.x)) \
			* Basis(Vector3.RIGHT, clampf(pitch + deg_to_rad(weapon.recoil.y), -1.55, 1.55))


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func eye_position() -> Vector3:
	return global_position + Basis(Vector3.UP, yaw) * _make_pose(eye_height, lean).head()


# ---- 入力 ----

func _unhandled_input(event: InputEvent) -> void:
	if not local_input or not Settings.mouse_held():
		return
	if event.is_action("streak") and not event.is_echo():
		streak_key.emit(event.is_pressed())
	if picking:
		if event is InputEventMouseMotion:
			pick_moved.emit(event.screen_relative)
		elif event.is_action_pressed("fire") or event.is_action_pressed("ads"):
			pick_clicked.emit(event.is_action_pressed("fire"))
		return
	if event is InputEventMouseMotion:
		# 物理フレームを待たずに視点へ反映する
		var scale := Settings.DEG_PER_COUNT * Settings.sensitivity
		scale /= lerpf(1.0, weapon.data.ads_zoom, ads)
		var turn := weapon.absorb(Vector2(event.screen_relative.x, -event.screen_relative.y) * scale)
		yaw = wrapf(yaw - deg_to_rad(turn.x), -PI, PI)
		pitch = clampf(pitch + deg_to_rad(turn.y), -1.5, 1.5)
	elif event.is_action_pressed("weapon_1"):
		_want_slot = 0
	elif event.is_action_pressed("weapon_2"):
		_want_slot = 1
	elif event.is_action_pressed("weapon_swap"):
		_want_slot = 1 - weapon.slot
	elif event.is_action_pressed("use"):
		used.emit()
	elif event.is_action_pressed("ping"):
		ping_pressed.emit()
	elif event.is_action_pressed("third_person") and can_third_person:
		third_person = not third_person
	elif event.is_action_pressed("respawn"):
		respawn_pressed.emit()
	if dead and event.is_action_pressed("fire"):
		watch_next.emit()


func _read_input() -> void:
	if not Settings.mouse_held():
		cmd = Command.new()
		_want_slot = -1
		_sprint_latch = false
		return
	cmd.move = Input.get_vector("left", "right", "back", "forward")
	cmd.jump = Input.is_action_just_pressed("jump")
	cmd.jump_held = Input.is_action_pressed("jump")
	cmd.crouch = Input.is_action_pressed("crouch")
	cmd.ads = Input.is_action_pressed("ads")
	cmd.fire = Input.is_action_pressed("fire")
	cmd.fire_pressed = Input.is_action_just_pressed("fire")
	if picking:
		_hush = true
	elif not cmd.fire and not cmd.ads:
		_hush = false
	if _hush:  # サークルを閉じたクリックで撃たないよう、指を離すまで待つ
		cmd.ads = false
		cmd.fire = false
		cmd.fire_pressed = false
	cmd.reload = Input.is_action_just_pressed("reload")
	cmd.ammo = Input.is_action_just_pressed("ammo")
	cmd.grenade = Input.is_action_just_pressed("grenade")
	cmd.melee = Input.is_action_just_pressed("melee")
	cmd.sprint = _sprint_command(Input.is_action_just_pressed("sprint"), Input.is_action_pressed("sprint"), get_physics_process_delta_time())
	cmd.slot = _want_slot
	_want_slot = -1
	cmd.lean = _lean_command(Input.is_action_just_pressed("lean_left"),
			Input.is_action_just_pressed("lean_right"), Input.get_axis("lean_left", "lean_right"))


## 走れる向きか。ふつうは前だけ。走りながら撃てる銃では、横と斜め前も
func _can_run() -> bool:
	return cmd.move.y > 0.5 or weapon.data.run_gun and cmd.move.y > -0.1 and cmd.move.length() > 0.5


## 長押し式なら押している間。トグル式なら、もう1回押すか、止まるか、狙う・しゃがむ・撃つまで
func _sprint_command(pressed: bool, held: bool, delta: float) -> bool:
	if not Settings.sprint_toggle:
		_sprint_latch = false
		return held
	if pressed:
		_sprint_latch = not _sprint_latch
		_sprint_grace = 0.3  # 走るキーを、移動キーより少し先に押してもよい
	if cmd.ads or cmd.crouch or cmd.fire and not weapon.data.run_gun:
		_sprint_latch = false
	elif _can_run():
		_sprint_grace = maxf(_sprint_grace, 0.15)
	else:
		_sprint_grace -= delta
		if _sprint_grace <= 0.0:
			_sprint_latch = false
	return _sprint_latch


## 長押し式なら押している向き。トグル式なら、同じキーで戻り、逆のキーで反対へ移る
func _lean_command(left: bool, right: bool, held: float) -> float:
	if not Settings.lean_toggle:
		_lean_latch = 0.0
		return held
	if sprinting or state != State.GROUND:
		_lean_latch = 0.0  # ダッシュ、ジャンプ、スライディング、乗り越えで解除
	elif left or right:
		var side := -1.0 if left else 1.0
		_lean_latch = 0.0 if _lean_latch == side else side
	return _lean_latch


# ---- 物理 ----

func _physics_process(delta: float) -> void:
	if local_input:
		_read_input()
	if frozen:
		var before := cmd
		cmd = Command.new()
		cmd.slot = -1 if dead else before.slot
		cmd.ammo = before.ammo and not dead
	if mech:
		order = cmd
		cmd = Mech.limit(cmd, mech.boarding > 0.0)
	_store_previous()
	_slide_wait = maxf(0.0, _slide_wait - delta)
	_land_slow = maxf(0.0, _land_slow - delta)
	_fire_block = maxf(0.0, _fire_block - delta)

	var crouch_pressed := cmd.crouch and not _crouch_was_held
	_crouch_was_held = cmd.crouch

	if state == State.VAULT:
		_update_vault(delta)
	else:
		_update_move(delta, crouch_pressed)

	var target_eye := config.stand_eye
	if state == State.SLIDE:
		target_eye = config.slide_eye
	elif crouched or state == State.VAULT:
		target_eye = config.crouch_eye
	var eye_rate := (config.stand_eye - config.crouch_eye) / config.stance_time
	if mech:  # 着地したメカに乗り込む
		target_eye = mech.data.eye if mech.progress() > Mech.LAND_AT else target_eye
		eye_rate = 0.9
	eye_height = move_toward(eye_height, target_eye, eye_rate * delta)

	var want_ads := cmd.ads and not sprinting and state != State.VAULT and state != State.SLIDE \
			and not weapon.reloading() and not weapon.switching() and not weapon.changing() and _throw <= 0.0 and _swing <= 0.0 and not weapon.data.shield
	ads_refused = weapon.data.still_ads and cmd.ads and mech == null and _too_fast_to_aim()
	if ads_refused:
		ads = move_toward(ads, 0.0, delta / 0.1)
	else:
		ads = move_toward(ads, 1.0 if want_ads else 0.0, delta / weapon.data.ads_time)
	_update_lean(delta)
	_update_throw(delta)
	_update_melee(delta)
	_knock_left = maxf(0.0, _knock_left - delta)
	weapon.tick(delta, self)
	if guard >= 0.0:
		guard = move_toward(guard, 1.0 if weapon.data.shield and _swing <= 0.0 else 0.0, delta / 0.25)  # 殴る間は頭が出る
	if _bolt > 0.0:
		_bolt -= delta
		if _bolt <= 0.0:
			Sfx.own("bolt", -7.0)
	for sound: Array in _sounds.update(delta, velocity, state, eye_height):
		if mech == null or sound[0] != "step":
			Sfx.own(sound[0], BodySounds.own_db(sound[1]))
	if mech and mech.stepped(_phase, horizontal_speed() * 0.07 if state == State.GROUND else 0.0):
		Sfx.own("mech_step", -9.0)
	_phase = wrapf(_phase + horizontal_speed() * delta * 3.2, 0.0, TAU)
	if mech:
		cmd = order


## 止まっていないと狙えない銃で、狙えない動きをしているか。しゃがんで歩くのだけは、遅くなる代わりに許す
func _too_fast_to_aim() -> bool:
	return _moving() and not (crouched and state == State.GROUND and horizontal_speed() < config.crouch_speed + 0.3)


## 自分から動いているか。動く床に乗っているだけや、壁に向かって歩いて進まないときは false
func _moving() -> bool:
	if state == State.AIR:  # 動く床から一瞬浮いただけなら、数えない
		return _air_time > 0.1 or velocity.y > 0.5
	return state != State.GROUND or horizontal_speed() > (0.05 if cmd.move.length() > 0.01 else 0.3)


func _update_move(delta: float, crouch_pressed: bool) -> void:
	var wish := Basis(Vector3.UP, yaw) * Vector3(cmd.move.x, 0, -cmd.move.y)
	wish = wish.limit_length(1.0)

	if mech == null and (cmd.jump or (cmd.jump_held and state == State.AIR)) and _try_vault(wish):
		return

	var on_floor := is_on_floor()
	if on_floor:
		if state == State.AIR:
			if _air_time > 0.15:
				_land_slow = config.landing_slow_time
			state = State.GROUND
		_air_time = 0.0
		_ground_y = global_position.y
	else:
		_air_time += delta
		if state == State.SLIDE:
			_end_slide()
		state = State.AIR

	if on_floor and state == State.GROUND and crouch_pressed and sprinting \
			and _slide_wait <= 0.0 and horizontal_speed() >= config.slide_min_speed:
		state = State.SLIDE
		_slide_left = config.slide_time
		_slide_dir = Vector3(velocity.x, 0, velocity.z).normalized()
		_fire_block = config.slide_to_fire

	_update_stance()

	sprinting = state == State.GROUND and cmd.sprint and not cmd.ads and (not cmd.fire or weapon.data.run_gun) and not crouched \
			and _can_run() and _land_slow <= 0.0
	if sprinting and not weapon.data.run_gun:
		_fire_block = maxf(_fire_block, config.sprint_to_fire + weapon.data.sprint_delay)

	var flat := Vector3(velocity.x, 0, velocity.z)
	match state:
		State.SLIDE:
			_slide_left -= delta
			var t := 1.0 - maxf(0.0, _slide_left) / config.slide_time
			flat = _slide_dir * lerpf(config.slide_start_speed, config.slide_end_speed, t)
			if _slide_left <= 0.0 or (get_real_velocity().length() < 1.0 and t > 0.1):
				_end_slide()
		State.GROUND:
			flat = _ground_velocity(flat, wish, delta)
		State.AIR:
			# わずかに寄せられるだけ。踏み切った速さは超えない
			var limit := maxf(flat.length(), config.air_nudge_speed)
			var rate := config.air_nudge_accel if flat.length() < config.air_nudge_speed else config.air_accel
			flat = (flat + wish * rate * delta).limit_length(limit)

	var vertical := velocity.y - config.gravity * delta
	if on_floor:
		vertical = 0.0
		if cmd.jump and _land_slow <= 0.0 and not _blocked_standing():
			if state == State.SLIDE:
				_end_slide()
			flat = flat.limit_length(config.sprint_speed)
			vertical = sqrt(2.0 * config.gravity * config.jump_height * (mech.data.jump_scale if mech else 1.0))
			state = State.AIR
			sprinting = false
	velocity = Vector3(flat.x, vertical, flat.z)
	move_and_slide()


func _ground_velocity(flat: Vector3, wish: Vector3, delta: float) -> Vector3:
	var top := config.walk_speed
	if sprinting:
		top = config.sprint_speed
	if crouched:
		top = minf(top, config.crouch_speed)
	if cmd.ads and not weapon.data.still_ads:  # 止まらないと狙えない銃は、歩く間は狙っていない
		top = minf(top, config.ads_speed)
	if crouched and weapon.data.still_ads and cmd.ads:
		top *= weapon.data.crouch_ads_move
	if _land_slow > 0.0:
		top *= config.landing_slow_factor
	if not sprinting and cmd.move.length() > 0.01:
		var way := cmd.move.normalized()
		top *= Vector2(way.x * config.strafe_scale, way.y).length()  # 斜めは中間の速さ
	var time := config.stop_time
	if wish.length() > 0.01:
		time = config.sprint_accel_time if sprinting else config.accel_time
	if mech:
		top *= mech.data.move_scale
	else:
		top *= weapon.data.move_scale if guard < 0.0 else minf(weapon.data.move_scale, 0.92)
	if _knock_left > 0.0:
		top *= melee.stagger_move_scale
	return flat.move_toward(wish * top, maxf(top, flat.length()) / time * delta)


func _end_slide() -> void:
	_slide_left = 0.0
	_slide_wait = config.slide_cooldown
	state = State.GROUND


func _update_stance() -> void:
	var low := cmd.crouch or state == State.SLIDE
	if low:
		crouched = true
	elif crouched and not _blocked_standing():
		crouched = false
	_set_height(CROUCH_HEIGHT if crouched else mech.data.height if mech else STAND_HEIGHT)


func _set_height(height: float) -> void:
	if not is_equal_approx(_shape.height, height):
		_shape.height = height
	_collider.position.y = height * 0.5


func _blocked_standing() -> bool:
	if _shape.height >= STAND_HEIGHT:
		return false
	var tall := CapsuleShape3D.new()
	tall.radius = RADIUS - 0.02
	tall.height = STAND_HEIGHT - 0.04
	return _overlaps(tall, global_position + Vector3.UP * (STAND_HEIGHT * 0.5 + 0.02))


func _overlaps(shape: Shape3D, at: Vector3, mask := WORLD_MASK) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, at)
	query.collision_mask = mask
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _ray(from: Vector3, to: Vector3, mask := WORLD_MASK) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, to, mask))


# ---- リーン ----

func _update_lean(delta: float) -> void:
	var target := cmd.lean
	if sprinting or state != State.GROUND:
		target = 0.0
	var next := move_toward(lean, target, delta / config.lean_time)
	# 頭が壁にめり込むなら、入る所まで戻す
	var head_shape := SphereShape3D.new()
	head_shape.radius = 0.14
	var to_world := Basis(Vector3.UP, yaw)
	for i in 10:
		if absf(next) < 0.02:
			break
		if not _overlaps(head_shape, global_position + to_world * _make_pose(eye_height, next).head()):
			break
		next *= 0.8
	lean = next


# ---- 乗り越え ----

func _try_vault(wish: Vector3) -> bool:
	if cmd.move.y <= 0.1:
		return false
	var base := global_position
	var forward := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	# 机や手すりのように、下が空いている物もある。低い所から順に探す
	for height: float in [config.vault_min_height - 0.05, 0.58, 0.72, 0.85, 0.97, 1.1, config.vault_max_height - 0.05]:
		var from := base + Vector3.UP * height
		var hit := _ray(from, from + forward * (RADIUS + config.vault_reach), SOLID_MASK)
		if hit.is_empty() or absf(hit.normal.y) > 0.1:
			continue
		var face: Vector3 = -hit.normal
		if forward.dot(face) < 0.6:
			continue
		var wall: float = (hit.position - base).dot(face)
		# 斜めに越えられない場所(遮蔽の端など)では、まっすぐ越える。窓の桟などに当たるなら、横へ少しずれる
		if Settings.vault_along_movement and _start_vault(_vault_heading(wish, face), face, wall):
			return true
		for shift: float in [0.0, 0.12, -0.12, 0.24, -0.24, 0.36, -0.36]:
			if _start_vault(face, face, wall, face.cross(Vector3.UP) * shift):
				return true
	return false


## 進行方向。壁に対して浅すぎる角度は、上限の角度まで起こす
func _vault_heading(wish: Vector3, face: Vector3) -> Vector3:
	var heading := wish.normalized()
	var most := deg_to_rad(config.vault_max_angle_deg)
	var angle := face.signed_angle_to(heading, Vector3.UP)
	return face.rotated(Vector3.UP, clampf(angle, -most, most))


func _start_vault(dir: Vector3, face: Vector3, wall: float, shift := Vector3.ZERO) -> bool:
	var base := global_position + shift
	var slant := 1.0 / dir.dot(face)  # 斜めだと、同じ厚みでも越える距離が伸びる
	var over := base + dir * (wall + 0.05) * slant
	var top := _ray(over + Vector3.UP * (config.vault_max_height + 0.1), over, SOLID_MASK)
	if top.is_empty() or top.normal.y < 0.9:
		return false
	var height: float = top.position.y - base.y
	if height < config.vault_min_height or top.position.y - _ground_y > config.vault_max_height:
		return false

	var lift := Vector3.UP * (CROUCH_HEIGHT * 0.5 + 0.03)
	if shift != Vector3.ZERO and _overlaps(_probe, base + lift, SOLID_MASK):
		return false
	var landing := Vector3.INF
	var travel := (wall + 0.05) * slant
	while travel <= (wall + config.vault_max_thickness + RADIUS) * slant:
		var spot := base + dir * travel
		# 途中に高い壁があれば通さない
		if _overlaps(_probe, spot + Vector3.UP * height + lift, SOLID_MASK):
			return false
		if not _overlaps(_probe, spot + lift, SOLID_MASK):
			landing = spot
			break
		travel += 0.05
	if landing == Vector3.INF:
		landing = base + dir * (wall + RADIUS + 0.05) * slant + Vector3.UP * height  # 厚い物には上に乗る

	if state == State.SLIDE:
		_end_slide()
	state = State.VAULT
	sprinting = false
	crouched = true
	_set_height(CROUCH_HEIGHT)
	_vault_t = 0.0
	# 距離が長くても、ダッシュより速くは進まない
	_vault_time = maxf(config.vault_time, base.distance_to(landing) / config.sprint_speed)
	_vault_shift = shift
	_vault_from = base - shift
	_vault_to = landing
	_vault_top = base.y + height + 0.03
	velocity = Vector3.ZERO
	var middle := Vector3.UP * (height + 0.5)  # 途中に割れていない窓があれば、体で割る
	crashed.emit(base + middle, landing * Vector3(1, 0, 1) + Vector3.UP * base.y + middle + dir * RADIUS)
	return true


func _update_vault(delta: float) -> void:
	_vault_t = minf(1.0, _vault_t + delta / _vault_time)
	var across := smoothstep(0.15, 1.0, _vault_t)
	var at := _vault_from.lerp(_vault_to - _vault_shift, across) + _vault_shift * smoothstep(0.0, 0.3, _vault_t)
	if _vault_t < 0.4:
		at.y = lerpf(_vault_from.y, _vault_top, smoothstep(0.0, 0.4, _vault_t))
	else:
		at.y = lerpf(_vault_top, _vault_to.y, smoothstep(0.65, 1.0, _vault_t))
	global_position = at
	if _vault_t >= 1.0:
		var dir := (_vault_to - _vault_from) * Vector3(1, 0, 1)
		velocity = dir.normalized() * config.vault_exit_speed
		_air_time = 0.0
		_fire_block = config.sprint_to_fire
		state = State.GROUND


# ---- 描画 ----

func _store_previous() -> void:
	_prev_pos = global_position
	_prev_eye = eye_height
	_prev_lean = lean


func _make_pose(eye: float, lean_amount: float) -> BodyPose:
	var pose: BodyPose = _dummy.pose
	pose.set_stance(eye, config)
	pose.lean = lean_amount
	pose.pitch = pitch
	pose.knock = pose_knock()
	return pose


## 自分の盾。相手から見た板と同じ場所に、透けた板と縁だけを出す
func _show_own_shield(at: Transform3D) -> void:
	var show := guard >= 0.0 and not third_person and not dead
	if _own_shield == null:
		if not show:
			return
		_own_shield = Node3D.new()
		_own_shield.top_level = true
		add_child(_own_shield)
		var size := BodyPose.SHIELD
		_shield_part(Vector3.ZERO, Vector3(size.x, size.y, 0.004), Color(0.6, 0.8, 1.0, 0.1))
		for side: int in [-1, 1]:
			_shield_part(Vector3(size.x * 0.5 * side, 0, 0), Vector3(0.022, size.y, 0.03), Color(0.22, 0.24, 0.3, 0.9))
			_shield_part(Vector3(0, size.y * 0.5 * side, 0), Vector3(size.x, 0.022, 0.03), Color(0.22, 0.24, 0.3, 0.9))
			_shield_part(Vector3(0, size.y * 0.47 * side, 0), Vector3(size.x * 0.9, 0.006, 0.02), Color(1.0, 0.45, 0.6, 0.9))
	_own_shield.visible = show
	_own_shield.global_transform = at


func _shield_part(at: Vector3, size: Vector3, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.use_z_clip_scale = true
	material.z_clip_scale = 0.2
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_own_shield.add_child(part)


func _process(delta: float) -> void:
	weapon.update_recoil(delta)
	var f := Engine.get_physics_interpolation_fraction()
	var at := _prev_pos.lerp(global_position, f)
	var turn := Basis(Vector3.UP, yaw)
	var pose := _make_pose(lerpf(_prev_eye, eye_height, f), lerpf(_prev_lean, lean, f))
	var head := at + turn * pose.head()

	_dummy.visible = (third_person or not local_input) and _fall < 1.0
	if _dummy.visible:
		_dummy.hold(weapon.data.model)
		_dummy.guard = guard if not dead else -1.0
		_dummy.swing = swing_progress()
		pose.phase = _phase
		pose.set_walk(velocity, yaw, state == State.GROUND)
		_dummy.apply_pose()
	if _dummy.visible or mech:
		_dummy.global_transform = Transform3D(turn, at)

	if not local_input:
		return
	var roll := -pose.lean * deg_to_rad(config.lean_camera_roll_deg)
	_fall = move_toward(_fall, 1.0 if dead else 0.0, delta / 0.35)
	if _fall > 0.0:
		var drop := _fall * _fall
		head.y = lerpf(head.y, at.y + 0.3, drop)
		roll += drop * 0.9
	var look := aim_basis() * Basis(Vector3.BACK, roll)
	_view_model.visible = not third_person and not dead and mech == null
	_show_own_shield(Transform3D(turn, at) * pose.shield(maxf(guard, 0.0)))
	_view_model.update(delta, self)
	if third_person:
		var back := head + look * Vector3(0.5, 0.2, 2.6)
		var hit := _ray(head, back)
		head = back if hit.is_empty() else hit.position.lerp(head, 0.1)
	if dead and is_instance_valid(watching):  # 味方の肩越し
		look = Basis(Vector3.UP, watching.rotation.y) * Basis(Vector3.RIGHT, watching.pose.pitch)
		head = watching.global_position + Vector3.UP * watching.pose.eye_height
		var behind := head + look * Vector3(0.45, 0.25, 1.9)
		var wall := _ray(head, behind)
		head = behind if wall.is_empty() else wall.position.lerp(head, 0.1)
	_camera.global_transform = Transform3D(look, head)
	# 設定は16:9での水平視野角。Godotの縦視野角へ直す
	var half := tan(deg_to_rad(Settings.fov) * 0.5) * 9.0 / 16.0
	_camera.fov = rad_to_deg(2.0 * atan(half / lerpf(1.0, weapon.data.ads_zoom, ads)))

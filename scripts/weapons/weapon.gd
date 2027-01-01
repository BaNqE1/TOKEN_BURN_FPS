extends Node
## 銃の状態: 連射、弾数、リロード、拡散、反動。

const WeaponData := preload("res://scripts/weapons/weapon_data.gd")
const Ballistics := preload("res://scripts/weapons/ballistics.gd")
const RELOAD_SOUNDS := {"mag_out": 0.14, "mag_in": 0.54, "bolt": 0.76}  # リロード全体のどこで鳴るか。見た目の動きもこれに合わせる
const CHANGE_TIME := 0.6     # 弾の種類を入れ替える秒数
const CHANGE_SOUNDS := {"mag_out": 0.12, "mag_in": 0.6}
const CLICK_BUFFER := 0.08  # 撃てる直前のクリックを取りこぼさない

signal fired(shot: Dictionary)
signal reload_step(sound: String)
signal switched(slot: int)

var data: WeaponData         # いま持っている銃
var ammo := 30
var slots: Array[WeaponData] = []  # 0=主武器 1=サイドアーム
var slot := 0
var switch_left := 0.0       # 0より大きい間は持ち替え中で撃てない
var reload_left := 0.0
var change_left := 0.0       # 0より大きい間は弾の種類を入れ替え中で撃てない
var other := false           # もう1種類の弾を選んでいるか。次のラウンドや復活でも覚えておく
var recoil := Vector2.ZERO  # 視点に足す角度(度)。x=右, y=上
var rng := RandomNumberGenerator.new()

var _kept := {}              # 外した武器の番号 -> 残弾。選び直しても弾が戻らないように覚えておく
var _ammos: Array[int] = []  # 持っていない間の残弾
var _cooldown := 0.0
var _click := 0.0
var _since_shot := 10.0
var _index := 0
var _heat := 0.0            # 連射で広がった腰だめの拡散
var _kick := Vector2.ZERO   # まだ視点に出ていない跳ね


func setup(primary: WeaponData, sidearm: WeaponData = null) -> void:
	slots = [_loaded(primary)]
	if sidearm:
		slots.append(_loaded(sidearm))
	reset()


## 選んである種類の弾を込めた銃
func _loaded(gun: WeaponData) -> WeaponData:
	return gun.other_ammo if other and gun.other_ammo else gun


func reset() -> void:
	slot = 0
	data = slots[0]
	switch_left = 0.0
	_kept.clear()
	_ammos.clear()
	for each in slots:
		_ammos.append(each.magazine)
	ammo = data.magazine
	reload_left = 0.0
	change_left = 0.0
	recoil = Vector2.ZERO
	_kick = Vector2.ZERO
	_cooldown = 0.0
	_click = 0.0
	_since_shot = 10.0
	_index = 0
	_heat = 0.0


## 装備をその場で入れ替える。手に持っている銃が変われば、構え直す時間がかかる
func refit(primary: WeaponData, sidearm: WeaponData) -> void:
	_ammos[slot] = ammo
	for i in slots.size():
		_kept[slots[i].model] = _ammos[i]
	slots = [_loaded(primary), _loaded(sidearm)]
	_ammos.clear()
	for each in slots:
		_ammos.append(_kept.get(each.model, each.magazine))
	if slots[slot] == data:
		return
	_draw()


## 次に持つとき、弾がいっぱいの状態から始める
func forget(gun: WeaponData) -> void:
	_kept.erase(gun.model)


## 持ち替える。リロードは中断し、残弾は銃ごとに覚えておく
func select(next: int) -> void:
	if next == slot or next < 0 or next >= slots.size():
		return
	_ammos[slot] = ammo
	slot = next
	_draw()


func _draw() -> void:
	data = slots[slot]
	ammo = _ammos[slot]
	reload_left = 0.0
	change_left = 0.0
	switch_left = data.draw_time
	_cooldown = 0.0
	_click = 0.0
	_index = 0
	_heat = 0.0
	switched.emit(slot)


func switching() -> bool:
	return switch_left > 0.0


## 0..1。持ち替え中でなければ -1
func switch_progress() -> float:
	return 1.0 - switch_left / data.draw_time if switching() else -1.0


func reloading() -> bool:
	return reload_left > 0.0


func changing() -> bool:
	return change_left > 0.0


## 0..1。弾の種類を入れ替えていなければ -1
func change_progress() -> float:
	return 1.0 - change_left / CHANGE_TIME if changing() else -1.0


## 弾の種類を選べる銃か。data は選んだ弾の側にもなるので、両方を見る
func has_choice() -> bool:
	return data.ammo_name != ""


func start_change() -> void:
	if has_choice() and not changing() and not reloading() and not switching():
		change_left = CHANGE_TIME


## 入れ替え終わった。残弾はそのまま
func _change(primary: WeaponData) -> void:
	other = not other
	data = _loaded(primary)
	slots[slot] = data
	_index = 0


## 0..1。リロードしていなければ -1
func reload_progress() -> float:
	return 1.0 - reload_left / data.reload_time if reloading() else -1.0


func start_reload() -> void:
	if not reloading() and not switching() and not changing() and ammo < data.magazine:
		reload_left = data.reload_time


## いまの拡散(度)。ADSが完了していれば地上では0(2丁の銃は狭まるだけ)
func spread(player: Node) -> float:
	var hip := data.hip_spread + _heat
	hip += data.hip_spread_moving * clampf(player.horizontal_speed() / 4.0, 0.0, 1.0)
	if player.sprinting:
		hip += data.hip_spread_running
	if player.crouched:
		hip *= data.hip_crouch_scale
	var out: float = hip * lerpf(1.0, data.ads_spread, player.ads)
	if player.state == player.State.AIR:
		out += data.air_spread
	return out


func tick(delta: float, player: Node) -> void:
	switch_left = maxf(0.0, switch_left - delta)
	if player.cmd.slot >= 0:
		select(player.cmd.slot)
	_since_shot += delta
	_heat = move_toward(_heat, 0.0, delta * 6.0) if _since_shot > 0.12 else _heat
	if _since_shot > data.pattern_reset_time:
		_index = 0
	_click = maxf(0.0, _click - delta)
	if player.cmd.fire_pressed:
		_click = CLICK_BUFFER

	if changing() and not player.can_change_ammo():
		change_left = 0.0  # 殴る、投げるなどで取りやめ。種類は変わらない
	elif changing():
		var was := change_progress()
		change_left -= delta
		var now := 1.0 - change_left / CHANGE_TIME
		for sound: String in CHANGE_SOUNDS:
			if was < CHANGE_SOUNDS[sound] and now >= CHANGE_SOUNDS[sound]:
				reload_step.emit(sound)
		if change_left <= 0.0:
			change_left = 0.0
			_change(player.main_gun())
	elif player.cmd.ammo and player.can_change_ammo():
		start_change()

	if reloading():
		var before := 1.0 - reload_left / data.reload_time
		reload_left -= delta
		var after := 1.0 - reload_left / data.reload_time
		for sound: String in RELOAD_SOUNDS:
			if before < RELOAD_SOUNDS[sound] and after >= RELOAD_SOUNDS[sound]:
				reload_step.emit(sound)
		for at: float in data.reload_extra:
			if before < at and after >= at:
				reload_step.emit(data.reload_extra[at])
		if reload_left <= 0.0:
			reload_left = 0.0
			ammo = data.magazine
	elif player.cmd.reload and not player.staggered():
		start_reload()

	# 端数を持ち越すので、物理フレームの刻みに関係なく連射速度は正確になる
	_cooldown = maxf(_cooldown - delta, -delta)
	# 空で撃とうとしたら、リロードする。押した瞬間なら次の1発を待つ間でもよく、押しっぱなしなら待ち終わってから
	if ammo <= 0 and (_click > 0.0 or player.cmd.fire and _cooldown <= 0.0001) and player.can_reload_empty():
		_click = 0.0
		start_reload()
	if not ((player.cmd.fire and data.automatic) or _click > 0.0):
		_cooldown = maxf(_cooldown, 0.0)
		return
	if data.shield or ammo <= 0 or _cooldown > 0.0001 or reloading() or changing() or not player.can_fire():
		return
	_click = 0.0
	_fire(player)
	_cooldown += 60.0 / data.rounds_per_minute


func _fire(player: Node) -> void:
	ammo -= 1
	var aim: Basis = player.aim_basis()
	var cone := deg_to_rad(spread(player))
	var offset := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * tan(cone)
	var traces: Array[Dictionary] = []
	for apart in data.pattern():
		var dir := (aim * Vector3(offset.x + apart.x, offset.y + apart.y, -1)).normalized()
		traces.append(Ballistics.trace(player.get_world_3d().direct_space_state,
				player.get_tree().get_nodes_in_group("targets"), player.eye_position(), dir, data))
	var shot := Ballistics.gather(traces)
	for each: Dictionary in shot.hits:
		each.kind = data.model
		each.stagger = data.shield_stagger
		each.fire = data.burns
		each.noscope = data.scope and player.ads <= 0.9  # 0.9 からスコープの画面になる
		each.killed = each.target.take_hit(each)
	if not shot.hits.is_empty():
		shot.merge(shot.hits[0], true)

	add_recoil(data.crouch_recoil if player.crouched and player.state == player.State.GROUND else 1.0)
	_heat = minf(_heat + data.hip_spread_per_shot, data.hip_spread_shot_max)
	_since_shot = 0.0
	fired.emit(shot)


## 1発分の跳ね。連射が続くほど、読めない揺れが大きくなる
func add_recoil(stance := 1.0) -> void:
	var wild := data.recoil_random * clampf((_index - 1) / 4.0, 0.0, 1.0)
	var kick := data.recoil_pattern[mini(_index, data.recoil_pattern.size() - 1)]
	kick += Vector2(rng.randf_range(-1, 1), rng.randf_range(-0.4, 0.4)) * wild
	_kick += kick * data.recoil() * stance
	_index += 1


## 描画フレームごとに呼ぶ
func update_recoil(delta: float) -> void:
	var step := _kick * minf(1.0, delta / data.kick_time * 2.0)
	_kick -= step
	recoil += step
	if _since_shot > data.recover_delay:
		recoil *= exp(-data.recover_rate * delta)


## マウスで反動を抑えた分は、反動のほうを消す。撃ち終わりに照準が下がりすぎない
func absorb(turn: Vector2) -> Vector2:
	for axis in 2:
		if turn[axis] * recoil[axis] < 0.0:
			var used := minf(absf(turn[axis]), absf(recoil[axis])) * signf(turn[axis])
			recoil[axis] += used
			turn[axis] -= used
	return turn

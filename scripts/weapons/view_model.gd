extends Node3D
## 自分の画面に見える銃。見た目だけで、弾の計算には影響しない。

const GunModels := preload("res://scripts/weapons/gun_models.gd")
const Weapon := preload("res://scripts/weapons/weapon.gd")
const Tail := preload("res://scripts/weapons/grenade_model.gd")
const Melee := preload("res://scripts/weapons/melee.gd")
const CYCLE_TIME := 0.75
const SWAP_AT := 0.4  # 持ち替えのこの時点で、画面外で銃が入れ替わる

var model: GunModels.GunModel
var _models: Array[GunModels.GunModel] = []
var _back := 0.0
var _flash := 0.0
var _low := 0.0
var _bob := 0.0
var _cycle := 0.0  # 狙撃銃のボルトを引く動き。1→0
var _tail := Tail.new()  # 投げる手に持つグレネード
var _cake: Node3D         # 殴る手に持つロールケーキ


func _ready() -> void:
	for kind in GunModels.MODELS.size():
		var each := GunModels.create(kind)
		each.first_person = true
		add_child(each)
		_models.append(each)
	_hold(0)
	_tail.first_person = true
	_tail.visible = false
	add_child(_tail)
	_tail.top_level = true
	_cake = Melee.make_cake(true)
	_cake.top_level = true
	_cake.visible = false
	add_child(_cake)


func _hold(kind: int) -> void:
	model = _models[kind]
	for each in _models:
		each.visible = each == model


func muzzle() -> Vector3:
	return model.to_global(model.muzzle)


func _twin() -> bool:
	return _models.find(model) in GunModels.TWIN


func on_fired(_shot: Dictionary) -> void:
	model.shoot()
	_back = 0.0 if _twin() else 1.0  # 2丁の銃は、撃った側だけが跳ねる
	_flash = 0.03
	_cycle = 1.0


func update(delta: float, player: Node) -> void:
	var swap: float = player.weapon.switch_progress()
	if (swap < 0.0 or swap >= SWAP_AT) and model != _models[player.weapon.data.model]:
		_hold(player.weapon.data.model)
	_back = maxf(0.0, _back - delta / 0.09)
	_flash = maxf(0.0, _flash - delta)
	# スコープをのぞいている間は、発射の光で相手を隠さない
	model.flash.visible = _flash > 0.0 and not model.quiet \
			and not (_models.find(model) in GunModels.LONG and player.ads > 0.5)
	model.visible = not (player.weapon.data.scope and player.ads > 0.9)
	_cycle = maxf(0.0, _cycle - delta / CYCLE_TIME)
	model.left_hand.visible = player.guard < 0.0 or player.weapon.reloading()  # 盾を持つ間、左手は盾の裏
	var reload: float = player.weapon.reload_progress()
	var change: float = player.weapon.change_progress()
	var lowered: bool = (player.sprinting and reload < 0.0 and not player.weapon.data.run_gun) or player.state == player.State.VAULT \
			or player.throw_progress() >= 0.0 or player.swing_progress() >= 0.0
	_low = move_toward(_low, 1.0 if lowered else 0.0, delta / 0.16)
	_bob += delta * player.horizontal_speed() * 1.9
	var ads := smoothstep(0.0, 1.0, player.ads)
	var low := smoothstep(0.0, 1.0, _low)
	var sway: float = minf(player.horizontal_speed() / 6.0, 1.0) * (1.0 - ads) * 0.008
	position = model.hip.lerp(model.aim, ads) + Vector3(0.0, -0.09, 0.04) * low
	position += Vector3(cos(_bob) * sway, -absf(sin(_bob)) * sway, _back * lerpf(0.03, 0.012, ads))
	rotation = Vector3(-0.35 * low, 0.5 * low, 0.25 * low)
	if swap >= 0.0:  # 前の銃を下げ、次の銃を上げる
		var down := swap / SWAP_AT if swap < SWAP_AT else (1.0 - swap) / (1.0 - SWAP_AT)
		down = smoothstep(0.0, 1.0, down)
		position += Vector3(0.02, -0.28, 0.05) * down
		rotation.x -= 0.7 * down
	# 拳銃のスライド。撃つと下がり、弾切れでは下がったまま止まる
	var empty: bool = player.weapon.ammo == 0 and model == _models[player.weapon.data.model] \
			and reload < Weapon.RELOAD_SOUNDS.bolt
	model.slide.position.z = 0.03 if empty else 0.03 * _back
	if player.weapon.data.bolt_action and reload < 0.0:
		var pull := _pulse(1.0 - _cycle, 0.55, 0.35) if _cycle > 0.0 else 0.0
		position += Vector3(-0.02, -0.02, 0.05) * pull
		rotation += Vector3(0.05, 0.05, 0.3) * pull
	model.animate(delta, reload)
	if change >= 0.0 or reload >= 0.0:
		model.show_shell(player.weapon.data.burns != (change >= 0.0))  # 入れ替え中は、これから込める弾の色
	if change >= 0.0:
		_animate_change(change)
	elif not _twin():
		_animate_reload(reload)
	_animate_throw(player.throw_progress())
	_animate_swing(player.swing_progress())


## 左手でしっぽを持ち上げ、前へ投げる
func _animate_throw(p: float) -> void:
	_tail.visible = p >= 0.0 and p < 0.5
	if _tail.visible:
		var at := Vector3(-0.2, -0.32, -0.42).lerp(Vector3(-0.12, -0.02, -0.38), smoothstep(0.0, 0.3, p))
		at += Vector3(0.05, 0.06, -0.4) * smoothstep(0.36, 0.5, p)
		_tail.global_transform = get_parent().global_transform * Transform3D(Basis(Vector3.BACK, 0.3), at)


## 右上から左下へ、ロールケーキを振り抜く
func _animate_swing(p: float) -> void:
	_cake.visible = p >= 0.0
	if p < 0.0:
		return
	_cake.global_transform = get_parent().global_transform * Melee.pose(p, Melee.OWN_PATH)
	position += Vector3(0.05, -0.16, 0.05) * minf(1.0, p * 8.0)  # 振る間、銃は下へよける


## 弾倉を抜く → 新しい弾倉を差し込む → ボルトを引く。音と同じ時刻で動く
func _animate_reload(p: float) -> void:
	model.mag.visible = true
	if p < 0.0:
		model.mag.position = Vector3.ZERO
		model.left_hand.position = Vector3.ZERO
		return
	var out: float = Weapon.RELOAD_SOUNDS.mag_out
	var seat: float = Weapon.RELOAD_SOUNDS.mag_in + 0.03  # 差し込み音の「ガチッ」の瞬間
	var bolt: float = Weapon.RELOAD_SOUNDS.bolt

	# 銃を手前に傾けて弾倉の口を見せ、終わりに構え直す
	var tilt := smoothstep(0.0, out, p) * (1.0 - smoothstep(0.86, 1.0, p))
	position += Vector3(-0.05, 0.1, -0.16) * tilt
	rotation += Vector3(0.3, 0.3, -0.75) * tilt
	# ボルトを引く間は銃を下げ、手で照準をふさがない
	var drop := smoothstep(seat + 0.03, bolt - 0.02, p) * (1.0 - smoothstep(0.86, 1.0, p))
	position += Vector3(0.05, -0.15, -0.02) * drop
	rotation += Vector3(-0.1, -0.1, 0.4) * drop
	# 差し込みとボルトで銃が揺れる
	var knock := _pulse(p, seat, 0.07)
	var tug := _pulse(p, bolt + 0.02, 0.09)
	position += Vector3(0, 0.022 * knock, 0.03 * tug)
	rotation.x += 0.06 * knock - 0.05 * tug

	var drop_to := model.mag_drop
	if p < out:
		model.left_hand.position = model.at_mag * smoothstep(0.0, out, p)
	elif p < seat:
		var gone := smoothstep(out, out + 0.16, p) * (1.0 - smoothstep(seat - 0.2, seat, p))
		model.mag.position = drop_to * gone
		model.left_hand.position = model.at_mag + drop_to * gone
	elif p < bolt:
		model.left_hand.position = model.at_mag.lerp(model.at_bolt, smoothstep(seat + 0.03, bolt, p))
	else:
		var back := Vector3(0, 0, 0.05) * _pulse(p, bolt + 0.02, 0.09)
		model.left_hand.position = (model.at_bolt + back).lerp(Vector3.ZERO, smoothstep(bolt + 0.08, 0.98, p))


## 弾の種類を入れ替える: 銃を傾け、左手が下から別の弾を持ってきて差し込む
func _animate_change(p: float) -> void:
	var tilt := smoothstep(0.0, 0.2, p) * (1.0 - smoothstep(0.75, 1.0, p))
	position += Vector3(-0.03, 0.06, -0.08) * tilt + Vector3(0, 0.02, 0) * _pulse(p, 0.63, 0.1)
	rotation += Vector3(0.2, 0.25, -0.6) * tilt
	var away := smoothstep(0.05, 0.25, p) * (1.0 - smoothstep(0.35, 0.62, p))
	model.mag.position = model.mag_drop * away
	model.left_hand.position = model.at_mag * smoothstep(0.0, 0.2, p) * (1.0 - smoothstep(0.7, 1.0, p)) + model.mag_drop * away


## 時刻 at を中心に、幅 width で 0→1→0
static func _pulse(p: float, at: float, width: float) -> float:
	return maxf(0.0, 1.0 - absf(p - at) / width)

extends "res://scripts/map/burner_props.gd"
## 軌道エレベーターの駅の小物。作り方は props.gd と同じ。

const VIOLET := Color(0.66, 0.56, 0.95)
const SHELL := Color(0.74, 0.77, 0.8)
const SEAT := Color(0.24, 0.42, 0.46)


static func named(kind: String) -> String:
	var key := "orbit/" + kind
	if not _made.has(key):
		var part := kind.split(":")
		var build := new()
		build._rng.seed = hash(kind)
		build.callv("_" + part[0], Array(part.slice(1)).map(func(s: String) -> float: return float(s)))
		_made[key] = build._finish()
	return key


static func make(kind: String) -> Node3D:
	return Base.make(named(kind))


## 真ん中の塔。空へ伸びるケーブルの根元。人の体より太く、撃ち抜けない
func _tether() -> void:
	tube(Vector3(0, 0.15, 0), 1.45, 1.6, 0.3, PLATE, Vector3.ZERO, true, 16)
	tube(Vector3(0, 2.6, 0), 1.05, 1.25, 4.6, SHELL, Vector3.ZERO, true, 16)
	tube(Vector3(0, 5.3, 0), 1.7, 1.05, 0.8, PLATE, Vector3.ZERO, true, 16)
	tube(Vector3(0, 5.85, 0), 1.7, 1.7, 0.3, SHELL, Vector3.ZERO, true, 16)
	tube(Vector3(0, 45, 0), 0.16, 0.16, 80, PALE, Vector3.ZERO, false, 8)
	_lit = true
	for y: float in [0.34, 2.4, 4.85]:
		tube(Vector3(0, y, 0), 1.28, 1.3, 0.05, ICE, Vector3.ZERO, false, 16)
	tube(Vector3(0, 6.02, 0), 1.2, 1.2, 0.04, ICE, Vector3.ZERO, false, 16)
	for i in 3:
		var yaw := i * TAU / 3
		tube(Vector3(cos(yaw) * 0.3, 45, sin(yaw) * 0.3), 0.03, 0.03, 80, ICE, Vector3.ZERO, false, 5)
	_lit = false
	for i in 8:
		var yaw := i * TAU / 8
		box(Vector3(cos(yaw) * 1.14, 2.6, sin(yaw) * 1.14), Vector3(0.2, 4.5, 0.12), PLATE, Vector3(0, -yaw, 0), false)
	rough(Vector3(0, 2.5, 0), Vector3(2.3, 5.0, 1.2))
	rough(Vector3(0, 2.5, 0), Vector3(1.2, 5.0, 2.3))
	rough(Vector3(0, 2.5, 0), Vector3(1.8, 5.0, 1.8))


## ケーブルを昇り降りする客室。見た目だけ
func _climber() -> void:
	tube(Vector3.ZERO, 2.0, 2.0, 1.6, SHELL, Vector3.ZERO, false, 16)
	tube(Vector3(0, 1.3, 0), 0.7, 2.0, 1.0, PLATE, Vector3.ZERO, false, 16)
	tube(Vector3(0, -1.3, 0), 2.0, 0.7, 1.0, PLATE, Vector3.ZERO, false, 16)
	_lit = true
	tube(Vector3(0, 0.2, 0), 2.03, 2.03, 0.5, ICE, Vector3.ZERO, false, 16)
	tube(Vector3(0, -1.85, 0), 0.5, 0.3, 0.2, BULB, Vector3.ZERO, false, 12)
	_lit = false


## 植え込み付きの腰壁。しゃがむと隠れられ、乗り越えられる
func _planter(long: float) -> void:
	box(Vector3(0, 0.52, 0), Vector3(long, 1.04, 0.56), SHELL)
	box(Vector3(0, 0.05, 0), Vector3(long + 0.04, 0.1, 0.6), PLATE)
	box(Vector3(0, 1.045, 0), Vector3(long - 0.14, 0.02, 0.42), SOIL)
	for z: int in [-1, 1]:
		glow(Vector3(0, 0.2, 0.285 * z), Vector3(long - 0.3, 0.03, 0.01), ICE)
	for i in roundi(long * 9):
		var at := Vector3(_rng.randf_range(-0.5, 0.5) * (long - 0.3), 1.07, _rng.randf_range(-0.14, 0.14))
		ball(at, Vector3(0.22, 0.14, 0.2), LEAF.lightened(_rng.randf_range(0.0, 0.15)))
	rough(Vector3(0, 0.55, 0), Vector3(long, 1.1, 0.58))


## 立体映像の地図を映す机。腰の高さ
func _holo_table() -> void:
	box(Vector3(0, 0.45, 0), Vector3(1.5, 0.9, 0.62), PLATE)
	box(Vector3(0, 0.95, 0), Vector3(1.9, 0.12, 0.86), SHELL)
	glow(Vector3(0, 1.015, 0), Vector3(1.66, 0.01, 0.64), ICE.darkened(0.45))
	for i in 9:  # 小さな街の映像
		var tall := _rng.randf_range(0.03, 0.15)
		glow(Vector3(-0.64 + i * 0.16, 1.02 + tall / 2, _rng.randf_range(-0.2, 0.2)), Vector3(0.07, tall, 0.07), ICE if i % 3 else VIOLET)
	rough(Vector3(0, 0.51, 0), Vector3(1.9, 1.02, 0.86))


## 貨物コンテナ。tall=1.15 なら乗り越えられ、2.3 なら全身が隠れる
func _pod(long: float, tall: float) -> void:
	box(Vector3(0, tall / 2, 0), Vector3(long, tall - 0.06, 1.0), SHELL)
	for x: int in [-1, 1]:
		for y: float in [0.06, tall - 0.06]:
			box(Vector3(x * (long / 2 - 0.1), y, 0), Vector3(0.24, 0.12, 1.06), PLATE)
		box(Vector3(x * (long / 2 - 0.02), tall / 2, 0), Vector3(0.07, tall, 1.05), PLATE)
	for z: int in [-1, 1]:
		box(Vector3(0, tall / 2, 0.505 * z), Vector3(long - 0.7, tall * 0.62, 0.02), PALE, Vector3.ZERO, false)
		glow(Vector3(0, tall * 0.82, 0.52 * z), Vector3(long - 0.9, 0.04, 0.01), VIOLET)
		box(Vector3(long / 2 - 0.55, tall * 0.45, 0.518 * z), Vector3(0.16, 0.24, 0.02), MUSTARD, Vector3.ZERO, false)
	rough(Vector3(0, tall / 2, 0), Vector3(long, tall, 1.05))


## 実験用の円筒の水槽。全身が隠れる太さ
func _capsule() -> void:
	tube(Vector3(0, 0.3, 0), 0.5, 0.58, 0.6, PLATE, Vector3.ZERO, true, 14)
	tube(Vector3(0, 1.35, 0), 0.44, 0.44, 1.5, SEAT.lightened(0.18), Vector3.ZERO, true, 14)
	tube(Vector3(0, 2.3, 0), 0.5, 0.5, 0.42, PLATE, Vector3.ZERO, true, 14)
	_lit = true
	for y: float in [0.64, 2.07]:
		tube(Vector3(0, y, 0), 0.47, 0.47, 0.06, ICE, Vector3.ZERO, false, 14)
	for i in 7:
		var yaw := _rng.randf() * TAU
		ball(Vector3(cos(yaw) * 0.43, _rng.randf_range(0.8, 1.9), sin(yaw) * 0.43), Vector3.ONE * 0.06, ICE)
	_lit = false
	rough(Vector3(0, 1.25, 0), Vector3(0.9, 2.5, 0.9))


## 実験台。モニターの代わりに薄い光の板が立つ
func _bench() -> void:
	box(Vector3(0, 0.96, 0), Vector3(2.0, 0.08, 0.7), SHELL)
	for x: float in [-0.9, 0.9]:
		box(Vector3(x, 0.46, 0), Vector3(0.1, 0.92, 0.62), PLATE)
	box(Vector3(0, 0.55, 0), Vector3(1.8, 0.7, 0.06), PALE)
	for x: float in [-0.5, 0.45]:
		glow(Vector3(x, 1.18, -0.1), Vector3(0.5, 0.3, 0.01), ICE.darkened(0.3))
		box(Vector3(x, 1.02, -0.1), Vector3(0.3, 0.04, 0.08), DARK)
	tube(Vector3(0.85, 1.08, 0.12), 0.05, 0.07, 0.16, VIOLET, Vector3.ZERO, false, 8)
	rough(Vector3(0, 0.5, 0), Vector3(2.0, 1.0, 0.7))


## 調光ガラスの操作盤。壁に付ける。正面が +Z
func _panel() -> void:
	box(Vector3(0, 1.25, 0.03), Vector3(0.42, 0.56, 0.06), PLATE, Vector3.ZERO, false)
	glow(Vector3(0, 1.34, 0.065), Vector3(0.32, 0.26, 0.01), ICE)
	glow(Vector3(0, 1.08, 0.065), Vector3(0.14, 0.08, 0.01), BULB)


func _seat() -> void:
	box(Vector3(0, 0.42, 0), Vector3(1.9, 0.1, 0.5), SEAT)
	box(Vector3(0, 0.72, -0.24), Vector3(1.9, 0.5, 0.06), SEAT, Vector3(-0.15, 0, 0))
	for x: float in [-0.75, 0.75]:
		box(Vector3(x, 0.2, 0), Vector3(0.08, 0.4, 0.44), PLATE)
	rough(Vector3(0, 0.24, 0), Vector3(1.9, 0.48, 0.5))


func _tree() -> void:
	tube(Vector3(0, 0.25, 0), 0.62, 0.5, 0.5, SHELL, Vector3.ZERO, true, 12)
	tube(Vector3(0, 0.51, 0), 0.54, 0.54, 0.02, SOIL, Vector3.ZERO, false, 12)
	_limb(Vector3(0, 0.5, 0), Vector3(0.05, 2.3, 0), 0.09, WALNUT)
	for i in 7:
		var yaw := i * 2.4
		ball(Vector3(cos(yaw) * 0.55, 2.5 + 0.18 * (i % 3), sin(yaw) * 0.55), Vector3(1.0, 0.75, 1.0), LEAF.lightened(0.05 * (i % 3)))
	ball(Vector3(0, 3.0, 0), Vector3(1.1, 0.8, 1.1), LIME)
	rough(Vector3(0, 0.3, 0), Vector3(1.1, 0.6, 1.1))


## 塀の外の高層ビル。見えるだけ
func _city() -> void:
	for i in 15:
		var wide := _rng.randf_range(5.0, 8.5)
		var tall := _rng.randf_range(12.0, 34.0)
		var at := Vector3(-56 + i * 8, tall / 2 - 2, _rng.randf_range(-14, 0))
		var color := Color(0.42, 0.5, 0.6).lightened(_rng.randf_range(0.0, 0.25))
		if i % 3 == 1:
			tube(at, wide * 0.3, wide * 0.5, tall, color, Vector3.ZERO, false, 10)
			_lit = true
			tube(at + Vector3.UP * (tall * 0.3), wide * 0.37, wide * 0.38, 0.25, ICE, Vector3.ZERO, false, 10)
			_lit = false
		else:
			box(at, Vector3(wide, tall, wide), color, Vector3.ZERO, false)
			box(at + Vector3(0, tall / 2 + 0.8, 0), Vector3(wide * 0.5, 1.6, wide * 0.5), color.darkened(0.2), Vector3.ZERO, false)
			for k in int(tall / 2.4):
				if _rng.randf() < 0.75:
					glow(at + Vector3(_rng.randf_range(-0.12, 0.12) * wide, tall / 2 - 1.5 - k * 2.2, wide / 2 + 0.02), Vector3(wide * _rng.randf_range(0.3, 0.7), 0.22, 0.02), BULB if k % 3 else ICE)

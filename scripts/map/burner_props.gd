extends "res://scripts/map/park_props.gd"
## トークン焼却場の小物。作り方は props.gd と同じ。光って見える部品は _lit の間に足す。

const COIN := Color(0.86, 0.66, 0.24)
const COIN_DARK := Color(0.55, 0.38, 0.12)
const FIRE := Color(1.0, 0.6, 0.22)
const ICE := Color(0.4, 0.82, 0.95)
const PLATE := Color(0.3, 0.32, 0.36)
const PALE := Color(0.62, 0.64, 0.67)
const CRATE := Vector3(0.9, 1.0, 1.3)  # ベルトの箱


static func named(kind: String) -> String:
	var key := "burner/" + kind
	if not _made.has(key):
		var part := kind.split(":")
		var build := new()
		build._rng.seed = hash(kind)
		build.callv("_" + part[0], Array(part.slice(1)).map(func(s: String) -> float: return float(s)))
		_made[key] = build._finish()
	return key


static func make(kind: String) -> Node3D:
	return Base.make(named(kind))


func glow(at: Vector3, size: Vector3, color: Color) -> void:
	_lit = true
	box(at, size, color, Vector3.ZERO, false)
	_lit = false


## 平らに置いたコイン。表は +Y
func _coin(at: Vector3, r := 0.13, turn := Vector3.ZERO, solid := false) -> void:
	tube(at, r, r, 0.035, COIN, turn, solid, 10)
	tube(at, r * 0.62, r * 0.62, 0.042, COIN_DARK, turn, false, 10)


## 黄色と黒のしま。x の向きに伸びる
func stripes(at: Vector3, long: float, tall: float, deep: float) -> void:
	var count := maxi(2, roundi(long / 0.3))
	for i in count:
		box(at + Vector3((i + 0.5) * long / count - long / 2, 0, 0), Vector3(long / count, tall, deep), MUSTARD if i % 2 == 0 else DARK, Vector3.ZERO, false)


## サーバーの棚。人の背より高い。前も後ろも光る
func _rack() -> void:
	box(Vector3(0, 1.1, 0), Vector3(2.4, 2.2, 0.7), DARK.lightened(0.07))
	for x: float in [-1.18, -0.4, 0.4, 1.18]:
		box(Vector3(x, 1.1, 0), Vector3(0.06, 2.22, 0.74), PLATE)
	for face: int in [-1, 1]:
		for bay in 3:
			for row in 9:
				var at := Vector3((bay - 1) * 0.79, 0.24 + row * 0.22, 0.352 * face)
				box(at, Vector3(0.68, 0.17, 0.012), PLATE.darkened(0.25 + 0.1 * (row % 2)), Vector3.ZERO, false)
				for i in 4:
					if _rng.randf() < 0.7:
						glow(at + Vector3(-0.28 + i * 0.07, 0, 0.01 * face), Vector3(0.035, 0.03, 0.01), ICE if _rng.randf() < 0.8 else FIRE)
	rough(Vector3(0, 1.1, 0), Vector3(2.44, 2.2, 0.74))


## 大きなグラフィックボード。腰の高さの遮蔽。ファンは3つ
func _gpu() -> void:
	box(Vector3(0, 0.62, 0), Vector3(2.3, 1.06, 0.36), PLATE)
	box(Vector3(0, 1.12, 0), Vector3(2.34, 0.07, 0.42), COIN)
	box(Vector3(0, 0.06, 0), Vector3(1.5, 0.12, 0.3), COIN_DARK)
	box(Vector3(1.17, 0.58, 0), Vector3(0.05, 1.1, 0.44), PALE)
	for face: int in [-1, 1]:
		for i in 3:
			var at := Vector3((i - 1) * 0.74, 0.6, 0.185 * face)
			tube(at, 0.34, 0.34, 0.02, DARK, Vector3(PI / 2, 0, 0), false, 18)
			for k in 7:
				var a := k * TAU / 7
				box(at + Vector3(cos(a) * 0.18, sin(a) * 0.18, 0.012 * face), Vector3(0.26, 0.07, 0.012), PLATE.lightened(0.18), Vector3(0, 0, a + 0.35), false)
			_coin(at + Vector3(0, 0, 0.02 * face), 0.1, Vector3(PI / 2, 0, 0))
		glow(Vector3(0, 1.02, 0.186 * face), Vector3(2.1, 0.03, 0.01), ICE)
	rough(Vector3(0, 0.58, 0), Vector3(2.34, 1.16, 0.42))


## 炉の芯と煙突。のぞき窓の奥で火が燃える
func _core() -> void:
	tube(Vector3(0, 0.2, 0), 1.0, 1.1, 0.4, DARK, Vector3.ZERO, true, 16)
	tube(Vector3(0, 3.6, 0), 0.8, 0.8, 7.2, PLATE, Vector3.ZERO, true, 16)
	for y: float in [0.55, 2.3, 5.4, 6.8]:
		tube(Vector3(0, y, 0), 0.87, 0.87, 0.14, PALE, Vector3.ZERO, false, 16)
	for i in 8:
		var a := i * PI / 4 + PI / 8
		var out := Vector3(sin(a), 0, cos(a))
		_lit = true
		box(out * 0.79 + Vector3.UP * 1.4, Vector3(0.34, 1.2, 0.05), FIRE, Vector3(0, a, 0), false)
		box(out * 0.8 + Vector3.UP * 1.15, Vector3(0.2, 0.55, 0.05), Color(1, 0.88, 0.55), Vector3(0, a, 0), false)
		_lit = false
		for bar in 3:
			box(out * 0.83 + Vector3.UP * (1.05 + bar * 0.35), Vector3(0.38, 0.045, 0.05), DARK, Vector3(0, a, 0), false)
	rough(Vector3(0, 3.6, 0), Vector3(1.5, 7.2, 1.5))


## 炉の上の傘。2階から見下ろす射線を切る。上に乗れる
func _hood() -> void:
	var r := 2.9
	tube(Vector3(0, 2.75, 0), r, r, 0.3, PLATE, Vector3(0, PI / 8, 0), true, 8)
	tube(Vector3(0, 2.58, 0), 1.0, r - 0.15, 0.05, DARK, Vector3(0, PI / 8, 0), false, 8)
	var flat := r * cos(PI / 8)
	for i in 8:
		var turn := Basis(Vector3.UP, i * PI / 4)
		var wide := 2.0 * r * sin(PI / 8)
		for k in 6:
			box(turn * Vector3((k - 2.5) * wide / 6, 2.75, flat + 0.01), Vector3(wide / 6, 0.3, 0.02), MUSTARD if k % 2 == 0 else DARK, Vector3(0, i * PI / 4, 0), false)
	var side := 2.0 * r * sin(PI / 8)
	rough(Vector3(0, 2.75, 0), Vector3(flat * 2, 0.3, side))
	rough(Vector3(0, 2.75, 0), Vector3(side, 0.3, flat * 2))
	rough(Vector3(0, 2.75, 0), Vector3(flat * 1.55, 0.3, flat * 1.55))


## ベルトを流れるコインの箱。原点は箱の底の真ん中。当たり判定は burner_belt.gd
func _crate() -> void:
	box(Vector3(0, 0.48, 0), Vector3(0.84, 0.92, 1.24), COIN_DARK.lerp(PLATE, 0.45))
	for x: float in [-0.42, 0.42]:
		for z: float in [-0.62, 0.62]:
			box(Vector3(x, 0.5, z), Vector3(0.07, 1.0, 0.07), DARK)
	for y: float in [0.06, 0.94]:
		box(Vector3(0, y, 0), Vector3(0.9, 0.09, 1.3), DARK)
	for side: int in [-1, 1]:
		_coin(Vector3(0.43 * side, 0.5, 0), 0.3, Vector3(0, 0, PI / 2))
		_coin(Vector3(0, 0.5, 0.625 * side), 0.26, Vector3(PI / 2, 0, 0))
	for i in 14:
		_coin(Vector3(_rng.randf_range(-0.28, 0.28), 0.985, _rng.randf_range(-0.48, 0.48)), 0.12, Vector3(_rng.randf_range(-0.1, 0.1), 0, _rng.randf_range(-0.1, 0.1)))


## 台に積んだコインの山。腰の高さ
func _pallet() -> void:
	box(Vector3(0, 0.08, 0), Vector3(1.4, 0.16, 0.9), WALNUT)
	for ix in 5:
		for iz in 3:
			var tall := 1.0 - 0.07 * (_rng.randi() % 4)
			tube(Vector3(-0.54 + ix * 0.27, 0.16 + tall / 2, -0.28 + iz * 0.28), 0.13, 0.13, tall, COIN if (ix + iz) % 2 == 0 else COIN.darkened(0.18), Vector3.ZERO, true, 10)
			for k in 4:
				tube(Vector3(-0.54 + ix * 0.27, 0.3 + k * 0.2, -0.28 + iz * 0.28), 0.134, 0.134, 0.015, COIN_DARK, Vector3.ZERO, false, 10)
	rough(Vector3(0, 0.58, 0), Vector3(1.4, 1.14, 0.88))


## 冷却塔。人より高い遮蔽
func _cooler() -> void:
	box(Vector3(0, 1.45, 0), Vector3(1.6, 2.9, 1.6), PALE.darkened(0.15))
	box(Vector3(0, 0.15, 0), Vector3(1.72, 0.3, 1.72), DARK)
	box(Vector3(0, 2.85, 0), Vector3(1.72, 0.14, 1.72), DARK)
	for side in 4:
		var turn := Vector3(0, side * PI / 2, 0)
		var flat := Basis.from_euler(turn)
		for i in 9:
			box(flat * Vector3(0, 0.55 + i * 0.22, 0.81), Vector3(1.3, 0.07, 0.05), PLATE, turn, false)
		_lit = true
		box(flat * Vector3(0, 2.62, 0.81), Vector3(1.3, 0.05, 0.02), ICE, turn, false)
		_lit = false
	rough(Vector3(0, 1.45, 0), Vector3(1.72, 2.92, 1.72))


func _drum() -> void:
	tube(Vector3(0, 0.5, 0), 0.34, 0.34, 1.0, AQUA, Vector3.ZERO, true, 14)
	for y: float in [0.03, 0.35, 0.67, 0.99]:
		tube(Vector3(0, y, 0), 0.36, 0.36, 0.05, DARK, Vector3.ZERO, false, 14)
	rough(Vector3(0, 0.51, 0), Vector3(0.62, 1.02, 0.62))


## フォークリフト。前が +Z
func _forklift() -> void:
	box(Vector3(0, 0.55, -0.25), Vector3(1.1, 0.7, 1.5), MUSTARD)
	box(Vector3(0, 0.75, -0.85), Vector3(1.04, 0.75, 0.4), DARK)
	box(Vector3(0, 1.0, -0.35), Vector3(0.5, 0.2, 0.5), DARK)
	box(Vector3(0, 1.3, -0.62), Vector3(0.5, 0.55, 0.1), DARK, Vector3(-0.15, 0, 0))
	for x: float in [-0.48, 0.48]:
		for z: float in [-0.8, 0.45]:
			tube(Vector3(x * 1.1, 0.27, z), 0.27, 0.27, 0.2, DARK, Vector3(0, 0, PI / 2), true, 14)
			box(Vector3(x, 1.5, z * 0.9), Vector3(0.06, 1.3, 0.06), PLATE)
		box(Vector3(x * 0.6, 1.1, 0.66), Vector3(0.09, 2.1, 0.1), PLATE)
		box(Vector3(x * 0.6, 0.12, 1.15), Vector3(0.13, 0.05, 1.0), PALE)
	box(Vector3(0, 2.15, -0.15), Vector3(1.06, 0.06, 1.35), MUSTARD)
	rough(Vector3(0, 1.08, -0.15), Vector3(1.16, 2.18, 1.75))


## 監視室の操作卓。腰の高さ
func _console() -> void:
	box(Vector3(0, 0.45, 0), Vector3(1.9, 0.9, 0.6), PLATE)
	box(Vector3(0, 0.95, 0.06), Vector3(1.94, 0.08, 0.7), PALE, Vector3(0.14, 0, 0))
	for i in 22:
		glow(Vector3(-0.82 + (i % 11) * 0.164, 0.99 - 0.02 * (i / 11), 0.02 + 0.16 * (i / 11)), Vector3(0.07, 0.03, 0.06), [ICE, FIRE, BULB, PALE][_rng.randi() % 4])
	rough(Vector3(0, 0.5, 0), Vector3(1.94, 1.0, 0.68))


func _fan_ring() -> void:
	for i in 24:
		var a := i * TAU / 24
		box(Vector3(cos(a), sin(a), 0) * 1.14, Vector3(0.09, 0.32, 0.34), MUSTARD if i % 2 == 0 else DARK, Vector3(0, 0, a), true)
	for i in 4:  # 弾の通る、細い格子
		box(Vector3.ZERO, Vector3(2.24, 0.02, 0.02), PALE, Vector3(0, 0, i * PI / 4), false)


## 羽根。人は通れず、弾は羽根の間だけを通る
func _fan_blades() -> void:
	tube(Vector3.ZERO, 0.2, 0.2, 0.22, DARK, Vector3(PI / 2, 0, 0), true, 12)
	for i in 3:
		var a := i * TAU / 3
		box(Vector3(cos(a), sin(a), 0) * 0.62, Vector3(0.88, 0.5, 0.05), PALE.darkened(0.1), Vector3(0, 0, a), true)
		box(Vector3(cos(a), sin(a), 0) * 1.0, Vector3(0.1, 0.5, 0.06), MUSTARD, Vector3(0, 0, a), false)


## 遠くの煙突の列
func _stacks() -> void:
	for i in 9:
		var at := Vector3(-36 + i * 9 + _rng.randf_range(-2, 2), 0, _rng.randf_range(-6, 6))
		var tall := _rng.randf_range(11, 22)
		if i % 3 == 1:
			box(at + Vector3.UP * tall * 0.3, Vector3(8, tall * 0.6, 5), Color(0.16, 0.17, 0.24), Vector3.ZERO, false)
			for k in 12:
				glow(at + Vector3(-3 + (k % 6) * 1.2, 5.5 + (k / 6) * 1.3, 2.52), Vector3(0.5, 0.6, 0.02), FIRE.darkened(0.25))
			continue
		tube(at + Vector3.UP * tall / 2, 0.9, 1.4, tall, Color(0.2, 0.2, 0.27), Vector3.ZERO, false, 10)
		_lit = true
		tube(at + Vector3.UP * (tall - 0.8), 0.96, 0.98, 0.3, Color(0.85, 0.3, 0.2), Vector3.ZERO, false, 10)
		_lit = false

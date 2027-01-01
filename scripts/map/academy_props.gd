extends "res://scripts/map/props.gd"
## 空色学園の小物。作り方は props.gd と同じ。register を呼ぶと、map_base.gd の _prop でも置けるようになる。

const KINDS := ["school_desk", "lectern", "lockers", "snacks", "till", "fridge", "blossom", "soda", "tram", "clock_tower", "clouds", "street_stop", "beam_post"]
const CREAM := Color(0.91, 0.88, 0.8)
const AQUA := Color(0.3, 0.62, 0.7)
const NAVY := Color(0.16, 0.25, 0.38)
const GOLD := Color(0.93, 0.7, 0.3)
const CORAL := Color(0.88, 0.47, 0.4)
const PINK := Color(0.95, 0.72, 0.78)
const TRAM := Vector3(6.0, 2.3, 1.8)


static func register() -> void:
	for kind: String in KINDS:
		if not _made.has(kind):
			var build := new()
			build._rng.seed = hash(kind)
			build.call("_" + kind)
			_made[kind] = build._finish()


## 生徒の机といす。座る人は -Z(黒板の側)を向く
func _school_desk() -> void:
	box(Vector3(0, 0.7, 0), Vector3(0.66, 0.03, 0.46), OAK)
	box(Vector3(0, 0.6, 0), Vector3(0.58, 0.1, 0.38), STEEL)
	for x: float in [-0.29, 0.29]:
		for z: float in [-0.19, 0.19]:
			box(Vector3(x, 0.33, z), Vector3(0.03, 0.66, 0.03), STEEL)
		for z: float in [0.38, 0.72]:
			box(Vector3(x * 0.65, 0.21, z), Vector3(0.025, 0.42, 0.025), STEEL)
		box(Vector3(x * 0.65, 0.6, 0.74), Vector3(0.025, 0.4, 0.025), STEEL)
	box(Vector3(0, 0.43, 0.55), Vector3(0.4, 0.025, 0.38), OAK)
	box(Vector3(0, 0.72, 0.73), Vector3(0.4, 0.18, 0.02), OAK)
	box(Vector3(-0.1, 0.722, 0.02), Vector3(0.18, 0.012, 0.25), BOOKS[1], Vector3(0, 0.2, 0))
	box(Vector3(0.14, 0.719, 0), Vector3(0.17, 0.006, 0.24), WHITE, Vector3(0, -0.1, 0))
	box(Vector3(0.38, 0.45, 0), Vector3(0.1, 0.34, 0.28), NAVY)  # 横に掛けたかばん
	rough(Vector3(0, 0.36, 0), Vector3(0.66, 0.72, 0.46))
	rough(Vector3(0, 0.22, 0.55), Vector3(0.4, 0.44, 0.38))


func _lectern() -> void:
	box(Vector3(0, 0.5, 0), Vector3(1.1, 1.0, 0.5), OAK.darkened(0.15))
	box(Vector3(0, 1.02, 0), Vector3(1.2, 0.05, 0.6), OAK)
	box(Vector3(0, 0.5, -0.255), Vector3(0.9, 0.75, 0.01), AQUA)
	box(Vector3(0.2, 1.06, 0), Vector3(0.24, 0.03, 0.32), BOOKS[0], Vector3(0, 0.2, 0))
	rough(Vector3(0, 0.52, 0), Vector3(1.2, 1.04, 0.6))


func _lockers() -> void:
	box(Vector3(0, 0.95, 0), Vector3(2.0, 1.9, 0.42), STEEL.lightened(0.15))
	for i in 5:
		for row in 2:
			var at := Vector3(-0.8 + i * 0.4, 0.5 + row * 0.92, 0.215)
			box(at, Vector3(0.37, 0.88, 0.012), AQUA if (i + row) % 4 else GOLD)
			box(at + Vector3(0.13, 0, 0.01), Vector3(0.02, 0.1, 0.015), DARK)
			for k in 3:
				box(at + Vector3(0, 0.34 - k * 0.04, 0.008), Vector3(0.2, 0.012, 0.004), NAVY)
	rough(Vector3(0, 0.95, 0), Vector3(2.0, 1.9, 0.44))


## 両側から取れる菓子の棚。しゃがむと隠れられ、乗り越えられる
func _snacks() -> void:
	box(Vector3(0, 0.6, 0), Vector3(2.0, 1.2, 0.05), CREAM)
	box(Vector3(0, 0.08, 0), Vector3(2.0, 0.16, 0.7), STEEL)
	for side: int in [-1, 1]:
		box(Vector3(side * 0.99, 0.6, 0), Vector3(0.03, 1.2, 0.7), CREAM)
		for row in 3:
			box(Vector3(0, 0.17 + row * 0.35, 0.18 * side), Vector3(1.96, 0.025, 0.34), STEEL)
			var x := -0.9
			while x < 0.88:
				var wide := _rng.randf_range(0.1, 0.2)
				var tall := _rng.randf_range(0.14, 0.26)
				box(Vector3(x + wide / 2, 0.185 + row * 0.35 + tall / 2, 0.2 * side), Vector3(wide - 0.02, tall, 0.2), [CORAL, GOLD, AQUA, LIME, PINK, BOOKS[5]][_rng.randi() % 6])
				x += wide
	rough(Vector3(0, 0.6, 0), Vector3(2.0, 1.2, 0.7))


func _till() -> void:
	box(Vector3(0, 0.45, 0), Vector3(2.4, 0.9, 0.6), CREAM)
	box(Vector3(0, 0.93, 0), Vector3(2.5, 0.06, 0.7), OAK)
	box(Vector3(0, 0.3, 0.306), Vector3(2.4, 0.16, 0.01), CORAL)
	box(Vector3(-0.5, 1.07, 0), Vector3(0.4, 0.2, 0.36), DARK)
	box(Vector3(-0.5, 1.28, -0.08), Vector3(0.36, 0.24, 0.03), NAVY, Vector3(-0.25, 0, 0))
	for i in 3:  # 保温ケースの肉まん
		ball(Vector3(0.55 + i * 0.17, 1.06, 0), Vector3(0.15, 0.1, 0.15), WHITE, Vector3.ZERO, true)
	box(Vector3(0.72, 1.27, 0), Vector3(0.66, 0.03, 0.4), CORAL)
	for x: float in [0.41, 1.03]:
		box(Vector3(x, 1.1, 0), Vector3(0.02, 0.32, 0.38), STEEL)
	rough(Vector3(0, 0.48, 0), Vector3(2.5, 0.96, 0.7))


func _fridge() -> void:
	box(Vector3(0, 1.05, -0.1), Vector3(3.0, 2.1, 0.5), WHITE)
	for i in 4:
		var x := -1.125 + i * 0.75
		box(Vector3(x, 1.05, 0.155), Vector3(0.68, 1.8, 0.01), NAVY)
		for row in 4:
			box(Vector3(x, 0.25 + row * 0.44, 0.2), Vector3(0.66, 0.02, 0.1), STEEL)
			for k in 5:
				tube(Vector3(x - 0.26 + k * 0.13, 0.38 + row * 0.44, 0.2), 0.035, 0.045, 0.24, [AQUA, GOLD, LIME, CORAL, WHITE][(row + i + k / 2) % 5], Vector3.ZERO, true, 6)
		box(Vector3(x + 0.35, 1.05, 0.24), Vector3(0.03, 1.8, 0.04), STEEL)
	rough(Vector3(0, 1.05, 0), Vector3(3.0, 2.1, 0.5))


## 花ざかりの木。花は弾も人も素通しする
func _blossom() -> void:
	tube(Vector3(0, 1.1, 0), 0.1, 0.17, 2.2, WALNUT, Vector3.ZERO, true, 8)
	for i in 4:
		var yaw := i * TAU / 4 + 0.4
		tube(Vector3(sin(yaw) * 0.4, 2.5, cos(yaw) * 0.4), 0.03, 0.07, 1.1, WALNUT, Vector3(0.8 * cos(yaw), 0, -0.8 * sin(yaw)), false, 6)
	for i in 15:
		var yaw := i * 2.4
		var far := 0.35 + 0.95 * _rng.randf()
		ball(Vector3(sin(yaw) * far, 2.75 + _rng.randf() * 1.1, cos(yaw) * far), Vector3(1.15, 0.75, 1.15) * _rng.randf_range(0.8, 1.15), PINK.lightened(_rng.randf_range(0, 0.3)))
	for i in 26:  # 散った花びら
		var at := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.3, 1.9)
		box(Vector3(at.x, 0.012, at.y), Vector3(0.07, 0.003, 0.05), PINK, Vector3(0, _rng.randf() * TAU, 0), false)
	rough(Vector3(0, 1.1, 0), Vector3(0.3, 2.2, 0.3))


func _soda() -> void:
	box(Vector3(0, 0.95, 0), Vector3(1.0, 1.9, 0.7), AQUA)
	box(Vector3(0, 1.78, 0.355), Vector3(0.9, 0.14, 0.01), GOLD)
	box(Vector3(0, 1.2, 0.355), Vector3(0.86, 0.95, 0.01), CREAM)
	for row in 3:
		for i in 6:
			tube(Vector3(-0.35 + i * 0.14, 0.89 + row * 0.31, 0.38), 0.035, 0.035, 0.18, [CORAL, NAVY, GOLD, LIME][(i / 2 + row) % 4], Vector3.ZERO, true, 8)
	box(Vector3(0, 0.34, 0.355), Vector3(0.7, 0.22, 0.01), DARK)
	rough(Vector3(0, 0.95, 0), Vector3(1.0, 1.9, 0.72))


func _street_stop() -> void:
	tube(Vector3(0, 1.1, 0), 0.03, 0.04, 2.2, STEEL, Vector3.ZERO, true, 8)
	tube(Vector3(0, 2.2, 0), 0.28, 0.28, 0.05, AQUA, Vector3(PI / 2, 0, 0), true, 18)
	box(Vector3(0, 2.2, 0), Vector3(0.36, 0.1, 0.07), WHITE)
	tube(Vector3(0, 0.05, 0), 0.2, 0.24, 0.1, DARK)
	rough(Vector3(0, 1.1, 0), Vector3(0.2, 2.2, 0.2))


## 光の盾を出す柱。上の輪の部分がスイッチ
func _beam_post() -> void:
	box(Vector3(0, 0.55, 0), Vector3(0.24, 1.1, 0.24), NAVY)
	box(Vector3(0, 1.12, 0), Vector3(0.28, 0.06, 0.28), GOLD)
	tube(Vector3(0, 1.18, 0), 0.08, 0.08, 0.06, CORAL, Vector3.ZERO, true, 12)
	for side: int in [-1, 1]:
		box(Vector3(0.125 * side, 0.7, 0), Vector3(0.01, 0.6, 0.06), AQUA)
	rough(Vector3(0, 0.6, 0), Vector3(0.28, 1.2, 0.28))


## 無人の路面電車。前後は同じ形。弾と人の当たり判定は academy_tram.gd の箱
func _tram() -> void:
	var half := TRAM / 2
	box(Vector3(0, 0.16, 0), Vector3(TRAM.x - 0.5, 0.24, TRAM.z - 0.1), DARK, Vector3.ZERO, false)
	box(Vector3(0, 0.66, 0), Vector3(TRAM.x, 0.86, TRAM.z), CREAM, Vector3.ZERO, false)
	box(Vector3(0, 1.5, 0), Vector3(TRAM.x - 0.06, 0.84, TRAM.z - 0.06), NAVY, Vector3.ZERO, false)
	box(Vector3(0, 2.08, 0), Vector3(TRAM.x, 0.34, TRAM.z), AQUA, Vector3.ZERO, false)
	box(Vector3(0, 2.28, 0), Vector3(TRAM.x - 0.3, 0.05, TRAM.z - 0.3), CREAM.darkened(0.12), Vector3.ZERO, false)
	for side: int in [-1, 1]:
		box(Vector3(0, 0.86, half.z * side), Vector3(TRAM.x, 0.1, 0.02), CORAL, Vector3.ZERO, false)
		for i in 7:  # 窓の柱と、扉
			box(Vector3(-2.97 + i * 0.99, 1.5, (half.z - 0.01) * side), Vector3(0.1, 0.84, 0.03), CREAM, Vector3.ZERO, false)
		for x: float in [-1.5, 1.5]:
			box(Vector3(x, 1.02, half.z * side), Vector3(1.0, 1.7, 0.03), AQUA.darkened(0.15), Vector3.ZERO, false)
			for k: float in [-0.25, 0.25]:
				box(Vector3(x + k, 1.35, (half.z + 0.012) * side), Vector3(0.38, 0.8, 0.02), NAVY.lightened(0.12), Vector3.ZERO, false)
		for x: float in [-2.1, 2.1]:
			tube(Vector3(x, 0.2, (half.z - 0.12) * side), 0.2, 0.2, 0.1, STEEL, Vector3(PI / 2, 0, 0), false)
		for z: float in [-0.6, 0.6]:  # 前照灯
			tube(Vector3(half.x * side, 0.62, z), 0.11, 0.11, 0.04, Color(1, 0.97, 0.8), Vector3(0, 0, PI / 2), false)
		box(Vector3(half.x * side, 0.35, 0), Vector3(0.1, 0.16, TRAM.z - 0.1), CORAL, Vector3.ZERO, false)
		box(Vector3(half.x * side, 2.08, 0), Vector3(0.03, 0.2, 0.9), GOLD, Vector3.ZERO, false)


## 遠くの時計塔。文字盤は +Z を向く。針は arena_academy.gd が回す
func _clock_tower() -> void:
	box(Vector3(0, 9, 0), Vector3(5, 22, 5), CREAM, Vector3.ZERO, false)
	for x: float in [-2.5, 2.5]:
		box(Vector3(x, 9, 2.5), Vector3(0.7, 22, 0.5), AQUA, Vector3.ZERO, false)
	for i in 5:
		box(Vector3(0, 1.5 + i * 2.4, 2.52), Vector3(1.4, 1.5, 0.05), NAVY, Vector3.ZERO, false)
	box(Vector3(0, 20.3, 0), Vector3(6.2, 0.7, 6.2), GOLD, Vector3.ZERO, false)
	tube(Vector3(0, 23.4, 0), 0.05, 3.9, 5.6, AQUA.darkened(0.2), Vector3(0, PI / 4, 0), false, 4)
	tube(Vector3(0, 16.6, 2.55), 2.6, 2.6, 0.3, NAVY, Vector3(PI / 2, 0, 0), false, 32)
	tube(Vector3(0, 16.6, 2.62), 2.3, 2.3, 0.3, WHITE.lightened(0.6), Vector3(PI / 2, 0, 0), false, 32)
	for i in 12:  # エリアが開く15秒の目盛りだけ、朱色で長い
		var turn := -i * TAU / 12
		box(Vector3(0, 16.6, 2.79) + Vector3(-sin(turn), cos(turn), 0) * 1.9, Vector3(0.28 if i == 3 else 0.12, 0.7 if i == 3 else 0.4, 0.03), CORAL if i == 3 else NAVY, Vector3(0, 0, turn), false)


func _clouds() -> void:
	for i in 11:
		var at := Vector3.BACK.rotated(Vector3.UP, i * TAU / 11 + _rng.randf() * 0.3) * _rng.randf_range(85, 110) + Vector3.UP * _rng.randf_range(18, 46)
		for k in 6:
			ball(at + Vector3(_rng.randf_range(-10, 10), _rng.randf_range(-1, 3), _rng.randf_range(-10, 10)), Vector3(15, 6.5, 15) * _rng.randf_range(0.6, 1.1), Color(0.98, 0.99, 1.0))

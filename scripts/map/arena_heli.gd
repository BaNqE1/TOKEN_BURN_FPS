extends "res://scripts/map/map_base.gd"
## ヘリポート。54m x 34m。真ん中の一段高い発着台に、ヘリが2機。台の上がそのままエリアになる。
## 台へは坂か、縁の乗り越えで上がる。両側の管制室の2階から台を見下ろせる。

const WALL := 3.6
const PAD := 1.2       # 発着台の高さ
const UP := 2.7
const T := 0.3
const PAINT := Color(0.85, 0.7, 0.2)


func _ready() -> void:
	title = "ヘリポート"
	_shell(Vector2(54, 34), WALL, 24.6, 4.4)

	# ---- 発着台。坂は東西南北に1つずつ
	_box(Vector3(0, PAD / 2, 0), Vector3(17, PAD, 15), DECK_COLOR)
	_ramp(-12.5, -8.5, 1.6, 4.6, PAD, Vector2(1, 0))
	_ramp(-6.4, -3.4, 7.5, 11.5, PAD, Vector2(0, -1))
	for bar: Array in [[Vector3(-0.75, 0, 0), Vector3(0.35, 0.01, 2.6)], [Vector3(0.75, 0, 0), Vector3(0.35, 0.01, 2.6)], [Vector3.ZERO, Vector3(1.2, 0.01, 0.35)]]:
		_box(bar[0] + Vector3.UP * (PAD + 0.01), bar[1], PAINT, false)
	_vehicle(HELICOPTER, Vector3(-4.7, PAD, -1.62), 0)
	_pair(-2.4, -0.9, 2.4, 2.7, LOW_HEIGHT, LOW, 0.0, PAD)
	_vehicle(BIKE, Vector3(1.6, PAD, -4.6), 60)
	_zone(4.9, [Vector3(0, PAD, 0)] as Array[Vector3])

	# ---- 陣地の前の建物と貨物
	_office()
	_pair(-20.6, -18.0, -17.0, -13.4, 2.6, METAL)
	_pair(-20.6, -18.0, -10.6, -2.6, 2.6, METAL)
	_pair(-20.6, -18.0, 11.9, 17.0, 2.6, METAL)

	# ---- 外側の道: 背の低い荷物が中心
	_pair(-13.4, -11.0, -10.4, -6.8, 2.4, METAL)
	_pair(-8.0, -6.0, -12.0, -11.6, LOW_HEIGHT, LOW)
	_pair(-1.4, 1.4, -13.4, -9.5, 2.4, METAL)
	_pair(-14.0, -13.6, -4.6, -1.8, LOW_HEIGHT, LOW)
	_pair(-11.6, -11.2, 7.4, 9.6, LOW_HEIGHT, LOW)
	_vehicle(BIKE, Vector3(-14.2, 0, 13.4), 100)
	_light()


## 西の管制室。x -20.6..-15, z -2.6..8.6。1階は通り抜けでき、2階の窓から台を見る
func _office() -> void:
	const W := -20.6
	const E := -15.0
	const S := -2.6
	const N := 8.6
	const TOP := 5.2
	_pair(W, E, S, S + T, TOP, HARD)
	_pair(W, E, N - T, N, TOP, HARD)
	# 陣地側
	_window(W, W + T, S + T, -0.7, 0.0, 2.3, UP)
	_pair(W, W + T, -0.7, 6.6, UP, HARD)
	_window(W, W + T, 6.6, N - T, 0.0, 2.3, UP)
	_pair(W, W + T, S + T, N - T, TOP - UP, HARD, 0.0, UP)
	# 台の側: 1階は出入口、2階は横長の窓が2つ
	_pair(E - T, E, S + T, 1.8, UP, HARD)
	_window(E - T, E, 1.8, 3.6, 0.0, 2.3, UP)
	_pair(E - T, E, 3.6, N - T, UP, HARD)
	_pair(E - T, E, S + T, -1.6, TOP - UP, HARD, 0.0, UP)
	_window(E - T, E, -1.6, 2.2, 1.05, 2.1, TOP - UP, HARD, UP)
	_pair(E - T, E, 2.2, 3.4, TOP - UP, HARD, 0.0, UP)
	_window(E - T, E, 3.4, 7.2, 1.05, 2.1, TOP - UP, HARD, UP)
	_pair(E - T, E, 7.2, N - T, TOP - UP, HARD, 0.0, UP)
	# 2階の床と階段。陣地から入ってすぐ上がれる
	_pair(W + 1.9, E - T, S + T, N - T, 0.25, DECK_COLOR, 0.0, UP - 0.25)
	_pair(W + T, W + 1.9, S + T, -0.7, 0.25, DECK_COLOR, 0.0, UP - 0.25)
	_ramp(W + T, W + 1.9, -0.7, 4.7, UP, Vector2(0, -1))
	_pair(W + 1.9, W + 2.0, 0.4, 4.7, 0.9, LOW, 0.0, UP)
	_pair(-17.6, -16.6, 0.4, 4.6, UP - 0.25, METAL)


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(15.8, UP, -5.0), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(1.6, PAD, 0.8), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(10.4, 0, -8.0), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(12.6, 0, 6.4), 1.65, 0.0, PI / 2)

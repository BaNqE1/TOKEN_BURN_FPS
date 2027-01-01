extends "res://scripts/map/map_base.gd"
## 補給基地。50m x 34m。屋根に上がれる倉庫が2棟と、真ん中の広場に戦車。
## 倉庫の屋根から広場を見下ろせるが、戦車の陰と倉庫の軒下は死角になる。

const WALL := 3.6
const ROOF := 2.8
const T := 0.3
const CRATE := Color(0.46, 0.42, 0.3)


func _ready() -> void:
	title = "補給基地"
	_shell(Vector2(50, 34), WALL, 22.6, 4.4)
	_warehouse()

	# ---- 広場
	_vehicle(TANK, Vector3(-2.2, 0, -3.9), 100)
	_vehicle(BIKE, Vector3(-3.4, 0, 1.0), 10)
	_pair(-0.9, 0.9, -0.2, 0.2, LOW_HEIGHT, LOW)
	_pair(-4.6, -4.2, 2.6, 4.4, LOW_HEIGHT, LOW)
	_zone(5.0)

	# ---- 陣地の前の貨物
	_pair(-18.6, -16.2, -17.0, -14.0, 2.6, METAL)
	_pair(-18.6, -16.2, -12.0, -5.0, 2.6, METAL)
	_pair(-18.6, -16.2, 13.0, 17.0, 2.6, METAL)

	# ---- 北と南の道
	_pair(-10.6, -8.2, -15.2, -11.4, 2.6, METAL)
	_pair(-3.4, -1.0, -11.6, -9.4, 1.1, CRATE)
	_pair(-12.6, -12.2, -9.0, -6.6, LOW_HEIGHT, LOW)
	_pair(-7.4, -5.2, 13.2, 13.6, LOW_HEIGHT, LOW)
	_pair(-0.8, 1.6, -16.0, -13.4, 2.4, CRATE)
	_light()


## 西の倉庫。x -18.6..-9, z -2.6..10。中は通り抜けでき、屋根へは南の坂で上がる
func _warehouse() -> void:
	const W := -18.6
	const E := -9.0
	const S := -2.6
	const N := 10.0
	_pair(W, E, S, N, 0.25, DECK_COLOR, 0.0, ROOF - 0.25)
	var h := ROOF - 0.25
	_pair(W, -13.0, S, S + T, h, HARD)
	_window(-13.0, -11.0, S, S + T, 0.0, 2.2, h)
	_pair(-11.0, E, S, S + T, h, HARD)
	_pair(W, E, N - T, N, h, HARD)
	# 陣地側
	_pair(W, W + T, S + T, -0.6, h, HARD)
	_window(W, W + T, -0.6, 1.2, 0.0, 2.2, h)
	_pair(W, W + T, 1.2, 6.8, h, HARD)
	_window(W, W + T, 6.8, 8.6, 0.0, 2.2, h)
	_pair(W, W + T, 8.6, N - T, h, HARD)
	# 広場側: 出入口と、長い窓
	_pair(E - T, E, S + T, 0.2, h, HARD)
	_window(E - T, E, 0.2, 3.4, 1.1, 2.2, h)
	_pair(E - T, E, 3.4, 5.2, h, HARD)
	_window(E - T, E, 5.2, 7.2, 0.0, 2.2, h)
	_pair(E - T, E, 7.2, N - T, h, HARD)
	# 中の荷物: 出入口どうしの見通しを切る
	_pair(-15.4, -14.2, -1.2, 2.6, h, METAL)
	_pair(-12.6, -11.4, 3.6, 6.4, h, METAL)
	_pair(-15.6, -14.4, 6.2, 9.0, h, METAL)
	# 屋根の縁。間から広場をのぞく
	_pair(E - 0.2, E, S, 1.0, 0.9, LOW, 0.0, ROOF)
	_pair(E - 0.2, E, 4.0, 7.0, 0.9, LOW, 0.0, ROOF)
	_pair(-13.4, -12.2, 1.6, 4.4, 1.1, CRATE, 0.0, ROOF)
	# 屋根への坂
	_ramp(-16.1, -10.4, 10.0, 11.8, ROOF, Vector2(1, 0))
	_pair(-10.4, E, 10.0, 11.8, 0.25, DECK_COLOR, 0.0, ROOF - 0.25)


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(9.9, ROOF, -5.5), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(8.0, 0, 1.6), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(1.4, 0, -2.0), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(10.4, 0, 10.4), 1.65, 0.0, PI / 2)

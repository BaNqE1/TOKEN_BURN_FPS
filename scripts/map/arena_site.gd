extends "res://scripts/map/map_base.gd"
## 工事現場。52m x 34m。ベニヤの仕切りが立つ広場を、両側の足場の上から見下ろせる。
## 足場の手すりもベニヤなので、裏に伏せていても撃ち抜かれる。

const T := PLANK
const UP := 2.6
const PIPE := Color(0.66, 0.64, 0.58)


func _ready() -> void:
	title = "工事現場"
	_shell(Vector2(52, 34), 3.6, 23.6, 4.4)
	_scaffold()

	# ---- 広場: コンクリートの柱と土管、ベニヤの仕切り、戦車
	_pair(-3.6, -3.0, -3.6, -3.0, 3.2, HARD)
	_pair(-0.9, 0.9, -0.25, 0.25, LOW_HEIGHT, PIPE)
	_pair(-0.35, 0.35, -0.75, 0.75, 2.6, HARD)
	_pair(-4.4, -2.6, 2.6, 3.1, LOW_HEIGHT, PIPE)
	_plank(-3.0, -0.8, -3.3, -3.3 + T, 2.3)
	_plank(-3.0, -3.0 + T, -0.8, 1.6, 2.3)
	_pair(-0.7, 0.7, -6.6, -3.1, 2.6, HARD)
	_pair(4.6, 6.4, -14.2, -8.6, 2.4, METAL)
	_zone(5.0)
	_vehicle(TANK, Vector3(-3.4, 0, -9.4), 75)

	# ---- 陣地の前の資材
	_pair(-19.6, -17.4, -17.0, -14.0, 2.6, METAL)
	_pair(-19.6, -17.4, -11.2, -5.4, 2.6, METAL)
	_pair(-19.6, -17.4, -2.8, 5.8, 2.6, METAL)
	_pair(-19.6, -17.4, 8.4, 12.0, 2.6, METAL)
	_pair(-19.6, -17.4, 14.4, 17.0, 2.6, METAL)

	# ---- 南北の道: 仕切りと、低い土管
	_plank(-14.6, -12.0, -8.6, -8.6 + T, 2.3)
	_plank(-9.6, -9.6 + T, -14.6, -11.8, 2.3)
	_pair(-12.8, -10.6, -13.0, -12.5, LOW_HEIGHT, PIPE)
	_plank(-9.2, -7.0, 9.8, 9.8 + T, 2.3)
	_pair(-11.4, -9.2, 13.2, 13.7, LOW_HEIGHT, PIPE)
	_vehicle(BIKE, Vector3(-9.0, 0, -6.0), 30)
	_light()


## 西の足場。x -14..-9.4, z -3..8。下はくぐれる
func _scaffold() -> void:
	const W := -14.0
	const E := -9.4
	_pair(W, E, -3.0, 8.0, 0.2, DECK_COLOR, 0.0, UP - 0.2)
	for x: float in [W, E - 0.3]:
		for z: float in [-3.0, 2.3, 7.7]:
			_pair(x, x + 0.3, z, z + 0.3, UP - 0.2, HARD)
	_plank(E - T, E, -3.0, 0.4, 1.1, UP)
	_plank(E - T, E, 2.6, 8.0, 1.1, UP)
	_pair(W + 1.6, W + 2.8, 4.6, 5.8, 1.2, METAL, 0.0, UP)
	_ramp(W, W + 1.6, 8.0, 14.2, UP, Vector2(0, -1))
	# 下の仕切り
	_plank(-12.6, -10.6, 1.0, 1.0 + T, UP - 0.2)
	_plank(-11.8, -11.8 + T, 4.0, 6.6, UP - 0.2)


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(10.2, UP, -6.0), 1.05, 0.0, PI / 2)
	_dummy_at(Vector3(10.2, UP, -1.4), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(3.6, 0, -0.4), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(11.2, 0, -5.4), 1.65, 0.0, PI / 2)

extends "res://scripts/map/map_base.gd"
## ニュータウン。48m x 30m。広い通りをはさんで2階建ての家が向かい合い、通りの真ん中に戦車が2台止まっている。
## 裏庭から始まり、家の中を抜けるか、両脇の庭を回る。

const WALL := 5.4
const UP := 2.7        # 2階の床の高さ
const SLAB := 0.25
const T := 0.3
const FENCE := 2.4
const HOUSE := Color(0.72, 0.62, 0.42)
const TRIM := Color(0.82, 0.84, 0.86)
const HEDGE := Color(0.26, 0.46, 0.28)


func _ready() -> void:
	title = "ニュータウン"
	_shell(Vector2(48, 30), 3.6, 21.6, 4.4)
	_house()

	# ---- 裏庭の柵。出口は北と南で場所をずらし、反対側の裏庭まで見通せない
	_pair(-18.0, -17.7, -15.0, -13.2, FENCE, TRIM)
	_pair(-18.0, -17.7, -10.6, -6.0, FENCE, TRIM)
	_pair(-18.0, -17.7, 6.0, 7.2, FENCE, TRIM)
	_pair(-18.0, -17.7, 9.8, 15.0, FENCE, TRIM)

	# ---- 通り: 戦車、バイク、庭の低い生け垣
	_vehicle(TANK, Vector3(-3.3, 0, -2.6), 14)
	_vehicle(BIKE, Vector3(-3.0, 0, 3.4), 70)
	_vehicle(BIKE, Vector3(-9.0, 0, -8.6), 20)
	_pair(-1.9, -0.1, 1.2, 1.5, LOW_HEIGHT, LOW)
	_pair(-8.6, -8.2, -5.2, -2.4, 1.1, HEDGE)
	_pair(-8.6, -8.2, 2.0, 4.6, 1.1, HEDGE)
	_zone(4.6)

	# ---- 両脇の庭: 物置と荷物
	_pair(-3.6, 0.6, -12.4, -9.4, 2.6, METAL)
	_pair(-12.6, -9.4, 10.2, 12.6, 2.4, HOUSE)
	_pair(-14.6, -12.0, -9.6, -9.2, LOW_HEIGHT, HEDGE)
	_pair(-6.4, -4.6, 9.0, 9.4, LOW_HEIGHT, LOW)
	_light()
	_long_match()


## 途中で復活するモード用。復活できる場所と、コンクエストの地点。地点は、通りの北と南の端で戦車を盾にする
func _long_match() -> void:
	flags = [Vector3(0, 0, -6.2), Vector3(0, 0, 6.2)]
	flag_half = 3.0
	_respawn(-22.4, -12.8, -90)
	_respawn(-22.4, 12.8, -90)
	_respawn(-21.0, -4.0, -90)
	_respawn(-21.0, 4.5, -90)
	_respawn(-15.6, -13.8, -90)
	_respawn(-15.4, 13.8, -90)
	_respawn(-16.4, -5.0, -90)
	_respawn(-12.3, 1.0, 180)
	_respawn(-6.6, -13.6, -90)
	_respawn(-7.4, 13.6, -90)
	_respawn(-16.2, -4.6, -90, UP)
	_respawn(-12.4, 5.0, 0, UP)


## 西の家。x -17.7..-11, z -6..6
func _house() -> void:
	const W := -17.7
	const E := -11.0
	_pair(W, E, -6.0, -6.0 + T, WALL, HOUSE)
	_pair(W, E, 6.0 - T, 6.0, WALL, HOUSE)
	# 裏庭側: 1階に出入口が2つ、2階に外階段への出口
	_pair(W, W + T, -5.7, -4.6, UP, HOUSE)
	_window(W, W + T, -4.6, -3.0, 0.0, 2.3, UP, HOUSE)
	_pair(W, W + T, -3.0, 3.6, UP, HOUSE)
	_window(W, W + T, 3.6, 5.2, 0.0, 2.3, UP, HOUSE)
	_pair(W, W + T, 5.2, 5.7, UP, HOUSE)
	_pair(W, W + T, -5.7, 5.7, WALL - UP, HOUSE, 0.0, UP)
	# 通り側、1階: 玄関と大きい窓
	_pair(E - T, E, -5.7, -2.2, UP, HOUSE)
	_window(E - T, E, -2.2, -0.6, 0.0, 2.3, UP, HOUSE)
	_pair(E - T, E, -0.6, 1.4, UP, HOUSE)
	_window(E - T, E, 1.4, 4.4, 1.1, 2.35, UP, HOUSE)
	_pair(E - T, E, 4.4, 5.7, UP, HOUSE)
	# 通り側、2階: 窓が2つと、ベランダへの出口
	_pair(E - T, E, -5.7, -4.8, WALL - UP, HOUSE, 0.0, UP)
	_window(E - T, E, -4.8, -2.2, 1.05, 2.35, WALL - UP, HOUSE, UP)
	_pair(E - T, E, -2.2, -0.8, WALL - UP, HOUSE, 0.0, UP)
	_window(E - T, E, -0.8, 0.8, 0.0, 2.2, WALL - UP, HOUSE, UP)
	_pair(E - T, E, 0.8, 2.2, WALL - UP, HOUSE, 0.0, UP)
	_window(E - T, E, 2.2, 4.8, 1.05, 2.35, WALL - UP, HOUSE, UP)
	_pair(E - T, E, 4.8, 5.7, WALL - UP, HOUSE, 0.0, UP)
	# ベランダ。手すりの外は通りへ飛び降りられる
	_pair(E, E + 1.7, -1.8, 1.8, 0.2, DECK_COLOR, 0.0, UP - 0.2)
	_pair(E + 1.6, E + 1.7, -1.8, 1.8, 0.9, TRIM, 0.0, UP)
	_pair(E, E + 1.6, 1.7, 1.8, 0.9, TRIM, 0.0, UP)
	# 2階の床。階段の上だけ開いている
	_pair(W + T, E - T, -5.7, -2.0, SLAB, DECK_COLOR, 0.0, UP - SLAB)
	_pair(W + 1.9, E - T, -2.0, 5.7, SLAB, DECK_COLOR, 0.0, UP - SLAB)
	_ramp(W + T, W + 1.9, -2.0, 3.4, UP, Vector2(0, -1))
	_pair(W + 1.9, W + 2.0, -1.0, 3.4, 0.9, LOW, 0.0, UP)
	# 家具: 出入口から窓への見通しを切る
	_pair(-14.6, -13.4, -3.4, -1.4, UP - SLAB, METAL)
	_pair(-14.4, -13.6, 2.0, 5.0, UP - SLAB, METAL)
	_pair(-14.2, -13.0, -4.2, -3.8, 1.1, LOW, 0.0, UP)


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(11.7, UP, -3.4), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(11.7, UP, 3.4), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(9.4, 0, 1.4), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(1.2, 0, -5.6), 1.65, 0.0, PI / 2)

extends "res://scripts/map/map_base.gd"
## 二階と窓。36m x 24m。通りをはさんで2階建ての家が向かい合う。
## 2階の窓からエリアを見下ろせるが、橋の下と通りの壁は死角になる。

const WALL := 5.4
const UP := 2.7        # 2階の床の高さ
const SLAB := 0.25
const T := 0.3


func _ready() -> void:
	title = "二階と窓"
	_shell(Vector2(36, 24), WALL, 16.4, 3.0)
	_house()

	# ---- 橋。両方の2階をつなぎ、エリアの真上を通る
	_box(Vector3(0, UP - 0.1, 0), Vector3(13.4, 0.2, 1.7), DECK_COLOR)
	for side: int in [-1, 1]:  # 膝までの手すり。乗り越えて通りへ飛び降りられる高さ
		_box(Vector3(0, UP + 0.25, 0.8 * side), Vector3(13.4, 0.5, 0.1), LOW)

	# ---- 通り: エリアの中の壁と、端の低い壁
	_pair(-1.9, -1.6, 0.9, 3.1, 1.3, LOW)
	_pair(-3.9, -3.5, -3.6, -1.6, LOW_HEIGHT, LOW)
	_zone(3.4)

	# ---- 家の外側を回る道。互い違いの壁で、端から端までは見通せない
	_pair(-10.4, -10.1, 6.8, 9.8, WALL, HARD)
	_pair(-9.0, -7.0, -9.6, -8.4, 1.1, METAL)
	_pair(-4.8, -4.4, -12.0, -8.1, WALL, HARD)
	_pair(-3.0, -1.2, 9.0, 9.4, LOW_HEIGHT, LOW)
	_light()


## 西の家。x -13..-6.4, z -6.8..6.8
func _house() -> void:
	# 横の壁
	_pair(-13.0, -6.4, -6.8, -6.5, WALL, HARD)
	_pair(-13.0, -6.4, 6.5, 6.8, WALL, HARD)
	# 陣地側の壁。出入口は1階に2つ。2階に窓はない
	_pair(-13.0, -13.0 + T, -6.5, -5.0, UP, HARD)
	_window(-13.0, -13.0 + T, -5.0, -3.4, 0.0, 2.3, UP)
	_pair(-13.0, -13.0 + T, -3.4, 4.7, UP, HARD)
	_window(-13.0, -13.0 + T, 4.7, 6.3, 0.0, 2.3, UP)
	_pair(-13.0, -13.0 + T, 6.3, 6.5, UP, HARD)
	_pair(-13.0, -13.0 + T, -6.5, 6.5, WALL - UP, HARD, 0.0, UP)
	# 通り側、1階: 出入口が1つ、窓が1つ
	_pair(-6.7, -6.4, -6.5, -5.4, UP, HARD)
	_window(-6.7, -6.4, -5.4, -3.8, 0.0, 2.3, UP)
	_pair(-6.7, -6.4, -3.8, 1.4, UP, HARD)
	_window(-6.7, -6.4, 1.4, 4.4, 1.1, 2.35, UP)
	_pair(-6.7, -6.4, 4.4, 6.5, UP, HARD)
	# 通り側、2階: 窓が2つと、橋への出口
	_pair(-6.7, -6.4, -6.5, -5.2, WALL - UP, HARD, 0.0, UP)
	_window(-6.7, -6.4, -5.2, -2.4, 1.05, 2.35, WALL - UP, HARD, UP)
	_pair(-6.7, -6.4, -2.4, -0.75, WALL - UP, HARD, 0.0, UP)
	_window(-6.7, -6.4, -0.75, 0.75, 0.0, 2.2, WALL - UP, HARD, UP)
	_pair(-6.7, -6.4, 0.75, 2.2, WALL - UP, HARD, 0.0, UP)
	_window(-6.7, -6.4, 2.2, 5.0, 1.05, 2.35, WALL - UP, HARD, UP)
	_pair(-6.7, -6.4, 5.0, 6.5, WALL - UP, HARD, 0.0, UP)
	# 2階の床。階段の上だけ開いている
	_pair(-12.7, -6.7, -6.5, -1.4, SLAB, DECK_COLOR, 0.0, UP - SLAB)
	_pair(-11.1, -6.7, -1.4, 6.5, SLAB, DECK_COLOR, 0.0, UP - SLAB)
	_ramp(-12.7, -11.1, -1.4, 4.0, UP, Vector2(0, -1))
	_pair(-11.1, -11.0, 0.7, 4.0, 0.9, LOW, 0.0, UP)      # 階段の手すり
	_pair(-11.1, -11.0, -0.4, 0.7, 0.5, LOW, 0.0, UP)     # 上の端は低く、階段の側からも乗り越えられる
	# 1階と2階の家具
	_pair(-9.6, -8.4, -1.6, -0.4, UP - SLAB, METAL)
	_pair(-9.4, -8.6, 3.1, 5.0, UP - SLAB, METAL)         # 出入口から窓への見通しを切る
	_pair(-9.4, -8.2, -3.4, -3.0, 1.1, LOW, 0.0, UP)


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(7.3, UP, -3.6), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(7.3, UP, 3.8), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(7.3, 0, -2.8), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(2.6, 0, -2.0), 1.65, 0.0, PI / 2)

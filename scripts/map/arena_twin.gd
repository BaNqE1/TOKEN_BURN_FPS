extends "res://scripts/map/map_base.gd"
## 二つの庭。34m x 24m。低い壁をはさんで、エリアが2つ並んで同時に開く。
## 片方を踏んでいる間に、もう片方を踏まれると相手も進む。止めに行くか、競争するかの読み合い。

const WALL := 3.4
const YARD := 4.6   # 中央から各エリアの中心まで


func _ready() -> void:
	title = "二つの庭"
	_shell(Vector2(34, 24), WALL, 15.6, 3.2)
	# ---- 陣地の壁。出口は3つ
	_pair(-13.6, -13.3, -12.0, -10.0, WALL, HARD)
	_pair(-13.6, -13.3, -7.4, -1.2, WALL, HARD)
	_pair(-13.6, -13.3, 0.8, 7.0, WALL, HARD)
	_pair(-13.6, -13.3, 9.4, 12.0, WALL, HARD)
	_pair(-10.6, -9.6, -2.0, 1.8, WALL, METAL)            # 中央の出口の正面

	# ---- 2つの庭の境。真ん中は低く、頭を出して隣の庭を撃てる
	_pair(-6.2, -1.8, -0.15, 0.15, WALL, HARD)
	_box(Vector3(0, 0.65, 0), Vector3(3.6, 1.3, 0.3), LOW)

	# ---- 庭の中 (それぞれ互い違いの壁が2枚)
	_pair(-1.5, -1.2, -5.6, -3.4, 1.3, LOW)
	_pair(1.2, 1.5, -6.2, -4.0, 1.3, LOW)

	# ---- 庭へ入る道
	_pair(-6.6, -5.8, -8.2, -3.1, WALL, HARD)             # 西の門柱
	_pair(5.6, 6.0, -5.2, -2.6, LOW_HEIGHT, LOW)
	_pair(-4.4, -2.0, -9.6, -9.2, LOW_HEIGHT, LOW)        # 奥の道
	_pair(5.6, 6.6, -12.0, -8.4, WALL, METAL)
	# 出口の正面。陣地どうしの斜めの射線を切る
	_pair(-9.2, -8.8, -11.0, -8.0, WALL, HARD)
	_pair(-9.8, -9.0, 4.7, 8.2, WALL, METAL)
	_zone(2.5, [Vector3(0, 0, -YARD), Vector3(0, 0, YARD)], ["北の庭", "南の庭"])
	_light()


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(2.0, 0, -4.8), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(2.0, 0, 4.4), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(7.6, 0, 1.6), 1.65, 0.0, PI / 2)

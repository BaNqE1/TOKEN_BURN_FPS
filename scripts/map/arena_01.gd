extends "res://scripts/map/map_base.gd"
## 小さいマップ。24m x 16m。
## 西側(x<0)の持ち主から見た半分だけを書き、もう半分は180度回して作る。
## 片方だけを直すことができないので、必ず公平になる。
##
##   中央の列  |z|<3      : 開けた撃ち合い。真ん中に制圧エリア
##   南西 / 北東          : 小部屋と木の壁の室内CQB
##   北西 / 南東          : 低い遮蔽が並ぶ側面ルート

const WALL := 3.0
const T := 0.3  # 硬い壁の厚み


func _ready() -> void:
	title = "小さいマップ"
	_box(Vector3(0, -0.25, 0), Vector3(24, 0.5, 16), FLOOR)
	for side: int in [-1, 1]:
		_box(Vector3(12.25 * side, WALL / 2, 0), Vector3(0.5, WALL, 17), HARD)
		_box(Vector3(0, WALL / 2, 8.25 * side), Vector3(24, WALL, 0.5), HARD)
	_half()
	spawns = [Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-11, 0.01, 0)),
			Transform3D(Basis(Vector3.UP, PI / 2), Vector3(11, 0.01, 0))]
	# 自陣が分かるように床の色を変える(青=西、赤=東)
	_box(Vector3(-10.6, 0.003, 0), Vector3(2.8, 0.006, 16), Color(0.24, 0.31, 0.42), false)
	_box(Vector3(10.6, 0.003, 0), Vector3(2.8, 0.006, 16), Color(0.42, 0.28, 0.26), false)
	zone = ControlZone.new()
	add_child(zone)
	_light()


func _half() -> void:
	# ---- 陣地: 正面の壁で開始直後の撃ち合いを防ぐ。出口は側面、中央、室内の3つ
	_pair(-9.0 - T, -9.0, -5.0, -2.9, WALL, HARD)
	_pair(-9.0 - T, -9.0, -1.7, 5.0, WALL, HARD)

	# ---- 中央の列
	_pair(-6.4, -6.05, 0.3, 2.0, LOW_HEIGHT, LOW)      # 自陣寄りの低い遮蔽
	_pair(-5.6, -4.4, -1.6, -0.4, WALL, HARD)          # 柱
	_pair(-2.5, -2.15, -0.9, 0.7, LOW_HEIGHT, LOW)     # 制圧エリアの手前
	_pair(-3.6, -2.4, 1.7, 2.7, STEP_HEIGHT, STEP)     # 低い台

	# ---- 南西: 室内CQB (x -9..-0.5, z 3..8)
	# 陣地からの入口
	_pair(-9.0 - T, -9.0, 6.4, 8.0, WALL, HARD)
	# 中央との仕切り: 出入口が1つ、木の壁が1枚
	_pair(-9.0, -7.0, 3.0, 3.0 + T, WALL, HARD)
	_pair(-5.6, -4.0, 3.0, 3.0 + T, WALL, HARD)
	_pair(-4.0, -1.8, 3.1, 3.2, WALL, WOOD, 1.0)
	_pair(-1.8, -0.5, 3.0, 3.0 + T, WALL, HARD)
	# 部屋の仕切り: 出入口と、薄い木の壁
	_pair(-4.85, -4.55, 3.0 + T, 4.5, WALL, HARD)
	_pair(-4.75, -4.7, 5.9, 8.0, WALL, WOOD, 1.0)
	# 奥の壁: 両脇が出入口
	_pair(-0.8, -0.5, 4.6, 6.6, WALL, HARD)
	# 中の家具
	_pair(-7.4, -6.3, 6.9, 8.0, 0.9, LOW)
	_pair(-3.0, -2.0, 5.2, 5.55, LOW_HEIGHT, LOW)

	# ---- 南東: 低い遮蔽の側面 (x -0.5..9, z 3..8)
	_pair(1.6, 4.6, 3.0, 3.35, LOW_HEIGHT, LOW)        # 中央を撃ち下ろせる低い壁
	_pair(4.6, 6.0, 3.0, 3.0 + T, WALL, HARD)
	_pair(1.6, 1.95, 5.3, 7.0, LOW_HEIGHT, LOW)
	_pair(3.8, 5.4, 5.3, 5.65, LOW_HEIGHT, LOW)
	_pair(6.6, 7.0, 6.0, 8.0, WALL, HARD)
	_pair(7.4, 8.6, 4.2, 5.2, STEP_HEIGHT, STEP)


func add_practice_targets() -> void:
	target_body = Target.Body.ARONA  # 対戦相手と同じ体で練習する
	_dummy_at(Vector3(4.0, 0, 1.0), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(5.2, 0, -4.8), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(5.6, 0, 6.6), 1.05, 0.0, PI / 2)
	_dummy_at(Vector3(-2.9, 0, 4.2), 1.65, 0.0, PI)  # 木の壁の裏
	_dummy_at(Vector3(8.0, 0, -2.4), 1.65, 0.0, PI / 2)

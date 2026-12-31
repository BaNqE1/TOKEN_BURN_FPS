extends "res://scripts/map/map_base.gd"
## 広場。32m x 20m。遮蔽は最小限で、エイムと動きがそのまま出る。
## 180度回した反対側にも同じものを置く(_pair)。

const WALL := 3.4


func _ready() -> void:
	title = "広場"
	_shell(Vector2(32, 20), WALL, 14.8, 3.0)
	# ---- 陣地の壁。出口は北と南の2つ
	_pair(-13.2, -12.9, -5.0, 5.0, WALL, HARD)
	_pair(-13.2, -12.9, -10.0, -8.0, WALL, HARD)
	_pair(-13.2, -12.9, 8.0, 10.0, WALL, HARD)
	# ---- 広場。背の高い柱が2本と、低い壁が2種類だけ
	_pair(-8.0, -7.0, 4.6, 8.2, WALL, METAL)
	_pair(-6.6, -6.2, -3.4, -1.0, LOW_HEIGHT, LOW)
	_pair(-2.6, -0.8, -8.0, -7.6, LOW_HEIGHT, LOW)
	# ---- エリアの中: 真ん中の高い壁と、頭だけ出せる壁
	_box(Vector3(0, WALL / 2, 0), Vector3(0.6, WALL, 3.6), HARD)
	_pair(-2.7, -2.4, 0.4, 2.4, 1.3, LOW)
	_zone(3.6)
	_light()


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(6.6, 0, 6.4), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(7.4, 0, 2.0), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(3.4, 0, -1.4), 1.05, 0.0, PI / 2)

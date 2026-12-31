extends "res://scripts/map/map_base.gd"
## ハードポイント。36m x 28m。開くエリアは1か所だけで、中央、北の小屋、南の小屋の順に移る。
## 北と南はどちらの陣地からも同じ遠さなので、次の場所へ先回りするかを考える。

const WALL := 3.4
const HUT := 8.6    # 中央から小屋の中心まで


func _ready() -> void:
	title = "ハードポイント"
	_shell(Vector2(36, 28), WALL, 16.6, 3.2)
	# ---- 陣地の壁。出口は3つ
	_pair(-14.6, -14.3, -14.0, -11.0, WALL, HARD)
	_pair(-14.6, -14.3, -8.6, -2.6, WALL, HARD)
	_pair(-14.6, -14.3, -0.8, 7.6, WALL, HARD)
	_pair(-14.6, -14.3, 10.0, 14.0, WALL, HARD)
	_pair(-11.4, -10.4, -4.0, 1.6, WALL, METAL)

	# ---- 中央: 高さ0.4mの台と、エリアの中の壁
	_pair(-6.6, -6.2, 0.6, 3.0, LOW_HEIGHT, LOW)
	_pair(-1.55, -1.25, -1.6, 0.6, 1.3, LOW)
	_pair(-7.4, -5.6, -4.0, -2.8, 0.4, STEP)

	# ---- 北の小屋(南にも同じもの)。x -4..4, z -12..-5。西と東で入り方が違う
	_pair(-4.0, -3.7, -12.2, -10.2, WALL, HARD)
	_pair(-4.0, -3.7, -8.4, -7.6, WALL, HARD)             # 出入口は -10.2..-8.4
	_window(-4.0, -3.7, -7.6, -5.4, 1.1, 2.35, WALL)
	_pair(3.7, 4.0, -12.2, -11.4, WALL, HARD)
	_window(3.7, 4.0, -11.4, -9.4, 1.1, 2.35, WALL)
	_pair(3.7, 4.0, -9.4, -7.4, WALL, HARD)               # 出入口は -7.4..-5.6
	_pair(3.7, 4.0, -5.6, -5.1, WALL, HARD)
	_pair(-4.0, -1.0, -5.4, -5.1, WALL, HARD)             # 中央側の壁と出入口
	_pair(0.8, 2.0, -5.4, -5.1, WALL, HARD)
	_pair(2.0, 3.7, -5.3, -5.2, WALL, WOOD, 1.0)
	_pair(-4.0, 4.0, -12.2, -11.9, WALL, HARD)            # 奥の壁。裏に細い道がある
	_pair(-0.9, 0.9, -8.75, -8.45, 1.3, LOW)              # エリアの中の壁

	# ---- 小屋までの道
	_pair(-9.4, -8.6, -9.0, -5.3, WALL, HARD)
	_pair(-10.6, -9.8, 5.1, 7.5, WALL, HARD)              # 陣地どうしの斜めの射線を切る
	_pair(-7.2, -6.0, -11.4, -11.0, LOW_HEIGHT, LOW)
	_pair(7.0, 8.0, -10.6, -7.6, WALL, METAL)
	_pair(9.6, 11.4, -5.6, -5.2, LOW_HEIGHT, LOW)
	_zone(2.6, [Vector3.ZERO, Vector3(0, 0, -HUT), Vector3(0, 0, HUT)], ["中央", "北の小屋", "南の小屋"], 8.0)
	_light()


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(2.0, 0, 0.6), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(1.8, 0, -7.4), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(1.8, 0, 10.4), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(9.0, 0, 2.0), 1.65, 0.0, PI / 2)

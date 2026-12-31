extends "res://scripts/map/map_base.gd"
## 研究所。32m x 22m。部屋を木の引き戸で区切り、中央には床からせり上がる壁がある。
## ドアは閉めると音がして、木なので撃ち抜ける。

const WALL := 3.2
const T := 0.3


func _ready() -> void:
	title = "研究所"
	_shell(Vector2(32, 22), WALL, 14.6, 3.4)
	# ---- 陣地の壁: 北は開いた出口、中央と南はドア
	_pair(-12.6, -12.3, -11.0, -7.8, WALL, HARD)
	_pair(-12.6, -12.3, -6.2, 1.0, WALL, HARD)
	_door(-12.5, -12.4, 1.0, 2.6, WALL, Vector2(0, 1.55))
	_pair(-12.6, -12.3, 2.6, 7.4, WALL, HARD)
	_door(-12.5, -12.4, 7.4, 9.0, WALL, Vector2(0, -1.55))
	_pair(-12.6, -12.3, 9.0, 11.0, WALL, HARD)

	# ---- 中央の廊下 (|z|<3.6)
	_pair(-9.4, -8.2, -0.4, 2.6, WALL, METAL)            # 正面の射線を切る棚
	_pair(-6.4, -6.0, -2.6, -0.8, LOW_HEIGHT, LOW)
	# 北の壁。ドアが1つと、エリアを狙える開口部が1つ
	_pair(-12.3, -9.4, -3.9, -3.6, WALL, HARD)
	_door(-9.4, -7.9, -3.8, -3.7, WALL, Vector2(-1.45, 0))
	_pair(-7.9, -3.2, -3.9, -3.6, WALL, HARD)
	_window(-3.2, -1.2, -3.9, -3.6, 1.1, 2.35, WALL)
	_pair(-1.2, 1.0, -3.9, -3.6, WALL, HARD)
	# (1.0..2.6 は開いた通り道)
	_pair(2.6, 5.4, -3.9, -3.6, WALL, HARD)
	_door(5.4, 6.9, -3.8, -3.7, WALL, Vector2(1.45, 0))
	_pair(6.9, 12.3, -3.9, -3.6, WALL, HARD)

	# ---- 北の部屋 (z<-3.9)。仕切りのドアで2つに分かれる
	_pair(-T / 2, T / 2, -11.0, -8.8, WALL, HARD)
	_door(-0.05, 0.05, -8.8, -7.2, WALL, Vector2(0, -1.55))
	_pair(-T / 2, T / 2, -7.2, -3.9, WALL, HARD)
	_pair(-8.6, -5.6, -7.6, -6.8, 1.05, LOW)             # 実験台
	_pair(-3.9, -3.5, -11.0, -9.0, WALL, WOOD, 1.0)      # 薄い板の仕切り
	_pair(3.4, 4.4, -9.0, -7.0, WALL, METAL)
	_pair(8.4, 9.4, -6.2, -4.9, WALL, METAL)             # ドア越しの斜めの射線を切る
	_pair(7.6, 9.8, -8.6, -7.8, 1.05, LOW)

	# ---- 中央: スイッチで上がり下がりする壁。最初は床の中
	_risers(-1.9, -1.6, -2.4, 1.0, 1.3, Vector3(-4.6, 1.1, 3.4))
	_zone(3.0)
	_light()


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(4.4, 0, 1.4), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(-2.0, 0, -7.6), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(5.8, 0, 6.0), 1.65, 0.0, PI / 2)

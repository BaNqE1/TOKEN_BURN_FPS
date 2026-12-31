extends "res://scripts/map/map_base.gd"
## 練習部屋兼、射撃場。箱だけで作る。24m x 16m。

func _ready() -> void:
	_box(Vector3(0, -0.25, 0), Vector3(24, 0.5, 16), FLOOR)
	for side: int in [-1, 1]:
		_box(Vector3(12.25 * side, 1.5, 0), Vector3(0.5, 3, 17), HARD)
		_box(Vector3(0, 1.5, 8.25 * side), Vector3(24, 3, 0.5), HARD)
	# リーン用の角
	_box(Vector3(-4, 1.5, -5), Vector3(0.4, 3, 6), HARD)
	_box(Vector3(-1, 1.5, -2.2), Vector3(3, 3, 0.4), HARD)
	_box(Vector3(5, 1.5, -4), Vector3(1.2, 3, 1.2), HARD)
	# 乗り越え用: 薄い、中くらい、上に乗れる厚い箱
	_box(Vector3(0, LOW_HEIGHT / 2, 3), Vector3(3, LOW_HEIGHT, 0.3), LOW)
	_box(Vector3(5, LOW_HEIGHT / 2, 3), Vector3(2.4, LOW_HEIGHT, 0.7), LOW)
	_box(Vector3(-6, 0.5, 3), Vector3(2, 1.0, 2), LOW)
	# ジャンプで登る段差: 低い台と、2段の階段状の台
	_box(Vector3(2.5, STEP_HEIGHT / 2, -6), Vector3(1.6, STEP_HEIGHT, 1.6), STEP)
	_box(Vector3(-9.5, STEP_HEIGHT / 2, 0), Vector3(2, STEP_HEIGHT, 2), STEP)
	_box(Vector3(-9.5, STEP_HEIGHT, -1.6), Vector3(2, STEP_HEIGHT * 2, 1.2), STEP)
	# しゃがみでくぐる梁
	_box(Vector3(9.5, 2.15, 0), Vector3(5, 1.7, 1.5), HARD)
	# 5mごとの距離線(走りの確認用)
	for i in range(-2, 3):
		_box(Vector3(i * 5.0, 0.002, 6.5), Vector3(0.06, 0.01, 2.6), Color.WHITE, false)

	# 撃ち抜ける木の壁。厚みで威力の落ち方が違う
	var x := 7.0
	for cm: int in [5, 10, 20]:
		_box(Vector3(x, 1.1, -4.5), Vector3(1.3, 2.2, cm / 100.0), WOOD, true, 1.0)
		_sign("木 %dcm" % cm, Vector3(x, 2.4, -4.5))
		_dummy_at(Vector3(x, 0, -6), 1.65, 0.0)
		x += 1.7
	# 長い射線の両端(初期位置から11m、端から端まで約22m)
	_dummy_at(Vector3(11, 0, 6.5), 1.65, 0.0, -PI / 2)
	_dummy_at(Vector3(-11, 0, 6.5), 1.65, 0.0, PI / 2)
	# 左右に動く的
	_dummy_at(Vector3(1, 0, -7.4), 1.65, 0.0).strafe = 6.0

	_dummy_at(Vector3(-9, 0, -6), 1.65, 0.0)
	_dummy_at(Vector3(-7.5, 0, -6), 1.05, 0.0)
	_dummy_at(Vector3(-6, 0, -6), 1.65, 1.0)

	# 盾を構えた的。殴ると盾がのけぞる
	var guarded := _dummy_at(Vector3(10, 0, 3.4), 1.65, 0.0, 1.9)
	guarded.guard = 1.0
	guarded.apply_pose()

	title = "射撃場"
	spawns = [Transform3D(Basis.IDENTITY, Vector3(0, 0.01, 6.5)), Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.01, -3.5))]
	_light()

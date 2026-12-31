extends "res://scripts/map/map_base.gd"
## 長屋。48m x 32m。薄い板でできた家が並び、足音を聞いて壁ごと撃てる。
## 茶色い板は撃ち抜ける。灰色の柱と石垣、青いコンテナは撃ち抜けない。

const T := PLANK
const H := 2.5       # 家の壁の高さ
const POST := 0.4    # 角の柱


func _ready() -> void:
	title = "長屋"
	_shell(Vector2(48, 32), 3.6, 21.6, 4.4)

	# ---- 陣地の前の石垣。撃ち抜けないので、開始直後は安全
	_pair(-18.4, -18.0, -16.0, -13.6, H, HARD)
	_pair(-18.4, -18.0, -11.0, -4.4, H, HARD)
	_pair(-18.4, -18.0, -1.8, 5.0, H, HARD)
	_pair(-18.4, -18.0, 7.6, 12.0, H, HARD)
	_pair(-18.4, -18.0, 14.6, 16.0, H, HARD)

	# ---- 家が3軒ずつ
	_house(-15.0, -7.6, -3.4, 4.2, 1.6)
	_house(-13.6, -6.6, 7.4, 13.4, 10.4)
	_house(-14.6, -8.6, -13.2, -7.0, -10.2)

	# ---- エリア: 板のついたてと、低い石垣
	_plank(-2.9, -0.5, -2.2, -2.2 + T, 2.2)
	_plank(-3.4, -3.4 + T, 0.6, 3.2, 2.2)
	_pair(-1.1, 1.1, -0.2, 0.2, LOW_HEIGHT, LOW)
	_pair(-0.35, 0.35, -0.45, 0.45, H, HARD)  # 真ん中の柱
	_pair(-1.8, -0.6, 3.4, 3.8, LOW_HEIGHT, LOW)
	_zone(4.8)

	# ---- 南北の道
	_pair(-3.2, -0.6, -14.6, -11.4, 2.4, METAL)
	_pair(0.4, 1.6, -9.6, -4.8, 2.4, METAL)
	_pair(-5.8, -4.4, -4.5, -3.1, 2.4, HARD)
	_plank(-5.4, -5.4 + T, -9.4, -6.2, 2.2)
	_plank(-3.6, -0.8, -6.6, -6.6 + T, 2.2)
	_pair(-4.6, -2.4, 12.0, 12.4, LOW_HEIGHT, LOW)
	_vehicle(BIKE, Vector3(-5.0, 0, 5.6), 60)
	_light()


## 板の家。東西に出入口と窓、南北に出入口。door は東西の出入口の位置(z)
func _house(x0: float, x1: float, z0: float, z1: float, door: float) -> void:
	for x: float in [x0, x1 - POST]:
		for z: float in [z0, z1 - POST]:
			_pair(x, x + POST, z, z + POST, H, HARD)
	var a := z0 + POST
	var b := z1 - POST
	for x: float in [x0 + 0.15, x1 - 0.15 - T]:
		var gap := door if x < x0 + 1.0 else z0 + z1 - door  # 出入口どうしを一直線にしない
		_plank(x, x + T, a, gap - 0.7, H)
		_plank_window(x, x + T, gap - 0.7, gap + 0.7, 0.0, 2.2, H)
		_plank(x, x + T, gap + 0.7, b, H)
	var middle := (x0 + x1) / 2.0
	for z: float in [z0 + 0.15, z1 - 0.15 - T]:
		var gap := middle - 1.6 if z < z0 + 1.0 else middle + 1.6
		_plank(x0 + POST, gap - 0.7, z, z + T, H)
		_plank_window(gap - 0.7, gap + 0.7, z, z + T, 0.0, 2.2, H)
		_plank(gap + 0.7, x1 - POST, z, z + T, H)
	# 中の仕切りと、撃ち抜けない家具
	_plank(middle, middle + T, (z0 + z1) / 2 - 1.5, (z0 + z1) / 2 + 1.5, H)
	_pair(x0 + 1.4, x0 + 2.4, z1 - 1.6, z1 - 1.1, 1.2, METAL)


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(12.4, 0, 1.6), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(9.0, 0, -11.6), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(4.0, 0, -1.9), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(11.0, 0, 9.0), 1.05, 0.0, PI / 2)

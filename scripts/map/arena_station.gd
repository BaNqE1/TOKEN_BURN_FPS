extends "res://scripts/map/map_base.gd"
## 駅。56m x 34m。一段高いホームの両側に木造の電車が止まっている。ホームの真ん中がエリア。
## 電車は通り抜けられ、腰から上の板は撃ち抜ける。床下は鉄で撃ち抜けない。

const DECK := 1.0     # ホームと、電車の床の高さ
const T := PLANK
const CAR := 2.4      # 電車の壁の高さ(床から)
const ROOF := Color(0.42, 0.22, 0.16)


func _ready() -> void:
	title = "駅"
	_shell(Vector2(56, 34), 3.6, 25.6, 4.4)

	# ---- ホーム。端は坂
	_box(Vector3(0, DECK / 2, 0), Vector3(11.0, DECK, 22.0), DECK_COLOR)
	_ramp(-5.0, -1.4, -15.0, -11.0, DECK, Vector2(0, 1))
	_pair(-1.0, 1.0, -11.0, -7.9, 2.4, METAL, 0.0, DECK)  # 売店
	_pair(-3.9, -3.3, 0.0, 0.8, 2.6, HARD, 0.0, DECK)
	_pair(-3.6, -1.4, -6.6, -6.2, LOW_HEIGHT, LOW, 0.0, DECK)
	_pair(-1.1, 1.1, -0.2, 0.2, LOW_HEIGHT, LOW, 0.0, DECK)
	_plank(-3.2, -3.2 + T, -3.4, -0.8, 2.2, DECK)
	_plank(-2.2, -0.4, 3.0, 3.0 + T, 2.2, DECK)
	_zone(4.6, [Vector3(0, DECK, 0)] as Array[Vector3])
	_car()

	# ---- 駅舎。陣地とホームの間をふさぐ
	_pair(-21.6, -19.6, -17.0, -13.8, 2.8, HARD)
	_pair(-21.6, -19.6, -11.0, -3.2, 2.8, HARD)
	_pair(-21.6, -19.6, -0.4, 6.4, 2.8, HARD)
	_pair(-21.6, -19.6, 9.2, 13.2, 2.8, HARD)
	_pair(-21.6, -19.6, 15.4, 17.0, 2.8, HARD)

	# ---- 駅前: 待合の板壁と荷物
	_plank(-16.4, -16.4 + T, -4.4, -0.4, 2.3)
	_plank(-16.4, -13.8, 3.6, 3.6 + T, 2.3)
	_plank(-15.6, -15.6 + T, 7.0, 10.4, 2.3)
	_pair(-14.6, -12.6, -10.6, -8.4, 2.4, METAL)
	_pair(-13.6, -13.2, -2.0, 0.6, LOW_HEIGHT, LOW)
	_pair(-8.6, -6.2, -15.4, -12.3, 2.4, METAL)
	_pair(-12.0, -9.8, 13.6, 14.0, LOW_HEIGHT, LOW)
	_vehicle(BIKE, Vector3(-15.0, 0, 13.0), 40)
	_vehicle(BIKE, Vector3(-1.0, 0, -15.6), 90)
	_light()


## 西の電車。x -9.0..-6.2, z -9..9。両側に扉が3つずつ
func _car() -> void:
	const W := -9.0
	const E := -6.2
	_pair(W, E, -9.0, 9.0, DECK, METAL)
	_pair(E, -5.5, -9.0, 9.0, 0.12, DECK_COLOR, 0.0, DECK - 0.12)  # ホームとのすき間をうめる
	_ramp(W - 3.4, W, 3.2, 4.8, DECK, Vector2(1, 0))
	_ramp(W - 3.4, W, -6.8, -5.2, DECK, Vector2(1, 0))
	for x: float in [W, E - T]:
		_side(x, [-6.0, 4.0] if x == W else [-3.4, 1.2, 7.0])
	for z: float in [-9.0, 9.0 - T]:
		_plank(W, E, z, z + T, CAR, DECK)
	for x: float in [W, E - 0.2]:  # 角の鉄の柱
		for z: float in [-9.0, 8.8]:
			_pair(x, x + 0.2, z, z + 0.2, CAR, METAL, 0.0, DECK)
	_pair(W, E, -9.0, 9.0, 0.15, ROOF, 0.0, DECK + CAR)
	_plank(W + 0.7, W + 2.8, -1.0, -1.0 + T, CAR, DECK)  # 車内の仕切り。西の端だけ通れる


## 電車の横の壁。扉の間は、腰から上が窓
func _side(x: float, doors: Array) -> void:
	var from := -9.0 + T
	for door: float in doors + [99.0]:
		var to: float = minf(door - 0.75, 9.0 - T)
		_plank(x, x + T, from, from + 0.5, CAR, DECK)
		_plank_window(x, x + T, from + 0.5, to - 0.5, 1.05, 1.95, CAR, DECK)
		_plank(x, x + T, to - 0.5, to, CAR, DECK)
		if door < 90.0:
			_plank(x, x + T, door - 0.75, door + 0.75, CAR - 2.15, DECK + 2.15)
			from = door + 0.75


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(7.6, DECK, -5.4), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(7.6, DECK, 4.6), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(3.6, DECK, 2.0), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(14.6, 0, 1.6), 1.65, 0.0, PI / 2)

extends "res://scripts/map/arena_office.gd"
## キヴォトスの学園(ブルーアーカイブのテーマ)。48m x 32m。2階建ての校舎が2棟、中庭をはさんで向かい合い、渡り廊下でつながる。
## 仕掛け: 1) 時刻どおりに通りを往復する無人の路面電車  2) スイッチで6秒張れる光の盾  3) 横へ滑る黒板の抜け道
## 壁、窓、床、手すりの作り方は arena_office.gd のものを使う。

const Parts := preload("res://scripts/map/academy_props.gd")
const Tram := preload("res://scripts/map/academy_tram.gd")
const Shield := preload("res://scripts/map/academy_shield.gd")

const BRICK := Color(0.86, 0.87, 0.87)   # 校舎の外壁
const ROOM := Color(0.86, 0.87, 0.85)
const ROOFING := Color(0.3, 0.47, 0.55)
const PAVE := Color(0.6, 0.6, 0.58)
const ROAD := Color(0.33, 0.35, 0.39)
const LINE := Color(0.85, 0.85, 0.82)
const TILE := Color(0.57, 0.5, 0.4)
const BOARD := Color(0.13, 0.33, 0.28)
const LANE := 13.6       # 線路の z
const HALL := -5.6       # 教室と廊下の間の壁の z
const SHIELD_TIME := 6.0

var _hands: Array[Node3D] = []


func _ready() -> void:
	title = "キヴォトス学園"
	Parts.register()
	_shell(Vector2(48, 32), 3.6, 21.6, 4.0)
	_school(0.0, UP)
	_school(UP, TOP - UP)
	_floors_and_stairs()
	_shop()
	_courtyard()
	_streets()
	_furnish()
	for side: int in [1, -1]:
		var tram := Tram.new()
		tram.map = self
		tram.side = side
		tram.lane = -LANE
		add_child(tram)
	_zone(3.5)
	_far_away()
	_light()


func _process(_delta: float) -> void:
	for hand in _hands:  # 60秒で1周。15秒の朱色の目盛りで、中央が開く
		hand.rotation.z = -time * TAU / 60.0


## 校舎の1つの階。北の棟を作ると、_pair が南の棟も作る。x -13..4, z -10..-3.5
func _school(base: float, height: float) -> void:
	var ground := base == 0.0
	_run(false, -12.875, base, height, BRICK, [[-10, -8.8, "w"], [-8.8, -6.6, "w" if ground else "g"], [-6.6, -5.4, "w"], [-5.4, -3.9, "d" if ground else "g"], [-3.9, -3.5, "w"]])
	_run(false, 3.875, base, height, BRICK, [[-10, -5.4, "w"], [-5.4, -3.9, "d"], [-3.9, -3.5, "w"]])
	if ground:
		_run(true, -9.875, base, height, BRICK, [[-12.75, -11.3, "w"], [-11.3, -7.9, "g"], [-7.9, -6.6, "w"], [-6.6, -5.0, "d"], [-5.0, -3.6, "w"], [-3.6, -0.2, "g"], [-0.2, 1.0, "w"], [1.0, 2.5, "d"], [2.5, 3.75, "w"]])
		_run(true, -3.625, base, height, BRICK, [[-12.75, -11.5, "w"], [-11.5, -8.1, "g"], [-8.1, -7.0, "w"], [-7.0, -5.4, "d"], [-5.4, -4.4, "w"], [-4.4, -1.6, "g"], [-1.6, 1.6, "w"], [1.6, 3.1, "d"], [3.1, 3.75, "w"]])
	else:
		_run(true, -9.875, base, height, BRICK, [[-12.75, -11.3, "w"], [-11.3, -7.9, "g"], [-7.9, -7.0, "w"], [-7.0, -5.2, "g"], [-5.2, -3.4, "w"], [-3.4, 2.6, "g"], [2.6, 3.75, "w"]])
		_run(true, -3.625, base, height, BRICK, [[-12.75, -11.8, "w"], [-11.8, -6.9, "g"], [-6.9, -5.8, "w"], [-5.8, -2.3, "g"], [-2.3, -1.3, "w"], [-1.3, 1.3, "d"], [1.3, 3.75, "w"]])
	var inside := height - SLAB if ground else height
	_run(true, HALL, base, inside, ROOM, [[-12.75, -11.4, "w"], [-11.4, -9.9, "d"], [-9.9, -8.8, "w"], [-8.8, -6.2, "g"], [-6.2, -3.3, "w"], [-3.3, -1.8, "d"], [-1.8, 0.1, "w"], [0.1, 2.7, "g"], [2.7, 3.75, "w"]])
	# 2つの教室の間の壁。穴を黒板がふさぐ
	_run(false, -4.5, base, inside, ROOM, [[-9.75, -9.5, "w"], [-9.5, -8.0, "d"], [-8.0, HALL - T / 2, "w"]])
	_blackboard(base)


## 黒板。F か弾で横へ滑り、隣の教室への抜け道が開く。もう一度 F で閉まる
func _blackboard(base: float) -> void:
	for side: int in [1, -1]:
		var size := Vector3(0.1, 2.28, 1.6)
		var index := _make_door(Vector3(-4.3 * side, base + 1.14, -8.75 * side), size, Vector3(0, 0, 1.62 * side), Parts.OAK.darkened(0.25), 0.0, false)
		doors[index].set_meta("hatch", uses.size())
		for face: int in [1, -1]:
			var x := 0.052 * face
			_part(doors[index], Vector3(x, 0.38, 0), Vector3(0.012, 1.2, 1.5), BOARD)
			_part(doors[index], Vector3(x * 1.3, -0.26, 0), Vector3(0.05, 0.04, 1.5), Parts.STEEL)
			var chalk := Label3D.new()
			chalk.text = ["日直  そら\n撃っても、ひらく", "本日の時間割\n体育 体育 避難訓練"][0 if base == 0.0 else 1]
			chalk.font_size = 40
			chalk.pixel_size = 0.0035
			chalk.outline_size = 0
			chalk.modulate = Color(0.93, 0.94, 0.88)
			chalk.double_sided = false
			chalk.position = Vector3(x * 1.25, 0.45, 0)
			chalk.rotation.y = PI / 2 * face
			doors[index].add_child(chalk)
		uses.append({"at": [Vector3(-4.4 * side, base + 1.3, -8.75 * side)], "doors": [index], "name": "黒板", "shoot": true,
				"texts": ["黒板をずらす", "黒板を戻す"]})


## 動くものに付ける、見た目だけの箱
func _part(to: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = StandardMaterial3D.new()
	mesh.material.albedo_color = color
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = at
	to.add_child(visual)


func _floors_and_stairs() -> void:
	var holes := [[-8.6, -7.7], [1.0, -7.7]]
	_floor_with_hole(-12.75, -4.5, -9.75, HALL, -8.6, -7.7)
	_floor_with_hole(-4.5, 3.75, -9.75, HALL, 1.0, -7.7)
	_slab(-12.75, 3.75, HALL, -3.75)
	for y: float in [0.0, UP]:
		_carpet(-12.75, 3.75, -9.75, HALL, TILE, y, holes if y > 0.0 else [])
		_carpet(-12.75, 3.75, HALL, -3.75, Color(0.47, 0.55, 0.57), y)
	_carpet(-12.75, 3.75, -9.75, HALL, CEILING, UP - SLAB - 0.004, holes)
	_carpet(-12.75, 3.75, HALL, -3.75, CEILING, UP - SLAB - 0.004)
	_carpet(-12.75, 3.75, -9.75, -3.75, CEILING, TOP - 0.004)
	_pair(-13.3, 4.3, -10.3, -3.2, 0.2, ROOFING, 0.0, TOP)
	for side: int in [1, -1]:  # 外壁の、階の境の帯
		for z: float in [-10.01, -3.49]:
			_box(Vector3(-4.5 * side, 2.8, z * side), Vector3(17.02, 0.28, 0.03), Parts.AQUA, false)
	# 校舎の横の階段。通りから2階の廊下へ上る
	_ramp(4.0, 5.5, -11.4, -5.4, UP, Vector2(0, 1))
	_pair(4.0, 5.5, -5.4, -3.5, SLAB, DECK_COLOR, 0.0, UP - SLAB)
	_rail(5.4, 5.5, -5.4, -3.5)
	_rail(4.0, 5.4, -3.6, -3.5)
	for i in 15:
		for side: int in [1, -1]:
			_box(Vector3(4.75 * side, 0.2 + i * 0.2 + 0.004, (-11.0 + i * 0.4) * side), Vector3(1.47, 0.03, 0.05), METAL_TRIM, false)
	# 通りの上のひさし。窓から出て、電車の屋根へ飛び移れる
	_pair(-3.6, 2.9, -11.3, -10.0, 0.15, ROOFING, 0.0, UP - 0.15)
	# 渡り廊下。下の壁画の柱が、中庭の端から端への見通しを切る
	_box(Vector3(0, UP - SLAB / 2, 0), Vector3(2.6, SLAB, 7.0), DECK_COLOR)
	_rail(-1.3, -1.2, -3.5, 3.5)
	_box(Vector3(0, (UP - SLAB) / 2, 0), Vector3(0.6, UP - SLAB, 2.0), ROOFING)
	for side: int in [1, -1]:
		for i in 3:
			_box(Vector3(0.305 * side, 0.7 + i * 0.6, (0.5 - i * 0.5) * side), Vector3(0.012, 0.42, 0.42), [Parts.GOLD, Parts.PINK, Parts.CREAM][i], false)


## 商店。1階だけ。x 7..13, z -10..-4
func _shop() -> void:
	_run(false, 7.125, 0, UP, Parts.CREAM, [[-10, -4, "w"]])
	_run(false, 12.875, 0, UP, Parts.CREAM, [[-10, -7.6, "w"], [-7.6, -6.1, "d"], [-6.1, -4, "w"]])
	_run(true, -9.875, 0, UP, Parts.CREAM, [[7.25, 8.4, "w"], [8.4, 9.9, "d"], [9.9, 12.75, "w"]])
	_run(true, -4.125, 0, UP, Parts.CREAM, [[7.25, 7.6, "w"], [7.6, 10.4, "g"], [10.4, 10.7, "w"], [10.7, 12.2, "d"], [12.2, 12.75, "w"]])
	_pair(6.8, 13.2, -10.2, -3.8, 0.2, ROOFING, 0.0, UP)
	_carpet(7.25, 12.75, -9.75, -4.25, Color(0.7, 0.7, 0.66))
	_carpet(7.25, 12.75, -9.75, -4.25, CEILING, UP - 0.004)
	for i in 12:  # しま模様の日よけ
		var color: Color = Parts.CORAL if i % 2 == 0 else Parts.CREAM
		_pair(7.0 + i * 0.5, 7.5 + i * 0.5, -4.0, -3.3, 0.1, color, 0.0, 2.55)
	_letters("エンジェル24", 10.0, 2.85, -3.78, 0, 90)
	_prop("snacks", 9.3, -6.0)
	_prop("snacks", 9.3, -7.7)
	_prop("till", 11.9, -9.1, 180)
	_prop("fridge", 7.55, -7.4, 90)
	_lamps(UP, [Vector2(9, -6.8), Vector2(11.4, -6.8)])


func _courtyard() -> void:
	_carpet(-13, 13, -3.5, 3.5, PAVE)
	# 中庭の門
	_pair(-11.2, -10.8, -1.0, 4.0, UP, BRICK)
	_pair(-11.3, -10.7, -1.0, 4.0, 0.15, ROOFING, 0.0, UP)
	# エリアの中の、しゃがむと隠れられる花壇
	_prop("flowerbed", -2.2, 2.2)
	_prop("flowerbed", -2.4, -1.5, 90)
	_prop("blossom", -8.6, 2.6)
	_prop("bench", -8.4, -2.9)
	# 光の盾。中央の西と東に1枚ずつ。スイッチは両側から押せる
	for side: int in [1, -1]:
		var shield := Shield.new()
		shield.size = Vector3(0.06, 2.4, 3.0)
		shield.closed_at = Vector3(-4.9 * side, 1.25, -0.6 * side)
		add_child(shield)
		doors.append(shield)
		uses.append({"at": [Vector3(-4.9 * side, 1.2, 1.15 * side)], "doors": [doors.size() - 1], "name": "光の盾",
				"texts": ["光の盾を張る(%d秒)" % SHIELD_TIME, "光の盾を消す"], "hold": SHIELD_TIME})
		_box(Vector3(-4.9 * side, 0.02, -0.6 * side), Vector3(0.14, 0.04, 3.1), Parts.GOLD, false)
	_prop("beam_post", -4.9, 1.15)


func _streets() -> void:
	# 車道、線路、横断歩道
	_carpet(-14.8, 14.8, -15.2, -12.0, ROAD)
	for z: float in [-LANE - 0.6, -LANE + 0.6]:
		_carpet(-13.2, 13.2, z - 0.05, z + 0.05, Color(0.55, 0.57, 0.6), 0.002)
	for x: float in [-9.8, 6.3]:
		for i in 5:
			_carpet(x + i * 0.75, x + 0.4 + i * 0.75, -15.1, -12.1, LINE, 0.001)
	# 通りの端の門。互い違いに空けて、端から端までは見通せない
	_pair(-15.15, -14.85, -16, -11.2, UP, BRICK)
	_pair(14.85, 15.15, -13.5, -9.0, UP, BRICK)
	_pair(-12.5, -11.5, -11.8, -10, 2.7, BRICK)
	_prop("street_stop", -7.2, -15.5)
	_prop("street_stop", 10.0, -15.5)
	_prop("soda", -6.0, -15.6)
	_prop("soda", 3.3, -10.4, 180)
	_prop("bench", -8.7, -15.65)
	_prop("bench", 8.4, -15.65)
	_prop("plant", -0.5, -15.6)
	for side: int in [1, -1]:  # 外周の塀の帯と笠木
		for band: Array in [[0.3, 0.6, ROOFING], [3.25, 0.25, Parts.CREAM], [3.63, 0.12, ROOFING]]:
			_box(Vector3(0, band[0], -15.985 * side), Vector3(48, band[1], 0.04), band[2], false)
			_box(Vector3(-23.985 * side, band[0], 0), Vector3(0.04, band[1], 32), band[2], false)
	# 校門の前。陣地のすぐ外
	_pair(-17.9, -17.5, -7.4, -4.4, 1.1, HEDGE)
	_pair(-17.9, -17.5, 4.4, 7.4, 1.1, HEDGE)
	_pair(-16.6, -16.2, -3.3, 1.6, 1.1, HEDGE)
	# 廊下の扉の前の掲示板。中庭ごしに、反対の陣地から廊下を見通せないようにする
	_pair(-14.65, -14.45, -5.8, -3.6, 2.4, ROOFING)
	for i in 4:
		for side: int in [1, -1]:
			_box(Vector3(-14.66 * side, 1.5 + 0.12 * (i % 2), (-5.45 + i * 0.5) * side), Vector3(0.012, 0.5, 0.36), [Parts.CREAM, Parts.PINK, Parts.GOLD, Parts.CREAM][i], false)
	_prop("blossom", -18.6, -10.6)
	_prop("blossom", -18.6, 10.6)
	_prop("blossom", -14.3, 2.9)
	_prop("streetlight", -18.2, -3.2)
	_prop("streetlight", -18.2, 3.2)
	_prop("bench", -23.4, 7.0, 90)
	_vehicle(BIKE, Vector3(-16.8, 0, 13.2), 20)


func _furnish() -> void:
	for y: float in [0.0, UP]:
		# 教室。机は黒板を向く。落とし戸の上と下は空けておく
		for spot: Vector2 in [Vector2(-10.9, -7.6), Vector2(-11.9, -8.9), Vector2(-6.8, -6.6), Vector2(-6.9, -7.8), Vector2(-12.1, -7.3)]:
			_prop("school_desk", spot.x, spot.y, -90, y)
		for spot: Vector2 in [Vector2(-1.0, -9.2), Vector2(-1.2, -8.1), Vector2(-1.0, -7.1), Vector2(2.9, -6.4), Vector2(2.9, -8.9)]:
			_prop("school_desk", spot.x, spot.y, 90, y)
		_prop("lectern", -3.2, -7.1, 90, y)
		_prop("clock", -5.5, -9.74, 0, y + 2.3)
		_prop("lockers", -4.7, HALL + 0.36, 0, y)
		_lamps(UP - SLAB if y == 0.0 else TOP, [Vector2(-10.6, -7.7), Vector2(-6.6, -7.7), Vector2(-1.8, -7.7), Vector2(2.6, -7.7), Vector2(-10, -4.6), Vector2(-4, -4.6), Vector2(1, -4.6)])
	_prop("plant", -12.4, -6.1)
	_prop("plant", -12.4, -6.1, 0, UP)
	_prop("plant", 3.4, -3.95, 0, UP)
	_letters("1-A", -10.6, 2.52, HALL + 0.13, 0, 70)
	_letters("1-B", -2.5, 2.52, HALL + 0.13, 0, 70)
	_letters("2-A", -10.6, UP + 2.55, HALL + 0.13, 0, 70)
	_letters("2-B", -2.5, UP + 2.55, HALL + 0.13, 0, 70)


## 見た目だけの遠景。時計塔の針は、ラウンドの時間を指す
func _far_away() -> void:
	_letters("キヴォトス学園", -13.02, 3.0, -7.7, -90, 130)
	add_child(Parts.make("clouds"))
	_sky_ring()
	for side: int in [1, -1]:
		var tower := Parts.make("clock_tower")
		tower.position = Vector3(6 * side, -2, -34 * side)
		tower.rotation.y = 0.0 if side == 1 else PI
		add_child(tower)
		var hand := Node3D.new()
		hand.position = Vector3(0, 16.6, 2.82)
		_part(hand, Vector3(0, 0.8, 0), Vector3(0.18, 2.2, 0.05), Parts.NAVY)
		tower.add_child(hand)
		_hands.append(hand)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 13:
		var tall := rng.randf_range(6, 15)
		var wide := rng.randf_range(4.0, 6.5)
		var x := -42 + i * 7.0
		var deep := 29 + rng.randf() * 12
		for side: int in [1, -1]:
			if absf(x - 6) > 6:
				_house(Vector3(x * side, -2, -deep * side), Vector3(wide, tall, 6), i)
			if i < 7:
				_house(Vector3((-40 - i % 3 * 4) * side, -2, (-24 + i * 8) * side), Vector3(6, tall, wide), i + 1)


## 空に浮かぶ、大きな光の輪。見た目だけ
func _sky_ring() -> void:
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(0.9, 0.98, 1.0, 0.75)
	glow.disable_fog = true
	var center := Node3D.new()
	center.position = Vector3(0, 95, 0)
	add_child(center)
	for ring: Array in [[150.0, 1.5], [141.0, 0.5], [104.0, 0.9], [60.0, 0.5]]:
		var mesh := TorusMesh.new()
		mesh.outer_radius = ring[0]
		mesh.inner_radius = ring[0] - ring[1] * 2.0
		mesh.rings = 96
		mesh.ring_segments = 6
		mesh.material = glow
		var visual := MeshInstance3D.new()
		visual.mesh = mesh
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		center.add_child(visual)
	for i in 12:  # 内と外の輪をつなぐ光の目盛り
		var mark := BoxMesh.new()
		mark.size = Vector3(1.2, 0.6, 34.0 if i % 3 == 0 else 9.0)
		mark.material = glow
		var visual := MeshInstance3D.new()
		visual.mesh = mark
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.position = Vector3(0, 0, 121.0 if i % 3 == 0 else 134.0).rotated(Vector3.UP, i * TAU / 12)
		visual.rotation.y = i * TAU / 12
		center.add_child(visual)


func _house(at: Vector3, size: Vector3, i: int) -> void:
	_box(at + Vector3.UP * size.y / 2, size, Color(0.86, 0.87, 0.86).darkened(0.06 * (i % 3)), false)
	_box(at + Vector3.UP * (size.y + 0.3), Vector3(size.x + 0.6, 0.6, size.z + 0.6), [ROOFING, Parts.CORAL, Parts.GOLD][i % 3], false)
	for floor in int(size.y / 3.0) - 1:
		_box(at + Vector3.UP * (3.4 + floor * 3.0), Vector3(size.x + 0.05, 1.1, size.z + 0.05), Color(0.45, 0.6, 0.7), false)


func _light() -> void:
	super()
	var env: Environment = (get_child(get_child_count() - 1) as WorldEnvironment).environment
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.2, 0.5, 0.86)
	sky.sky_horizon_color = Color(0.74, 0.88, 0.96)
	sky.ground_horizon_color = Color(0.74, 0.88, 0.96)
	sky.ground_bottom_color = Color(0.5, 0.62, 0.68)
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(-2.0, UP, -4.6), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(6.5, UP, 7.2), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(2.6, 0, 1.0), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(6.2, 0, -7.0), 1.65, 0.0, PI / 2)

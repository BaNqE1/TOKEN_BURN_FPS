extends "res://scripts/map/arena_office.gd"
## トークン焼却場。40m x 28m。道は3本で、どの道も役割が違う。
##   左=サーバールーム(棚の間の近距離) / 中央=炉のホール / 右=ベルト(箱の陰に隠れて前へ運ばれる)。上には監視室と渡り廊下。
## 仕掛け: 15秒で沈む炉の隔壁 / 流れるベルトと箱 / 回る換気扇 / 撃つと崩れるコインの水槽 / くぐれるシャッター / 落とし戸。

const Parts := preload("res://scripts/map/burner_props.gd")
const Belt := preload("res://scripts/map/burner_belt.gd")
const Vault := preload("res://scripts/map/burner_vault.gd")
const Tank := preload("res://scripts/map/burner_tank.gd")

const COOL := Color(0.5, 0.56, 0.63)       # サーバールームの壁
const WARM := Color(0.6, 0.56, 0.5)        # 搬入口の壁
const HALL := Color(0.56, 0.57, 0.6)
const GAP := 1.4                           # シャッターの下の隙間。しゃがみとスライディングで通れる
const FAN := Vector3(-8.2, 1.5, -6.5)
const FAN_SPEED := 1.5

var _trim := Parts.new()
var _fans: Array[Node3D] = []
var _boards: Array[Label3D] = []
var _tanks: Array[Node3D] = []
var _shown := ""


func _ready() -> void:
	title = "トークン焼却場"
	_shell(Vector2(40, 28), 5.8, 18.3, 4.6)
	_walls()
	_upper()
	_stairs()
	_floors_and_trim()
	_machines()
	_furnish()
	_zone(3.7)
	_long_match()
	_signs()
	var trims: Mesh = _trim._finish()[0]
	for side: int in [0, 1]:
		var each := MeshInstance3D.new()
		each.mesh = trims
		each.rotation.y = PI * side
		add_child(each)
	_light()


func _prop(kind: String, x: float, z: float, turn := 0.0, y := 0.0) -> void:
	super(Parts.named(kind), x, z, turn, y)


## arena_office.gd の種類に、k=コインの水槽 s=半分開いたシャッター n=換気扇の穴 を足す
func _run(along_x: bool, at: float, base: float, height: float, color: Color, parts: Array) -> void:
	super(along_x, at, base, height, color, parts)
	for p: Array in parts:
		var x0: float = p[0] if along_x else at - T / 2
		var x1: float = p[1] if along_x else at + T / 2
		var z0: float = at - T / 2 if along_x else p[0]
		var z1: float = at + T / 2 if along_x else p[1]
		var mid := Vector3((x0 + x1) / 2, 0, (z0 + z1) / 2)
		match p[2]:
			"k":
				_pair(x0, x1, z0, z1, SILL, Parts.PLATE, 0.0, base)
				_pair(x0, x1, z0, z1, height - LINTEL, color, 0.0, base + LINTEL)
				_tank(mid + Vector3.UP * (base + (SILL + LINTEL) / 2), Vector3(x1 - x0, LINTEL - SILL, 0.14) if along_x else Vector3(0.14, LINTEL - SILL, z1 - z0))
			"s":
				_pair(x0, x1, at - 0.05, at + 0.05, height - GAP, Parts.PALE.darkened(0.15), 0.0, base + GAP)
				for i in 8:
					_trim.box(Vector3(mid.x, base + GAP + 0.1 + i * 0.17, at), Vector3(x1 - x0, 0.03, 0.13), Parts.PLATE, Vector3.ZERO, false)
				_trim.stripes(Vector3(mid.x, base + GAP + 0.07, at), x1 - x0, 0.14, 0.16)
			"n":
				_pair(x0, x1, z0, z1, FAN.y - 1.15, color, 0.0, base)
				_pair(x0, x1, z0, z1, height - FAN.y - 1.15, color, 0.0, base + FAN.y + 1.15)
		if p[2] in ["w", "g", "k"]:
			_band(x0, x1, z0, z1, base, 0.22, Parts.DARK)
		if p[2] != "s":
			_band(x0, x1, z0, z1, base + height - 0.14, 0.14, Parts.PLATE)
		if p[2] == "d":  # 出入口の上の、行き先の色
			_trim.glow(mid + Vector3.UP * (base + 2.42), Vector3(x1 - x0 - 0.3, 0.07, T + 0.04) if along_x else Vector3(T + 0.04, 0.07, z1 - z0 - 0.3), Parts.ICE if color == COOL else Parts.FIRE if color == WARM else Parts.BULB)


func _band(x0: float, x1: float, z0: float, z1: float, y: float, tall: float, color: Color) -> void:
	_trim.box(Vector3((x0 + x1) / 2, y + tall / 2, (z0 + z1) / 2), Vector3(x1 - x0 + 0.02, tall, z1 - z0 + 0.03), color, Vector3.ZERO, false)


func _tank(at: Vector3, area: Vector3) -> void:
	for side: int in [1, -1]:
		var each := Tank.new()
		each.position = at * Vector3(side, 1, side)
		each.size = area
		each.set_meta("breakable", breakables.size())
		breakables.append(each)
		_tanks.append(each)
		add_child(each)


# ---- 壁。西の陣地から見て左(北)がサーバールーム、北東が搬入口 ----

func _walls() -> void:
	# 陣地との境。出口は4つ+階段
	_run(false, -15.3, 0, UP, HALL, [[-14, -13, "w"], [-13, -11.4, "d"], [-11.4, -5.6, "w"], [-5.6, -4.0, "d"], [-4.0, 3.0, "w"], [3.0, 4.6, "d"], [4.6, 9.6, "w"], [9.6, 12.2, "d"], [12.2, 14, "w"]])
	_run(false, -15.3, UP, TOP - UP, HALL, [[-14, -11.3, "w"], [-11.3, -9.9, "d"], [-9.9, 14, "w"]])
	# ホールとの境
	_run(true, -6.5, 0, UP, COOL, [[-15.175, -13.4, "w"], [-13.4, -11.8, "d"], [-11.8, -9.35, "w"], [-9.35, -7.05, "n"], [-7.05, -3.0, "w"], [-3.0, -1.4, "d"], [-1.4, 0.125, "w"]])
	_run(true, -6.5, 0, UP, WARM, [[0.125, 3.0, "w"], [3.0, 5.8, "s"], [5.8, 15.175, "w"]])
	_run(true, -6.5, UP, TOP - UP, COOL, [[-15.175, -13.6, "w"], [-13.6, -10.8, "g"], [-10.8, -8.8, "w"], [-8.8, -6.0, "g"], [-6.0, -4.2, "w"], [-4.2, -1.2, "g"], [-1.2, 0.125, "w"]])
	_run(true, -6.5, UP, TOP - UP, WARM, [[8.2, 15.175, "w"]])
	# サーバールームと搬入口の境。水槽を割ると、ベルトから飛び込める
	_run(false, 0, 0, UP - SLAB, COOL, [[-14, -12.9, "w"], [-12.9, -10.1, "k"], [-10.1, -9.2, "w"], [-9.2, -7.6, "d"], [-7.6, -6.625, "w"]])
	_run(false, 0, UP, TOP - UP, COOL, [[-14, -12.8, "w"], [-12.8, -9.6, "g"], [-9.6, -8.0, "w"], [-8.0, -6.625, "d"]])
	# ロビーと炉の間の、コインの壁
	_run(false, -10.6, 0, 2.9, HALL, [[-2.5, -2.2, "w"], [-2.2, 0, "k"], [0, 2.2, "k"], [2.2, 2.5, "w"]])


func _upper() -> void:
	_floor_with_hole(-15.175, 0.125, -14, -6.625, -10.0, -12.3)
	_slab(0.125, 8.2, -8.1, -6.375)
	_rail(0.125, 8.2, -8.1, -8.0)
	_rail(0.125, 8.2, -6.475, -6.375)
	_pair(-15.425, 0.3, -14.0, -6.2, 0.15, Parts.PLATE, 0.0, TOP)
	_carpet(-15.175, -0.125, -13.95, -6.625, Color(0.34, 0.37, 0.42), UP, [[-10.0, -12.3]])
	_carpet(-15.175, -0.125, -13.95, -6.625, CEILING, UP - SLAB - 0.004, [[-10.0, -12.3]])
	_carpet(-15.175, -0.125, -13.95, -6.625, CEILING, TOP - 0.004)
	# ホールの上を渡る梁
	for x: float in [-11.0, -6.0]:
		_trim.box(Vector3(x, 5.95, 0), Vector3(0.3, 0.3, 13.0), Parts.PLATE, Vector3.ZERO, false)


func _stairs() -> void:
	# 陣地の奥から監視室へ。下は通り抜けられる
	_ramp(-20, -18.7, -10, -4, UP, Vector2(0, -1), 0.0, 0.0, Parts.PLATE.lightened(0.12))
	_pair(-20, -15.425, -11.3, -10, SLAB, DECK_COLOR, 0.0, UP - SLAB)
	_rail(-18.7, -15.425, -10.1, -10.0)
	_rail(-20, -15.425, -11.3, -11.2)
	_rail(-18.8, -18.7, -10.0, -9.0)
	# 搬入口から渡り廊下へ
	_ramp(8.2, 14.2, -7.95, -6.625, UP, Vector2(-1, 0), 0.0, 0.0, Parts.PLATE.lightened(0.12))
	for i in 15:
		var y := 0.1 + i * 0.2 + 0.004
		_trim.box(Vector3(-19.35, y, -4.2 - i * 0.4), Vector3(1.27, 0.03, 0.05), Parts.DARK, Vector3.ZERO, false)
		_trim.box(Vector3(14.0 - i * 0.4, y, -7.29), Vector3(0.05, 0.03, 1.3), Parts.DARK, Vector3.ZERO, false)


func _floors_and_trim() -> void:
	_carpet(-15.175, -0.125, -14, -6.625, Color(0.36, 0.41, 0.48))
	_carpet(0.125, 15.175, -14, -6.625, Color(0.44, 0.41, 0.37))
	_carpet(-15.175, 0, -6.375, 6.375, Color(0.42, 0.43, 0.45))
	for i in 4:  # サーバールームの床を走る配線
		_trim.glow(Vector3(-7.6, 0.006, -7.4 - i * 0.1), Vector3(14.6, 0.004, 0.025), Parts.ICE.darkened(0.35))
	for side: int in [1, -1]:  # 炉の回りの床のしま。隔壁が沈む所
		_trim.stripes(Vector3(0, 0.004, Vault.HALF * side), 9.2, 0.006, 0.5)
	for i in 30:
		for x: float in [-Vault.HALF, Vault.HALF]:
			_trim.box(Vector3(x, 0.004, -4.35 + i * 0.3), Vector3(0.5, 0.006, 0.3), Parts.MUSTARD if i % 2 == 0 else Parts.DARK, Vector3.ZERO, false)
	for i in 8:  # 搬入口の床の矢印としま
		_trim.box(Vector3(1.6 + i * 1.7, 0.004, -9.85), Vector3(0.9, 0.004, 0.08), Parts.MUSTARD, Vector3.ZERO, false)
		_trim.box(Vector3(1.6 + i * 1.7, 0.004, -12.15), Vector3(0.9, 0.004, 0.08), Parts.MUSTARD, Vector3.ZERO, false)
	for y: float in [0.3, 3.3, 5.5]:  # 外の塀の帯
		_trim.box(Vector3(0, y, -13.985), Vector3(40, 0.3 if y > 1.0 else 0.6, 0.04), Parts.PLATE, Vector3.ZERO, false)
		_trim.box(Vector3(-19.985, y, 0), Vector3(0.04, 0.3 if y > 1.0 else 0.6, 28), Parts.PLATE, Vector3.ZERO, false)
	for i in 3:  # 塀を走る配管
		_trim.tube(Vector3(7.6, 4.1 + i * 0.28, -13.85), 0.09, 0.09, 14.8, [Parts.MUSTARD, Parts.AQUA, Parts.PALE][i], Vector3(0, 0, PI / 2), false, 8)


func _machines() -> void:
	var vault := Vault.new()
	vault.map = self
	add_child(vault)
	doors.append(vault)
	add_child(Parts.make("core"))
	add_child(Parts.make("hood"))
	for side: int in [1, -1]:
		var belt := Belt.new()
		belt.map = self
		belt.position = Vector3(7.9 * side, 0, -11.0 * side)
		belt.rotation.y = 0.0 if side == 1 else PI
		add_child(belt)
		# 換気扇。人は通れない
		var at := FAN * Vector3(side, 1, side)
		var ring := Parts.make("fan_ring")
		ring.position = at
		add_child(ring)
		var grill := StaticBody3D.new()
		grill.collision_layer = ROUGH
		grill.collision_mask = 0
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.3, 2.3, 0.2)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		grill.add_child(collider)
		grill.position = at
		add_child(grill)
		var blades := Parts.make("fan_blades")
		blades.position = at
		add_child(blades)
		_fans.append(blades)
	# 炉の上の掲示板。四方から読める
	_box(Vector3(0, 4.35, 0), Vector3(2.5, 1.3, 2.5), Parts.DARK)
	for i in 4:
		var board := Label3D.new()
		board.font_size = 60
		board.pixel_size = 0.0048
		board.outline_size = 0
		board.double_sided = false
		board.modulate = Parts.FIRE
		board.rotation.y = i * PI / 2
		board.position = Vector3(0, 4.35, 0) + Basis(Vector3.UP, i * PI / 2) * Vector3(0, 0, 1.27)
		add_child(board)
		_boards.append(board)
	var fire := OmniLight3D.new()
	fire.position = Vector3(0, 2.2, 0)
	fire.light_color = Parts.FIRE
	fire.light_energy = 1.3
	fire.omni_range = 9.0
	add_child(fire)


func _furnish() -> void:
	# 炉の中の低い遮蔽
	_prop("gpu", -2.6, 0.9, 90)
	_prop("gpu", 0.9, 2.7)
	# ホール
	_prop("cooler", -7.6, 4.3)
	_prop("rack", -12.9, 2.6, 90)
	_prop("gpu", -7.3, -2.9, 90)
	_prop("pallet", -12.9, 5.5)
	_prop("drum", -14.6, -2.9)
	_prop("drum", -14.5, -2.2)
	# サーバールーム
	_prop("rack", -11.6, -10.3)
	_prop("rack", -7.6, -12.75, 90)
	_prop("rack", -4.4, -10.3)
	_prop("rack", -5.4, -8.4, 90)
	_prop("gpu", -2.4, -12.5, 90)
	_prop("console", -14.7, -9.7, 90)
	# 搬入口
	_prop("pallet", 9.6, -13.3)
	_prop("pallet", 1.6, -8.9, 90)
	_prop("drum", 5.6, -13.4)
	_prop("drum", 6.3, -13.3)
	_prop("drum", 10.9, -8.6)
	# 監視室
	_prop("console", -9.8, -7.1, 0, UP)
	_prop("console", -5.1, -7.1, 0, UP)
	_prop("rack", -5.6, -11.6, 90, UP)
	_prop("gpu", -2.4, -9.6, 0, UP)
	# 陣地
	_prop("forklift", -17.0, 7.4, 30)
	_prop("pallet", -16.3, -7.6, 90)
	_prop("pallet", -19.4, 9.6, 90)
	_prop("drum", -19.4, 13.3)
	_prop("drum", -18.7, 13.5)
	_prop("stacks", 0, -40)


func _long_match() -> void:
	flags = [Vector3(-2.5, 0, -10.5), Vector3(2.5, 0, 10.5)]
	flag_half = 2.3
	_respawn(-19.0, 0, -90)
	_respawn(-17.6, -12.6, -90)
	_respawn(-17.8, 11.6, -90)
	_respawn(-19.0, 5.0, -90)
	_respawn(-14.3, -7.4, 0)
	_respawn(-9.4, -13.2, 90)
	_respawn(14.2, -13.2, 90)
	_respawn(1.3, -13.2, -90)
	_respawn(-14.2, -13.0, -90, UP)
	_respawn(-2.0, -13.0, 180, UP)


func _signs() -> void:
	for text: Array in [["サーバールーム", -12.2, Parts.ICE], ["焼却炉", -4.8, Parts.BULB], ["焼却炉", 3.8, Parts.BULB], ["搬入ベルト", 10.9, Parts.FIRE]]:
		_glow_text(text[0], -15.45, 2.72, text[1], -90, 54, text[2])
	# 陣地の正面の看板。大きなコインと、3本の道の案内
	_trim.tube(Vector3(-15.46, 3.5, -0.4), 1.0, 1.0, 0.06, Parts.COIN, Vector3(0, 0, PI / 2), false, 24)
	_trim.tube(Vector3(-15.48, 3.5, -0.4), 0.78, 0.78, 0.06, Parts.COIN_DARK, Vector3(0, 0, PI / 2), false, 24)
	_trim._lit = true
	for i in 3:  # 真ん中の炎
		_trim.tube(Vector3(-15.53, 3.42 + 0.1 * (i % 2), -0.66 + i * 0.26), 0.0, 0.17, 0.62 + 0.3 * (i % 2), Parts.FIRE, Vector3.ZERO, false, 8)
	_trim._lit = false
	_glow_text("トークン焼却場", -15.45, 1.95, -0.4, -90, 120, Parts.BULB)
	_glow_text("← サーバー・監視室          ベルト →", -15.45, 1.4, -0.4, -90, 60, Parts.PALE)
	_glow_text("監視室", -15.45, 5.5, -10.6, -90, 54, Parts.ICE)
	_glow_text("くぐれ", 4.4, 2.6, -6.36, 0, 60, Parts.BULB)
	_glow_text("くぐれ", 4.4, 2.6, -6.64, 180, 60, Parts.BULB)
	_glow_text("TOKEN BURN", -10.75, 2.7, 0, -90, 80, Parts.FIRE)
	_glow_text("TOKEN BURN", -10.45, 2.7, 0, 90, 80, Parts.FIRE)
	_glow_text("トークンは大切に", 11.6, 4.4, -6.36, 0, 110, Parts.COIN)


func _glow_text(text: String, x: float, y: float, z: float, turn: float, tall: int, color: Color) -> void:
	var first := get_child_count()
	_letters(text, x, y, z, turn, tall)
	for i in range(first, get_child_count()):
		(get_child(i) as Label3D).modulate = color


func _process(_delta: float) -> void:
	for i in _fans.size():
		_fans[i].rotation = Vector3(0, PI * i, time * FAN_SPEED)
	var left := ceili(Vault.open_at() - time)
	var burnt := int(time * 20.0) * 617 + 1000000 * _tanks.filter(func(t: Node) -> bool: return t.broken).size()
	var text := "炉の開放まで\n%d" % left if left > 0 and not Vault.Modes.respawning() else "焼却中\n%s" % _commas(burnt)
	if text != _shown:
		_shown = text
		for board in _boards:
			board.text = text


static func _commas(number: int) -> String:
	var text := str(number)
	for i in range(text.length() - 3, 0, -3):
		text = text.insert(i, ",")
	return text


## 夜に入る前の空。炉の火と機械の光が映えるが、人は見えるよう、暗くはしない
func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, 38, 0)
	sun.light_color = Color(0.85, 0.9, 1.0)
	sun.light_energy = 0.75
	add_child(sun)
	var paint := ProceduralSkyMaterial.new()
	paint.sky_top_color = Color(0.1, 0.13, 0.28)
	paint.sky_horizon_color = Color(0.6, 0.38, 0.36)
	paint.sky_curve = 0.2
	paint.ground_horizon_color = Color(0.4, 0.28, 0.3)
	paint.ground_bottom_color = Color(0.15, 0.13, 0.18)
	paint.sun_angle_max = 0.0
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = paint
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.96, 1.0)
	env.ambient_light_energy = 0.62
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(-5.0, UP, -7.6), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(4.0, UP, -7.3), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(6.5, 0, -2.0), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(4.0, 0, -12.9), 1.65, 0.0, -PI / 2)

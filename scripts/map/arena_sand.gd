extends "res://scripts/map/arena_office.gd"
## 砂塵。44m x 30m。動く仕掛けは1つもない、角と距離と遮蔽だけの撃ち合いマップ。道は3本。
##   左=ロング(長い通り) / 中央=半開きの木の扉と井戸の広場 / 右=テラス(少し高い所から、相手のロングを見下ろす)
## 覚えることは1つだけ: 木は撃ち抜ける、石は撃ち抜けない。

const Parts := preload("res://scripts/map/sand_props.gd")
const THICK := 0.4
const TALL := 4.2
const DECK := 1.2       # テラスの高さ
const WALL := Color(0.74, 0.66, 0.53)
const WALL_2 := Color(0.67, 0.58, 0.46)
const BASE := Color(0.5, 0.42, 0.33)
const SAND := Color(0.6, 0.53, 0.42)
const BOX := 1.2        # 木箱の大きさ

static var _bricks: ImageTexture


func _ready() -> void:
	title = "砂塵"
	_shell(Vector2(44, 30), TALL, 20.0, 4.8)
	_walls()
	_terrace()
	_boxes()
	_dress()
	_zone(3.7)
	_long_match()
	_light()


## 石の壁と床には、ごく薄い石積みの模様を付ける。木の模様は撃ち抜ける物だけ
func _box(at: Vector3, area: Vector3, color: Color, solid := true, density := 0.0) -> void:
	var first := get_child_count()
	if color == HARD:
		color = WALL_2
	elif color == FLOOR:
		color = SAND
	super(at, area, color, solid, density)
	if density > 0.0 or not color in [WALL, WALL_2, BASE, SAND]:
		return
	if _bricks == null:
		_bricks = _stone()
	var material: StandardMaterial3D = ((get_child(first) as MeshInstance3D).mesh as BoxMesh).material
	material.albedo_texture = _bricks
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.5


static func _stone() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var tint := []
	for i in 64:
		tint.append(rng.randf_range(0.9, 1.0))
	var image := Image.create_empty(128, 128, true, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var row := y / 32
			var along := (x + 32 * (row % 2)) % 128
			var shade: float = tint[row * 8 + along / 64] + rng.randf_range(-0.025, 0.025)
			if y % 32 == 0 or along % 64 == 0:
				shade *= 0.86
			image.set_pixel(x, y, Color.WHITE * clampf(shade, 0.0, 1.0))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _prop(kind: String, x: float, z: float, turn := 0.0, y := 0.0) -> void:
	super(Parts.named(kind), x, z, turn, y)


## 壁を1列に作る。parts: [始まり, 終わり, 種類]。w=壁 a=アーチの出入口 v=乗り越えられる窓 x=半開きの木の扉
func _line(along_x: bool, at: float, color: Color, parts: Array) -> void:
	for p: Array in parts:
		var x0: float = p[0] if along_x else at - THICK / 2
		var x1: float = p[1] if along_x else at + THICK / 2
		var z0: float = at - THICK / 2 if along_x else p[0]
		var z1: float = at + THICK / 2 if along_x else p[1]
		match p[2]:
			"w":
				_pair(x0, x1, z0, z1, TALL, color)
				_pair(x0 - 0.03, x1 + 0.03, z0 - 0.03, z1 + 0.03, 0.35, BASE)
			"a":
				_pair(x0, x1, z0, z1, TALL - 3.0, color, 0.0, 3.0)
				_prop("arch:%.2f" % (p[1] - p[0]), (x0 + x1) / 2, (z0 + z1) / 2, 0 if along_x else 90)
			"v":
				_pair(x0, x1, z0, z1, 0.95, color)
				_pair(x0, x1, z0, z1, TALL - 2.6, color, 0.0, 2.6)
			"x":  # 真ん中のすき間は人が通れる幅。扉は撃ち抜ける
				_pair(x0, x1, z0, z1, TALL - 2.8, color, 0.0, 2.8)
				_plank(at - 0.04, at + 0.04, p[0], -0.55, 2.8)
				_plank(at - 0.04, at + 0.04, 0.55, p[1], 2.8)
		_pair(x0 - 0.05, x1 + 0.05, z0 - 0.05, z1 + 0.05, 0.14, BASE, 0.0, TALL)


func _walls() -> void:
	# 陣地の出口は3つ。左=ロング、真ん中、右=テラス
	_line(false, -17, WALL, [[-15, -12.5, "w"], [-12.5, -9.5, "a"], [-9.5, 3.1, "w"], [3.1, 5.1, "a"], [5.1, 7.8, "w"], [7.8, 11.4, "a"], [11.4, 15, "w"]])
	# 広場の木の扉。向かい合う2つの扉のすき間が、まっすぐ並ぶ
	_line(false, -9, WALL_2, [[-5.5, -1.6, "w"], [-1.6, 1.6, "x"], [1.6, 5.5, "w"]])
	# 広場と、北の通りの間
	_line(true, -5.7, WALL, [[-17, -14.6, "w"], [-14.6, -12.6, "a"], [-12.6, -7.8, "w"], [-7.8, -5.8, "a"], [-5.8, -1.4, "w"], [-1.4, 1.4, "v"], [1.4, 4.4, "w"], [4.4, 6.4, "a"], [6.4, 17, "w"]])
	# 通りの真ん中の塔。両端の陣地どうしの見通しを切る。左右どちらからも回り込める
	_pair(-0.8, 0.8, -12.2, -8.5, 5.4, WALL_2)
	_pair(-0.86, 0.86, -12.26, -8.44, 0.35, BASE)
	_pair(-0.95, 0.95, -12.35, -8.35, 0.2, BASE, 0.0, 5.4)
	# テラスの下の道の柱。扉のすき間から相手の陣地が見えるのを防ぐ
	_pair(11.2, 12.0, -9.2, -7.4, TALL, WALL_2)
	_pair(11.17, 12.03, -9.23, -7.37, 0.35, BASE)
	_pair(11.1, 12.1, -9.3, -7.3, 0.14, BASE, 0.0, TALL)


func _terrace() -> void:
	_pair(5.0, 13.4, -15, -10.6, DECK, WALL_2)
	_pair(4.95, 13.4, -15, -10.55, 0.1, BASE, 0.0, DECK)
	_ramp(13.4, 16.8, -12.6, -10.6, DECK + 0.1, Vector2(-1, 0), 0.0, 0.0, BASE.lightened(0.12))
	_pair(13.4, 16.8, -15, -12.6, DECK + 0.1, WALL_2)
	_pair(4.95, 5.35, -13.4, -10.55, 0.55, WALL, 0.0, DECK + 0.1)  # ロングを見張る低い塀。しゃがむと頭だけ出る
	_crate(4.35, -14.3, 0.4)  # ロングからテラスへ上がる踏み台


## 木箱。中は空なので、薄い板と同じくらい撃ち抜ける
func _crate(x: float, z: float, tall := BOX, base := 0.0, wide := BOX) -> void:
	_pair(x - wide / 2, x + wide / 2, z - wide / 2, z + wide / 2, tall, WOOD, PLANK * 2.0 / wide, base)
	_prop("crate_frame:%.2f:%.2f" % [tall, wide], x, z, 0, base)


func _boxes() -> void:
	# 広場。井戸と、斜めに向き合う木箱
	add_child(Parts.make("well"))
	_crate(-3.1, -2.2)
	_crate(-2.4, 3.2)
	_crate(-7.9, 4.6)
	_crate(-7.9, 4.6, BOX, BOX)
	# 扉の手前
	_crate(-10.1, -4.6)
	_crate(-13.2, 0.6)
	_crate(-13.2, 0.6, BOX, BOX)
	_crate(-13.2, -0.6)
	_prop("barrel", -16.3, -4.9)
	# ロング
	_crate(-12.2, -14.2)
	_crate(-12.2, -13.0)
	_crate(-12.2, -14.2, BOX, BOX)
	_crate(-8.6, -6.7)
	_prop("sandbags", -4.6, -11.2, 90)
	# テラスの下の道とテラスの上
	_crate(8.6, -6.6)
	_crate(9.75, -6.6, 0.7, 0.0, 1.0)
	_crate(9.4, -14.2, BOX, DECK + 0.1)
	# 陣地
	_crate(-21.2, -7.0)
	_crate(-21.2, -7.0, BOX, BOX)
	_crate(-21.2, 7.4)


func _dress() -> void:
	_prop("palm", -18.4, 13.6)
	_prop("palm", -9.4, -14.5, 200)
	_prop("pot", -17.9, -8.7)
	_prop("pot", -17.8, 6.5)
	_prop("pot", 2.6, -6.3)
	_prop("awning:2.8", -11.0, -5.45)
	_prop("awning:3.2", -18.0 + 6.2, -14.95)
	_prop("awning:2.8", 15.0, -14.95, 0, DECK)
	_prop("houses", 0, -19.5)
	for side: int in [1, -1]:
		var row := Parts.make("houses")
		row.position = Vector3(-26.5 * side, 0, 0)
		row.rotation.y = PI / 2 * side
		add_child(row)
	_carpet(-9, 9, -5.5, 5.5, SAND.lightened(0.08))
	# 壁のスプレー。地点の文字と、道の案内
	const INK := Color(0.28, 0.2, 0.15)
	_paint("A", -0.83, 2.9, -10.4, -90, 330, INK)
	_paint("A", 0.83, 2.9, -10.4, 90, 330, INK)
	_paint("←ロング", -17.23, 2.2, -7.2, -90, 90, INK)
	_paint("広場→", -17.23, 2.2, 1.9, -90, 90, INK)
	_paint("テラス→", -17.23, 3.4, 6.4, -90, 80, INK)
	_paint("砂塵", -17.23, 2.3, -2.4, -90, 300, INK)
	# 地点の文字は両側で変える
	for child in get_children():
		if child is Label3D and child.text == "A" and child.position.z > 0.0:
			child.text = "B"


func _paint(text: String, x: float, y: float, z: float, turn: float, tall: int, color: Color) -> void:
	var first := get_child_count()
	_letters(text, x, y, z, turn, tall)
	for i in range(first, get_child_count()):
		(get_child(i) as Label3D).modulate = color


func _long_match() -> void:
	flags = [Vector3(0, 0, -10.4), Vector3(0, 0, 10.4)]
	flag_half = 3.6
	_respawn(-20.0, 0, -90)
	_respawn(-20.6, -12.6, -90)
	_respawn(-20.6, 12.0, -90)
	_respawn(-18.6, -4.4, 180)
	_respawn(-19.4, 5.4, -90)
	_respawn(-15.8, -14.1, 180)
	_respawn(-15.9, -2.6, -90)
	_respawn(-10.2, 4.4, 90)
	_respawn(-15.6, 13.8, 0, DECK + 0.1)
	_respawn(16.0, -6.5, 90)


## 乾いた昼の光。影になる所も明るく保ち、敵が見えないせいで負けることをなくす
func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 32, 0)
	sun.light_color = Color(1.0, 0.94, 0.82)
	sun.light_energy = 1.0
	add_child(sun)
	var paint := ProceduralSkyMaterial.new()
	paint.sky_top_color = Color(0.33, 0.55, 0.78)
	paint.sky_horizon_color = Color(0.86, 0.8, 0.68)
	paint.sky_curve = 0.15
	paint.ground_horizon_color = Color(0.8, 0.72, 0.58)
	paint.ground_bottom_color = Color(0.5, 0.44, 0.35)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = paint
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.97, 0.92)
	env.ambient_light_energy = 0.58
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(5.6, 0, 1.6), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(12.0, 0, 0.2), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(6.3, DECK + 0.1, -12.0), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(-3.0, 0, -14.0), 1.65, 0.0, PI / 2)

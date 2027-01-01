extends "res://scripts/map/map_base.gd"
## 龍門楼。46m x 30m。2階建ての楼閣2つを、中庭をまたぐ屋根つきの橋がつなぐ。外側は池のある庭。
## 仕掛け: 銅鑼を撃つと中庭の影壁が沈む / 爆竹の煙 / 空を回る二頭の龍 / 落とし戸(橋の上にもある) / 割れる格子窓。

const China := preload("res://scripts/map/china_props.gd")
const Lattice := preload("res://scripts/map/lattice.gd")
const Gong := preload("res://scripts/map/gong.gd")
const Cracker := preload("res://scripts/map/cracker.gd")
const Dragons := preload("res://scripts/map/dragons.gd")

# 楼閣の外形(西の楼。東は180度回した同じ形)
const X0 := -15.0
const X1 := 2.5
const Z0 := -12.5
const Z1 := -4.5
const T := 0.25
const UP := 3.0       # 2階の床の高さ
const SLAB := 0.25
const TOP := 5.7      # 天井の高さ
const SILL := 0.9
const LINTEL := 2.45
const WALL := 2.7     # 塀の高さ
const GATE := 10.5    # 中庭と前庭を分ける塀の x
const PAVING := Color(0.47, 0.47, 0.45)
const GRASS := Color(0.36, 0.42, 0.27)
const PLANKING := Color(0.4, 0.3, 0.23)
const CEILING := Color(0.68, 0.6, 0.5)
const INSIDE := Color(0.76, 0.73, 0.66)

static var _stones: ImageTexture

var _trim := China.new()  # 柱、梁、窓枠。1つの形にまとめ、両側に置く


func _ready() -> void:
	title = "龍門楼"
	_grounds()
	_hall_walls()
	_upper_floor()
	_sky_bridge()
	_courtyard()
	_garden()
	_furnish()
	_tricks()
	_both(_trim._finish()[0])
	_zone(3.9)
	_light()


## 夕方寄りの暖かい空と光。人が見えなくならないよう、暗くはしない
func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 52, 0)
	sun.light_color = Color(1.0, 0.85, 0.66)
	sun.light_energy = 1.05
	add_child(sun)
	var paint := ProceduralSkyMaterial.new()
	paint.sky_top_color = Color(0.42, 0.52, 0.68)
	paint.sky_horizon_color = Color(0.95, 0.78, 0.6)
	paint.ground_horizon_color = Color(0.9, 0.74, 0.58)
	paint.ground_bottom_color = Color(0.5, 0.45, 0.42)
	paint.sun_angle_max = 8.0
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = paint
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED  # 窓ガラスに空が映ると、向こうの人が見にくい
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.96, 0.92)
	env.ambient_light_energy = 0.58
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


# ---- 部品 ----

## 同じ見た目を、反対側にも180度回して置く
func _both(mesh: Mesh) -> void:
	for side: int in [0, 1]:
		var each := MeshInstance3D.new()
		each.mesh = mesh
		each.rotation.y = PI * side
		add_child(each)


func _prop(kind: String, x: float, z: float, turn := 0.0, y := 0.0) -> void:
	China.prepare(kind)
	super(kind, x, z, turn, y)


## 上に立てる物や塀。弾と人が、同じ見えている形に当たる
func _solid_prop(kind: String, x: float, z: float, turn := 0.0, y := 0.0) -> void:
	for side: int in [0, 1]:
		var each := China.make(kind)
		each.position = Vector3(x, y, z) if side == 0 else Vector3(-x, y, -z)
		each.rotation.y = deg_to_rad(turn) + PI * side
		each.get_child(1).collision_layer = 1
		add_child(each)


## 見た目だけの床。反対側にも敷く
func _carpet(x0: float, x1: float, z0: float, z1: float, color: Color, y := 0.0, stones := 0.0) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(x1 - x0, 0.004, z1 - z0)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	if stones > 0.0:
		material.albedo_texture = _stone_look()
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3.ONE * stones
	mesh.material = material
	for side: int in [1, -1]:
		var each := MeshInstance3D.new()
		each.mesh = mesh
		each.position = Vector3((x0 + x1) / 2 * side, y + 0.002, (z0 + z1) / 2 * side)
		add_child(each)


## 石畳の模様
static func _stone_look() -> ImageTexture:
	if _stones == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		var image := Image.create_empty(128, 128, true, Image.FORMAT_RGB8)
		image.fill(Color.WHITE * 0.62)
		for row in 4:
			var x := -16 * (row % 2)
			while x < 128:
				var shade := rng.randf_range(0.84, 1.0)
				var long := 32
				image.fill_rect(Rect2i(x + 1, row * 32 + 1, long - 2, 30), Color(shade, shade, shade * 0.98))
				for i in 14:
					image.fill_rect(Rect2i(clampi(x + rng.randi_range(2, 28), 0, 126), row * 32 + rng.randi_range(3, 28), 2, 1), Color.WHITE * (shade - 0.07))
				x += long
		image.generate_mipmaps()
		_stones = ImageTexture.create_from_image(image)
	return _stones


## 壁を1列に作る。parts: [始まり, 終わり, 種類]。w=壁 d=出入口 g=格子窓
## along_x なら x の向きに伸び、at は壁の中心の z。そうでなければ逆
func _run(along_x: bool, at: float, base: float, height: float, color: Color, parts: Array) -> void:
	for p: Array in parts:
		var x0: float = p[0] if along_x else at - T / 2
		var x1: float = p[1] if along_x else at + T / 2
		var z0: float = at - T / 2 if along_x else p[0]
		var z1: float = at + T / 2 if along_x else p[1]
		if p[2] == "w":
			_pair(x0, x1, z0, z1, height, color, 0.0, base)
			_band(x0, x1, z0, z1, base, 0.3, China.STONE.darkened(0.3) if base == 0.0 else China.TIMBER)
		else:
			var head := 2.3 if p[2] == "d" else LINTEL
			_pair(x0, x1, z0, z1, height - head, color, 0.0, base + head)
			_band(x0, x1, z0, z1, base + head, 0.1, China.TIMBER)
			if p[2] == "g":
				_pair(x0, x1, z0, z1, SILL, China.PLASTER.darkened(0.25), 0.0, base)
				_band(x0, x1, z0, z1, base + SILL - 0.1, 0.1, China.TIMBER)
				_lattice(x0, x1, z0, z1, base + SILL, base + LINTEL)
		_band(x0, x1, z0, z1, base + height - 0.22, 0.22, China.TIMBER)
		for end: float in [p[0] + 0.16, p[1] - 0.16] if p[2] == "w" else []:  # 柱。出入口にはみ出さないよう、壁の端の内側に立てる
			var spot := Vector3(end, base + height / 2, at) if along_x else Vector3(at, base + height / 2, end)
			_trim.tube(spot, 0.17, 0.17, height, China.TIMBER, Vector3.ZERO, false, 8)


## 壁をひと回り太く巻く帯。見た目だけ
func _band(x0: float, x1: float, z0: float, z1: float, y: float, tall: float, color: Color) -> void:
	_trim.box(Vector3((x0 + x1) / 2, y + tall / 2, (z0 + z1) / 2), Vector3(x1 - x0 + 0.03, tall, z1 - z0 + 0.03), color, Vector3.ZERO, false)


func _lattice(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float) -> void:
	var along_x := x1 - x0 > z1 - z0
	var long := maxf(x1 - x0, z1 - z0)
	var count := maxi(1, roundi(long / 1.3))
	for i in count:
		var mid := (i + 0.5) * long / count
		var at := Vector3(x0 + mid if along_x else (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2 if along_x else z0 + mid)
		for side: int in [1, -1]:
			var each := Lattice.new()
			each.position = at * Vector3(side, 1, side)
			each.size = Vector3(long / count if along_x else 0.03, y1 - y0, 0.03 if along_x else long / count)
			each.set_meta("breakable", breakables.size())
			breakables.append(each)
			add_child(each)


func _slab(x0: float, x1: float, z0: float, z1: float) -> void:
	_pair(x0, x1, z0, z1, SLAB, PLANKING, 0.0, UP - SLAB)


## 塀と、その上の瓦
func _fence(x0: float, x1: float, z0: float, z1: float) -> void:
	_pair(x0, x1, z0, z1, WALL, China.PLASTER)
	_band(x0, x1, z0, z1, 0, 0.35, China.STONE.darkened(0.3))
	var along_x := x1 - x0 > z1 - z0
	_prop("cap:%.2f" % maxf(x1 - x0, z1 - z0), (x0 + x1) / 2, (z0 + z1) / 2, 0 if along_x else 90, WALL)


func _letters(text: String, x: float, y: float, z: float, turn: float, tall: int) -> void:
	for side: int in [1, -1]:
		var label := Label3D.new()
		label.text = text
		label.font_size = tall
		label.pixel_size = 0.004
		label.outline_size = 0
		label.modulate = Color(0.95, 0.78, 0.4)
		label.double_sided = false
		label.position = Vector3(x * side, y, z * side)
		label.rotation.y = deg_to_rad(turn) + (0.0 if side == 1 else PI)
		add_child(label)


# ---- 地面と外周 ----

func _grounds() -> void:
	size = Vector2(46, 30)
	_box(Vector3(0, -0.25, 0), Vector3(46, 0.5, 30), PAVING)
	_pair(-23.5, -23, -15.5, 15.5, 3.4, China.PLASTER.darkened(0.08))
	_pair(-23, 23, -15.5, -15, 3.4, China.PLASTER.darkened(0.08))
	_band(-23.5, -23, -15.5, 15.5, 0, 0.4, China.STONE.darkened(0.3))
	_band(-23, 23, -15.5, -15, 0, 0.4, China.STONE.darkened(0.3))
	_prop("cap:31", -23.25, 0, 90, 3.4)
	_prop("cap:46", 0, -15.25, 0, 3.4)
	spawns = [Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-20.8, 0.01, 0)), Transform3D(Basis(Vector3.UP, PI / 2), Vector3(20.8, 0.01, 0))]
	_own_floors(21.1, 3.8, 30)
	_carpet(-19.2, -GATE, -Z1, 15, GRASS)
	_carpet(-GATE, X1 - 5.0, -Z1, 15, GRASS)
	_carpet(-19.2, X0, -15, Z1, PAVING.darkened(0.12), 0.0, 0.5)
	_carpet(X0, X1, -15, Z0, PAVING.darkened(0.12), 0.0, 0.5)
	_carpet(-19.2, 0, Z1, -Z1, PAVING.lightened(0.25), 0.0, 0.42)
	_carpet(X0, X1, Z0, Z1, PLANKING.lightened(0.08), 0.001)
	# 2階から見える、遠くの岩山
	for i in 7:
		_prop("peak", -48 + i * 15, -44 - (i * 7 % 13), i * 50, -3.0)
		if i < 4:
			_prop("peak", -50 - i % 2 * 9, -24 + i * 17, i * 70 + 30, -4.0)


# ---- 楼閣 ----

func _hall_walls() -> void:
	# 1階。西、東、南(中庭の側)、北(裏路地)
	_run(false, X0 + T / 2, 0, UP - SLAB, China.PLASTER, [[-12.5, -11.4, "w"], [-11.4, -9.4, "g"], [-9.4, -8.4, "w"], [-8.4, -6.8, "d"], [-6.8, -4.5, "w"]])
	_run(false, X1 - T / 2, 0, UP - SLAB, China.PLASTER, [[-12.5, -10.6, "w"], [-10.6, -9.0, "d"], [-9.0, -7.8, "w"], [-7.8, -5.8, "g"], [-5.8, -4.5, "w"]])
	_run(true, Z1 - T / 2, 0, UP - SLAB, China.PLASTER, [[-14.75, -13.9, "w"], [-13.9, -11.3, "g"], [-11.3, -8.4, "w"], [-8.4, -6.8, "d"], [-6.8, -5.5, "w"], [-5.5, -3.9, "d"], [-3.9, 2.25, "w"]])
	_run(true, Z0 + T / 2, 0, UP - SLAB, China.PLASTER, [[-14.75, -5.5, "w"], [-5.5, -3.9, "d"], [-3.9, -2.6, "w"], [-2.6, -0.2, "g"], [-0.2, 2.25, "w"]])
	_run(false, -6.3, 0, UP - SLAB, INSIDE, [[-12.25, -7.0, "w"], [-7.0, -5.4, "d"], [-5.4, -4.75, "w"]])
	# 2階
	_run(false, X0 + T / 2, UP, TOP - UP, China.PLASTER, [[-12.5, -11.2, "w"], [-11.2, -8.6, "g"], [-8.6, -7.8, "w"], [-7.8, -5.4, "g"], [-5.4, -4.5, "w"]])
	_run(false, X1 - T / 2, UP, TOP - UP, China.PLASTER, [[-12.5, -11.6, "w"], [-11.6, -9.0, "g"], [-9.0, -8.0, "w"], [-8.0, -5.6, "g"], [-5.6, -4.5, "w"]])
	_run(true, Z1 - T / 2, UP, TOP - UP, China.PLASTER, [[-14.75, -14.0, "w"], [-14.0, -10.8, "g"], [-10.8, -9.6, "w"], [-9.6, -6.5, "g"], [-6.5, -5.6, "w"], [-5.6, -2.4, "g"],
			[-2.4, -1.5, "w"], [-1.5, 1.5, "d"], [1.5, 2.25, "w"]])
	_run(true, Z0 + T / 2, UP, TOP - UP, China.PLASTER, [[-14.75, -5.4, "w"], [-5.4, -2.6, "g"], [-2.6, -1.4, "w"], [-1.4, 1.3, "g"], [1.3, 2.25, "w"]])
	_run(false, -5.9, UP, TOP - UP, INSIDE, [[-12.25, -8.6, "w"], [-8.6, -6.6, "d"], [-6.6, -4.75, "w"]])
	# 軒と大屋根
	var hx := (X1 - X0) / 2
	var hz := (Z1 - Z0) / 2
	var mid := Vector2((X0 + X1) / 2, (Z0 + Z1) / 2)
	_solid_prop("skirt:%f:%f" % [hx, hz], mid.x, mid.y, 0, UP)
	_prop("hall_roof:%f:%f" % [hx, hz], mid.x, mid.y, 0, TOP)
	_pair(X0, X1, Z0, Z1, 0.12, PLANKING, 0.0, TOP)
	_carpet(X0 + T, X1 - T, Z0 + T, Z1 - T, CEILING, TOP - 0.005)  # 天井は明るくして、人を見やすくする
	for i in 7:
		_trim.box(Vector3(X0 + 1.3 + i * 2.5, TOP - 0.06, mid.y), Vector3(0.16, 0.12, Z1 - Z0 - 0.3), China.TIMBER.lightened(0.1), Vector3.ZERO, false)
	_prop("plaque:2.6", X0 - 0.06, -7.6, -90, UP - 0.1)
	_letters("龍門楼", X0 - 0.19, UP - 0.1, -7.6, -90, 110)


func _upper_floor() -> void:
	# 階段と、その穴
	_ramp(-13.4, -7.4, -12.25, -10.8, UP, Vector2(1, 0))
	var down := Vector3(-13.4, 0.004, -10.795)
	var back := Vector3(0, 0, -1.455)
	var high := Vector3(-7.4, UP + 0.004, -10.795)
	_trim.quad(down, high, high + back, down + back, Vector3.UP, PLANKING.lightened(0.12), false)
	_trim.quad(down, high, high, Vector3(-7.4, 0, -10.795), Vector3.BACK, INSIDE, false)
	_trim.quad(Vector3(-7.395, 0, -10.8), high + Vector3(0.005, 0, 0), high + back + Vector3(0.005, 0, 0), Vector3(-7.395, 0, -12.25), Vector3.RIGHT, INSIDE, false)
	for i in 15:
		var x := -13.2 + i * 0.4
		_trim.box(Vector3(x, (x + 13.4) * 0.5 + 0.004, -11.52), Vector3(0.06, 0.03, 1.45), China.TIMBER, Vector3.ZERO, false)
	_slab(X0, -13.4, Z0, Z1)
	_slab(-13.4, -7.4, Z0, -12.25)
	_slab(-13.4, -11.4, -10.8, Z1)
	_slab(-9.8, -7.4, -10.8, Z1)
	_slab(-11.4, -9.8, -10.8, -8.2)
	_slab(-11.4, -9.8, -6.6, Z1)
	_hatch(-10.6, -7.4, UP)
	_slab(-7.4, X1, Z0, Z1)
	_prop("rail:6.0", -10.4, -10.75, 0, UP)
	_prop("rail:1.45", -13.45, -11.52, 90, UP)


func _sky_bridge() -> void:
	_pair(-1.5, 1.5, -4.5, -3.3, SLAB, PLANKING, 0.0, UP - SLAB)
	_pair(-1.5, -0.7, -3.3, -1.9, SLAB, PLANKING, 0.0, UP - SLAB)
	_pair(0.7, 1.5, -3.3, -1.9, SLAB, PLANKING, 0.0, UP - SLAB)
	_box(Vector3(0, UP - SLAB / 2, 0), Vector3(3.0, SLAB, 3.8), PLANKING)
	_hatch(0, -2.6, UP, 1.4)
	for x: float in [-1.46, 1.46]:
		_prop("rail:4.4", x, -2.2, 90, UP)
		for z: float in [-3.3, 0.0] if x < 0.0 else [-3.3]:  # 真ん中の柱は、反対側に置く分と合わせて2本
			_prop("post:2.3", x, z, 0, UP)
		_band(x - 0.06, x + 0.06, -4.5, 0, UP + 2.2, 0.16, China.TIMBER)
		_band(x - 0.06, x + 0.06, -4.5, 0, UP - SLAB - 0.02, 0.24, China.TIMBER)
	var roof := China.make("bridge_roof:4.5")
	roof.position.y = UP + 2.35
	add_child(roof)
	for z: float in [-3.4, -1.2]:
		_prop("lantern", -1.75, z, 0, UP + 2.3)
		_prop("lantern", 1.75, z, 0, UP + 2.3)
	add_child(China.make("pier"))


# ---- 外 ----

func _courtyard() -> void:
	# 前庭との塀。円い門は少し北へずらし、向かいの門との間に橋の柱が入るようにする
	_fence(-GATE - 0.175, -GATE + 0.175, Z1, 0.2)
	_solid_prop("moon_wall:3.2", -GATE, 1.8, 90)
	_prop("cap:3.2", -GATE, 1.8, 90, WALL)
	_fence(-GATE - 0.175, -GATE + 0.175, 3.4, 4.325)
	# 池の庭との塀
	_fence(-GATE - 0.175, -8.4, 4.325, 4.675)
	_solid_prop("moon_wall:3.2", -6.8, 4.5)
	_prop("cap:3.2", -6.8, 4.5, 0, WALL)
	_fence(-5.2, -X1, 4.325, 4.675)
	_fence(-9.2, -8.85, 4.675, 6.6)  # 庭の門と向かいの門が並んで、陣地まで抜けるのを防ぐ
	_prop("trough", -2.7, 1.5, 90)
	_prop("trough", 2.6, 2.6)
	_prop("tripod", -2.9, -2.5)
	_prop("lion", -7.9, -2.2, -90)
	_prop("lion", -12.0, 0.0, -90)
	_prop("lion", -12.0, 3.6, -90)
	_prop("jar", -9.9, -4.0)
	_prop("jar", -9.2, -4.1)
	_prop("rock", -14.9, -2.5, 30)
	_prop("pine", -17.2, 3.2, 40)
	_prop("bench", -15.0, 4.0, 180)
	for at: Vector2 in [Vector2(-9.3, -3.7), Vector2(-4.3, -3.7)]:
		_prop("lantern", at.x, at.y, 0, UP - 0.35)


func _garden() -> void:
	# 池と太鼓橋。池は浅く、歩いて渡れる
	_pair(-15.4, -8.0, 7.2, 12.4, 0.03, China.STONE.darkened(0.2))
	_carpet(-15.2, -8.2, 7.4, 12.2, Color(0.2, 0.33, 0.34), 0.031)
	_solid_prop("arch_bridge:6.4", -11.7, 9.6)
	_prop("lotus", -13.6, 11.2, 0, 0.03)
	_prop("lotus", -9.9, 7.9, 60, 0.03)
	_prop("rock", -8.9, 11.5, 20)
	_prop("rock", -14.9, 7.7, 75)
	_prop("rock", -5.0, 13.3, 100)
	_prop("pine", -17.0, 13.0, 200)
	_prop("pine", -4.6, 6.0, 90)
	_prop("trough", -5.4, 9.6, 90)
	_prop("trough", -18.0, 8.2, 90)
	for at: Array in [[-13.4, 14.4, 0], [-10.4, 14.4, 180], [-7.6, 14.4, 0], [-19.9, 14.3, 20], [-9.7, 5.5, 90], [-21.9, -13.9, 60], [-22.3, 8.5, 90]]:
		_prop("bamboo", at[0], at[1], at[2])
	_prop("bench", -13.0, 5.2)
	# 庭の小道と草
	_carpet(-19.2, -15.0, 9.0, 10.2, PAVING.lightened(0.15), 0.002, 0.6)
	_carpet(-8.4, -X1, 9.0, 10.2, PAVING.lightened(0.15), 0.002, 0.6)
	_carpet(-7.4, -6.2, 4.6, 9.0, PAVING.lightened(0.15), 0.002, 0.6)
	for at: Vector2 in [Vector2(-18.4, 6.3), Vector2(-16.2, 7.6), Vector2(-15.9, 11.9), Vector2(-12.4, 6.6), Vector2(-7.5, 12.6), Vector2(-3.7, 11.4), Vector2(-4.3, 8.0), Vector2(-9.3, 6.5), Vector2(-18.6, 11.4), Vector2(-11.9, 13.3), Vector2(-16.4, 5.2)]:
		_prop("tuft", at.x, at.y, at.x * 40)
	# 裏路地。互い違いの塀で、端から端までは見通せない
	_fence(-10.35, -10.0, -13.85, Z0)
	_fence(-7.0, -6.65, -15.0, -13.6)
	_fence(0.5, 0.85, -13.85, Z0)
	_fence(4.6, 4.95, -15.0, -12.0)
	_prop("jar", -13.0, -14.5)
	_prop("jar", -2.0, -14.4)
	_prop("jar", -2.7, -14.5)
	for at: Vector2 in [Vector2(-15.7, -9.2), Vector2(-15.7, -6.0)]:
		_prop("lantern", at.x, at.y, 0, UP - 0.35)


# ---- 部屋の中 ----

func _furnish() -> void:
	# 1階の西: 茶館
	for at: Vector2 in [Vector2(-12.9, -6.4), Vector2(-8.0, -9.2)]:
		_prop("round_table", at.x, at.y)
		for i in 3:
			_prop("stool", at.x + sin(i * 2.1 + 0.5) * 0.95, at.y + cos(i * 2.1 + 0.5) * 0.95)
	_prop("counter", -11.6, -9.6, 0)
	_prop("cabinet", -6.68, -10.3, -90)
	_prop("scroll", -6.44, -8.4, -90, 1.6)
	_prop("jar", -14.3, -12.0)
	# 1階の東: 広間
	_prop("folding", -3.4, -7.0, 90)
	_prop("round_table", 0.3, -7.4)
	for i in 3:
		_prop("stool", 0.3 + sin(i * 2.1) * 0.95, -7.4 + cos(i * 2.1) * 0.95)
	_prop("cabinet", 1.0, -12.0)
	_prop("drum", -5.5, -11.0, 50)
	_prop("scroll", -1.6, -4.76, 180, 1.6)
	_prop("scroll", 1.4, -4.76, 180, 1.6)
	for x: float in [-2.3, 0.0]:  # 外の壁の浮き彫り
		_trim.box(Vector3(x, 1.45, -4.49), Vector3(1.7, 1.5, 0.03), China.STONE.darkened(0.2), Vector3.ZERO, false)
		_trim.box(Vector3(x, 1.45, -4.48), Vector3(1.5, 1.3, 0.04), China.PLASTER.darkened(0.12), Vector3.ZERO, false)
		_trim.box(Vector3(x, 1.45, -4.47), Vector3(0.7, 0.7, 0.05), China.STONE.darkened(0.3), Vector3(0, 0, PI / 4), false)
	_prop("scroll", -6.16, -9.2, 90, 1.6)
	# 2階の西: 書斎
	_prop("desk_long", -13.3, -8.2, 90, UP)
	_prop("stool", -12.4, -8.2, 0, UP)
	_prop("cabinet", -6.28, -5.7, -90, UP)
	_prop("trough", -8.3, -7.3, 90, UP)
	_prop("scroll", -6.04, -9.8, -90, UP + 1.5)
	# 2階の東: 橋へ続く広間
	_prop("folding", -2.0, -8.9, 15, UP)
	_prop("round_table", -3.7, -6.6, 0, UP)
	for i in 3:
		_prop("stool", -3.7 + sin(i * 2.1 + 1.0) * 0.95, -6.6 + cos(i * 2.1 + 1.0) * 0.95, 0, UP)
	_prop("desk_long", 0.9, -9.2, 90, UP)
	_prop("drum", -5.2, -11.6, 50, UP)
	_prop("jar", 1.8, -12.0, 0, UP)
	_prop("scroll", -5.76, -9.8, 90, UP + 1.5)
	for at: Vector2 in [Vector2(-12.5, -7.5), Vector2(-8.4, -7.5), Vector2(-3.6, -7.5), Vector2(0.2, -9.0)]:
		_prop("palace_lamp", at.x, at.y, 0, UP - SLAB)
		_prop("palace_lamp", at.x, at.y, 0, TOP)


# ---- 仕掛け ----

func _tricks() -> void:
	# 影壁2枚と銅鑼2つ。1つの組なので、どちらの銅鑼でも両方の壁が沈む。8秒でせり上がる
	var group := []
	var spots := []
	for side: int in [1, -1]:
		var wall := _make_door(Vector3(-5.6 * side, 1.2, 1.2 * side), Vector3(0.4, 2.4, 3.4), Vector3.DOWN * 2.42, China.STONE, 0.0, false)
		doors[wall].add_child(China.make("screen_wall:2.4:3.4"))
		group.append(wall)
	for side: int in [1, -1]:
		var gong := Gong.new()
		gong.closed_at = Vector3(-3.0 * side, 0, -3.9 * side)  # 楼の出入口(x=-5.5..-3.9)の前を空ける
		gong.rotation.y = PI * float(side < 0)
		gong.use = uses.size()
		add_child(gong)
		doors.append(gong)
		group.append(doors.size() - 1)
		spots.append(gong.closed_at + Vector3.UP * 1.3)
	uses.append({"at": spots, "doors": group, "name": "銅鑼", "texts": ["銅鑼を鳴らす(影壁が沈む)", "影壁を上げる"], "shoot": true, "hold": 8.0})
	# 爆竹: 中庭の門のわきと、池の庭から楼へ入る所
	_cracker(-9.6, 3.9, 145, Vector3(0, 0, 2.1))
	_cracker(-3.3, 7.0, -90, Vector3(0, 0, 1.6))
	add_child(Dragons.new())


func _cracker(x: float, z: float, turn: float, smoke: Vector3) -> void:
	for side: int in [1, -1]:
		var each := Cracker.new()
		each.closed_at = Vector3(x * side, 0, z * side)
		each.rotation.y = deg_to_rad(turn) + PI * float(side < 0)
		each.smoke_at = smoke
		each.use = uses.size()
		add_child(each)
		doors.append(each)
		uses.append({"at": [each.closed_at + Vector3.UP * 1.3], "doors": [doors.size() - 1], "name": "爆竹", "texts": ["爆竹に火をつける", "次の爆竹を待つ"], "shoot": true, "hold": Cracker.REARM})


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(-8.2, UP, -6.0), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(4.2, UP, 6.0), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(4.6, 0, 1.4), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(-4.6, 0, -9.0), 1.65, 0.0, PI / 2)

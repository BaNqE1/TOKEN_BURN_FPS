extends "res://scripts/map/arena_office.gd"
## リオの丘。58m x 38m。コンクエスト用。北の浜辺の遊歩道に地点A、南の路地のサッカーコートに地点B。
## 仕掛け: 1) 2つの水道橋の間を時刻どおりに往復するゴンドラ  2) 太鼓で地点の端から端へ動く山車  3) 家の2階と水道橋をつなぐ跳ね橋
## ほかに、2階と屋上の落とし戸と、割れる窓。壁、窓、床の作り方は arena_office.gd のものを使う。

const Parts := preload("res://scripts/map/brazil_props.gd")
const Gondola := preload("res://scripts/map/brazil_gondola.gd")
const Float := preload("res://scripts/map/brazil_float.gd")
const Bridge := preload("res://scripts/map/brazil_bridge.gd")

const TALL := 5.7        # 2階の天井
const SITE := 13.0       # 地点の中心の z
const HOUSE := Color(0.79, 0.65, 0.35)
const TAVERN := Color(0.37, 0.53, 0.52)
const SHACK := Color(0.74, 0.55, 0.45)
const STREET := Color(0.4, 0.4, 0.4)
const DIRT := Color(0.5, 0.45, 0.38)
const ROOM := Color(0.78, 0.76, 0.69)
const STONE := Color(0.78, 0.75, 0.67)
const OTHER := {HOUSE: Color(0.45, 0.58, 0.42), TAVERN: Color(0.78, 0.6, 0.46), SHACK: Color(0.46, 0.55, 0.63)}  # 反対側の家の色

var _look := Parts.new()  # 動かない物の見た目。全部を1つの形にまとめる


func _ready() -> void:
	title = "リオの丘"
	_shell(Vector2(58, 38), 1.5, 26.0, 5.0)
	_rim()
	_aqueduct()
	_yellow_house()
	_tavern()
	_shacks()
	_avenue()
	_site()
	_paint_ground()
	_furnish()
	_tricks()
	_signs()
	_far_away()
	_show(_look._finish()[0], true)
	_zone(3.5)
	flags = [Vector3(0, 0, -SITE), Vector3(0, 0, SITE)]
	flag_half = 3.5
	_come_back()
	_light()


# ---- 部品 ----

func _show(mesh: Mesh, shadow: bool) -> void:
	var each := MeshInstance3D.new()
	each.mesh = mesh
	if not shadow:
		each.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(each)


## 見た目は _look にまとめ、当たり判定だけを置く
func _box(at: Vector3, size: Vector3, color: Color, solid := true, density := 0.0) -> void:
	if density > 0.0:
		super(at, size, color, solid, density)
		return
	_look.box(at, size, color, Vector3.ZERO, false)
	if solid:
		_wall(at, size, 1)


func _wall(at: Vector3, size: Vector3, layer: int) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	var body := StaticBody3D.new()
	body.position = at
	body.collision_layer = layer
	body.add_child(collider)
	add_child(body)


func _pair(x0: float, x1: float, z0: float, z1: float, height: float, color: Color, density := 0.0, base := 0.0) -> void:
	var at := Vector3((x0 + x1) / 2, base + height / 2, (z0 + z1) / 2)
	var size := Vector3(x1 - x0, height, z1 - z0)
	_box(at, size, color, true, density)
	_box(at * Vector3(-1, 1, -1), size, OTHER.get(color, color), true, density)


## 見た目だけの箱。反対側にも置く
func _dress(at: Vector3, size: Vector3, color: Color) -> void:
	for side: int in [1, -1]:
		_look.box(at * Vector3(side, 1, side), size, color, Vector3.ZERO, false)


## 壁に、窓枠と戸口の枠を足す
func _run(along_x: bool, at: float, base: float, height: float, color: Color, parts: Array) -> void:
	super(along_x, at, base, height, color, parts)
	for p: Array in parts:
		if p[2] == "w":
			continue
		var low: float = 0.0 if p[2] == "d" else SILL
		var high := 2.3 if p[2] == "d" else LINTEL
		for spot: Array in [[p[0], low, high, 0.09], [p[1], low, high, 0.09], [(p[0] + p[1]) / 2, high, high + 0.1, p[1] - p[0] + 0.18], [(p[0] + p[1]) / 2, low - 0.08, low, p[1] - p[0] + 0.18]]:
			if spot[2] <= 0.0:
				continue
			var middle: float = base + (spot[1] + spot[2]) / 2
			_dress(Vector3(spot[0], middle, at) if along_x else Vector3(at, middle, spot[0]),
					Vector3(spot[3] if along_x else T + 0.08, spot[2] - spot[1], T + 0.08 if along_x else spot[3]), Parts.CREAM)


func _put(kind: String, at: Transform3D, solid: bool) -> void:
	_look.stamp(kind, at)
	if not solid:
		return
	var each := Parts.make(kind)
	each.transform = at
	each.get_child(0).free()
	add_child(each)


func _prop(kind: String, x: float, z: float, turn := 0.0, y := 0.0) -> void:
	for side: int in [1, -1]:
		_put(kind, Transform3D(Basis(Vector3.UP, deg_to_rad(turn) + (0.0 if side == 1 else PI)), Vector3(x * side, y, z * side)), true)


## 壁の飾り。弾も人も触れない。kind が2つなら、反対側は2つ目
func _deco(kind: String, x: float, y: float, z: float, turn := 0.0, other := "") -> void:
	for side: int in [1, -1]:
		_put(other if side == -1 and other != "" else kind, Transform3D(Basis(Vector3.UP, deg_to_rad(turn) + (0.0 if side == 1 else PI)), Vector3(x * side, y, z * side)), false)


## 入れない家。faces は飾りを付ける面の向き(度)。0=南 90=東 180=北 -90=西
func _shack(x0: float, x1: float, z0: float, z1: float, height: float, color: Color, faces: Array) -> void:
	_pair(x0, x1, z0, z1, height, color)
	_dress(Vector3((x0 + x1) / 2, height + 0.08, (z0 + z1) / 2), Vector3(x1 - x0 + 0.5, 0.16, z1 - z0 + 0.5), Parts.CEMENT)
	_dress(Vector3((x0 + x1) / 2, 0.2, (z0 + z1) / 2), Vector3(x1 - x0 + 0.04, 0.4, z1 - z0 + 0.04), Parts.CEMENT)
	_dress(Vector3((x0 + x1) / 2, 2.85, (z0 + z1) / 2), Vector3(x1 - x0 + 0.06, 0.14, z1 - z0 + 0.06), Parts.CEMENT)
	_deco("tank", x0 + 1.0, height + 0.16, z1 - 1.0)
	var n := int(absf(x0) * 3.0)
	for turn: int in faces:
		var flat := turn == 0 or turn == 180
		var long := (x1 - x0) if flat else (z1 - z0)
		var line := (z1 if turn == 0 else z0) if flat else (x1 if turn == 90 else x0)
		var count := maxi(1, int(long / 1.9))
		for i in count:
			var along := (x0 if flat else z0) + long * (i + 0.5) / count
			n += 1
			for level in int(height / 2.6):
				var at := Vector3(along, level * 2.9, line) if flat else Vector3(line, level * 2.9, along)
				if level == 0 and n % 2 == 0:
					_deco("front_door:%d" % (n % 7), at.x, 0.0, at.z, turn)
				elif (n + level) % 5 == 3:
					_deco("bricks", at.x, at.y + 1.0, at.z, turn)
				else:
					_deco("window_a:%d" % ((n + level * 3) % 7), at.x, at.y + 1.7, at.z, turn)


func _slab(x0: float, x1: float, z0: float, z1: float) -> void:
	_pair(x0, x1, z0, z1, SLAB, Parts.CEMENT, 0.0, UP - SLAB)


## 屋上と橋の上の、腰までの壁
func _parapet(x0: float, x1: float, z0: float, z1: float, color := STONE) -> void:
	_pair(x0, x1, z0, z1, 0.86, color, 0.0, UP)
	_dress(Vector3((x0 + x1) / 2, UP + 0.88, (z0 + z1) / 2), Vector3(x1 - x0 + 0.06, 0.05, z1 - z0 + 0.06), Parts.CEMENT)


# ---- 外周 ----

func _rim() -> void:
	# 陣地の側と浜の端は家の壁。地点の所は低い石垣にして、海と丘を見せる
	for part: Array in [[-29.0, -21.5, 4.6, SHACK], [-21.5, -11.5, 3.6, TAVERN], [9.5, 18.0, 3.0, HOUSE], [18.0, 29.0, 4.6, TAVERN]]:
		_pair(part[0], part[1], -19.5, -18.98, part[2], part[3])
		_dress(Vector3((part[0] + part[1]) / 2, part[2] + 0.07, -19.24), Vector3(part[1] - part[0], 0.14, 0.7), Parts.CEMENT)
		_dress(Vector3((part[0] + part[1]) / 2, 0.25, -18.98), Vector3(part[1] - part[0], 0.5, 0.05), Parts.CEMENT)
		var x: float = part[0] + 1.3
		while x < part[1] - 0.8:
			_deco("window_a:%d" % (int(absf(x) * 7) % 7), x, 1.7, -18.98)
			x += 2.7
	_dress(Vector3(-1, 1.54, -19.25), Vector3(21, 0.1, 0.7), Parts.CEMENT.lightened(0.15))
	for i in 11:
		_dress(Vector3(-11 + i * 2.0, 0.75, -18.99), Vector3(0.3, 1.5, 0.08), Parts.CEMENT)
	for part: Array in [[-19.5, -9.0, 4.6, TAVERN], [-9.0, 3.0, 5.4, HOUSE], [3.0, 19.5, 4.6, SHACK]]:
		_pair(-29.5, -28.98, part[0], part[1], part[2], part[3])
		_dress(Vector3(-29.24, part[2] + 0.07, (part[0] + part[1]) / 2), Vector3(0.7, 0.14, part[1] - part[0]), Parts.CEMENT)
		_dress(Vector3(-28.98, 0.25, (part[0] + part[1]) / 2), Vector3(0.05, 0.5, part[1] - part[0]), Parts.CEMENT)
		var z: float = part[0] + 1.6
		while z < part[1] - 1.0:
			_deco("window_a:%d" % (int(absf(z) * 5) % 7), -28.98, 1.7, z, 90)
			_deco("window_a:%d" % (int(absf(z) * 9) % 7), -28.98, 3.9, z, 90)
			z += 2.8
	# 石垣の外へ飛び出さないための、人だけを止める壁
	for side: int in [1, -1]:
		_wall(Vector3(0, 6, 19.5 * side), Vector3(60, 12, 0.9), ROUGH)
		_wall(Vector3(29.5 * side, 6, 0), Vector3(0.9, 12, 40), ROUGH)


# ---- 水道橋(高台) ----

func _aqueduct() -> void:
	_pair(-8.5, 8.5, -9.2, -6.8, SLAB, STONE, 0.0, UP - SLAB)
	for part: Array in [[-8.5, -6.9], [-4.2, -1.35], [1.35, 4.2], [6.9, 8.5]]:
		_pair(part[0], part[1], -9.2, -6.8, UP - SLAB, STONE)
		_dress(Vector3((part[0] + part[1]) / 2, 0.15, -8), Vector3(part[1] - part[0] + 0.1, 0.3, 2.5), Parts.CEMENT)
	for x: float in [-5.55, 0.0, 5.55]:
		for side: int in [1, -1]:
			_put("arch:2.7", Transform3D(Basis.IDENTITY, Vector3(x * side, 0, -8.0 * side)), true)
			(get_child(get_child_count() - 1).get_child(0) as StaticBody3D).collision_layer = 1
	for z: float in [-9.2, -6.8]:
		_dress(Vector3(0, 2.8, z), Vector3(17.02, 0.12, 0.12), Parts.CEMENT.lightened(0.15))
	# 上の、腰までの壁。北は地点を、南は大通りを見下ろす
	_parapet(-8.5, -0.8, -9.2, -9.0)
	_parapet(0.8, 8.5, -9.2, -9.0)
	_parapet(-8.5, -2.65, -7.0, -6.8)
	_parapet(-0.55, 0.55, -7.0, -6.8)
	_parapet(2.65, 8.5, -7.0, -6.8)
	_carpet(-8.5, 8.5, -9.0, -7.0, Color(0.55, 0.53, 0.48), UP)
	for i in 6:  # 床の菱形の模様
		for side: int in [1, -1]:
			_look.box(Vector3((-6.25 + i * 2.5) * side, UP + 0.002, -8.0 * side), Vector3(0.9, 0.005, 0.9), [Parts.SEA, Parts.SUN][i % 2], Vector3(0, PI / 4, 0), false)


# ---- 家 ----

## 2階建ての家。x -21..-12, z -16.5..-6.5。2階の東の戸口から、跳ね橋で水道橋へ渡る
func _yellow_house() -> void:
	_run(false, -20.875, 0, UP, HOUSE, [[-16.5, -10.4, "w"], [-10.4, -8.9, "d"], [-8.9, -6.5, "w"]])
	_run(false, -12.125, 0, UP, HOUSE, [[-16.5, -13.9, "w"], [-13.9, -12.4, "d"], [-12.4, -11.6, "w"], [-11.6, -9.4, "g"], [-9.4, -6.5, "w"]])
	_run(true, -6.625, 0, UP, HOUSE, [[-20.75, -19.6, "w"], [-19.6, -17.4, "g"], [-17.4, -15.3, "w"], [-15.3, -13.8, "d"], [-13.8, -12.25, "w"]])
	_run(true, -16.375, 0, UP, HOUSE, [[-20.75, -12.25, "w"]])
	_run(false, -16.6, 0, UP - SLAB, ROOM, [[-14.8, -14.3, "w"], [-14.3, -12.8, "d"], [-12.8, -6.75, "w"]])
	var tall := TALL - UP
	_run(false, -20.875, UP, tall, HOUSE, [[-16.5, -13.9, "w"], [-13.9, -11.4, "g"], [-11.4, -10.2, "w"], [-10.2, -7.7, "g"], [-7.7, -6.5, "w"]])
	_run(false, -12.125, UP, tall, HOUSE, [[-16.5, -14.4, "w"], [-14.4, -11.9, "g"], [-11.9, -11.3, "w"], [-11.3, -9.7, "g"], [-9.7, -8.9, "w"], [-8.9, -7.1, "d"], [-7.1, -6.5, "w"]])
	_run(true, -6.625, UP, tall, HOUSE, [[-20.75, -19.8, "w"], [-19.8, -17.2, "g"], [-17.2, -15.7, "w"], [-15.7, -13.1, "g"], [-13.1, -12.25, "w"]])
	_run(true, -16.375, UP, tall, HOUSE, [[-20.75, -13.6, "w"], [-13.6, -12.4, "g"], [-12.4, -12.25, "w"]])
	_run(false, -16.6, UP, tall, ROOM, [[-12.6, -9.3, "w"]])
	# 階段。西から東へ上る
	_ramp(-19.4, -13.4, -16.25, -14.8, UP, Vector2(1, 0))
	for i in 15:
		_dress(Vector3(-19.2 + i * 0.4, 0.1 + i * 0.2 + 0.004, -15.52), Vector3(0.06, 0.03, 1.45), Parts.WALNUT)
	_floor_with_hole(-20.75, -12.25, -14.8, -6.75, -14.4, -9.9)
	_slab(-20.75, -19.4, -16.25, -14.8)
	_slab(-13.4, -12.25, -16.25, -14.8)
	_rail(-19.4, -13.4, -14.85, -14.75)
	_rail(-19.5, -19.4, -16.25, -14.85)
	_carpet(-20.75, -16.7, -14.8, -6.75, Color(0.52, 0.42, 0.33))
	_carpet(-16.5, -12.25, -14.8, -6.75, Color(0.47, 0.52, 0.5))
	_carpet(-20.75, -12.25, -14.75, -6.75, Color(0.5, 0.38, 0.28), UP, [[-14.4, -9.9]])
	_carpet(-20.75, -12.25, -14.8, -6.75, CEILING, UP - SLAB - 0.004, [[-14.4, -9.9]])
	_carpet(-20.75, -12.25, -16.25, -6.75, CEILING, TALL - 0.004)
	_pair(-21.4, -11.6, -16.9, -6.1, 0.2, Parts.CEMENT, 0.0, TALL)
	for z: float in [-16.52, -6.48]:  # 階の境の帯
		_dress(Vector3(-16.5, 2.86, z), Vector3(9.04, 0.16, 0.06), Parts.CREAM)
	for x: float in [-21.02, -11.98]:
		_dress(Vector3(x, 2.86, -11.5), Vector3(0.06, 0.16, 10.0), Parts.CREAM)
	_deco("tank", -19.5, TALL + 0.2, -14.8)
	_deco("tank", -13.5, TALL + 0.2, -8.0)
	_shack_top(-18.6, -14.6, -13.2, -8.6)


## 屋根の上に積み増した部屋。見た目だけ
func _shack_top(x0: float, x1: float, z0: float, z1: float) -> void:
	var at := Vector3((x0 + x1) / 2, TALL + 1.4, (z0 + z1) / 2)
	_dress(at, Vector3(x1 - x0, 2.6, z1 - z0), Parts.BRICK)
	_dress(at + Vector3.UP * 1.38, Vector3(x1 - x0 + 0.5, 0.14, z1 - z0 + 0.5), Parts.CEMENT)
	for turn: int in [0, 90, 180, -90]:
		var way := Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(turn)) * Vector3(x1 - x0, 0, z1 - z0) / 2
		_deco("window_a:%d" % (absi(turn) / 90), at.x + way.x, at.y + 0.1, at.z + way.z, turn)


## 酒場。x -15.5..-8.5, z 5.5..10.5。屋上はそのまま水道橋へ続き、西のタイルの階段から上がる
func _tavern() -> void:
	var inside := UP - SLAB
	_run(true, 5.625, 0, inside, TAVERN, [[-15.5, -14.8, "w"], [-14.8, -12.6, "g"], [-12.6, -11.6, "w"], [-11.6, -10.1, "d"], [-10.1, -8.5, "w"]])
	_run(true, 10.375, 0, inside, TAVERN, [[-15.5, -14.5, "w"], [-14.5, -13.0, "d"], [-13.0, -11.9, "w"], [-11.9, -9.5, "g"], [-9.5, -8.5, "w"]])
	_run(false, -15.375, 0, inside, TAVERN, [[5.75, 6.2, "w"], [6.2, 7.7, "d"], [7.7, 10.25, "w"]])
	_run(false, -8.625, 0, inside, TAVERN, [[5.75, 10.25, "w"]])
	_floor_with_hole(-15.5, -8.5, 5.5, 10.5, -12.5, 7.7)
	_carpet(-15.25, -8.75, 5.75, 10.25, Color(0.6, 0.55, 0.47))
	_carpet(-15.25, -8.75, 5.75, 10.25, CEILING, inside - 0.004, [[-12.5, 7.7]])
	_carpet(-15.3, -8.7, 5.7, 10.3, Color(0.6, 0.47, 0.38), UP, [[-12.5, 7.7]])
	_parapet(-15.5, -12.4, 5.5, 5.7, TAVERN)
	_parapet(-11.0, -8.5, 5.5, 5.7, TAVERN)
	_parapet(-13.6, -8.5, 10.3, 10.5, TAVERN)
	_parapet(-15.5, -15.3, 5.7, 8.5, TAVERN)
	_parapet(-8.7, -8.5, 5.7, 6.8, TAVERN)
	_parapet(-8.7, -8.5, 9.2, 10.3, TAVERN)
	_dress(Vector3(-12, 2.7, 5.3), Vector3(6.6, 0.08, 0.9), Parts.FLAG_GREEN)
	# 色とりどりのタイルの階段
	_ramp(-21.5, -15.5, 8.5, 10.5, UP, Vector2(1, 0))
	var hues := [Parts.SUN, Parts.SEA, Parts.CREAM, Parts.SKY, Parts.LEAFY, Parts.PEACH]
	for i in 15:
		var x := -21.3 + i * 0.4
		var y := (x + 21.5) * 0.5
		for k in 6:
			_dress(Vector3(x - 0.12, y + 0.002, 8.67 + k * 0.333), Vector3(0.16, 0.05, 0.31), hues[(i * 5 + k * (1 + i % 3)) % 6])
		_dress(Vector3(x, y + 0.012, 9.5), Vector3(0.05, 0.03, 1.98), Parts.CREAM.lightened(0.2))
		for z: float in [8.495, 10.505]:
			if i > 0:
				_dress(Vector3(x, y / 2, z), Vector3(0.36, y - 0.1, 0.02), hues[(i + int(z)) % 6].darkened(0.1))


func _shacks() -> void:
	# 陣地の前の家。壁画が陣地と大通りを向く
	_shack(-20.3, -17.0, -3.4, 1.6, 5.4, SHACK, [0, 180])
	_deco("mural_toucan", -20.3, 0.35, -0.9, -90, "mural_bay")
	_deco("mural_bay", -17.0, 0.35, -0.9, 90, "mural_toucan")
	_deco("window_a:1", -17.0, 4.4, -2.2, 90)
	_deco("window_a:3", -17.0, 4.4, 0.4, 90)
	_deco("window_a:4", -20.3, 4.4, -2.2, -90)
	_deco("window_a:2", -20.3, 4.4, 0.4, -90)
	_shack(-21.5, -18.0, 12.0, 16.0, 5.6, HOUSE, [0, 90, 180, -90])
	_shack(-14.0, -11.0, 15.6, 18.98, 3.2, SHACK, [90, 180, -90])
	# 酒場の角から出る壁
	_pair(-15.5, -15.15, 1.0, 5.5, 2.7, Parts.CREAM)
	_dress(Vector3(-15.325, 2.75, 3.25), Vector3(0.5, 0.1, 4.6), Parts.CEMENT)
	_deco("mural_goal", -15.15, 0.15, 3.2, 90)
	_deco("mural_bay", -15.5, 0.15, 3.2, -90, "mural_toucan")


# ---- 外 ----

func _avenue() -> void:
	_put("macaws", Transform3D.IDENTITY, true)
	_prop("barrier", -2.3, 2.3)
	_prop("cart", -2.5, -2.4, 90)
	_prop("speakers", -7.4, -1.9, 90)
	_prop("barrier", -6.2, 3.6, 90)
	_prop("kombi", -12.4, -3.9, 0)
	_prop("fruit", -11.6, 3.4, 20)
	_deco("pennants:13.6", -5.5, 4.7, 0, 90)
	_deco("pennants:13.6", -8.0, 4.9, 0, 90)
	_deco("laundry:3.1", -18.4, 4.9, -4.95, 90)
	_prop("streetlight", -16.2, 4.9)


## 地点Aのまわり。地点Bは180度回した形
func _site() -> void:
	# 中の遮蔽。山車の通り道(z -14..-12)は空けておく
	_prop("fruit", -2.7, -10.45)
	_prop("drums", 2.75, -10.4, 180)
	_prop("cart", 1.9, -15.5)
	_prop("barrier", -2.0, -15.6)
	_prop("goal", -5.8, -17.6)
	_put("football", Transform3D(Basis.IDENTITY, Vector3(-4.2, 0, -15.9)), false)
	_put("football", Transform3D(Basis.IDENTITY, Vector3(5.0, 0, 15.4)), false)
	_prop("kiosk", 5.6, -18.0)
	_prop("palm:5.4", -9.6, -18.2, 200)
	_prop("palm:6.2", 1.0, -18.3, 20)
	_prop("palm:5.0", 9.0, -17.9, 120)
	_prop("palm:5.8", 17.0, -17.6, 250)
	_prop("parasol:0", -1.9, -18.1, 170)
	_prop("parasol:1", 15.4, -14.4, 200)
	_prop("cart", 11.6, -12.6, 70)
	_prop("fruit", 15.6, -12.0, 90)
	_prop("kombi", 21.2, -17.6, 180)
	_prop("fruit", -16.6, -18.5)
	_prop("palm:5.6", -22.6, -16.6, 60)
	_prop("palm:5.2", -23.0, 14.3, 100)
	_prop("bench", -24.0, -9.0, 90)
	_prop("barrier", -23.0, -4.6, 90)
	_prop("barrier", -23.0, 4.6, 90)
	_prop("streetlight", -11.6, -17.2)
	_prop("streetlight", -22.6, 7.2)


func _paint_ground() -> void:
	_carpet(-24, 0, -6.5, 5.5, STREET)
	_carpet(-24, -12, 5.5, 19, DIRT)
	_carpet(-24, -12, -19, -6.5, DIRT.lightened(0.08))
	for i in 10:  # 大通りの、色の帯
		for side: int in [1, -1]:
			_look.box(Vector3((-15.5 + i * 1.5) * side, 0.005, 5.0 * side), Vector3(1.5, 0.004, 0.5), [Parts.FLAG_GREEN, Parts.FLAG_YELLOW, Parts.FLAG_BLUE][i % 3].lerp(STREET, 0.35), Vector3.ZERO, false)
			_look.box(Vector3((-15.5 + i * 1.5) * side, 0.005, -6.0 * side), Vector3(1.5, 0.004, 0.5), [Parts.FLAG_YELLOW, Parts.FLAG_BLUE, Parts.FLAG_GREEN][i % 3].lerp(STREET, 0.35), Vector3.ZERO, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 260:  # 大通りに散った紙吹雪
		var hue: Color = [Parts.FLAG_GREEN, Parts.FLAG_YELLOW, Parts.SKY, Parts.PEACH, Parts.CREAM][i % 5]
		_look.box(Vector3(rng.randf_range(-15, 15), 0.006, rng.randf_range(-4.6, 4.6)), Vector3(0.11, 0.003, 0.06), hue, Vector3(0, rng.randf() * PI, 0), false)
	# 北: 波模様の石畳と砂浜
	_look.box(Vector3(3, 0.002, -13), Vector3(30, 0.004, 12), Color(0.36, 0.36, 0.37), Vector3.ZERO, false)
	_look.box(Vector3(3, 0.004, -17.9), Vector3(30, 0.006, 2.2), Parts.SAND, Vector3.ZERO, false)
	for band in 6:
		var mid := -9.9 - band * 1.3
		for i in 100:
			var x := -12.0 + i * 0.3
			var a := mid + 0.34 * sin(x * TAU / 2.7)
			var b := mid + 0.34 * sin((x + 0.3) * TAU / 2.7)
			_look.quad(Vector3(x, 0.006, a - 0.32), Vector3(x + 0.3, 0.006, b - 0.32), Vector3(x + 0.3, 0.006, b + 0.32), Vector3(x, 0.006, a + 0.32), Vector3.UP, Color(0.64, 0.63, 0.6), false)
	# 南: 路地のサッカーコート
	_look.box(Vector3(-3, 0.002, 13), Vector3(30, 0.004, 12), DIRT.lightened(0.05), Vector3.ZERO, false)
	_look.box(Vector3(0, 0.004, 13.6), Vector3(17, 0.005, 8.8), Color(0.32, 0.46, 0.38), Vector3.ZERO, false)
	var chalk := Color(0.76, 0.76, 0.68)
	for line: Array in [[0, 9.25, 17, 0.1], [0, 17.95, 17, 0.1], [-8.45, 13.6, 0.1, 8.8], [8.45, 13.6, 0.1, 8.8], [0, 13.6, 17, 0.1], [5.8, 15.7, 4.2, 0.1], [3.7, 16.8, 0.1, 2.2], [7.9, 16.8, 0.1, 2.2]]:
		_look.box(Vector3(line[0], 0.008, line[1]), Vector3(line[2], 0.004, line[3]), chalk, Vector3.ZERO, false)
	for i in 32:
		var way := Vector3.BACK.rotated(Vector3.UP, i * TAU / 32)
		var next := Vector3.BACK.rotated(Vector3.UP, (i + 1) * TAU / 32)
		var mid := Vector3(0, 0.009, 13.6)
		_look.quad(mid + way * 2.3, mid + next * 2.3, mid + next * 2.4, mid + way * 2.4, Vector3.UP, chalk, false)
	for side: int in [1, -1]:  # 地点の大きな文字
		var label := Label3D.new()
		label.text = "A" if side == 1 else "B"
		label.font_size = 400
		label.pixel_size = 0.007
		label.outline_size = 0
		label.modulate = Color(0.95, 0.9, 0.7, 0.4)
		label.position = Vector3(0, 0.02, -SITE * side)
		label.rotation = Vector3(-PI / 2, 0.0 if side == 1 else PI, 0)
		add_child(label)


func _furnish() -> void:
	# 家の1階
	_prop("sofa", -17.3, -8.6, -90)
	_prop("table_set", -19.2, -12.2, 90)
	_prop("stove", -20.35, -7.3, 90)
	_prop("fruit", -12.9, -7.6, 90)
	_prop("plant", -16.0, -7.3)
	# 2階
	_prop("hammock", -18.6, -13.6, 0, UP)
	_prop("sofa", -17.2, -11.0, -90, UP)
	_prop("coffee_table", -18.5, -11.0, 90, UP)
	_prop("bookshelf", -16.2, -11.6, 90, UP)
	_prop("table_set", -15.0, -12.9, 0, UP)
	_prop("plant", -20.3, -7.2, 0, UP)
	_prop("plant", -12.7, -11.6, 0, UP)
	# 酒場
	_prop("bar", -10.0, 8.3, -90)
	_deco("bottles", -8.75, 0.6, 8.3, -90)
	_prop("table_set", -12.35, 9.75)
	# 屋上
	_prop("tank", -9.7, 9.5, 0, UP)
	_prop("tank", -14.5, 6.5, 0, UP)
	_prop("table_set", -9.9, 6.3, 0, UP)
	_lamps(UP - SLAB, [Vector2(-18.7, -10.5), Vector2(-14.4, -12), Vector2(-14.4, -7.6), Vector2(-13.8, 9), Vector2(-10.6, 6.8)])
	_lamps(TALL, [Vector2(-18.7, -9.5), Vector2(-14.4, -12.4), Vector2(-14.4, -8)])


func _lamps(y: float, spots: Array) -> void:
	for at: Vector2 in spots:
		_deco("lamp", at.x, y, at.y)


# ---- 仕掛け ----

func _tricks() -> void:
	for side: int in [1, -1]:
		add_child(Gondola.new(self, side))
		_put("station", Transform3D(Basis.IDENTITY, Vector3(-1.6 * side, UP, -8.8)), true)
		_put("station", Transform3D(Basis(Vector3.UP, PI), Vector3(-1.6 * side, UP, 8.8)), true)
		for i in 20:  # 綱。ゴンドラの通る高さに合わせて張る
			var ends := []
			for k in 2:
				var z := -8.5 + (i + k) * 0.85
				ends.append(Vector3(-1.6 * side, Gondola.rise(clampf(z / Gondola.ENDS / 2 + 0.5, 0.0, 1.0)) + 3.3, z))
			_look._beam(ends[0], ends[1], 0.04, Parts.DARK)
		var ride := Float.new()
		ride.closed_at = Vector3(0, 0, -SITE * side)
		ride.rotation.y = 0.0 if side == 1 else PI
		add_child(ride)
		doors.append(ride)
		uses.append({"at": [Vector3(2.75 * side, 1.2, -10.4 * side)], "doors": [doors.size() - 1], "name": "太鼓",
				"texts": ["太鼓を鳴らす(山車が動く)", "太鼓を鳴らす(山車が戻る)"]})
		var bridge := Bridge.new()
		bridge.closed_at = Vector3(-8.5 * side, UP, -8.0 * side)
		bridge.rotation.y = 0.0 if side == 1 else PI
		bridge.use = uses.size()
		bridge.look = StandardMaterial3D.new()
		bridge.look.albedo_color = WOOD
		bridge.look.roughness = 1.0
		_plank_look(bridge.look)
		add_child(bridge)
		doors.append(bridge)
		uses.append({"at": [Vector3(-7.7 * side, UP + 1.3, -8.0 * side), Vector3(-12.5 * side, UP + 1.3, -8.0 * side)], "doors": [doors.size() - 1],
				"name": "跳ね橋", "texts": ["跳ね橋を下ろす", "跳ね橋を上げる"], "shoot": true})


func _signs() -> void:
	_dress(Vector3(-10.85, 2.45, 4.87), Vector3(2.1, 0.42, 0.04), Parts.FLAG_BLUE)
	_letters("BOTECO", -10.85, 2.45, 4.84, 180, 90)
	_letters("RIO", -11.97, 1.7, -7.95, 90, 190)
	_letters("COCO GELADO", 5.6, 2.38, -16.82, 0, 70)
	_letters("TELEFÉRICO", -1.6, UP + 2.98, -8.63, 0, 52)
	_letters("TELEFÉRICO", 1.6, UP + 2.98, -8.63, 0, 52)


func _letters(text: String, x: float, y: float, z: float, turn: float, tall: int) -> void:
	super(text, x, y, z, turn, tall)
	for i in 2:
		(get_child(get_child_count() - 1 - i) as Label3D).modulate = Color(0.95, 0.88, 0.62)


## 復活する所。壁や遮蔽の陰で、陣地、家の中、路地、高台に散らす
func _come_back() -> void:
	_respawn(-26.5, -12.0, -90)
	_respawn(-26.5, 12.0, -90)
	_respawn(-25.0, -6.5, -90)
	_respawn(-22.2, 0.0, -90)
	_respawn(-19.0, -17.8, -90)
	_respawn(-15.7, 17.3, -90)
	_respawn(-16.6, 13.4, -90)
	_respawn(-19.3, -9.8, 180)
	_respawn(-14.3, -13.5, 180)
	_respawn(-13.9, 6.6, 180)
	_respawn(-15.4, -7.7, 0, UP)
	_respawn(-13.6, 9.4, -90, UP)


# ---- 遠景と光 ----

func _far_away() -> void:
	for kind: String in ["far_bay", "far_hill"]:
		Parts.prepare(kind)
		_show(Parts._made[kind][0], false)


func _light() -> void:
	super()
	var sun: DirectionalLight3D = get_child(get_child_count() - 2)
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.0
	var env: Environment = (get_child(get_child_count() - 1) as WorldEnvironment).environment
	var paint := ProceduralSkyMaterial.new()
	paint.sky_top_color = Color(0.17, 0.47, 0.8)
	paint.sky_horizon_color = Color(0.78, 0.89, 0.93)
	paint.ground_horizon_color = Color(0.78, 0.89, 0.93)
	paint.ground_bottom_color = Color(0.5, 0.62, 0.66)
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = paint
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED  # 窓ガラスに空が映ると、向こうの人が見にくい


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(-4.5, UP, -7.9), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(5.0, UP, 8.0), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(3.4, 0, -15.0), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(4.2, 0, 1.0), 1.65, 0.0, PI / 2)

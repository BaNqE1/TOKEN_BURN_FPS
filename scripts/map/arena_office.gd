extends "res://scripts/map/map_base.gd"
## オフィス。46m x 30m。吹き抜けを囲む2階建てのビル(32m x 20m)。1階も2階も、建物全体が戦場になる。
## 窓ガラスと仕切りのガラスは撃つと割れ、割れた窓は乗り越えられる。2階の床には、撃つか F で開く落とし戸がある。
## 階段は両側に1つずつ。2階の回廊の手すりからは、エリアを見下ろせる。

const X := 16.0
const Z := 10.0
const T := 0.25
const UP := 3.0        # 2階の床の高さ
const SLAB := 0.25
const TOP := 5.8       # 天井の高さ
const SILL := 0.9      # 窓の下。乗り越えられる
const LINTEL := 2.5    # 窓の上
const WALL_COLOR := Color(0.84, 0.85, 0.86)
const OUTSIDE := Color(0.62, 0.66, 0.72)
const ACCENT := Color(0.16, 0.45, 0.5)
const CEILING := Color(0.95, 0.95, 0.94)
const HEDGE := Color(0.26, 0.46, 0.28)


func _ready() -> void:
	title = "オフィス"
	_shell(Vector2(46, 30), 3.6, 20.8, 3.8)
	_outer_walls()
	_ground_floor()
	_upper_floor()
	_furnish_ground()
	_furnish_upper()
	_garden()
	_zone(3.9)
	_light()
	_long_match()


## 途中で復活するモード用。復活できる場所と、コンクエストの地点。地点は、北と南の事務室の真ん中
func _long_match() -> void:
	flags = [Vector3(-1.0, 0, -7.3), Vector3(1.0, 0, 7.3)]
	flag_half = 2.3
	_respawn(-21.6, -12.6, -90)
	_respawn(-21.6, 12.6, -90)
	_respawn(-20.8, 0, -90)
	_respawn(-14.2, 1.4, -90)
	_respawn(-15.0, -12.6, -90)
	_respawn(-15.0, 12.6, -90)
	_respawn(-8.6, -6.0, -90)
	_respawn(13.0, -8.6, 90)
	_respawn(-15.0, 1.0, -90, UP)
	_respawn(-11.0, -5.6, 90, UP)


## 壁を1列に作る。parts: [始まり, 終わり, 種類]。w=壁 d=出入口 g=窓 f=床からのガラス o=何もない
## along_x なら x の向きに伸び、at は壁の中心の z。そうでなければ逆
func _run(along_x: bool, at: float, base: float, height: float, color: Color, parts: Array) -> void:
	for p: Array in parts:
		var x0: float = p[0] if along_x else at - T / 2
		var x1: float = p[1] if along_x else at + T / 2
		var z0: float = at - T / 2 if along_x else p[0]
		var z1: float = at + T / 2 if along_x else p[1]
		match p[2]:
			"w":
				_pair(x0, x1, z0, z1, height, color, 0.0, base)
			"d":
				_pair(x0, x1, z0, z1, height - 2.3, color, 0.0, base + 2.3)
			"g", "f":
				var low := SILL if p[2] == "g" else 0.08
				_pair(x0, x1, z0, z1, low, color, 0.0, base)
				_pair(x0, x1, z0, z1, height - LINTEL, color, 0.0, base + LINTEL)
				if along_x:
					_glass(x0, x1, at - 0.015, at + 0.015, base + low, base + LINTEL)
				else:
					_glass(at - 0.015, at + 0.015, z0, z1, base + low, base + LINTEL)


func _outer_walls() -> void:
	# 西(正面玄関)。東は180度回した同じ形
	_run(false, -X + T / 2, 0, UP, OUTSIDE, [[-10, -8.2, "w"], [-8.2, -5.4, "g"], [-5.4, -1.5, "w"], [-1.5, 1.5, "d"], [1.5, 5.4, "w"], [5.4, 8.2, "g"], [8.2, 10, "w"]])
	_run(false, -X + T / 2, UP, TOP - UP, OUTSIDE, [[-10, -8.8, "w"], [-8.8, -5.4, "g"], [-5.4, -2.6, "w"], [-2.6, 2.6, "g"], [2.6, 5.4, "w"], [5.4, 8.8, "g"], [8.8, 10, "w"]])
	# 北(庭の側)
	_run(true, -Z + T / 2, 0, UP, OUTSIDE, [[-15.75, -13.6, "w"], [-13.6, -10.2, "g"], [-10.2, -7.4, "w"], [-7.4, -5.8, "d"], [-5.8, -2.8, "w"], [-2.8, 0.6, "g"],
			[0.6, 5, "w"], [5, 8.4, "g"], [8.4, 11.6, "w"], [11.6, 13.2, "d"], [13.2, 15.75, "w"]])
	_run(true, -Z + T / 2, UP, TOP - UP, OUTSIDE, [[-15.75, -13.6, "w"], [-13.6, -8.5, "g"], [-8.5, -4.2, "w"], [-4.2, 2.6, "g"], [2.6, 7.5, "w"], [7.5, 12.6, "g"], [12.6, 15.75, "w"]])
	# 屋根。吹き抜けの上は天窓で、梁だけが渡る
	_pair(-X, X, -Z, -4.5, 0.15, DECK_COLOR, 0.0, TOP)
	_pair(-X, -5, -4.5, 4.5, 0.15, DECK_COLOR, 0.0, TOP)
	_pair(-2.6, -2.4, -4.5, 4.5, 0.15, METAL_TRIM, 0.0, TOP)
	# 玄関のひさし
	_pair(-X - 1.6, -X, -2.0, 2.0, 0.12, ACCENT, 0.0, 2.6)


func _ground_floor() -> void:
	# 廊下と部屋を分ける壁。吹き抜けに面した所はガラス
	_run(true, -4.6, 0, UP - SLAB, WALL_COLOR, [[-15.75, -13, "w"], [-13, -11.4, "d"], [-11.4, -5.1, "w"], [-5.1, -1.7, "f"], [-1.7, -0.1, "d"],
			[-0.1, 1.8, "w"], [1.8, 5.1, "g"], [5.1, 8.2, "w"], [8.2, 9.8, "d"], [9.8, 15.75, "w"]])
	# 北の2部屋の仕切り
	_run(false, 3.2, 0, UP - SLAB, WALL_COLOR, [[-9.75, -9.6, "w"], [-9.6, -8.1, "d"], [-8.1, -4.725, "w"]])
	# ロビーの奥の壁。玄関から吹き抜けへの見通しを切る
	_pair(-8.75, -8.4, -2.9, 1.3, UP - SLAB, ACCENT)
	# 吹き抜けの柱
	_pair(-5.25, -4.75, -4.7, -4.2, TOP, WALL_COLOR)
	_pair(-5.25, -4.75, 4.2, 4.7, TOP, WALL_COLOR)
	_pair(4.55, 4.85, -9.75, -8.8, UP - SLAB, WALL_COLOR)
	_pair(5.0, 5.25, -3.6, -2.1, UP - SLAB, ACCENT)  # 事務室から向こうの玄関への見通しを切る
	_stairs()
	# 床の色: ロビーは明るい石、部屋はカーペットと板張り
	_carpet(-15.75, -5, -4.475, 4.475, Color(0.72, 0.72, 0.7))
	_carpet(-5, 0, -4.475, 4.475, Color(0.5, 0.52, 0.54))
	_carpet(-15.75, 3.08, -9.75, -4.725, Color(0.27, 0.34, 0.42))
	_carpet(3.32, 15.75, -9.75, -4.725, Color(0.55, 0.42, 0.3))


## ロビーから東へ上る階段。高い側の下は、南の部屋の出入口(x=-9.8..-8.2)へ通り抜けられる。低い側の下は物置でふさぐ
func _stairs() -> void:
	const FOOT := -14.6
	const WAY := -9.8  # ここから東が通り道。段の裏は、低い所で2.15m
	_ramp(FOOT, -8.6, 3.0, 4.475, UP, Vector2(1, 0), 0.0, SLAB)
	_ramp(FOOT + SLAB * 2, WAY, 3.0, 4.475, (WAY - FOOT) / 2 - SLAB, Vector2(1, 0), 0.0, 0.0, WALL_COLOR)
	for side: int in [1, -1]:
		var turn := Vector3(side, 1, side)
		for i in 15:  # 段の縁。通り道の上では、裏にも桟を出す
			var x := FOOT + 0.2 + i * 0.4
			var y := (x - FOOT) * 0.5
			_box(Vector3(x, y + 0.004, 3.74) * turn, Vector3(0.05, 0.03, 1.47), METAL_TRIM, false)
			if x > WAY:
				_box(Vector3(x, y - SLAB - 0.01, 3.74) * turn, Vector3(0.1, 0.06, 1.47), METAL_TRIM, false)
		# 側板。坂に沿わせる
		var mesh := BoxMesh.new()
		mesh.size = Vector3(6.65, 0.25, 0.03)
		mesh.material = StandardMaterial3D.new()
		mesh.material.albedo_color = METAL_TRIM
		var board := MeshInstance3D.new()
		board.mesh = mesh
		board.position = Vector3(-11.6, UP / 2 - SLAB / 2, 2.985) * turn
		board.rotation.z = atan(0.5) * side
		add_child(board)
		# 通り道の角の柱と、物置の扉
		_box(Vector3(WAY - 0.05, 1.06, 2.985) * turn, Vector3(0.1, 2.12, 0.03), METAL_TRIM, false)
		_box(Vector3(-10.75, 0.72, 2.99) * turn, Vector3(0.96, 1.34, 0.02), METAL_TRIM, false)
		_box(Vector3(-10.75, 0.71, 2.985) * turn, Vector3(0.88, 1.28, 0.02), ACCENT, false)
		_box(Vector3(-10.42, 0.75, 2.96) * turn, Vector3(0.04, 0.16, 0.04), METAL_TRIM, false)


func _upper_floor() -> void:
	# 北の棟の床。落とし戸の穴を2つ空ける
	_floor_with_hole(-15.75, 1.0, -9.75, -4.5, -9.6, -7.2)
	_floor_with_hole(1.0, 15.75, -9.75, -4.5, 9.8, -6.9)
	# 西の棟の床。階段の穴を空ける
	_slab(-15.75, -5, -4.5, 3.0)
	_slab(-15.75, -14.6, 3.0, 4.5)
	_slab(-8.6, -5, 3.0, 4.5)
	# ガラスの手すり: 吹き抜けと階段
	_rail(-5.05, -4.95, -4.2, 4.2)
	_rail(-4.75, 4.75, -4.5, -4.4)
	_rail(-14.6, -8.6, 2.9, 3.0)
	_rail(-14.7, -14.6, 3.0, 4.5)
	# 天井は白。暗くしないで、人を見やすくする
	_carpet(-15.75, 15.75, -9.75, -4.5, CEILING, UP - SLAB - 0.004, [[-9.6, -7.2], [9.8, -6.9]])
	_carpet(-15.75, -5, -4.5, 3.0, CEILING, UP - SLAB - 0.004)
	_carpet(-15.75, 15.75, -9.75, -4.5, CEILING, TOP - 0.004)
	_carpet(-15.75, -5, -4.5, 4.5, CEILING, TOP - 0.004)
	# 棟を分ける壁
	_run(true, -4.6, UP, TOP - UP, WALL_COLOR, [[-15.75, -12.9, "w"], [-12.9, -11.3, "d"], [-11.3, -9.4, "w"], [-9.4, -6.9, "f"], [-6.9, -5.25, "o"]])
	# 階段の上の壁は、南の棟の北側にあたる
	_run(true, 4.6, UP, TOP - UP, WALL_COLOR, [[-15.75, -8.6, "w"], [-8.6, -6.9, "d"], [-6.9, -5.25, "w"]])
	_run(false, 3.2, UP, TOP - UP, WALL_COLOR, [[-9.75, -7.4, "w"]])
	_carpet(-15.75, -5, -4.5, 2.9, Color(0.42, 0.3, 0.24), UP)
	_carpet(-15.75, 15.75, -9.75, -4.5, Color(0.3, 0.38, 0.4), UP, [[-9.6, -7.2], [9.8, -6.9]])


func _slab(x0: float, x1: float, z0: float, z1: float) -> void:
	_pair(x0, x1, z0, z1, SLAB, DECK_COLOR, 0.0, UP - SLAB)


func _floor_with_hole(x0: float, x1: float, z0: float, z1: float, hx: float, hz: float) -> void:
	_slab(x0, hx - 0.8, z0, z1)
	_slab(hx + 0.8, x1, z0, z1)
	_slab(hx - 0.8, hx + 0.8, z0, hz - 0.8)
	_slab(hx - 0.8, hx + 0.8, hz + 0.8, z1)
	_hatch(hx, hz, UP)


## ガラスの手すり。上の棒だけが硬い
func _rail(x0: float, x1: float, z0: float, z1: float) -> void:
	_pair(x0, x1, z0, z1, 0.06, METAL_TRIM, 0.0, UP)
	_pair(x0, x1, z0, z1, 0.06, METAL_TRIM, 0.0, UP + 0.94)
	if x1 - x0 > z1 - z0:
		_glass(x0, x1, (z0 + z1) / 2 - 0.015, (z0 + z1) / 2 + 0.015, UP + 0.06, UP + 0.94)
	else:
		_glass((x0 + x1) / 2 - 0.015, (x0 + x1) / 2 + 0.015, z0, z1, UP + 0.06, UP + 0.94)


## 見た目だけの床。holes は落とし戸の中心 [x, z]
func _carpet(x0: float, x1: float, z0: float, z1: float, color: Color, y := 0.0, holes := []) -> void:
	var cuts := [x0]
	for hole: Array in holes:
		cuts.append_array([hole[0] - 0.9, hole[0] + 0.9])
	cuts.append(x1)
	for i in range(cuts.size() - 1):
		var z_parts := [[z0, z1]]
		if i % 2 == 1:
			var hz: float = holes[i / 2][1]
			z_parts = [[z0, hz - 0.9], [hz + 0.9, z1]]
		for part: Array in z_parts:
			for side: int in [1, -1]:
				_box(Vector3((cuts[i] + cuts[i + 1]) / 2 * side, y + 0.001, (part[0] + part[1]) / 2 * side), Vector3(cuts[i + 1] - cuts[i], 0.003, part[1] - part[0]), color, false)


## 向かい合わせの机。x, z は島の真ん中。間の板は撃ち抜ける
func _island(x: float, z: float, count: int, y := 0.0) -> void:
	for i in count:
		var at := x + (i - (count - 1) / 2.0) * 1.55
		_prop("desk_code" if i % 2 == 0 else "desk_dual", at, z + 0.42, 0, y)
		_prop("desk_dual" if i % 2 == 0 else "desk_code", at, z - 0.42, 180, y)
		_prop("chair", at + 0.1, z + 1.12, 12 if i % 2 == 0 else -20, y)
		_prop("chair", at - 0.1, z - 1.12, 165 if i % 2 == 0 else 200, y)
	_plank(x - count * 0.775, x + count * 0.775, z - 0.02, z + 0.02, 1.35, y)


func _lamps(y: float, spots: Array) -> void:
	for at: Vector2 in spots:
		_prop("lamp", at.x, at.y, 0, y)


## 壁の文字。turn(度)=0 で +Z を向く。反対側にも置く
func _letters(text: String, x: float, y: float, z: float, turn: float, tall: int) -> void:
	for side: int in [1, -1]:
		var label := Label3D.new()
		label.text = text
		label.font_size = tall
		label.pixel_size = 0.004
		label.outline_size = 0
		label.double_sided = false
		label.position = Vector3(x * side, y, z * side)
		label.rotation.y = deg_to_rad(turn) + (0.0 if side == 1 else PI)
		add_child(label)


func _furnish_ground() -> void:
	# ロビー
	_prop("reception", -10.1, -0.8, 90)
	_prop("chair", -9.35, -0.3, 60)
	_prop("sofa", -14.0, -4.0)
	_prop("coffee_table", -14.0, -3.0)
	_prop("vase", -13.9, -3.0, 0, 0.42)
	_prop("plant", -15.3, -2.3)
	_prop("plant", -15.3, 2.1)
	_prop("painting", -10.0, -4.47, 0, 1.6)
	_prop("elevator", -8.4, -0.8, 90)
	_letters("受付", -8.77, 2.1, -0.8, -90, 90)
	# 吹き抜け: 木を囲む花壇。しゃがむと隠れられる
	add_child(Props.make("big_tree"))
	_prop("flowerbed", -2.5, 1.5)
	_prop("flowerbed", -2.7, -2.3, 90)
	_prop("plant", -4.5, -3.8)
	# 事務室(北西)
	_island(-3.1, -7.2, 2)
	_island(-14.0, -7.5, 1)
	_prop("copier", 0.2, -9.35)
	_prop("bookshelf", 2.2, -5.0, 180)
	_prop("bookshelf", -10.2, -4.95, 180)
	_prop("cooler", 1.0, -9.5)
	_prop("plant", 2.75, -7.6)
	_prop("plant", -11.3, -9.3)
	_prop("bin", -5.3, -6.0)
	_prop("whiteboard", 0.9, -6.6, 75)
	_prop("clock", -8.8, -9.74, 0, 2.2)
	# 休憩室と会議室(北東)
	_prop("meeting_table", 6.3, -7.4)
	for i in 3:
		_prop("chair", 5.3 + i, -6.45, 15 - 15 * i)
		_prop("chair", 5.3 + i, -8.35, 170 + 12 * i)
	_prop("vase", 6.6, -7.4, 0, 0.745)
	_prop("television", 3.33, -5.5, 90)
	_prop("vending", 15.3, -8.8, -90)
	_prop("vending", 15.3, -7.7, -90)
	_prop("sofa", 13.3, -5.2, 180)
	_prop("coffee_table", 13.3, -6.2)
	_prop("vase", 13.5, -6.2, 0, 0.42)
	_prop("plant", 15.3, -5.2)
	_prop("plant", 10.8, -9.3)
	_prop("bin", 15.4, -6.9)
	_lamps(UP - SLAB, [Vector2(-13.5, -7.2), Vector2(-6.5, -7.2), Vector2(-3, -7.2), Vector2(0.6, -7.2), Vector2(6.3, -7.2), Vector2(13, -7.2), Vector2(-12, -0.8), Vector2(-12, 1.8), Vector2(-6.8, 0)])


func _furnish_upper() -> void:
	# 西の棟: 役員の机と、吹き抜けを見下ろす休憩所
	_prop("desk_dual", -13.6, -1.6, 90, UP)
	_prop("chair", -12.7, -1.6, 80, UP)
	_prop("bookshelf", -10.5, -4.28, 0, UP)
	_prop("television", -14.3, -4.46, 0, UP)
	_prop("plant", -15.3, -4.0, 0, UP)
	_prop("plant", -15.3, 2.2, 0, UP)
	_prop("sofa", -9.2, -0.8, 90, UP)
	_prop("coffee_table", -8.1, -0.8, 90, UP)
	_prop("vase", -8.1, -0.6, 0, UP + 0.42)
	_plank(-9.95, -9.9, -2.2, 0.6, 1.35, UP)
	_prop("cooler", -5.7, 3.9, -90, UP)
	# 北の棟: 仕切りのある机、サーバー、会議
	_island(-13.3, -7.2, 2, UP)
	_island(-4.9, -7.6, 2, UP)
	_prop("copier", -0.6, -9.35, 0, UP)
	_prop("whiteboard", -1.2, -6.7, 90, UP)
	for i in 3:
		_prop("server", 2.65, -9.3 + i * 0.85, -90, UP)
	_prop("bookshelf", 3.55, -8.5, 90, UP)
	_prop("meeting_table", 6.5, -7.6, 90, UP)
	for i in 3:
		_prop("chair", 5.6, -8.5 + i * 0.9, -80 - 12 * i, UP)
		_prop("chair", 7.4, -8.5 + i * 0.9, 100 - 12 * i, UP)
	_prop("vase", 6.5, -7.5, 0, UP + 0.745)
	_island(13.3, -7.4, 1, UP)
	_prop("plant", 15.3, -9.3, 0, UP)
	_prop("plant", 4.0, -5.0, 0, UP)
	_prop("plant", -7.6, -9.3, 0, UP)
	_prop("bin", -2.9, -6.3, 0, UP)
	_prop("clock", 4.0, -9.74, 0, UP + 2.2)
	_lamps(TOP, [Vector2(-13.3, -7.2), Vector2(-9.5, -7.2), Vector2(-5, -7.2), Vector2(0, -7.2), Vector2(6.5, -7.2), Vector2(10, -7.2), Vector2(13.3, -7.2), Vector2(-12.5, -1), Vector2(-8, -1)])


## 建物の外。互い違いの塀で、端から端までは見通せない
func _garden() -> void:
	for wall: Array in [[-9.4, -9.1, -15.0, -12.2], [-3.4, -3.1, -12.9, -10.0], [8.6, 8.9, -15.0, -12.2], [4.0, 4.3, -12.1, -10.0]]:
		_pair(wall[0], wall[1], wall[2], wall[3], 2.7, OUTSIDE)
	_pair(-1.6, 0.2, -12.6, -12.1, 1.1, HEDGE)
	_pair(5.6, 7.4, -12.6, -12.1, 1.1, HEDGE)
	_pair(-17.9, -17.5, -6.6, -3.6, 1.1, HEDGE)
	_pair(-17.9, -17.5, 3.6, 6.6, 1.1, HEDGE)
	_prop("tree", -12.6, -13.8)
	_prop("tree", -3.4, -14.2)
	_prop("tree", 1.6, -14.0)
	_prop("tree", 12.0, -13.8)
	_prop("tree", -20.6, -10.6)
	_prop("tree", -20.6, 10.6)
	_prop("bench", -7.2, -14.4)
	_prop("bench", 5.4, -14.4)
	_prop("bench", -22.3, 6.4, 90)
	_prop("streetlight", -18.6, -2.6)
	_prop("streetlight", -18.6, 2.6)
	_vehicle(BIKE, Vector3(-18.4, 0, -9.4), 75)
	_carpet(-15.9, 15.9, -14.95, -10.05, Color(0.33, 0.45, 0.3))
	_letters("TOKEN OFFICE", -X - 1.62, 2.98, 0, -90, 120)
	# 2階から見える、遠くの街並み。見た目だけ
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 16:
		var tall := rng.randf_range(7, 20)
		var at := Vector3(-44 + i * 5.8, tall / 2 - 2, -30 - rng.randf() * 10)
		for side: int in [1, -1]:
			_box(at * Vector3(side, 1, side), Vector3(rng.randf_range(3.5, 5.0), tall, 4), Color(0.5, 0.56, 0.64).lightened(rng.randf() * 0.2), false)
			if i < 9:
				_box(Vector3((-40 - i % 3 * 3) * side, tall / 2 - 2, (-24 + i * 6) * side), Vector3(4, tall, 4), Color(0.52, 0.58, 0.66), false)


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(-7.4, UP, -5.6), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(6.4, UP, 1.4), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(3.4, 0, 0.4), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(-6.3, 0, -6.0), 1.65, 0.0, PI / 2)

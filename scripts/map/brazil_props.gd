extends "res://scripts/map/china_props.gd"
## リオの丘の小物と遠景。曲がった面(quad など)は china_props.gd のものを使う。
## stamp で、できあがった小物の見た目を別の形に写し取り、マップ全体を1つの形にまとめて描画を軽くする。

const CREAM := Color(0.82, 0.78, 0.68)
const SUN := Color(0.8, 0.65, 0.32)
const SEA := Color(0.3, 0.53, 0.5)
const PEACH := Color(0.8, 0.58, 0.46)
const SKY := Color(0.4, 0.53, 0.64)
const LEAFY := Color(0.38, 0.54, 0.37)
const BRICK := Color(0.57, 0.4, 0.31)
const CEMENT := Color(0.58, 0.57, 0.54)
const FLAG_GREEN := Color(0.12, 0.45, 0.26)   # 国旗の緑、黄、青
const FLAG_YELLOW := Color(0.9, 0.74, 0.22)
const FLAG_BLUE := Color(0.14, 0.25, 0.5)
const SAND := Color(0.72, 0.64, 0.48)
const PAINTS := [SUN, SEA, PEACH, CREAM, SKY, LEAFY, BRICK]
const FLOAT := Vector3(4.8, 1.05, 1.9)        # 山車の台
const CABIN := Vector3(2.0, 0.95, 2.6)        # ゴンドラの床と、腰までの壁

static var _cube := []   # 1辺1mの箱と球の [点, 法線]
static var _globe := []
static var _copies := {} # 小物の名前 -> 見た目の [点, 法線, 色]


static func prepare(kind: String) -> void:
	var part := kind.split(":")
	var build := new()
	if _made.has(kind) or not build.has_method("_" + part[0]):
		return
	build._rng.seed = hash(kind)
	build.callv("_" + part[0], Array(part.slice(1)).map(func(s: String) -> float: return float(s)))
	_made[kind] = build._finish()


static func make(kind: String) -> Node3D:
	prepare(kind)
	return Base.make(kind)


func box(at: Vector3, size: Vector3, color: Color, turn := Vector3.ZERO, solid := true) -> void:
	if _cube.is_empty():
		_cube = _unit(BoxMesh.new())
	_cast(_cube, at, size, color, turn, solid)


func ball(at: Vector3, size: Vector3, color: Color, turn := Vector3.ZERO, solid := false) -> void:
	if _globe.is_empty():
		var mesh := SphereMesh.new()
		mesh.radial_segments = 8
		mesh.rings = 4
		_globe = _unit(mesh)
	_cast(_globe, at, size, color, turn, solid)


static func _unit(mesh: PrimitiveMesh) -> Array:
	var build := new()
	build._add(mesh, Transform3D.IDENTITY, Color.WHITE, false)
	return [build._verts, build._normals]


## 1辺1mの形を、伸ばして置く。1点ずつ計算するより、ずっと速い
func _cast(unit: Array, at: Vector3, size: Vector3, color: Color, turn: Vector3, solid: bool) -> void:
	var basis := Basis.from_euler(turn)
	var verts: PackedVector3Array = Transform3D(basis.scaled_local(size), at) * (unit[0] as PackedVector3Array)
	_verts.append_array(verts)
	_normals.append_array(Transform3D(basis.scaled_local(Vector3.ONE / size), Vector3.ZERO) * (unit[1] as PackedVector3Array))
	var paint := PackedColorArray()
	paint.resize(verts.size())
	paint.fill(color)
	_colors.append_array(paint)
	if solid:
		_solid.append_array(verts)


## 小物の見た目を、ここへ写す
func stamp(kind: String, at: Transform3D) -> void:
	prepare(kind)
	if not _copies.has(kind):
		var arrays: Array = _made[kind][0].surface_get_arrays(0)
		_copies[kind] = [arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_COLOR]]
	_verts.append_array(at * (_copies[kind][0] as PackedVector3Array))
	_normals.append_array(Transform3D(at.basis, Vector3.ZERO) * (_copies[kind][1] as PackedVector3Array))
	_colors.append_array(_copies[kind][2])


## 平らな絵の1枚。points は XY の上の凸多角形。正面は +Z
func sheet(points: Array, color: Color, z: float) -> void:
	for i in range(1, points.size() - 1):
		var a := Vector3(points[0].x, points[0].y, z)
		var b := Vector3(points[i].x, points[i].y, z)
		var c := Vector3(points[i + 1].x, points[i + 1].y, z)
		quad(a, b, c, c, Vector3.BACK, color, false)


func disc(at: Vector2, r: Vector2, color: Color, z: float, from := 0.0, to := TAU, turn := 0.0) -> void:
	var points := []
	for i in 19:
		points.append(at + (Vector2.from_angle(lerpf(from, to, i / 18.0)) * r).rotated(turn))
	sheet(points, color, z)


## 回転体。rings は [半径, 高さ]
func lathe(at: Vector3, rings: Array, color: Color, sides := 14, wobble := 0.0) -> void:
	for i in rings.size() - 1:
		for k in sides:
			var p := []
			for j: Array in [[i, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				var yaw: float = (j[1] % sides) * TAU / sides
				var r: float = rings[j[0]][0] * (1.0 + wobble * sin(yaw * 3.0 + j[0] * 1.7))
				p.append(at + Vector3(sin(yaw) * r, rings[j[0]][1], cos(yaw) * r))
			quad(p[0], p[1], p[2], p[3], p[0] + p[2] - at * 2.0 + Vector3.UP * 0.1, color.darkened(0.05 * ((i + k) % 3)), false)


# ---- アーチの水道橋 ----

## アーチの天井の曲がった部分。幅 wide の口の上をふさぐ。厚さは 2.4m
func _arch(wide: float) -> void:
	for i in 14:
		var p := Vector3(-cos(i * PI / 14) * wide / 2, 1.95 + sin(i * PI / 14) * 0.72, 1.2)
		var q := Vector3(-cos((i + 1) * PI / 14) * wide / 2, 1.95 + sin((i + 1) * PI / 14) * 0.72, 1.2)
		var back := Vector3(0, 0, -2.4)
		for face: int in [0, 1]:
			var off := back * face
			quad(p + off, q + off, Vector3(q.x, 2.75, 1.2) + off, Vector3(p.x, 2.75, 1.2) + off, Vector3(0, 0, 1 - face * 2), CREAM)
		quad(p, q, q + back, p + back, Vector3(-p.x, -1, 0), CREAM.darkened(0.12))
		for face: int in [-1, 1]:  # 口のふちの石
			var a := Vector3(p.x * 1.1, 1.95 + (p.y - 1.95) * 1.16, 1.215 * face)
			var b := Vector3(q.x * 1.1, 1.95 + (q.y - 1.95) * 1.16, 1.215 * face)
			quad(p * Vector3(1, 1, 0) + Vector3(0, 0, 1.215 * face), q * Vector3(1, 1, 0) + Vector3(0, 0, 1.215 * face), b, a, Vector3(0, 0, face), CEMENT.lightened(0.05 * (i % 2)), false)


## ロープウェイの乗り場の門。綱は +Z へ出る
func _station() -> void:
	for x: float in [-1.35, 1.35]:
		box(Vector3(x, 1.65, 0), Vector3(0.16, 3.3, 0.16), FLAG_GREEN)
		box(Vector3(x, 3.0, 0.35), Vector3(0.1, 0.1, 0.9), FLAG_GREEN, Vector3(0.6, 0, 0))
		rough(Vector3(x, 1.65, 0), Vector3(0.16, 3.3, 0.16))
	box(Vector3(0, 3.3, 0), Vector3(3.0, 0.2, 0.24), FLAG_GREEN)
	tube(Vector3(0, 3.3, 0.25), 0.42, 0.42, 0.1, FLAG_YELLOW, Vector3(0, 0, PI / 2), true, 20)
	tube(Vector3(0, 3.3, 0.25), 0.12, 0.12, 0.2, DARK, Vector3(0, 0, PI / 2), true, 10)
	box(Vector3(0, 2.98, 0.14), Vector3(1.5, 0.32, 0.04), FLAG_BLUE)


## ゴンドラ。原点は床の上の面の真ん中。両端(Z)が乗り口
func _cabin() -> void:
	var half := CABIN / 2
	box(Vector3(0, -0.09, 0), Vector3(CABIN.x, 0.18, CABIN.z), CEMENT.darkened(0.3))
	for x: int in [-1, 1]:
		box(Vector3((half.x - 0.04) * x, half.y, 0), Vector3(0.08, CABIN.y, CABIN.z), FLAG_YELLOW.darkened(0.08))
		box(Vector3((half.x + 0.005) * x, 0.5, 0), Vector3(0.02, 0.22, CABIN.z - 0.1), FLAG_GREEN)
		box(Vector3((half.x - 0.04) * x, CABIN.y, 0), Vector3(0.12, 0.06, CABIN.z), STEEL)
		for z: int in [-1, 1]:
			box(Vector3((half.x - 0.22) * x, half.y, (half.z - 0.04) * z), Vector3(0.44, CABIN.y, 0.08), FLAG_YELLOW.darkened(0.14))
			box(Vector3((half.x - 0.05) * x, 1.6, (half.z - 0.05) * z), Vector3(0.08, 1.36, 0.08), STEEL)
	box(Vector3(0, 2.32, 0), Vector3(CABIN.x + 0.1, 0.1, CABIN.z + 0.1), FLAG_GREEN)
	box(Vector3(0, 2.41, 0), Vector3(CABIN.x - 0.5, 0.1, CABIN.z - 0.5), FLAG_GREEN.lightened(0.12))
	box(Vector3(0, 2.85, 0), Vector3(0.1, 0.9, 0.3), STEEL)
	tube(Vector3(0, 3.3, 0), 0.14, 0.14, 0.14, DARK, Vector3(0, 0, PI / 2), true, 12)


# ---- カーニバル ----

## 山車。羽根の扇を背負ったオオハシ。台の上に乗れる。原点は床、向きは X
func _float() -> void:
	var half := FLOAT / 2
	box(Vector3(0, 0.62, 0), Vector3(FLOAT.x, 0.86, FLOAT.z), FLAG_BLUE.lightened(0.08))
	box(Vector3(0, 0.12, 0), Vector3(FLOAT.x - 0.5, 0.24, FLOAT.z - 0.3), DARK)
	for side: int in [-1, 1]:
		for i in 8:  # 垂れ幕と電球
			disc_side(Vector3(-2.1 + i * 0.6, 1.0, (half.z + 0.012) * side), 0.3, side, FLAG_YELLOW if i % 2 else FLAG_GREEN)
			ball(Vector3(-2.1 + i * 0.6, 0.3, (half.z + 0.01) * side), Vector3.ONE * 0.11, CREAM.lightened(0.5))
		for x: float in [-1.6, 1.6]:
			tube(Vector3(x, 0.24, (half.z - 0.1) * side), 0.24, 0.24, 0.14, DARK, Vector3(PI / 2, 0, 0), false)
		box(Vector3(0, 1.0, (half.z - 0.01) * side), Vector3(FLOAT.x, 0.1, 0.06), GOLD)
		box(Vector3((half.x + 0.01) * side, 0.62, 0), Vector3(0.03, 0.5, 1.3), FLAG_GREEN)
		box(Vector3((half.x + 0.02) * side, 0.62, 0), Vector3(0.03, 0.34, 0.34), FLAG_YELLOW, Vector3(PI / 4, 0, 0))
	box(Vector3(0, 1.048, 0), Vector3(FLOAT.x - 0.12, 0.02, FLOAT.z - 0.12), WALNUT.lightened(0.15))
	# 羽根の扇。両面
	tube(Vector3(0, 1.3, 0), 0.42, 0.5, 0.5, GOLD.darkened(0.15), Vector3.ZERO, true, 12)
	for i in 11:
		var lean := (i - 5) * 0.27
		var way := Vector3(0, cos(lean), sin(lean))
		var long := 1.45 if i % 2 == 0 else 1.25
		var root := Vector3(0, 1.45, 0)
		if absf(lean) > 1.1:
			long = 0.95
		box(root + way * long / 2, Vector3(0.05, long, 0.24), [FLAG_GREEN, SEA, FLAG_BLUE][i % 3], Vector3(lean, 0, 0))
		ball(root + way * (long + 0.02), Vector3(0.09, 0.42, 0.32), [FLAG_YELLOW, SUN.lightened(0.2)][i % 2], Vector3(lean, 0, 0), true)
	for face: int in [-1, 1]:  # 表と裏に1羽ずつ
		ball(Vector3(0.24 * face, 1.85, 0), Vector3(0.5, 0.95, 0.62), DARK, Vector3.ZERO, true)
		ball(Vector3(0.34 * face, 2.02, 0), Vector3(0.42, 0.5, 0.46), CREAM.lightened(0.3), Vector3.ZERO, true)
		ball(Vector3(0.3 * face, 2.34, 0), Vector3(0.44, 0.42, 0.42), DARK, Vector3.ZERO, true)
		ball(Vector3(0.68 * face, 2.28, 0), Vector3(0.72, 0.24, 0.2), Color(0.93, 0.6, 0.2), Vector3(0, 0, -0.18 * face), true)
		for z: int in [-1, 1]:
			ball(Vector3(0.44 * face, 2.42, 0.16 * z), Vector3(0.11, 0.13, 0.08), SKY.lightened(0.3))


func disc_side(at: Vector3, r: float, side: int, color: Color) -> void:
	for i in 6:
		var a := Vector3(cos(PI + i * PI / 6), sin(PI + i * PI / 6), 0) * r
		var b := Vector3(cos(PI + (i + 1) * PI / 6), sin(PI + (i + 1) * PI / 6), 0) * r
		quad(at, at + a, at + b, at + b, Vector3(0, 0, side), color, false)


## 太鼓。しゃがむと隠れられる。正面は +Z
func _drums() -> void:
	tube(Vector3(0, 0.62, 0), 0.5, 0.5, 0.8, FLAG_YELLOW.darkened(0.05), Vector3.ZERO, true, 18)
	for y: float in [0.25, 1.0]:
		tube(Vector3(0, y, 0), 0.53, 0.53, 0.07, STEEL, Vector3.ZERO, true, 18)
	tube(Vector3(0, 1.05, 0), 0.47, 0.47, 0.03, CREAM.lightened(0.3), Vector3.ZERO, true, 18)
	for x: int in [-1, 1]:
		tube(Vector3(0.82 * x, 0.68, 0.08), 0.3, 0.28, 0.5, FLAG_GREEN if x == 1 else FLAG_BLUE, Vector3.ZERO, true, 14)
		tube(Vector3(0.82 * x, 0.94, 0.08), 0.32, 0.32, 0.05, STEEL, Vector3.ZERO, true, 14)
		tube(Vector3(0.82 * x, 0.965, 0.08), 0.28, 0.28, 0.02, CREAM.lightened(0.3), Vector3.ZERO, true, 14)
		for z: float in [-0.1, 0.26]:
			box(Vector3(0.82 * x, 0.22, z), Vector3(0.05, 0.44, 0.05), STEEL)
		box(Vector3(0.14 * x, 1.1, 0.1), Vector3(0.04, 0.04, 0.5), OAK, Vector3(0, 0.5 * x, 0), false)
	for i in 10:
		var yaw := i * TAU / 10
		box(Vector3(sin(yaw) * 0.5, 0.62, cos(yaw) * 0.5), Vector3(0.03, 0.72, 0.03), FLAG_GREEN, Vector3(0, yaw, 0), false)
	rough(Vector3(0, 0.53, 0), Vector3(1.0, 1.06, 1.0))
	rough(Vector3(0, 0.48, 0.08), Vector3(2.2, 0.96, 0.6))


## 中央の、背中合わせの2羽のコンゴウインコ
func _macaws() -> void:
	tube(Vector3(0, 0.45, 0), 0.72, 0.82, 0.9, CEMENT, Vector3.ZERO, true, 12)
	tube(Vector3(0, 0.94, 0), 0.8, 0.8, 0.1, GOLD.darkened(0.2), Vector3.ZERO, true, 12)
	tube(Vector3(0, 0.45, 0), 0.8, 0.83, 0.3, FLAG_GREEN, Vector3.ZERO, true, 12)
	for turn: int in [0, 1]:
		var flip := Basis(Vector3.UP, PI * turn)
		var part := func(at: Vector3, size: Vector3, color: Color, lean := Vector3.ZERO) -> void:
			ball(flip * at, size, color, (flip * Basis.from_euler(lean)).get_euler(), true)
		part.call(Vector3(0, 1.55, 0.22), Vector3(0.62, 1.15, 0.56), FLAG_BLUE.lightened(0.14), Vector3(-0.15, 0, 0))
		part.call(Vector3(0, 1.52, 0.34), Vector3(0.48, 0.95, 0.44), FLAG_YELLOW, Vector3(-0.15, 0, 0))
		part.call(Vector3(0, 2.25, 0.3), Vector3(0.5, 0.52, 0.52), FLAG_BLUE.lightened(0.14))
		part.call(Vector3(0, 2.44, 0.34), Vector3(0.36, 0.2, 0.36), FLAG_GREEN)
		part.call(Vector3(0, 2.2, 0.56), Vector3(0.16, 0.3, 0.26), DARK, Vector3(0.5, 0, 0))
		for x: int in [-1, 1]:
			part.call(Vector3(0.18 * x, 2.26, 0.45), Vector3(0.16, 0.24, 0.16), CREAM.lightened(0.4))
			part.call(Vector3(0.24 * x, 2.3, 0.5), Vector3(0.06, 0.07, 0.06), DARK)
			part.call(Vector3(0.48 * x, 1.6, 0.12), Vector3(0.3, 1.1, 0.5), FLAG_BLUE, Vector3(0, 0, 0.35 * x))
			part.call(Vector3(0.62 * x, 1.3, 0.12), Vector3(0.2, 0.7, 0.34), SEA, Vector3(0, 0, 0.5 * x))
	rough(Vector3(0, 0.5, 0), Vector3(1.5, 1.0, 1.5))
	rough(Vector3(0, 1.75, 0), Vector3(1.1, 1.5, 1.1))


## 大きなスピーカーの山。上まで隠れる
func _speakers() -> void:
	for row in 2:
		for x: float in [-0.55, 0.55]:
			box(Vector3(x, 0.55 + row * 1.12, 0), Vector3(1.06, 1.08, 0.9), DARK.lightened(0.08 + 0.05 * row))
			for face: int in [-1, 1]:
				tube(Vector3(x, 0.45 + row * 1.12, 0.455 * face), 0.38, 0.38, 0.03, STEEL.darkened(0.3), Vector3(PI / 2, 0, 0), false, 18)
				tube(Vector3(x, 0.45 + row * 1.12, 0.465 * face), 0.31, 0.31, 0.03, DARK, Vector3(PI / 2, 0, 0), false, 18)
				tube(Vector3(x, 0.45 + row * 1.12, 0.475 * face), 0.11, 0.11, 0.03, STEEL, Vector3(PI / 2, 0, 0), false, 12)
				box(Vector3(x, 0.96 + row * 1.12, 0.455 * face), Vector3(0.7, 0.14, 0.02), FLAG_YELLOW if row == 0 else FLAG_GREEN, Vector3.ZERO, false)
	box(Vector3(0, 2.29, 0), Vector3(2.2, 0.06, 0.94), FLAG_GREEN)
	rough(Vector3(0, 1.16, 0), Vector3(2.16, 2.32, 0.9))


## 通りの柵と三角の旗。しゃがむと隠れられる
func _barrier() -> void:
	box(Vector3(0, 0.55, 0), Vector3(2.2, 0.9, 0.08), FLAG_BLUE.lightened(0.15))
	for x: float in [-1.0, 1.0]:
		box(Vector3(x, 0.5, 0), Vector3(0.08, 1.0, 0.14), STEEL)
		box(Vector3(x, 0.04, 0), Vector3(0.1, 0.08, 0.6), STEEL)
	box(Vector3(0, 1.03, 0), Vector3(2.24, 0.08, 0.14), STEEL)
	for face: int in [-1, 1]:
		box(Vector3(0, 0.55, 0.045 * face), Vector3(0.5, 0.5, 0.01), FLAG_YELLOW, Vector3(0, 0, PI / 4), false)
		tube(Vector3(0, 0.55, 0.055 * face), 0.17, 0.17, 0.01, FLAG_GREEN, Vector3(PI / 2, 0, 0), false, 16)
		for x: int in [-1, 1]:
			box(Vector3(0.75 * x, 0.55, 0.045 * face), Vector3(0.18, 0.86, 0.01), FLAG_GREEN, Vector3.ZERO, false)
	rough(Vector3(0, 0.535, 0), Vector3(2.24, 1.07, 0.2))


# ---- 浜と路地 ----

## ヤシの木。幹は少し曲がる。葉は弾も人も素通しする
func _palm(tall: float) -> void:
	var last := Vector3.ZERO
	for i in 7:
		var t := (i + 1) / 7.0
		var next := Vector3(0.75 * t * t, tall * t, 0.1 * sin(t * 3.0))
		_limb(last, next, lerpf(0.17, 0.1, t), OAK.darkened(0.34 + 0.07 * (i % 2)))
		last = next
	for i in 13:
		var yaw := i * 2.4
		var out := Vector3(cos(yaw), 0, sin(yaw))
		var wide := Vector3(-sin(yaw), 0, cos(yaw))
		var lift := 0.9 - 0.11 * (i % 7)
		var a := last
		var long := _rng.randf_range(2.1, 2.7)
		for k in 5:
			var t := (k + 1) / 5.0
			var b := last + out * long * t + Vector3.UP * (lift * t - 1.7 * t * t)
			var w0 := wide * 0.34 * sin(0.35 + k / 5.0 * 2.7)
			var w1 := wide * 0.34 * sin(0.35 + t * 2.7)
			for side: int in [-1, 1]:
				var drop := Vector3.DOWN * 0.12
				var color := LEAF.lightened(0.04 * (i % 4) + 0.03 * side)
				quad(a, b, b + w1 * side + drop, a + w0 * side + drop, Vector3.UP, color, false)
				quad(a, b, b + w1 * side + drop, a + w0 * side + drop, Vector3.DOWN, color.darkened(0.2), false)
			a = b
	for i in 5:
		ball(last + Vector3(sin(i * 1.26) * 0.2, -0.16, cos(i * 1.26) * 0.2), Vector3.ONE * 0.24, LIME.darkened(0.25))
	rough(Vector3(0.05, 1.4, 0), Vector3(0.3, 2.8, 0.3))


## 浜の屋台。正面は +Z。後ろの壁と屋根で、上まで隠れる
func _kiosk() -> void:
	box(Vector3(0, 0.5, 0.5), Vector3(2.9, 1.0, 0.5), FLAG_GREEN.lightened(0.1))
	box(Vector3(0, 1.03, 0.52), Vector3(3.0, 0.06, 0.66), OAK)
	box(Vector3(0, 1.25, -0.72), Vector3(3.0, 2.5, 0.16), SUN)
	for x: int in [-1, 1]:
		box(Vector3(1.42 * x, 1.25, -0.1), Vector3(0.16, 2.5, 1.3), SUN)
		box(Vector3(1.42 * x, 1.8, 0.62), Vector3(0.1, 1.5, 0.1), OAK)
	for i in 8:
		box(Vector3(-1.54 + i * 0.44, 2.58, 0.1), Vector3(0.44, 0.08, 2.1), [FLAG_GREEN, FLAG_YELLOW][i % 2], Vector3(0.1, 0, 0))
		box(Vector3(-1.54 + i * 0.44, 2.38, 1.15), Vector3(0.44, 0.2, 0.03), [FLAG_GREEN, FLAG_YELLOW][i % 2], Vector3.ZERO, false)
	for row in 2:  # 棚のびん
		box(Vector3(0, 1.4 + row * 0.45, -0.52), Vector3(2.6, 0.04, 0.26), OAK)
		for i in 13:
			tube(Vector3(-1.2 + i * 0.2, 1.54 + row * 0.45, -0.52), 0.03, 0.05, 0.24, [LIME, SUN, SEA, CREAM][(i + row) % 4], Vector3.ZERO, false, 7)
	for i in 6:
		ball(Vector3(-1.2 + i * 0.26, 1.17, 0.55), Vector3.ONE * 0.24, LIME.darkened(0.15), Vector3.ZERO, true)
	box(Vector3(0.95, 1.2, 0.5), Vector3(0.3, 0.3, 0.3), STEEL)
	rough(Vector3(0, 0.53, 0.5), Vector3(3.0, 1.06, 0.6))
	rough(Vector3(0, 1.25, -0.72), Vector3(3.0, 2.5, 0.16))
	for x: int in [-1, 1]:
		rough(Vector3(1.42 * x, 1.25, 0.02), Vector3(0.16, 2.5, 1.5))


## ココナッツの荷車。しゃがむと隠れられる
func _cart() -> void:
	box(Vector3(0, 0.62, 0), Vector3(1.9, 0.5, 0.8), FLAG_YELLOW.darkened(0.06))
	box(Vector3(0, 0.62, 0), Vector3(1.92, 0.12, 0.82), FLAG_GREEN)
	box(Vector3(0, 0.3, 0), Vector3(1.6, 0.2, 0.6), WALNUT)
	for x: float in [-0.6, 0.6]:
		for z: int in [-1, 1]:
			tube(Vector3(x, 0.28, 0.4 * z), 0.28, 0.28, 0.07, WALNUT.darkened(0.2), Vector3(PI / 2, 0, 0), true, 14)
			tube(Vector3(x, 0.28, 0.42 * z), 0.08, 0.08, 0.08, STEEL, Vector3(PI / 2, 0, 0), false, 10)
	for i in 18:
		ball(Vector3(-0.78 + (i % 6) * 0.31, 0.95 + 0.06 * (i % 2), -0.25 + (i / 6) * 0.25), Vector3(0.3, 0.28, 0.28), LIME.darkened(0.12 + 0.06 * (i % 3)), Vector3.ZERO, true)
	rough(Vector3(0, 0.54, 0), Vector3(1.94, 1.08, 0.84))


## 市場の果物の箱。しゃがむと隠れられる
func _fruit() -> void:
	for i in 3:
		box(Vector3(-0.66 + i * 0.66, 0.3, 0), Vector3(0.62, 0.6, 0.8), OAK.darkened(0.12 * (i % 2)))
		for k in 3:
			box(Vector3(-0.66 + i * 0.66, 0.12 + k * 0.2, 0.405), Vector3(0.64, 0.05, 0.01), WALNUT, Vector3.ZERO, false)
			box(Vector3(-0.66 + i * 0.66, 0.12 + k * 0.2, -0.405), Vector3(0.64, 0.05, 0.01), WALNUT, Vector3.ZERO, false)
		box(Vector3(-0.66 + i * 0.66, 0.8, 0), Vector3(0.6, 0.36, 0.74), OAK.darkened(0.1 * ((i + 1) % 2)))
		for k in 12:
			var at := Vector3(-0.86 + i * 0.66 + (k % 4) * 0.13, 1.0, -0.24 + (k / 4) * 0.24)
			if i == 0:
				ball(at, Vector3(0.1, 0.1, 0.26), FLAG_YELLOW, Vector3(0.3, 0.2 * k, 0))
			else:
				ball(at, Vector3.ONE * 0.16, [LIME, Color(0.88, 0.58, 0.22)][i - 1])
	rough(Vector3(0, 0.5, 0), Vector3(1.98, 1.0, 0.82))


## 路地に停まった、2色塗りのワゴン車。前は +X
func _kombi() -> void:
	box(Vector3(0, 0.72, 0), Vector3(4.2, 0.78, 1.7), SEA)
	box(Vector3(0, 1.12, 0), Vector3(4.24, 0.08, 1.74), CREAM)
	box(Vector3(-0.05, 1.5, 0), Vector3(3.96, 0.72, 1.6), CREAM)
	box(Vector3(-0.1, 1.9, 0), Vector3(3.7, 0.12, 1.4), CREAM.lightened(0.15))
	box(Vector3(0, 0.34, 0), Vector3(4.3, 0.12, 1.6), STEEL)
	for z: int in [-1, 1]:
		for i in 4:
			box(Vector3(-1.5 + i * 0.95, 1.52, 0.805 * z), Vector3(0.78, 0.44, 0.02), FLAG_BLUE.darkened(0.45))
		for x: float in [-1.3, 1.35]:
			tube(Vector3(x, 0.32, 0.76 * z), 0.32, 0.32, 0.2, DARK, Vector3(PI / 2, 0, 0), true, 16)
			tube(Vector3(x, 0.32, 0.87 * z), 0.16, 0.16, 0.02, STEEL, Vector3(PI / 2, 0, 0), false, 12)
		box(Vector3(1.94, 1.52, 0.38 * z), Vector3(0.02, 0.46, 0.68), FLAG_BLUE.darkened(0.45))
		tube(Vector3(2.12, 0.82, 0.58 * z), 0.14, 0.14, 0.04, CREAM.lightened(0.5), Vector3(0, 0, PI / 2), true, 14)
		tube(Vector3(2.12, 0.55, 0.62 * z), 0.05, 0.05, 0.04, Color(0.93, 0.6, 0.2), Vector3(0, 0, PI / 2), false, 10)
	tube(Vector3(2.12, 0.92, 0), 0.19, 0.19, 0.03, CREAM, Vector3(0, 0, PI / 2), false, 18)
	box(Vector3(-0.3, 2.06, 0.1), Vector3(1.9, 0.12, 0.5), SUN, Vector3(0, 0.05, 0))  # 屋根の波乗り板
	rough(Vector3(0, 0.56, 0), Vector3(4.24, 1.12, 1.72))
	rough(Vector3(-0.05, 1.5, 0), Vector3(3.96, 0.9, 1.6))


## 屋上の青い給水タンク。しゃがむと隠れられる
func _tank() -> void:
	tube(Vector3(0, 0.52, 0), 0.72, 0.6, 1.0, SKY.lerp(FLAG_BLUE, 0.35), Vector3.ZERO, true, 18)
	tube(Vector3(0, 1.05, 0), 0.5, 0.76, 0.12, SKY, Vector3.ZERO, true, 18)
	tube(Vector3(0, 0.75, 0), 0.72, 0.7, 0.06, SKY, Vector3.ZERO, true, 18)
	box(Vector3(0.74, 0.3, 0), Vector3(0.06, 0.6, 0.06), CEMENT)
	rough(Vector3(0, 0.55, 0), Vector3(1.3, 1.1, 1.3))


## サッカーのゴール。網は素通し。口は +Z
func _goal() -> void:
	for x: float in [-1.5, 1.5]:
		tube(Vector3(x, 1.0, 0), 0.05, 0.05, 2.0, WHITE, Vector3.ZERO, true, 8)
		_beam(Vector3(x, 2.0, 0), Vector3(x, 0.03, -0.95), 0.04, WHITE)
		rough(Vector3(x, 1.0, 0), Vector3(0.1, 2.0, 0.1))
	tube(Vector3(0, 2.0, 0), 0.05, 0.05, 3.1, WHITE, Vector3(0, 0, PI / 2), true, 8)
	box(Vector3(0, 0.03, -0.95), Vector3(3.0, 0.05, 0.05), WHITE, Vector3.ZERO, false)
	for i in 14:
		_beam(Vector3(-1.4 + i * 0.215, 1.98, -0.02), Vector3(-1.4 + i * 0.215, 0.03, -0.95), 0.012, CREAM)
		if i < 9:
			_beam(Vector3(-1.5, 0.2 + i * 0.2, -0.86 + i * 0.094), Vector3(1.5, 0.2 + i * 0.2, -0.86 + i * 0.094), 0.012, CREAM)


func _football() -> void:
	ball(Vector3(0, 0.13, 0), Vector3.ONE * 0.26, WHITE)
	for i in 6:
		var way := Vector3(sin(i * 2.4), cos(i * 1.3), cos(i * 2.4)).normalized()
		ball(Vector3(0, 0.13, 0) + way * 0.1, Vector3.ONE * 0.075, DARK)


func _parasol(hue: float) -> void:
	tube(Vector3(0, 1.1, 0), 0.025, 0.03, 2.2, CREAM, Vector3.ZERO, true, 8)
	for i in 10:
		var a := Vector3(sin(i * TAU / 10), 0, cos(i * TAU / 10)) * 1.15
		var b := Vector3(sin((i + 1) * TAU / 10), 0, cos((i + 1) * TAU / 10)) * 1.15
		var color: Color = [[FLAG_GREEN, FLAG_YELLOW], [SKY, CREAM], [PEACH, CREAM]][int(hue)][i % 2]
		quad(Vector3.UP * 2.4, a + Vector3.UP * 2.0, b + Vector3.UP * 2.0, b + Vector3.UP * 2.0, Vector3.UP, color, false)
		quad(Vector3.UP * 2.38, a + Vector3.UP * 1.98, b + Vector3.UP * 1.98, b + Vector3.UP * 1.98, Vector3.DOWN, color.darkened(0.2), false)
	for x: int in [-1, 1]:  # 寝いす
		box(Vector3(0.62 * x, 0.28, 0.15), Vector3(0.55, 0.05, 1.1), CREAM)
		box(Vector3(0.62 * x, 0.48, -0.55), Vector3(0.55, 0.05, 0.6), CREAM, Vector3(0.9, 0, 0))
		box(Vector3(0.62 * x, 0.14, 0.1), Vector3(0.5, 0.28, 0.05), OAK)
		rough(Vector3(0.62 * x, 0.2, 0), Vector3(0.55, 0.38, 1.3))


## 黄色いプラスチックの卓といす
func _table_set() -> void:
	box(Vector3(0, 0.72, 0), Vector3(0.8, 0.04, 0.8), FLAG_YELLOW)
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			box(Vector3(0.34 * x, 0.35, 0.34 * z), Vector3(0.05, 0.7, 0.05), FLAG_YELLOW.darkened(0.15))
		box(Vector3(0.72 * x, 0.42, 0), Vector3(0.4, 0.04, 0.4), FLAG_YELLOW)
		box(Vector3(0.91 * x, 0.64, 0), Vector3(0.04, 0.44, 0.4), FLAG_YELLOW)
		for z: int in [-1, 1]:
			box(Vector3(0.72 * x, 0.2, 0.17 * z), Vector3(0.36, 0.4, 0.03), FLAG_YELLOW.darkened(0.15))
	for i in 3:
		tube(Vector3(-0.15 + i * 0.16, 0.85, 0.1 * (i - 1)), 0.03, 0.035, 0.22 - 0.05 * i, [LIME, SUN, CREAM][i], Vector3.ZERO, false, 8)
	rough(Vector3(0, 0.37, 0), Vector3(0.8, 0.74, 0.8))


## 酒場のカウンター。後ろ(-Z)にびんの棚
func _bar() -> void:
	box(Vector3(0, 0.5, 0), Vector3(2.8, 1.0, 0.55), SEA.darkened(0.2))
	box(Vector3(0, 1.03, 0), Vector3(2.9, 0.06, 0.66), OAK)
	for i in 7:
		box(Vector3(-1.2 + i * 0.4, 0.5, 0.28), Vector3(0.28, 0.28, 0.01), CREAM, Vector3(0, 0, PI / 4), false)
	tube(Vector3(0.9, 1.25, 0), 0.05, 0.05, 0.4, GOLD, Vector3.ZERO, true, 8)
	for i in 3:
		tube(Vector3(-0.9 + i * 0.3, 1.14, 0.1), 0.04, 0.03, 0.15, LIME.lightened(0.3), Vector3.ZERO, false, 8)
	rough(Vector3(0, 0.53, 0), Vector3(2.9, 1.06, 0.66))


func _bottles() -> void:
	for row in 3:
		box(Vector3(0, 0.3 + row * 0.5, 0.14), Vector3(2.4, 0.04, 0.28), OAK)
		for i in 14:
			tube(Vector3(-1.1 + i * 0.17, 0.46 + row * 0.5, 0.15), 0.025, 0.05, _rng.randf_range(0.2, 0.32), [LIME, SUN, SEA, CREAM, BRICK, SKY][_rng.randi() % 6], Vector3.ZERO, false, 7)


## 柱につるしたハンモック
func _hammock() -> void:
	for x: int in [-1, 1]:
		tube(Vector3(1.3 * x, 0.7, 0), 0.05, 0.06, 1.4, WALNUT, Vector3.ZERO, true, 8)
		rough(Vector3(1.3 * x, 0.7, 0), Vector3(0.12, 1.4, 0.12))
	for i in 10:
		var t0 := i / 5.0 - 1.0
		var t1 := (i + 1) / 5.0 - 1.0
		var p := Vector3(t0 * 1.25, 0.5 + 0.75 * t0 * t0, 0)
		var q := Vector3(t1 * 1.25, 0.5 + 0.75 * t1 * t1, 0)
		var w0 := Vector3(0, 0.08, 0.42 * (1.0 - t0 * t0) + 0.03)
		var w1 := Vector3(0, 0.08, 0.42 * (1.0 - t1 * t1) + 0.03)
		for side: int in [-1, 1]:
			var flip := Vector3(1, 1, side)
			for hint: int in [-1, 1]:
				quad(p, q, q + w1 * flip, p + w0 * flip, Vector3.UP * hint, [FLAG_YELLOW, FLAG_GREEN, SEA][i % 3], false)


func _stove() -> void:
	box(Vector3(0, 0.45, 0), Vector3(0.7, 0.9, 0.6), WHITE)
	box(Vector3(0, 0.45, 0.305), Vector3(0.5, 0.4, 0.01), DARK)
	box(Vector3(0, 0.91, 0), Vector3(0.66, 0.03, 0.56), DARK)
	tube(Vector3(-0.15, 1.02, 0.08), 0.15, 0.14, 0.2, STEEL, Vector3.ZERO, true, 12)
	box(Vector3(0.75, 0.9, 0), Vector3(0.7, 1.8, 0.62), SEA.lightened(0.2))
	box(Vector3(0.5, 1.1, 0.33), Vector3(0.03, 0.4, 0.03), STEEL)
	rough(Vector3(0, 0.46, 0), Vector3(0.7, 0.92, 0.6))
	rough(Vector3(0.75, 0.9, 0), Vector3(0.7, 1.8, 0.62))


# ---- 壁の飾り(見た目だけ)。正面は +Z、原点は壁の面 ----

func _window_a(hue: float) -> void:
	box(Vector3(0, 0, 0.02), Vector3(1.0, 1.1, 0.04), CREAM, Vector3.ZERO, false)
	box(Vector3(0, 0, 0.035), Vector3(0.84, 0.94, 0.03), FLAG_BLUE.darkened(0.5), Vector3.ZERO, false)
	box(Vector3(0, 0, 0.05), Vector3(0.05, 0.94, 0.02), CREAM, Vector3.ZERO, false)
	box(Vector3(0, -0.58, 0.1), Vector3(1.1, 0.07, 0.2), CEMENT, Vector3.ZERO, false)
	for x: int in [-1, 1]:
		box(Vector3(0.74 * x, 0, 0.04), Vector3(0.44, 1.06, 0.04), PAINTS[int(hue)].darkened(0.3), Vector3.ZERO, false)
		for k in 5:
			box(Vector3(0.74 * x, -0.4 + k * 0.2, 0.065), Vector3(0.34, 0.1, 0.02), PAINTS[int(hue)].darkened(0.15), Vector3.ZERO, false)


func _front_door(hue: float) -> void:
	box(Vector3(0, 1.05, 0.02), Vector3(1.1, 2.1, 0.05), CREAM, Vector3.ZERO, false)
	box(Vector3(0, 1.02, 0.04), Vector3(0.9, 2.0, 0.05), PAINTS[int(hue)].darkened(0.35), Vector3.ZERO, false)
	for k in 3:
		box(Vector3(0, 0.4 + k * 0.6, 0.07), Vector3(0.66, 0.42, 0.02), PAINTS[int(hue)].darkened(0.22), Vector3.ZERO, false)
	ball(Vector3(0.34, 1.0, 0.1), Vector3.ONE * 0.07, GOLD)


## 塗りのはげた所の、れんが
func _bricks() -> void:
	for row in 7:
		var wide := 1.5 - absf(row - 2.6) * 0.3
		var x := -wide / 2 + 0.09 * (row % 2)
		while x < wide / 2:
			box(Vector3(x, row * 0.15, 0.004), Vector3(0.25, 0.125, 0.014), BRICK.darkened(_rng.randf_range(0.0, 0.18)), Vector3.ZERO, false)
			x += 0.28


## 二つの家の間の洗濯物
func _laundry(long: float) -> void:
	box(Vector3.ZERO, Vector3(long, 0.015, 0.015), DARK, Vector3.ZERO, false)
	var x := -long / 2 + 0.5
	while x < long / 2 - 0.5:
		var wide := _rng.randf_range(0.4, 0.75)
		var tall := _rng.randf_range(0.5, 0.9)
		var color: Color = [CREAM, SUN, SEA, SKY, PEACH, WHITE, FLAG_YELLOW][_rng.randi() % 7]
		box(Vector3(x + wide / 2, -tall / 2, 0), Vector3(wide, tall, 0.02), color, Vector3(_rng.randf_range(-0.12, 0.12), 0, 0), false)
		if _rng.randf() < 0.4:
			box(Vector3(x + wide / 2, -0.14, 0), Vector3(wide + 0.3, 0.24, 0.022), color, Vector3.ZERO, false)
		x += wide + 0.16


## 紙の小旗の列。真ん中がたるむ
func _pennants(long: float) -> void:
	var count := int(long / 0.34)
	var sag := func(t: float) -> float: return -0.5 * (1.0 - pow(t * 2.0 - 1.0, 2.0))
	for i in count:
		var t := (i + 0.5) / count
		var at := Vector3((t - 0.5) * long, sag.call(t), 0)
		var color: Color = [FLAG_GREEN, FLAG_YELLOW, FLAG_BLUE.lightened(0.2), CREAM][i % 4]
		for face: int in [-1, 1]:
			quad(at + Vector3(-0.12, 0, 0), at + Vector3(0.12, 0, 0), at + Vector3(0.12, -0.3, 0), at + Vector3(0, -0.2, 0), Vector3(0, 0, face), color, false)
			quad(at + Vector3(-0.12, 0, 0), at + Vector3(0, -0.2, 0), at + Vector3(-0.12, -0.3, 0), at + Vector3(-0.12, -0.3, 0), Vector3(0, 0, face), color, false)
		_beam(Vector3((float(i) / count - 0.5) * long, sag.call(float(i) / count), 0), Vector3((float(i + 1) / count - 0.5) * long, sag.call(float(i + 1) / count), 0), 0.015, DARK)


## 壁画: 岩山と太陽と波。幅 4.4、高さ 2.4。原点は下の真ん中
func _mural_bay() -> void:
	box(Vector3(0, 1.2, 0.005), Vector3(4.4, 2.4, 0.01), SKY.lightened(0.2), Vector3.ZERO, false)
	for i in 12:
		var way := Vector2.from_angle(i * TAU / 12)
		var wide := way.orthogonal() * 0.16
		if way.y > -0.3:
			sheet([Vector2(1.0, 1.35) + wide * 0.4, Vector2(1.0, 1.35) - wide * 0.4, Vector2(1.0, 1.35) + way * 1.0 - wide, Vector2(1.0, 1.35) + way * 1.0 + wide], SUN.lightened(0.15), 0.014)
	disc(Vector2(1.0, 1.35), Vector2(0.52, 0.52), FLAG_YELLOW, 0.018)
	disc(Vector2(-0.7, 0.7), Vector2(0.62, 1.35), LEAFY.darkened(0.3), 0.022, 0, PI)
	disc(Vector2(0.35, 0.7), Vector2(0.8, 0.6), LEAFY.darkened(0.15), 0.024, 0, PI)
	disc(Vector2(-1.6, 0.7), Vector2(0.6, 0.45), LEAFY, 0.026, 0, PI)
	sheet([Vector2(-2.2, 0), Vector2(2.2, 0), Vector2(2.2, 0.72), Vector2(-2.2, 0.72)], FLAG_BLUE.lightened(0.18), 0.028)
	for row in 3:
		for i in 22:
			var x := -2.2 + i * 0.2
			var y := 0.52 - row * 0.2
			var a := 0.05 * sin(x * 5.0 + row)
			var b := 0.05 * sin((x + 0.2) * 5.0 + row)
			sheet([Vector2(x, y + a - 0.035), Vector2(x + 0.2, y + b - 0.035), Vector2(x + 0.2, y + b + 0.035), Vector2(x, y + a + 0.035)], [CREAM, SEA.lightened(0.2), CREAM][row], 0.032)


## 壁画: 大きなオオハシ
func _mural_toucan() -> void:
	box(Vector3(0, 1.2, 0.005), Vector3(4.4, 2.4, 0.01), SEA.lightened(0.1), Vector3.ZERO, false)
	for i in 9:
		var at := Vector2(-2.0 + i * 0.5, 0.25 + 1.8 * fposmod(i * 0.38, 1.0))
		disc(at, Vector2(0.65, 0.17), [LEAFY, FLAG_GREEN, LEAFY.darkened(0.2)][i % 3], 0.012 + i * 0.001, 0, TAU, i * 1.1)
	disc(Vector2(-0.55, 0.95), Vector2(0.62, 1.0), DARK, 0.026, 0, TAU, 0.25)
	disc(Vector2(-0.35, 1.35), Vector2(0.4, 0.5), CREAM.lightened(0.3), 0.03)
	disc(Vector2(-0.35, 1.75), Vector2(0.45, 0.42), DARK, 0.032)
	disc(Vector2(0.0, 1.72), Vector2(1.75, 0.34), Color(0.92, 0.6, 0.22), 0.036, -PI / 2, PI / 2, -0.12)
	disc(Vector2(1.3, 1.55), Vector2(0.34, 0.16), DARK, 0.038, -PI / 2, PI / 2, -0.15)
	disc(Vector2(-0.25, 1.85), Vector2(0.17, 0.17), SKY.lightened(0.35), 0.04)
	disc(Vector2(-0.25, 1.85), Vector2(0.08, 0.08), DARK, 0.042)


## 壁画: 国旗の色の、四角と丸
func _mural_goal() -> void:
	box(Vector3(0, 1.2, 0.005), Vector3(4.4, 2.4, 0.01), FLAG_GREEN.lightened(0.08), Vector3.ZERO, false)
	sheet([Vector2(-1.9, 1.2), Vector2(0, 0.15), Vector2(1.9, 1.2), Vector2(0, 2.25)], FLAG_YELLOW, 0.014)
	disc(Vector2(0, 1.2), Vector2(0.68, 0.68), FLAG_BLUE, 0.02)
	disc(Vector2(0.06, 1.14), Vector2(0.36, 0.36), CREAM.lightened(0.3), 0.024)  # 蹴られて飛ぶ球
	for i in 5:
		disc(Vector2(0.06, 1.14) + Vector2.from_angle(i * TAU / 5 + 0.3) * 0.25, Vector2(0.08, 0.08), DARK, 0.028)
	disc(Vector2(0.06, 1.14), Vector2(0.1, 0.1), DARK, 0.028)
	for i in 3:
		sheet([Vector2(-1.2 + i * 0.1, 0.75 + i * 0.22), Vector2(-0.5, 0.95 + i * 0.16), Vector2(-0.5, 1.0 + i * 0.16), Vector2(-1.2 + i * 0.1, 0.79 + i * 0.22)], CREAM, 0.026)


# ---- 遠景 ----

func _far_bay() -> void:
	quad(Vector3(-260, -1.5, -24), Vector3(260, -1.5, -24), Vector3(260, -2.6, -44), Vector3(-260, -2.6, -44), Vector3.UP, SAND.lightened(0.1), false)
	quad(Vector3(-320, -2.5, -38), Vector3(320, -2.5, -38), Vector3(320, -2.5, -330), Vector3(-320, -2.5, -330), Vector3.UP, Color(0.2, 0.47, 0.56), false)
	for i in 3:  # 波打ちぎわ
		quad(Vector3(-200, -2.44, -39 - i * 3.0), Vector3(200, -2.44, -40 - i * 3.4), Vector3(200, -2.44, -40.5 - i * 3.4), Vector3(-200, -2.44, -39.6 - i * 3.0), Vector3.UP, Color(0.82, 0.9, 0.9), false)
	var rock := Color(0.38, 0.43, 0.42)
	lathe(Vector3(-52, -3, -150), [[30, 0], [27, 12], [23, 28], [17, 43], [10, 53], [4, 57], [0, 58]], rock, 16, 0.07)
	lathe(Vector3(4, -3, -140), [[36, 0], [31, 9], [20, 17], [9, 21], [0, 22]], rock.lerp(LEAF, 0.35), 16, 0.1)
	_beam(Vector3(-50, 54, -148), Vector3(4, 18.5, -138), 0.25, DARK)
	box(Vector3(-24, 35, -143), Vector3(4, 2.6, 2.6), FLAG_YELLOW, Vector3.ZERO, false)
	for i in 5:
		lathe(Vector3(70 + i * 42, -3, -200 - 20 * (i % 2)), [[34, 0], [26, 10 + i * 2], [11, 19 + i * 3], [0, 22 + i * 3]], Color(0.44, 0.54, 0.58), 12, 0.12)
		lathe(Vector3(-130 - i * 40, -3, -190 + 18 * i), [[36, 0], [27, 13], [12, 24 + i * 2], [0, 27 + i * 2]], Color(0.44, 0.54, 0.58), 12, 0.12)
	for i in 7:  # 帆の舟
		var at := Vector3(-55 + i * 19, -2.4, -62 - (i * 29 % 40))
		box(at + Vector3.UP * 0.3, Vector3(3.4, 0.7, 1.1), CREAM, Vector3.ZERO, false)
		for face: int in [-1, 1]:
			quad(at + Vector3(0, 0.8, 0), at + Vector3(1.7, 0.9, 0), at + Vector3(0, 5.0, 0), at + Vector3(0, 5.0, 0), Vector3(0, 0, face), [WHITE, SUN, PEACH][i % 3], false)


## 丘に重なる家々と、腕を広げた像の立つ山
func _far_hill() -> void:
	for side: float in [-1.0, 0.0, 1.0]:  # 東、南、西の斜面
		var turn := Basis(Vector3.UP, side * PI / 2)
		var far := 24.0 if side == 0.0 else 34.0
		quad(turn * Vector3(-75, -3, far - 2), turn * Vector3(75, -3, far - 2), turn * Vector3(75, 20 if side == 0.0 else 9, far + 46), turn * Vector3(-75, 20 if side == 0.0 else 9, far + 46), Vector3.UP, LEAF.darkened(0.2), false)
		for row in 8 if side == 0.0 else 4:
			var x := -50.0 + _rng.randf() * 3.0
			while x < 50.0:
				var size := Vector3(_rng.randf_range(3.2, 5.2), _rng.randf_range(4.0, 7.5), 4.5)
				var at := Vector3(x, -3.5 + row * (2.6 if side == 0.0 else 1.5), far + row * 4.6 + _rng.randf_range(-0.7, 0.7))
				if side == 0.0 or absf(x) < 30.0:
					_hut(Transform3D(turn, turn * at), size)
				x += size.x + _rng.randf_range(0.1, 1.5)
	var rock := Color(0.33, 0.42, 0.37)
	lathe(Vector3(-20, -3, 140), [[95, 0], [72, 18], [44, 38], [20, 56], [7, 66], [4, 68], [0, 68]], rock, 18, 0.1)
	lathe(Vector3(75, -3, 165), [[80, 0], [55, 20], [30, 34], [0, 43]], Color(0.4, 0.5, 0.5), 14, 0.12)
	lathe(Vector3(-120, -3, 150), [[80, 0], [55, 16], [28, 30], [0, 36]], Color(0.4, 0.5, 0.5), 14, 0.12)
	var stone := Color(0.84, 0.85, 0.83)
	var foot := Vector3(-20, 65, 139)
	box(foot + Vector3(0, 1.5, 0), Vector3(4, 3, 4), stone.darkened(0.2), Vector3.ZERO, false)
	tube(foot + Vector3(0, 8, 0), 1.15, 1.7, 11, stone, Vector3.ZERO, false, 10)
	box(foot + Vector3(0, 11.6, 0), Vector3(16.5, 1.3, 1.1), stone, Vector3.ZERO, false)
	box(foot + Vector3(0, 10.5, 0), Vector3(8.5, 1.4, 1.0), stone, Vector3.ZERO, false)
	ball(foot + Vector3(0, 14.4, 0), Vector3(1.7, 2.2, 1.7), stone)


func _hut(at: Transform3D, size: Vector3) -> void:
	var color: Color = PAINTS[_rng.randi() % 7]
	var turn := at.basis.get_euler()
	color = color.lightened(0.08).darkened(_rng.randf() * 0.15)
	box(at * Vector3(0, size.y / 2, 0), size, color, turn, false)
	box(at * Vector3(0, size.y + 0.1, 0), Vector3(size.x + 0.3, 0.2, size.z + 0.3), CEMENT, turn, false)
	for i in 2:
		box(at * Vector3((i - 0.5) * size.x * 0.5, size.y - 1.3, -size.z / 2), Vector3(0.9, 1.0, 0.08), FLAG_BLUE.darkened(0.45), turn, false)
	if _rng.randf() < 0.4:
		box(at * Vector3(0.6, size.y + 0.7, 0), Vector3(1.1, 1.0, 1.1), SKY.lerp(FLAG_BLUE, 0.35), turn, false)

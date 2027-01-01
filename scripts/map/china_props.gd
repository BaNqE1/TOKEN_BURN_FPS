extends "res://scripts/map/props.gd"
## 龍門楼の小物と瓦屋根。箱や筒のほかに、反った屋根、月洞門、太鼓橋のような曲がった面も作れる。
## kind は "名前:数:数" の形で、長さなどを渡せる(例 "rail:4.3")。

const Base := preload("res://scripts/map/props.gd")
const TIMBER := Color(0.3, 0.13, 0.1)      # 柱と格子。敵の赤と紛れないよう、暗くくすませる
const TILE := Color(0.2, 0.27, 0.28)
const GOLD := Color(0.78, 0.6, 0.27)
const STONE := Color(0.6, 0.6, 0.57)
const PLASTER := Color(0.8, 0.77, 0.69)
const BRONZE := Color(0.33, 0.36, 0.3)
const JADE := Color(0.2, 0.5, 0.4)
const SILK := Color(0.47, 0.09, 0.07)      # 提灯と爆竹
const BAMBOO := Color(0.42, 0.55, 0.26)

static var _light: StandardMaterial3D

var _lit := false  # true の間に足した部品は、自分で光って見える
var _glow_verts := PackedVector3Array()
var _glow_colors := PackedColorArray()


## まだ作っていなければ作る。作った物は props.gd の make() で置ける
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


func _add(mesh: PrimitiveMesh, at: Transform3D, color: Color, solid: bool) -> void:
	var first := _verts.size()
	super(mesh, at, color, solid)
	if _lit:
		_glow_verts.append_array(_verts.slice(first))
		_glow_colors.append_array(_colors.slice(first))
		_verts.resize(first)
		_normals.resize(first)
		_colors.resize(first)


func _finish() -> Array:
	var out := super()
	if not _glow_verts.is_empty():
		if _light == null:
			_light = StandardMaterial3D.new()
			_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_light.vertex_color_use_as_albedo = true
			_light.vertex_color_is_srgb = true
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _glow_verts
		arrays[Mesh.ARRAY_COLOR] = _glow_colors
		out[0].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out[0].surface_set_material(out[0].get_surface_count() - 1, _light)
	return out


# ---- 曲がった面 ----

## a, b, c, d を順に回る四角。hint の側を表にする
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, hint: Vector3, color: Color, solid := true) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 1e-10:
		normal = (d - a).cross(c - a)
	normal = normal.normalized()
	var corners := PackedVector3Array([a, b, c, a, c, d])
	if normal.dot(hint) < 0.0:
		normal = -normal
		corners = PackedVector3Array([a, c, b, a, d, c])
	_verts.append_array(corners)
	_normals.append_array([normal, normal, normal, normal, normal, normal])
	_colors.append_array([color, color, color, color, color, color])
	if solid:
		_solid.append_array(corners)


## 反った瓦屋根。inner(棟の側)から outer(軒)までの四方の面。大きさは真ん中からの長さ。lift は隅の反り上がり
func roof(inner: Vector2, outer: Vector2, top: float, low: float, lift: float, sides := [0, 1, 2, 3], rows := 4) -> void:
	for side: int in sides:
		var turn := Basis(Vector3.UP, side * PI / 2)
		var a := inner if side % 2 == 0 else Vector2(inner.y, inner.x)
		var b := outer if side % 2 == 0 else Vector2(outer.y, outer.x)
		var spot := func(s: float, v: float) -> Vector3:
			var long := lerpf(a.x, b.x, v)
			var u := minf(1.0, absf(s) / maxf(long, 0.01))
			return turn * Vector3(clampf(s, -long, long), lerpf(top, low, 1.0 - pow(1.0 - v, 1.7)) + lift * v * v * pow(u, 5.0), lerpf(a.y, b.y, v))
		var out := turn * Vector3.BACK
		var down := Vector3.DOWN * 0.1
		for i in 10:  # 平らな面。隅ほど細かく分ける
			var u0 := sin((i / 10.0 - 0.5) * PI)
			var u1 := sin(((i + 1) / 10.0 - 0.5) * PI)
			for k in rows:
				var v0 := float(k) / rows
				var v1 := float(k + 1) / rows
				var l0 := lerpf(a.x, b.x, v0)
				var l1 := lerpf(a.x, b.x, v1)
				var p := [spot.call(u0 * l0, v0), spot.call(u1 * l0, v0), spot.call(u1 * l1, v1), spot.call(u0 * l1, v1)]
				quad(p[0], p[1], p[2], p[3], Vector3.UP, TILE.darkened(0.25))
				quad(p[0] + down, p[1] + down, p[2] + down, p[3] + down, Vector3.DOWN, TIMBER.lightened(0.1), false)
				if k == rows - 1:
					quad(p[3], p[2], p[2] + down, p[3] + down, out, GOLD.darkened(0.35))
		var wide := turn * Vector3(0.07, 0, 0)
		var s := -b.x + 0.16
		while s < b.x - 0.1:  # 丸瓦の筋
			var from := clampf((absf(s) - a.x) / maxf(b.x - a.x, 0.01), 0.0, 1.0)
			var last: Vector3 = spot.call(s, from)
			for k in rows:
				var next: Vector3 = spot.call(s, lerpf(from, 1.0, (k + 1.0) / rows))
				var up := Vector3.UP * 0.07
				quad(last - wide, last + up, next + up, next - wide, Vector3.UP - wide, TILE, false)
				quad(last + wide, last + up, next + up, next + wide, Vector3.UP + wide, TILE.lightened(0.06), false)
				last = next
			box(last + Vector3(0, -0.01, 0) + out * 0.01, Vector3(0.13, 0.13, 0.13), TILE.lightened(0.16), turn.get_euler(), false)
			s += 0.38
		if sides.size() == 4:  # 隅の棟と、反り返った先
			var last: Vector3 = spot.call(a.x, 0.0)
			for k in rows:
				var next: Vector3 = spot.call(b.x, (k + 1.0) / rows)
				_beam(last, next, 0.17, TILE.lightened(0.1))
				last = next
			var tip: Vector3 = last + (last * Vector3(1, 0, 1)).normalized() * 0.12
			ball(tip + Vector3.UP * 0.14, Vector3(0.2, 0.34, 0.2), GOLD.darkened(0.2))


## 2点をつなぐ角材
func _beam(from: Vector3, to: Vector3, wide: float, color: Color, solid := false) -> void:
	var way := to - from
	var mesh := BoxMesh.new()
	mesh.size = Vector3(wide, wide, way.length() + wide * 0.5)
	_add(mesh, Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT), (from + to) / 2), color, solid)


## 2点をつなぐ丸太。上へ行くほど細い
func _limb(from: Vector3, to: Vector3, r: float, color: Color) -> void:
	var way := (to - from).normalized()
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = r
	mesh.top_radius = r * 0.84
	mesh.height = from.distance_to(to) + r * 0.3
	mesh.radial_segments = 8
	mesh.rings = 0
	_add(mesh, Transform3D(Basis(Quaternion(Vector3.UP, way)), (from + to) / 2), color, true)


## 草のひとむら。見た目だけ
func _tuft() -> void:
	for i in 14:
		var yaw := i * 2.4
		var at := Vector3(sin(yaw), 0, cos(yaw)) * _rng.randf_range(0.05, 0.5)
		var tip := at * 1.25 + Vector3(0, _rng.randf_range(0.12, 0.3), 0)
		var wide := Vector3(cos(yaw), 0, -sin(yaw)) * 0.025
		for side: int in [-1, 1]:
			quad(at - wide, at + wide, tip, tip, at * side + Vector3.UP * 0.1, LEAF.lightened(0.06 * (i % 4)), false)


## 楼閣の大屋根。hx, hz は壁までの半分の長さ。原点は天井の高さ
func _hall_roof(hx: float, hz: float) -> void:
	var ridge := hx - hz * 0.75
	roof(Vector2(ridge, 0.05), Vector2(hx + 1.15, hz + 1.15), 2.6, -0.1, 0.55)
	box(Vector3(0, 2.72, 0), Vector3(ridge * 2 + 0.3, 0.3, 0.2), TILE.lightened(0.1))
	box(Vector3(0, 2.9, 0), Vector3(ridge * 2 + 0.3, 0.07, 0.26), GOLD.darkened(0.25))
	for side: int in [-1, 1]:  # 棟の端の、魚の尾の飾り
		for i in 4:
			box(Vector3((ridge + 0.1 - i * 0.05) * side, 2.95 + i * 0.16, 0), Vector3(0.34 - i * 0.05, 0.18, 0.16), GOLD.darkened(0.15), Vector3(0, 0, -0.25 * i * side))
	ball(Vector3(0, 3.1, 0), Vector3(0.34, 0.34, 0.34), GOLD)
	ball(Vector3(0, 3.36, 0), Vector3(0.18, 0.3, 0.18), GOLD)


## 1階と2階の間の軒。上を歩ける。原点は2階の床
func _skirt(hx: float, hz: float) -> void:
	roof(Vector2(hx, hz), Vector2(hx + 1.0, hz + 1.0), -0.04, -0.4, 0.22, [0, 1, 2, 3], 2)


func _bridge_roof(half: float) -> void:
	roof(Vector2(0.05, half), Vector2(2.05, half), 1.05, 0.0, 0.0, [1, 3], 3)
	box(Vector3(0, 1.1, 0), Vector3(0.2, 0.22, half * 2), TILE.lightened(0.1))
	ball(Vector3(0, 1.35, 0), Vector3(0.3, 0.4, 0.3), GOLD)


## 塀の上の瓦。原点は塀の上端
func _cap(long: float) -> void:
	roof(Vector2(long / 2, 0.03), Vector2(long / 2, 0.4), 0.26, 0.0, 0.0, [0, 2], 1)
	box(Vector3(0, 0.28, 0), Vector3(long, 0.1, 0.13), TILE.lightened(0.1))


## 円い門のある塀。幅 wide、高さ 2.7
func _moon_wall(wide: float) -> void:
	const R := 1.28
	const MID := 1.15
	const HIGH := 2.7
	var angles := []
	for i in 32:
		angles.append(i * TAU / 32)
	for corner: Vector2 in [Vector2(-wide / 2, -MID), Vector2(wide / 2, -MID), Vector2(wide / 2, HIGH - MID), Vector2(-wide / 2, HIGH - MID)]:
		angles.append(fposmod(corner.angle(), TAU))
	angles.sort()
	angles.append(angles[0] + TAU)
	var rim := func(angle: float, r: float) -> Vector3: return Vector3(cos(angle) * r, maxf(0.0, MID + sin(angle) * r), 0)
	var edge := func(angle: float) -> Vector3:
		var way := Vector2.from_angle(angle)
		var far := minf((wide / 2) / maxf(absf(way.x), 0.0001), ((HIGH - MID) if way.y > 0 else MID) / maxf(absf(way.y), 0.0001))
		return Vector3(way.x * far, MID + way.y * far, 0)
	for i in angles.size() - 1:
		var p: Vector3 = rim.call(angles[i], R)
		var q: Vector3 = rim.call(angles[i + 1], R)
		if p.y <= 0.0 and q.y <= 0.0 or p.distance_to(q) < 0.001:
			continue
		var ring0: Vector3 = rim.call(angles[i], R + 0.14)
		var ring1: Vector3 = rim.call(angles[i + 1], R + 0.14)
		for face: int in [-1, 1]:
			var z := Vector3(0, 0, 0.175 * face)
			quad(p + z, q + z, edge.call(angles[i + 1]) + z, edge.call(angles[i]) + z, z, PLASTER)
			quad(p + z * 1.25, q + z * 1.25, ring1 + z * 1.25, ring0 + z * 1.25, z, STONE.darkened(0.25), false)
		var deep := Vector3(0, 0, 0.215)
		quad(p - deep, q - deep, q + deep, p + deep, Vector3(0, MID, 0) - p, STONE.darkened(0.35))


## 太鼓橋。x の向きに渡る。long は全長。上を歩ける
func _arch_bridge(long: float) -> void:
	var high := func(x: float) -> float: return 0.95 * pow(cos(x / long * PI), 2.0)
	var steps := 14
	for i in steps:
		var x0 := (float(i) / steps - 0.5) * long
		var x1 := (float(i + 1) / steps - 0.5) * long
		var y0: float = high.call(x0)
		var y1: float = high.call(x1)
		quad(Vector3(x0, y0, -1), Vector3(x1, y1, -1), Vector3(x1, y1, 1), Vector3(x0, y0, 1), Vector3.UP, STONE.darkened(0.12 + 0.05 * (i % 2)))
		for side: int in [-1, 1]:
			var z := 1.0 * side
			quad(Vector3(x0, 0, z), Vector3(x1, 0, z), Vector3(x1, y1, z), Vector3(x0, y0, z), Vector3(0, 0, side), STONE)
			if i > 1 and i < steps - 2:  # 欄干
				_beam(Vector3(x0, y0 + 0.5, z * 0.95), Vector3(x1, y1 + 0.5, z * 0.95), 0.1, STONE.lightened(0.1), true)
				box(Vector3((x0 + x1) / 2, (y0 + y1) / 2 + 0.24, z * 0.95), Vector3(x1 - x0 - 0.1, 0.34, 0.06), STONE.darkened(0.05))
			if i > 1 and i < steps - 1:
				box(Vector3(x0, y0 + 0.3, z * 0.95), Vector3(0.12, 0.66, 0.13), STONE.lightened(0.05))
	for side: int in [-1, 1]:  # 水の抜ける穴。塗りだけ
		tube(Vector3(0, 0.06, 0.985 * side), 0.62, 0.62, 0.04, Color(0.1, 0.14, 0.15), Vector3(PI / 2, 0, 0), false, 20)


# ---- 中庭 ----

## しゃがむと隠れられる石の鉢植え
func _trough() -> void:
	box(Vector3(0, 0.5, 0), Vector3(2.0, 0.92, 0.5), STONE)
	box(Vector3(0, 0.06, 0), Vector3(2.12, 0.12, 0.62), STONE.darkened(0.2))
	box(Vector3(0, 1.0, 0), Vector3(2.1, 0.12, 0.6), STONE.lightened(0.08))
	for side: int in [-1, 1]:
		box(Vector3(0, 0.52, 0.255 * side), Vector3(1.7, 0.5, 0.02), STONE.darkened(0.16))
		for i in 5:
			box(Vector3(-0.64 + i * 0.32, 0.52, 0.268 * side), Vector3(0.17, 0.17, 0.02), STONE.lightened(0.1), Vector3(0, 0, PI / 4))
	box(Vector3(0, 1.07, 0), Vector3(1.9, 0.03, 0.4), SOIL)
	for i in 9:  # 牡丹
		var at := Vector3(-0.84 + i * 0.21, 1.14, _rng.randf_range(-0.1, 0.1))
		ball(at, Vector3(0.24, 0.14, 0.24), LEAF)
		if i % 2 == 0:
			ball(at + Vector3.UP * 0.07, Vector3(0.15, 0.11, 0.15), [Color(0.95, 0.85, 0.75), Color(0.9, 0.7, 0.45)][i / 2 % 2])
	rough(Vector3(0, 0.53, 0), Vector3(2.1, 1.06, 0.6))


## 青銅の鼎(かなえ)
func _tripod() -> void:
	tube(Vector3(0, 0.08, 0), 0.62, 0.7, 0.16, STONE, Vector3.ZERO, true, 8)
	for i in 3:
		tube(Vector3(sin(i * TAU / 3) * 0.33, 0.36, cos(i * TAU / 3) * 0.33), 0.08, 0.06, 0.42, BRONZE, Vector3.ZERO, true, 8)
	tube(Vector3(0, 0.78, 0), 0.52, 0.42, 0.5, BRONZE, Vector3.ZERO, true, 16)
	tube(Vector3(0, 0.8, 0), 0.54, 0.54, 0.1, GOLD.darkened(0.4), Vector3.ZERO, true, 16)
	tube(Vector3(0, 1.06, 0), 0.58, 0.56, 0.08, BRONZE.lightened(0.1), Vector3.ZERO, true, 16)
	tube(Vector3(0, 1.1, 0), 0.48, 0.48, 0.02, Color(0.45, 0.42, 0.38), Vector3.ZERO, true, 16)
	for side: int in [-1, 1]:
		box(Vector3(0.52 * side, 1.2, 0), Vector3(0.07, 0.24, 0.26), BRONZE.lightened(0.05))
	for i in 5:
		tube(Vector3(-0.12 + i * 0.06, 1.24, 0.04 * (i % 2)), 0.006, 0.006, 0.3, GOLD, Vector3.ZERO, false, 4)
	rough(Vector3(0, 0.55, 0), Vector3(1.05, 1.1, 1.05))


## 石獅子。+Z を向く
func _lion() -> void:
	box(Vector3(0, 0.3, 0), Vector3(0.8, 0.6, 1.1), STONE.darkened(0.15))
	box(Vector3(0, 0.63, 0), Vector3(0.9, 0.08, 1.2), STONE)
	ball(Vector3(0, 0.98, -0.2), Vector3(0.56, 0.66, 0.72), STONE, Vector3(-0.4, 0, 0), true)
	for side: int in [-1, 1]:
		tube(Vector3(0.17 * side, 0.9, 0.24), 0.08, 0.1, 0.5, STONE, Vector3.ZERO, true, 8)
		ball(Vector3(0.17 * side, 0.7, 0.32), Vector3(0.2, 0.14, 0.28), STONE.lightened(0.06), Vector3.ZERO, true)
		ball(Vector3(0.28 * side, 0.8, -0.2), Vector3(0.2, 0.34, 0.46), STONE.darkened(0.06), Vector3.ZERO, true)
		ball(Vector3(0.1 * side, 1.5, 0.47), Vector3(0.08, 0.08, 0.06), DARK)
	ball(Vector3(0, 1.38, 0.18), Vector3(0.5, 0.5, 0.5), STONE, Vector3.ZERO, true)
	box(Vector3(0, 1.3, 0.42), Vector3(0.3, 0.17, 0.16), STONE.lightened(0.05))
	box(Vector3(0, 1.23, 0.505), Vector3(0.2, 0.03, 0.02), DARK)
	for i in 11:  # 巻き毛のたてがみ
		var way := i * TAU / 11
		ball(Vector3(sin(way) * 0.27, 1.4 + cos(way) * 0.25, 0.06), Vector3.ONE * 0.17, STONE.darkened(0.12))
	rough(Vector3(0, 0.33, 0), Vector3(0.9, 0.67, 1.2))
	rough(Vector3(0, 1.1, 0.0), Vector3(0.6, 1.0, 0.9))


## 太湖石。穴のあいた奇岩
func _rock() -> void:
	const ROWS := 11
	const AROUND := 13
	var gray := Color(0.5, 0.53, 0.53)
	var spot := func(row: int, i: int) -> Vector3:
		var t := float(row) / ROWS
		var way := (i % AROUND) * TAU / AROUND
		var r := (0.62 - 0.2 * t + 0.16 * sin(t * 11.0)) * (1.0 + 0.3 * sin(way * 3.0 + t * 7.0) + 0.17 * sin(way * 5.0 - t * 13.0))
		r *= 1.0 if row < ROWS else 0.15
		return Vector3(cos(way) * r * 1.1 + 0.22 * sin(t * 5.0), t * 2.4 + 0.14 * sin(way * 2.0) * t, sin(way) * r * 0.72)
	for row in ROWS:
		for i in AROUND:
			var a: Vector3 = spot.call(row, i)
			var c: Vector3 = spot.call(row + 1, i + 1)
			var shade := gray.darkened(0.05 + 0.05 * sin(row * 2.1 + i * 1.7))
			quad(a, spot.call(row, i + 1), c, spot.call(row + 1, i), (a + c) * Vector3(0.5, 0, 0.5) - Vector3(0.22 * sin(row * 5.0 / ROWS), 0, 0) + Vector3.UP * 0.02, shade)
	for hole: Array in [[0.1, 0.75, 0.42], [0.2, 1.35, 0.3], [0.05, 1.85, 0.2], [0.35, 1.05, 0.36]]:
		for side: int in [-1, 1]:
			ball(Vector3(hole[0] * (1 + side * 0.4), hole[1], hole[2] * side), Vector3(0.24, 0.32, 0.12), gray.darkened(0.72))
	rough(Vector3(0, 0.6, 0), Vector3(1.3, 1.2, 0.84))
	rough(Vector3(0.15, 1.75, 0), Vector3(0.9, 1.2, 0.56))


## 竹のひとむら。茎だけが弾を止める
func _bamboo() -> void:
	for i in 9:
		var at := Vector3(_rng.randf_range(-0.75, 0.75), 0, _rng.randf_range(-0.4, 0.4))
		var lean := Vector3(_rng.randf_range(-0.07, 0.07), 0, _rng.randf_range(-0.07, 0.07))
		var tall := _rng.randf_range(3.8, 5.4)
		var way := Basis.from_euler(lean)
		var color := BAMBOO.darkened(_rng.randf_range(0.0, 0.25))
		tube(at + way * Vector3(0, tall / 2, 0), 0.03, 0.045, tall, color, lean, true, 6)
		for k in 5:  # 節
			tube(at + way * Vector3(0, 0.5 + k * 0.7, 0), 0.055, 0.055, 0.03, color.lightened(0.25), lean, false, 6)
		for k in 9:
			var spot: Vector3 = at + way * Vector3(0, tall * _rng.randf_range(0.5, 1.02), 0)
			var yaw := _rng.randf() * TAU
			ball(spot + Basis(Vector3.UP, yaw) * Vector3(0.28, -0.05, 0), Vector3(0.66, 0.025, 0.13), LIME.darkened(_rng.randf_range(0.0, 0.4)), Vector3(0, yaw, _rng.randf_range(-0.6, 0.1)))
	rough(Vector3(0, 1.0, 0), Vector3(1.3, 2.0, 0.6))


## 曲がった松
func _pine() -> void:
	var at := Vector3.ZERO
	for i in 5:
		var next: Vector3 = [Vector3(0.1, 0.7, 0), Vector3(0.45, 1.4, 0.1), Vector3(0.35, 2.1, 0), Vector3(-0.15, 2.8, -0.1), Vector3(-0.1, 3.5, 0)][i]
		_limb(at, next, 0.14 - i * 0.02, WALNUT.darkened(0.1))
		at = next
	for pad: Array in [[0.95, 2.05, 0.1, 1.5], [-0.75, 2.75, 0.2, 1.6], [0.55, 3.15, -0.3, 1.5], [-0.15, 3.75, 0, 1.7], [0.15, 2.5, -0.85, 1.2]]:
		for k in 5:
			ball(Vector3(pad[0], pad[1], pad[2]) + Vector3(sin(k * 1.26), 0, cos(k * 1.26)) * pad[3] * 0.25 + Vector3.UP * 0.05 * (k % 2),
					Vector3(0.62, 0.34, 0.6) * pad[3] * 0.75, Color(0.17, 0.33, 0.22).lightened(0.05 * (k % 3)))
	rough(Vector3(0.15, 1.1, 0), Vector3(0.5, 2.2, 0.36))


func _lotus() -> void:
	for i in 10:
		var at := Vector3(_rng.randf_range(-1.2, 1.2), 0.05, _rng.randf_range(-0.9, 0.9))
		tube(at, 0.24, 0.2, 0.02, JADE.lightened(_rng.randf_range(0.0, 0.15)), Vector3(0, _rng.randf() * 3, 0), false, 9)
		if i % 3 == 0:
			for k in 6:
				ball(at + Vector3(sin(k * TAU / 6) * 0.07, 0.1, cos(k * TAU / 6) * 0.07), Vector3(0.09, 0.17, 0.05), Color(0.96, 0.8, 0.84), Vector3(0.5, k * TAU / 6, 0))


func _jar() -> void:
	tube(Vector3(0, 0.24, 0), 0.36, 0.22, 0.48, Color(0.3, 0.24, 0.19), Vector3.ZERO, true, 14)
	tube(Vector3(0, 0.62, 0), 0.24, 0.36, 0.28, Color(0.3, 0.24, 0.19), Vector3.ZERO, true, 14)
	tube(Vector3(0, 0.82, 0), 0.27, 0.22, 0.13, PLASTER, Vector3.ZERO, true, 14)
	box(Vector3(0, 0.42, 0.345), Vector3(0.28, 0.28, 0.03), SILK, Vector3(0.12, 0, PI / 4))
	rough(Vector3(0, 0.44, 0), Vector3(0.62, 0.88, 0.62))


## 橋を支える石の柱。まっすぐな見通しを切る。龍の浮き彫り
func _pier() -> void:
	box(Vector3(0, 1.375, 0), Vector3(0.9, 2.75, 2.5), STONE)
	box(Vector3(0, 0.15, 0), Vector3(1.1, 0.3, 2.7), STONE.darkened(0.2))
	box(Vector3(0, 2.6, 0), Vector3(1.1, 0.24, 2.7), STONE.darkened(0.1))
	for side: int in [-1, 1]:
		box(Vector3(0.455 * side, 1.4, 0), Vector3(0.02, 1.9, 2.1), JADE.darkened(0.45))
		var last := Vector3(0.48 * side, 0.75, -0.85)
		for i in 15:  # うねる龍
			var t := (i + 1) / 15.0
			var next := Vector3(0.48 * side, 1.4 + sin(t * 9.0) * 0.55 * (1.0 - t * 0.35), -0.85 + t * 1.55)
			_beam(last, next, 0.17 - absf(t - 0.5) * 0.12, GOLD.darkened(0.1 + 0.12 * (i % 2)))
			last = next
		ball(last + Vector3(0.02 * side, 0.03, 0.08), Vector3(0.14, 0.26, 0.34), GOLD)
		ball(Vector3(0.48 * side, 1.7, 0.95), Vector3(0.1, 0.18, 0.18), PLASTER)
	rough(Vector3(0, 1.375, 0), Vector3(1.0, 2.75, 2.6))


## 影壁(せり上がる壁)の飾り。原点は壁の中心、面は ±X
func _screen_wall(high: float, long: float) -> void:
	for side: int in [-1, 1]:
		box(Vector3(0.205 * side, 0, 0), Vector3(0.02, high - 0.5, long - 0.5), Color(0.24, 0.36, 0.33), Vector3.ZERO, false)
		box(Vector3(0.215 * side, 0, 0), Vector3(0.02, 1.15, 1.15), GOLD.darkened(0.15), Vector3(PI / 4, 0, 0), false)
		box(Vector3(0.22 * side, 0, 0), Vector3(0.022, 0.95, 0.95), JADE.darkened(0.45), Vector3(PI / 4, 0, 0), false)
		tube(Vector3(0.23 * side, 0, 0), 0.36, 0.36, 0.03, GOLD.darkened(0.1), Vector3(0, 0, PI / 2), false, 20)
		for y: int in [-1, 1]:
			for z: int in [-1, 1]:
				box(Vector3(0.215 * side, y * (high / 2 - 0.45), z * (long / 2 - 0.45)), Vector3(0.02, 0.26, 0.26), GOLD.darkened(0.25), Vector3.ZERO, false)


# ---- 建物の中 ----

func _round_table() -> void:
	tube(Vector3(0, 0.73, 0), 0.62, 0.62, 0.05, TIMBER.lightened(0.08), Vector3.ZERO, true, 20)
	tube(Vector3(0, 0.67, 0), 0.5, 0.52, 0.08, TIMBER, Vector3.ZERO, true, 20)
	for i in 4:
		var way := i * PI / 2 + PI / 4
		_beam(Vector3(sin(way) * 0.38, 0.66, cos(way) * 0.38), Vector3(sin(way) * 0.46, 0.0, cos(way) * 0.46), 0.06, TIMBER, true)
	tube(Vector3(0, 0.82, 0), 0.07, 0.09, 0.13, JADE)  # 急須と湯のみ
	ball(Vector3(0, 0.9, 0), Vector3(0.1, 0.06, 0.1), JADE.lightened(0.1))
	_beam(Vector3(0.07, 0.81, 0), Vector3(0.17, 0.87, 0), 0.025, JADE)
	for i in 4:
		tube(Vector3(sin(i * 1.6) * 0.36, 0.785, cos(i * 1.6) * 0.36), 0.04, 0.025, 0.05, PLASTER, Vector3.ZERO, true, 8)
	rough(Vector3(0, 0.37, 0), Vector3(1.05, 0.75, 1.05))


func _stool() -> void:
	tube(Vector3(0, 0.23, 0), 0.2, 0.2, 0.3, JADE.darkened(0.15))
	for y: float in [0.05, 0.42]:
		tube(Vector3(0, y, 0), 0.17, 0.17, 0.09, JADE.darkened(0.35))
	rough(Vector3(0, 0.23, 0), Vector3(0.34, 0.46, 0.34))


## 四つ折りの屏風。弾を通さない
func _folding() -> void:
	for i in 4:
		var turn := 0.38 if i % 2 == 0 else -0.38
		var at := Vector3(-1.17 + i * 0.78, 0, 0)
		box(at + Vector3(0, 1.02, 0), Vector3(0.84, 1.95, 0.05), TIMBER, Vector3(0, turn, 0))
		for side: int in [-1, 1]:
			var face := Basis(Vector3.UP, turn) * Vector3(0, 0, 0.03 * side)
			box(at + face + Vector3(0, 1.15, 0), Vector3(0.68, 1.4, 0.012), Color(0.82, 0.73, 0.5), Vector3(0, turn, 0))
			for k in 2:  # 山と月
				var shift := Basis(Vector3.UP, turn) * Vector3(-0.14 + k * 0.24, 0, 0.005 * side * (k + 1))
				box(at + face + shift + Vector3(0, 0.72 + 0.1 * (i % 2), 0), Vector3(0.3, 0.3, 0.012), [JADE.darkened(0.2), JADE][k], Vector3(0, turn, 0) )
			if i == 2:
				tube(at + face * 1.15 + Vector3(0, 1.5, 0), 0.13, 0.13, 0.012, GOLD.lightened(0.2), Vector3(PI / 2, turn, 0), true, 16)
			box(at + face + Vector3(0, 0.25, 0), Vector3(0.68, 0.28, 0.012), TIMBER.lightened(0.12), Vector3(0, turn, 0))
	rough(Vector3(0, 1.0, 0), Vector3(3.1, 2.0, 0.34))


## 薬棚。小さい引き出しが並ぶ
func _cabinet() -> void:
	box(Vector3(0, 1.0, 0), Vector3(1.8, 2.0, 0.42), TIMBER)
	box(Vector3(0, 2.05, 0), Vector3(1.96, 0.1, 0.5), TIMBER.darkened(0.2))
	for row in 7:
		for i in 7:
			var at := Vector3(-0.75 + i * 0.25, 0.24 + row * 0.25, 0.215)
			box(at, Vector3(0.225, 0.225, 0.015), TIMBER.lightened(0.14 + 0.05 * ((i + row) % 2)))
			box(at + Vector3(0, 0, 0.012), Vector3(0.05, 0.025, 0.012), GOLD)
	for i in 3:
		tube(Vector3(-0.6 + i * 0.55, 2.24, 0), 0.1, 0.13, 0.28, [JADE, PLASTER, Color(0.3, 0.4, 0.55)][i])
	rough(Vector3(0, 1.05, 0), Vector3(1.8, 2.1, 0.44))


## 茶館の帳場。+Z の側に人が立つ
func _counter() -> void:
	box(Vector3(0, 0.5, 0), Vector3(2.8, 1.0, 0.5), TIMBER)
	box(Vector3(0, 1.03, 0), Vector3(3.0, 0.07, 0.64), TIMBER.lightened(0.14))
	for side: int in [-1, 1]:
		for i in 5:
			box(Vector3(-1.1 + i * 0.55, 0.52, 0.255 * side), Vector3(0.44, 0.7, 0.02), TIMBER.lightened(0.1))
			box(Vector3(-1.1 + i * 0.55, 0.52, 0.268 * side), Vector3(0.2, 0.2, 0.015), GOLD.darkened(0.2), Vector3(0, 0, PI / 4))
	box(Vector3(0.8, 1.1, 0), Vector3(0.5, 0.05, 0.24), WALNUT)  # そろばん
	for i in 8:
		tube(Vector3(0.6 + i * 0.057, 1.14, 0), 0.02, 0.02, 0.17, GOLD.darkened(0.2), Vector3(PI / 2, 0, 0), true, 6)
	for i in 4:
		tube(Vector3(-1.1 + i * 0.3, 1.2, -0.05), 0.09, 0.11, 0.27, [JADE, PLASTER, CLAY.darkened(0.3), JADE.darkened(0.3)][i])
	rough(Vector3(0, 0.53, 0), Vector3(3.0, 1.06, 0.64))


## 書きもの机
func _desk_long() -> void:
	box(Vector3(0, 0.78, 0), Vector3(1.9, 0.06, 0.75), TIMBER.lightened(0.06))
	for side: int in [-1, 1]:
		box(Vector3(0.82 * side, 0.38, 0), Vector3(0.1, 0.76, 0.62), TIMBER)
		box(Vector3(0.97 * side, 0.83, 0), Vector3(0.06, 0.08, 0.75), TIMBER)
	box(Vector3(0, 0.815, 0.05), Vector3(0.95, 0.01, 0.4), PLASTER.lightened(0.2))
	for i in 3:  # 山水画の書きかけ
		box(Vector3(-0.25 + i * 0.22, 0.822, 0.05 - 0.05 * (i % 2)), Vector3(0.16, 0.006, 0.16), Color(0.3, 0.33, 0.36).lightened(0.15 * i), Vector3(0, PI / 4, 0))
	box(Vector3(0.66, 0.84, 0.1), Vector3(0.16, 0.06, 0.22), DARK)
	tube(Vector3(-0.68, 0.88, -0.12), 0.06, 0.05, 0.16, JADE)
	for i in 5:
		tube(Vector3(-0.68 + 0.02 * (i - 2), 1.03, -0.12), 0.008, 0.008, 0.24, WALNUT.lightened(0.2), Vector3(0.1 * (i % 3 - 1), 0, 0.1 * (2 - i)), true, 5)
	rough(Vector3(0, 0.41, 0), Vector3(1.96, 0.82, 0.75))


## 大太鼓
func _drum() -> void:
	tube(Vector3(0, 1.0, 0), 0.5, 0.5, 0.55, SILK.darkened(0.15), Vector3(PI / 2, 0, 0), true, 20)
	for side: int in [-1, 1]:
		tube(Vector3(0, 1.0, 0.28 * side), 0.46, 0.46, 0.03, PLASTER, Vector3(PI / 2, 0, 0), true, 20)
		tube(Vector3(0, 1.0, 0.24 * side), 0.53, 0.53, 0.05, GOLD.darkened(0.25), Vector3(PI / 2, 0, 0), true, 20)
		_beam(Vector3(-0.6, 0, 0.16 * side), Vector3(0.5, 0.85, 0.16 * side), 0.08, TIMBER, true)
		_beam(Vector3(0.6, 0, 0.16 * side), Vector3(-0.5, 0.85, 0.16 * side), 0.08, TIMBER, true)
	rough(Vector3(0, 0.75, 0), Vector3(1.0, 1.5, 0.6))


## 木の欄干。すき間は弾が通る
func _rail(long: float) -> void:
	for y: float in [0.07, 0.62, 0.93]:
		box(Vector3(0, y, 0), Vector3(long, 0.06, 0.08), TIMBER)
	var count := maxi(1, roundi(long / 0.75))
	for i in count + 1:
		var x := (float(i) / count - 0.5) * (long - 0.1)
		box(Vector3(x, 0.5, 0), Vector3(0.09, 1.0, 0.09), TIMBER.darkened(0.1))
		if i < count:
			var mid := x + (long - 0.1) / count / 2
			box(Vector3(mid, 0.35, 0), Vector3(0.045, 0.5, 0.045), TIMBER.lightened(0.1))
			box(Vector3(mid, 0.35, 0), Vector3((long - 0.1) / count, 0.045, 0.045), TIMBER.lightened(0.1))
	rough(Vector3(0, 0.48, 0), Vector3(long, 0.96, 0.1))


func _post(high: float) -> void:
	tube(Vector3(0, high / 2, 0), 0.08, 0.08, high, TIMBER, Vector3.ZERO, true, 8)
	rough(Vector3(0, high / 2, 0), Vector3(0.14, high, 0.14))


# ---- 飾り ----

## 提灯。原点はつり下げる所
func _lantern() -> void:
	tube(Vector3(0, -0.14, 0), 0.01, 0.01, 0.28, DARK, Vector3.ZERO, false, 4)
	_lit = true
	ball(Vector3(0, -0.52, 0), Vector3(0.56, 0.46, 0.56), Color(0.62, 0.17, 0.08))
	_lit = false
	for i in 10:  # 骨
		var way := i * TAU / 10
		ball(Vector3(sin(way) * 0.262, -0.52, cos(way) * 0.262), Vector3(0.05, 0.36, 0.05), SILK.darkened(0.1))
	for y: float in [-0.3, -0.74]:
		tube(Vector3(0, y, 0), 0.16, 0.16, 0.05, GOLD, Vector3.ZERO, false, 12)
	tube(Vector3(0, -0.95, 0), 0.035, 0.05, 0.36, GOLD.darkened(0.15), Vector3.ZERO, false, 6)


## 部屋の中の四角い宮灯
func _palace_lamp() -> void:
	tube(Vector3(0, -0.1, 0), 0.01, 0.01, 0.2, DARK, Vector3.ZERO, false, 4)
	_lit = true
	tube(Vector3(0, -0.38, 0), 0.19, 0.16, 0.3, Color(1.0, 0.84, 0.58), Vector3.ZERO, false, 6)
	_lit = false
	for y: float in [-0.2, -0.55]:
		tube(Vector3(0, y, 0), 0.24, 0.24, 0.045, TIMBER, Vector3.ZERO, false, 6)
	for i in 6:
		var way := i * TAU / 6
		box(Vector3(sin(way) * 0.19, -0.38, cos(way) * 0.19), Vector3(0.025, 0.34, 0.025), TIMBER, Vector3(0, way, 0), false)


## 掛け軸。原点は壁の面
func _scroll() -> void:
	box(Vector3(0, 0, 0.01), Vector3(0.62, 1.5, 0.015), Color(0.35, 0.42, 0.4), Vector3.ZERO, false)
	box(Vector3(0, 0, 0.02), Vector3(0.5, 1.15, 0.012), PLASTER.lightened(0.25), Vector3.ZERO, false)
	for y: float in [-0.76, 0.76]:
		tube(Vector3(0, y, 0.02), 0.025, 0.025, 0.72, TIMBER, Vector3(0, 0, PI / 2), false, 8)
	for i in 4:
		box(Vector3(-0.1 + 0.07 * i, -0.3 + i * 0.13, 0.028 + i * 0.001), Vector3(0.24, 0.24, 0.002), Color(0.25, 0.3, 0.32).lightened(0.14 * i), Vector3(0, 0, PI / 4), false)
	tube(Vector3(0.12, 0.38, 0.03), 0.06, 0.06, 0.004, SILK, Vector3(PI / 2, 0, 0), false, 12)


## 金の文字を載せる額。原点は壁の面
func _plaque(wide: float) -> void:
	box(Vector3(0, 0, 0.05), Vector3(wide, 0.7, 0.1), GOLD.darkened(0.3), Vector3.ZERO, false)
	box(Vector3(0, 0, 0.1), Vector3(wide - 0.16, 0.54, 0.02), Color(0.09, 0.12, 0.14), Vector3.ZERO, false)


## 桂林のような、遠くの岩山
func _peak() -> void:
	var color := Color(0.56, 0.56, 0.62)
	ball(Vector3(0, 5, 0), Vector3(9, 26, 8), color)
	ball(Vector3(5, 2, 1), Vector3(8, 17, 7), color.lightened(0.05))
	ball(Vector3(-5, 1, -1), Vector3(9, 14, 8), color.lightened(0.09))


# ---- 仕掛けの部品 ----

func _gong_frame() -> void:
	for side: int in [-1, 1]:
		box(Vector3(0.68 * side, 0.95, 0), Vector3(0.1, 1.9, 0.1), TIMBER)
		box(Vector3(0.68 * side, 0.05, 0), Vector3(0.14, 0.1, 0.6), TIMBER)
	box(Vector3(0, 1.9, 0), Vector3(1.7, 0.1, 0.12), TIMBER)
	box(Vector3(0, 1.98, 0), Vector3(1.3, 0.06, 0.12), GOLD.darkened(0.2))
	rough(Vector3(0, 0.98, 0), Vector3(1.46, 1.96, 0.2))


## 銅鑼の円盤。原点はつり下げる所
func _gong_disc() -> void:
	for side: int in [-1, 1]:
		tube(Vector3(0.25 * side, -0.1, 0), 0.01, 0.01, 0.24, DARK, Vector3.ZERO, false, 4)
	tube(Vector3(0, -0.62, 0), 0.5, 0.5, 0.05, GOLD.darkened(0.12), Vector3(PI / 2, 0, 0), true, 28)
	tube(Vector3(0, -0.62, 0), 0.42, 0.42, 0.06, GOLD.darkened(0.3), Vector3(PI / 2, 0, 0), false, 28)
	tube(Vector3(0, -0.62, 0), 0.36, 0.36, 0.07, GOLD, Vector3(PI / 2, 0, 0), false, 28)
	ball(Vector3(0, -0.62, 0), Vector3(0.26, 0.26, 0.15), GOLD.lightened(0.2))


## 爆竹を下げる竿
func _cracker_pole() -> void:
	tube(Vector3(0, 0.08, 0), 0.2, 0.26, 0.16, STONE)
	tube(Vector3(0, 1.3, 0), 0.03, 0.04, 2.5, BAMBOO.darkened(0.25), Vector3.ZERO, true, 8)
	_beam(Vector3(0, 2.5, -0.05), Vector3(0, 2.62, 0.5), 0.04, BAMBOO.darkened(0.25), true)
	rough(Vector3(0, 1.2, 0), Vector3(0.26, 2.4, 0.26))


## 爆竹の束。原点は上の端
func _crackers() -> void:
	tube(Vector3(0, -0.75, 0), 0.012, 0.012, 1.5, GOLD, Vector3.ZERO, true, 4)
	ball(Vector3(0, -0.02, 0), Vector3(0.24, 0.24, 0.24), GOLD, Vector3.ZERO, true)
	for row in 13:
		for i in 4:
			var way := i * TAU / 4 + row * 0.5
			tube(Vector3(sin(way) * 0.085, -0.2 - row * 0.1, cos(way) * 0.085), 0.034, 0.034, 0.15, SILK.lightened(0.12 if row % 3 else 0.0), Vector3(cos(way) * 0.45, 0, -sin(way) * 0.45), true, 6)


## 龍の頭。-Z へ進む
func _dragon_head(hue: float) -> void:
	var skin := GOLD if hue < 0.5 else JADE
	var mane := Color(0.9, 0.84, 0.7) if hue < 0.5 else GOLD
	ball(Vector3(0, 0.05, 0.1), Vector3(0.82, 0.74, 0.95), skin, Vector3.ZERO, true)
	box(Vector3(0, 0.0, -0.5), Vector3(0.5, 0.26, 0.66), skin.lightened(0.08), Vector3(0.1, 0, 0))
	box(Vector3(0, -0.27, -0.38), Vector3(0.42, 0.1, 0.6), skin.darkened(0.15), Vector3(-0.25, 0, 0))
	box(Vector3(0, -0.14, -0.42), Vector3(0.36, 0.16, 0.5), SILK.darkened(0.2), Vector3.ZERO, false)
	for side: int in [-1, 1]:
		ball(Vector3(0.15 * side, 0.13, -0.8), Vector3(0.17, 0.15, 0.15), skin.lightened(0.15))
		ball(Vector3(0.27 * side, 0.3, -0.22), Vector3(0.22, 0.22, 0.2), PLASTER.lightened(0.4))
		ball(Vector3(0.3 * side, 0.3, -0.31), Vector3(0.09, 0.11, 0.07), DARK)
		_beam(Vector3(0.2 * side, 0.36, 0.1), Vector3(0.34 * side, 0.8, 0.5), 0.07, mane, true)  # 角
		_beam(Vector3(0.28 * side, 0.6, 0.3), Vector3(0.52 * side, 0.82, 0.3), 0.05, mane)
		_beam(Vector3(0.24 * side, 0.02, -0.78), Vector3(0.62 * side, 0.18, -0.6), 0.03, mane)  # ひげ
		_beam(Vector3(0.62 * side, 0.18, -0.6), Vector3(0.9 * side, -0.05, 0.1), 0.025, mane)
		for i in 3:  # きば
			box(Vector3(0.19 * side, -0.14, -0.74 + i * 0.2), Vector3(0.04, 0.13, 0.04), Color.WHITE, Vector3.ZERO, false)
	for i in 12:
		var way := i * TAU / 12
		ball(Vector3(sin(way) * 0.42, 0.05 + cos(way) * 0.4, 0.38), Vector3(0.2, 0.2, 0.6), mane.darkened(0.1 * (i % 2)), Vector3(-cos(way) * 0.5, sin(way) * 0.5, 0))


## 龍の胴のひと節。長さ 0.72
func _dragon_body(hue: float) -> void:
	var skin := GOLD if hue < 0.5 else JADE
	tube(Vector3(0, 0, 0), 0.34, 0.36, 0.72, skin, Vector3(PI / 2, 0, 0), true, 12)
	tube(Vector3(0, 0, 0.22), 0.38, 0.35, 0.16, skin.darkened(0.25), Vector3(PI / 2, 0, 0), false, 12)
	tube(Vector3(0, 0, -0.18), 0.37, 0.35, 0.16, skin.lightened(0.14), Vector3(PI / 2, 0, 0), false, 12)
	box(Vector3(0, -0.31, 0), Vector3(0.34, 0.12, 0.7), PLASTER, Vector3.ZERO, false)
	box(Vector3(0, 0.42, 0), Vector3(0.05, 0.3, 0.34), SILK.darkened(0.1) if hue < 0.5 else GOLD, Vector3(PI / 4, 0, 0), false)


func _dragon_tail(hue: float) -> void:
	var skin := GOLD if hue < 0.5 else JADE
	tube(Vector3(0, 0, 0.1), 0.06, 0.3, 0.95, skin, Vector3(PI / 2, 0, 0), true, 12)
	for i in 5:
		ball(Vector3((i - 2) * 0.1, 0.05 * (2 - absi(i - 2)), 0.75), Vector3(0.12, 0.12, 0.7), PLASTER if hue < 0.5 else GOLD, Vector3(0, -(i - 2) * -0.3, 0))

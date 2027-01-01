extends RefCounted
## オフィスの小物。箱、筒、球を組み合わせて作り、種類ごとに1つの形にまとめて使い回す。
## 弾は見えている形だけに当たる(layer 8)。葉と花は素通しする。人は大まかな箱にぶつかる(layer 4)。
## どれも床の中心が原点で、正面が +Z。

const WHITE := Color(0.9, 0.91, 0.92)
const STEEL := Color(0.55, 0.58, 0.62)
const DARK := Color(0.13, 0.14, 0.16)
const OAK := Color(0.76, 0.6, 0.42)
const WALNUT := Color(0.38, 0.25, 0.17)
const LEAF := Color(0.2, 0.47, 0.22)
const LIME := Color(0.38, 0.62, 0.27)
const SOIL := Color(0.2, 0.14, 0.1)
const TEAL := Color(0.16, 0.5, 0.52)
const CLAY := Color(0.75, 0.42, 0.28)
const PETALS := [Color(0.95, 0.35, 0.45), Color(1.0, 0.8, 0.25), Color(0.98, 0.97, 0.95), Color(0.75, 0.45, 0.85), Color(1.0, 0.55, 0.25)]
const BOOKS := [Color(0.7, 0.22, 0.22), Color(0.2, 0.38, 0.62), Color(0.85, 0.7, 0.3), Color(0.25, 0.5, 0.36), Color(0.88, 0.87, 0.82), Color(0.42, 0.28, 0.5)]

static var _made := {}      # 種類 -> [見た目, 弾の形, 人の箱]
static var _pictures := {}
static var _paint: StandardMaterial3D

var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _solid := PackedVector3Array()
var _rough: Array = []
var _rng := RandomNumberGenerator.new()


static func make(kind: String) -> Node3D:
	if not _made.has(kind):
		var build := new()
		build._rng.seed = hash(kind)
		build.call("_" + kind)
		_made[kind] = build._finish()
	var root := Node3D.new()
	root.name = kind
	var visual := MeshInstance3D.new()
	visual.mesh = _made[kind][0]
	root.add_child(visual)
	if _made[kind][1]:
		var exact := StaticBody3D.new()
		exact.collision_layer = 8
		exact.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = _made[kind][1]
		exact.add_child(shape)
		root.add_child(exact)
	if not _made[kind][2].is_empty():
		var body := StaticBody3D.new()
		body.collision_layer = 4
		body.collision_mask = 0
		for each: Array in _made[kind][2]:
			var box := BoxShape3D.new()
			box.size = each[1]
			var shape := CollisionShape3D.new()
			shape.shape = box
			shape.position = each[0]
			body.add_child(shape)
		root.add_child(body)
	return root


## 割れる画面: [位置, 大きさ, 映すもの]
static func screens(kind: String) -> Array:
	match kind:
		"desk_code":
			return [[Vector3(-0.1, 1.09, -0.155), Vector3(0.58, 0.33, 0.012), "code"]]
		"desk_dual":
			return [[Vector3(-0.33, 1.09, -0.155), Vector3(0.58, 0.33, 0.012), "chart"], [Vector3(0.33, 1.09, -0.155), Vector3(0.58, 0.33, 0.012), "sheet"]]
		"reception":
			return [[Vector3(-0.7, 1.0, 0.105), Vector3(0.5, 0.3, 0.012), "sheet"]]
		"television":
			return [[Vector3(0, 1.5, 0.045), Vector3(1.7, 0.95, 0.012), "chart"]]
	return []


## 画面の絵
static func picture(kind: String) -> Texture2D:
	if _pictures.has(kind):
		return _pictures[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var image := Image.create_empty(64, 40, false, Image.FORMAT_RGB8)
	if kind == "code":
		image.fill(Color(0.09, 0.11, 0.15))
		var inset := 0
		for y in range(2, 38, 2):
			inset = clampi(inset + rng.randi_range(-1, 1), 0, 4)
			var x := 3 + inset * 3
			for word in rng.randi_range(1, 4):
				var long := rng.randi_range(3, 11)
				image.fill_rect(Rect2i(x, y, long, 1), [Color(0.45, 0.75, 1), Color(0.95, 0.65, 0.4), Color(0.6, 0.85, 0.5), Color(0.8, 0.82, 0.86)][rng.randi() % 4])
				x += long + 2
	elif kind == "chart":
		image.fill(Color(0.95, 0.96, 0.98))
		image.fill_rect(Rect2i(0, 0, 64, 5), Color(0.16, 0.5, 0.52))
		for i in 8:
			var tall := 6 + i * 2 + rng.randi_range(-3, 4)
			image.fill_rect(Rect2i(5 + i * 7, 36 - tall, 5, tall), Color(0.2, 0.5, 0.85) if i < 7 else Color(0.95, 0.5, 0.25))
		image.fill_rect(Rect2i(3, 36, 58, 1), Color(0.3, 0.3, 0.35))
	else:
		image.fill(Color(0.98, 0.98, 0.98))
		image.fill_rect(Rect2i(0, 0, 64, 4), Color(0.18, 0.55, 0.35))
		for y in range(7, 40, 4):
			image.fill_rect(Rect2i(0, y, 64, 1), Color(0.82, 0.84, 0.86))
			for x in range(3, 60, 12):
				if rng.randf() < 0.75:
					image.fill_rect(Rect2i(x, y + 2, rng.randi_range(3, 8), 1), Color(0.3, 0.33, 0.38))
	_pictures[kind] = ImageTexture.create_from_image(image)
	return _pictures[kind]


func _finish() -> Array:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.85
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _paint)
	var shape: ConcavePolygonShape3D
	if not _solid.is_empty():
		shape = ConcavePolygonShape3D.new()
		shape.set_faces(_solid)
		shape.backface_collision = true
	return [mesh, shape, _rough]


# ---- 部品 ----

func _add(mesh: PrimitiveMesh, at: Transform3D, color: Color, solid: bool) -> void:
	var arrays := mesh.get_mesh_arrays()
	var flat := at.basis.inverse().transposed()
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		var v: Vector3 = at * (arrays[Mesh.ARRAY_VERTEX][i] as Vector3)
		_verts.append(v)
		_normals.append((flat * (arrays[Mesh.ARRAY_NORMAL][i] as Vector3)).normalized())
		_colors.append(color)
		if solid:
			_solid.append(v)


func box(at: Vector3, size: Vector3, color: Color, turn := Vector3.ZERO, solid := true) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add(mesh, Transform3D(Basis.from_euler(turn), at), color, solid)


func tube(at: Vector3, top: float, bottom: float, height: float, color: Color, turn := Vector3.ZERO, solid := true, sides := 14) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 0
	_add(mesh, Transform3D(Basis.from_euler(turn), at), color, solid)


func ball(at: Vector3, size: Vector3, color: Color, turn := Vector3.ZERO, solid := false) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 4
	_add(mesh, Transform3D(Basis.from_euler(turn) * Basis.from_scale(size), at), color, solid)


func rough(at: Vector3, size: Vector3) -> void:
	_rough.append([at, size])


func _flower(at: Vector3, tall: float, color: Color) -> void:
	var lean := Vector3(_rng.randf_range(-0.16, 0.16), 0, _rng.randf_range(-0.16, 0.16))
	tube(at + Vector3.UP * tall / 2, 0.006, 0.008, tall, LIME, lean, false, 5)
	var head := at + Basis.from_euler(lean) * (Vector3.UP * tall / 2) + Vector3.UP * tall / 2
	for i in 5:
		var way := Vector3(cos(i * TAU / 5), 0.25, sin(i * TAU / 5))
		ball(head + way * 0.032, Vector3(0.055, 0.03, 0.055), color)
	ball(head + Vector3.UP * 0.012, Vector3.ONE * 0.035, Color(0.98, 0.82, 0.25) if color != PETALS[1] else Color(0.5, 0.3, 0.15))
	ball(at + Vector3(0.03, tall * 0.35, 0), Vector3(0.09, 0.015, 0.035), LEAF, Vector3(0, _rng.randf() * TAU, 0.6))


## 根元から広がる大きい葉
func _leaves(from: Vector3, count: int, long: float, color: Color) -> void:
	for i in count:
		var yaw := i * 2.4 + _rng.randf_range(-0.2, 0.2)
		var up := _rng.randf_range(0.35, 1.2)
		var far := long * _rng.randf_range(0.75, 1.1)
		var way := Basis.from_euler(Vector3(0, yaw, 0)) * Vector3(cos(up), sin(up), 0)
		ball(from + way * far / 2, Vector3(far, 0.02, far * 0.3), color.lightened(_rng.randf_range(0.0, 0.16)), Vector3(0, yaw, up))


func _monitor(x: float) -> void:
	box(Vector3(x, 1.09, -0.18), Vector3(0.62, 0.37, 0.035), DARK)
	box(Vector3(x, 0.84, -0.21), Vector3(0.05, 0.2, 0.03), STEEL)
	box(Vector3(x, 0.75, -0.2), Vector3(0.24, 0.015, 0.17), STEEL)


func _keyboard(x: float, z: float, y := 0.74) -> void:
	box(Vector3(x, y + 0.01, z), Vector3(0.44, 0.018, 0.15), DARK)
	for row in 4:
		box(Vector3(x, y + 0.022, z - 0.052 + row * 0.035), Vector3(0.41, 0.008, 0.026), Color(0.32, 0.34, 0.38))
	ball(Vector3(x + 0.32, y + 0.015, z), Vector3(0.06, 0.035, 0.1), DARK, Vector3.ZERO, true)


func _mug(x: float, z: float, y: float, color: Color) -> void:
	tube(Vector3(x, y + 0.05, z), 0.04, 0.036, 0.1, color, Vector3.ZERO, true, 10)
	tube(Vector3(x, y + 0.1, z), 0.033, 0.033, 0.004, Color(0.25, 0.15, 0.08), Vector3.ZERO, true, 10)
	box(Vector3(x + 0.05, y + 0.05, z), Vector3(0.03, 0.05, 0.012), color)


func _desk() -> void:
	box(Vector3(0, 0.72, 0), Vector3(1.5, 0.035, 0.76), OAK)
	for x: float in [-0.71, 0.71]:
		for z: float in [-0.34, 0.34]:
			box(Vector3(x, 0.35, z), Vector3(0.045, 0.7, 0.045), STEEL)
	box(Vector3(0, 0.48, -0.34), Vector3(1.38, 0.42, 0.02), WHITE)
	box(Vector3(0.47, 0.37, 0.02), Vector3(0.4, 0.6, 0.62), WHITE)
	for i in 3:  # 引き出し
		box(Vector3(0.47, 0.17 + i * 0.2, 0.335), Vector3(0.37, 0.18, 0.012), Color(0.82, 0.84, 0.86))
		box(Vector3(0.47, 0.2 + i * 0.2, 0.348), Vector3(0.12, 0.015, 0.015), STEEL)
	box(Vector3(-0.5, 0.26, -0.03), Vector3(0.19, 0.44, 0.44), DARK)  # パソコン本体
	box(Vector3(-0.5, 0.42, 0.194), Vector3(0.14, 0.03, 0.006), Color(0.35, 0.38, 0.42))
	box(Vector3(-0.5, 0.34, 0.194), Vector3(0.012, 0.012, 0.008), Color(0.3, 0.9, 1.0))
	rough(Vector3(0, 0.37, 0), Vector3(1.5, 0.74, 0.76))


func _desk_code() -> void:
	_desk()
	_monitor(-0.1)
	_keyboard(-0.1, 0.1)
	_mug(-0.6, 0.12, 0.74, TEAL)
	for i in 4:  # 書類の束と、付箋
		box(Vector3(0.52, 0.745 + i * 0.009, 0.08), Vector3(0.22, 0.008, 0.3), WHITE.darkened(0.06 * (i % 2)), Vector3(0, 0.08 * i - 0.1, 0))
	box(Vector3(0.27, 1.24, -0.158), Vector3(0.06, 0.06, 0.004), Color(1.0, 0.88, 0.35))
	tube(Vector3(-0.62, 0.79, -0.2), 0.035, 0.035, 0.1, STEEL, Vector3.ZERO, true, 8)
	for i in 3:
		tube(Vector3(-0.63 + i * 0.015, 0.87, -0.2), 0.005, 0.005, 0.14, BOOKS[i], Vector3(0.1 * i - 0.1, 0, 0.15 - 0.12 * i), true, 5)


func _desk_dual() -> void:
	_desk()
	_monitor(-0.33)
	_monitor(0.33)
	_keyboard(-0.05, 0.12)
	_mug(0.62, 0.22, 0.74, Color(0.85, 0.35, 0.3))
	tube(Vector3(-0.63, 0.785, 0.12), 0.06, 0.045, 0.09, CLAY)
	_leaves(Vector3(-0.63, 0.82, 0.12), 9, 0.16, LIME)


func _chair() -> void:
	for i in 5:
		var yaw := i * TAU / 5
		box(Vector3(sin(yaw) * 0.15, 0.09, cos(yaw) * 0.15), Vector3(0.045, 0.035, 0.3), DARK, Vector3(0, yaw, 0))
		ball(Vector3(sin(yaw) * 0.29, 0.035, cos(yaw) * 0.29), Vector3.ONE * 0.07, DARK, Vector3.ZERO, true)
	tube(Vector3(0, 0.26, 0), 0.03, 0.03, 0.34, STEEL, Vector3.ZERO, true, 8)
	box(Vector3(0, 0.46, 0), Vector3(0.48, 0.08, 0.46), TEAL)
	box(Vector3(0, 0.78, 0.23), Vector3(0.44, 0.52, 0.06), TEAL, Vector3(0.12, 0, 0))
	box(Vector3(0, 0.52, 0.24), Vector3(0.06, 0.2, 0.04), DARK)
	for side: int in [-1, 1]:
		box(Vector3(0.26 * side, 0.57, 0.02), Vector3(0.03, 0.2, 0.04), DARK)
		box(Vector3(0.26 * side, 0.68, 0.02), Vector3(0.05, 0.03, 0.27), DARK)
	rough(Vector3(0, 0.25, 0), Vector3(0.42, 0.5, 0.42))


func _plant() -> void:
	tube(Vector3(0, 0.24, 0), 0.24, 0.17, 0.48, WHITE)
	tube(Vector3(0, 0.475, 0), 0.21, 0.21, 0.02, SOIL)
	for i in 3:
		tube(Vector3(0.05 * (i - 1), 0.85, 0.03 * (i - 1)), 0.014, 0.02, 0.78, WALNUT, Vector3(0.08 * (i - 1), 0, -0.1 * (i - 1)), true, 6)
	_leaves(Vector3(0, 0.75, 0), 10, 0.5, LEAF)
	_leaves(Vector3(0, 1.1, 0), 12, 0.5, LEAF)
	_leaves(Vector3(0, 1.3, 0), 8, 0.4, LIME)
	rough(Vector3(0, 0.3, 0), Vector3(0.42, 0.6, 0.42))


## エリアの中の、しゃがんで隠れる高さの花壇
func _flowerbed() -> void:
	box(Vector3(0, 0.55, 0), Vector3(1.9, 1.1, 0.5), WHITE)
	box(Vector3(0, 0.05, 0), Vector3(1.94, 0.1, 0.54), TEAL)
	for z: float in [-0.235, 0.235]:
		box(Vector3(0, 1.13, z), Vector3(1.9, 0.1, 0.03), OAK)
	for x: float in [-0.935, 0.935]:
		box(Vector3(x, 1.13, 0), Vector3(0.03, 0.1, 0.5), OAK)
	box(Vector3(0, 1.12, 0), Vector3(1.84, 0.05, 0.44), SOIL)
	for i in 26:
		_flower(Vector3(-0.85 + (i % 13) * 0.142, 1.14, -0.11 if i < 13 else 0.11), _rng.randf_range(0.14, 0.26), PETALS[_rng.randi() % PETALS.size()])
	rough(Vector3(0, 0.59, 0), Vector3(1.9, 1.18, 0.5))


func _vase() -> void:
	tube(Vector3(0, 0.1, 0), 0.05, 0.07, 0.2, Color(0.35, 0.6, 0.75))
	for i in 5:
		_flower(Vector3(0.025 * cos(i * 1.3), 0.17, 0.025 * sin(i * 1.3)), 0.16 + 0.03 * (i % 3), PETALS[i % 3])


func _sofa() -> void:
	box(Vector3(0, 0.24, 0), Vector3(1.9, 0.28, 0.8), TEAL.darkened(0.15))
	for side: int in [-1, 1]:
		box(Vector3(0.43 * side, 0.43, 0.06), Vector3(0.84, 0.14, 0.64), TEAL.lightened(0.1))
		box(Vector3(0.43 * side, 0.68, -0.26), Vector3(0.84, 0.42, 0.16), TEAL.lightened(0.1), Vector3(-0.15, 0, 0))
		box(Vector3(0.9 * side, 0.42, 0), Vector3(0.14, 0.38, 0.8), TEAL.darkened(0.15))
		for z: float in [-0.32, 0.32]:
			tube(Vector3(0.84 * side, 0.05, z), 0.025, 0.02, 0.1, WALNUT, Vector3.ZERO, true, 6)
	box(Vector3(0, 0.55, -0.35), Vector3(1.9, 0.5, 0.1), TEAL.darkened(0.15))
	box(Vector3(-0.62, 0.62, -0.07), Vector3(0.34, 0.32, 0.1), Color(0.95, 0.78, 0.35), Vector3(-0.35, 0.2, 0.1))
	rough(Vector3(0, 0.25, 0), Vector3(1.9, 0.5, 0.8))
	rough(Vector3(0, 0.6, -0.3), Vector3(1.9, 0.5, 0.2))


func _coffee_table() -> void:
	box(Vector3(0, 0.4, 0), Vector3(1.1, 0.04, 0.6), WALNUT)
	box(Vector3(0, 0.16, 0), Vector3(1.0, 0.025, 0.5), WALNUT)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.25, 0.25]:
			box(Vector3(x, 0.2, z), Vector3(0.04, 0.4, 0.04), DARK)
	for i in 3:  # 雑誌
		box(Vector3(-0.28, 0.428 + i * 0.012, 0), Vector3(0.22, 0.01, 0.3), BOOKS[i], Vector3(0, 0.25 * i, 0))
	_mug(0.35, 0.12, 0.42, WHITE)
	rough(Vector3(0, 0.21, 0), Vector3(1.1, 0.42, 0.6))


func _meeting_table() -> void:
	box(Vector3(0, 0.72, 0), Vector3(3.0, 0.05, 1.15), WALNUT)
	for x: float in [-1.05, 1.05]:
		box(Vector3(x, 0.36, 0), Vector3(0.1, 0.7, 0.5), DARK)
		box(Vector3(x, 0.02, 0), Vector3(0.16, 0.04, 0.9), DARK)
	for i in 3:  # ノートパソコンと書類
		var x := -1.0 + i * 1.0
		var side := 1.0 if i % 2 == 0 else -1.0
		box(Vector3(x, 0.755, 0.3 * side), Vector3(0.33, 0.015, 0.23), STEEL)
		box(Vector3(x, 0.86, 0.17 * side), Vector3(0.33, 0.21, 0.01), DARK, Vector3(-0.25 * side, 0, 0))
		box(Vector3(x + 0.35, 0.749, -0.3 * side), Vector3(0.21, 0.006, 0.29), WHITE, Vector3(0, 0.2 * side, 0))
		_mug(x + 0.3, 0.36 * side, 0.745, [TEAL, WHITE, CLAY][i])
	tube(Vector3(0, 0.77, 0), 0.09, 0.1, 0.05, DARK)  # 会議用の電話
	rough(Vector3(0, 0.37, 0), Vector3(3.0, 0.745, 1.15))


func _whiteboard() -> void:
	box(Vector3(0, 1.3, 0), Vector3(1.8, 1.1, 0.03), WHITE.lightened(0.5))
	for y: float in [0.74, 1.86]:
		box(Vector3(0, y, 0), Vector3(1.86, 0.04, 0.05), STEEL)
	for side: int in [-1, 1]:
		box(Vector3(0.92 * side, 1.0, 0), Vector3(0.04, 1.8, 0.05), STEEL)
		box(Vector3(0.92 * side, 0.08, 0), Vector3(0.04, 0.04, 0.6), STEEL)
	box(Vector3(0, 0.72, 0.05), Vector3(0.9, 0.02, 0.08), STEEL)
	for face: int in [-1, 1]:  # 折れ線グラフと、書きこみ
		var z := 0.018 * face
		var last := Vector3(-0.75, 0.95, z)
		for i in 5:
			var next := Vector3(-0.6 + i * 0.17, 1.02 + 0.13 * i + _rng.randf_range(-0.08, 0.08), z)
			var d := next - last
			box((last + next) / 2, Vector3(d.length(), 0.015, 0.003), Color(0.85, 0.2, 0.2), Vector3(0, 0, atan2(d.y, d.x)))
			last = next
		for i in 5:
			box(Vector3(0.48, 1.66 - i * 0.13, z), Vector3(_rng.randf_range(0.3, 0.62), 0.022, 0.003), Color(0.15, 0.25, 0.6))
	for i in 3:
		box(Vector3(-0.2 + i * 0.16, 0.74, 0.05), Vector3(0.12, 0.018, 0.018), [Color.RED, Color.BLUE, DARK][i])
	rough(Vector3(0, 0.95, 0), Vector3(1.86, 1.9, 0.12))


func _bookshelf() -> void:
	box(Vector3(0, 1.0, -0.16), Vector3(1.4, 2.0, 0.03), WALNUT)
	for x: float in [-0.685, 0.685]:
		box(Vector3(x, 1.0, 0), Vector3(0.03, 2.0, 0.35), WALNUT)
	for row in 6:
		var y := 0.015 + row * 0.394
		box(Vector3(0, y, 0), Vector3(1.34, 0.03, 0.35), WALNUT)
		var x := -0.64
		while row < 5 and x < 0.58:
			if _rng.randf() < 0.13:  # 置き物のすき間
				x += 0.14
				continue
			var wide := _rng.randf_range(0.03, 0.065)
			var tall := _rng.randf_range(0.22, 0.32)
			box(Vector3(x + wide / 2, y + 0.015 + tall / 2, 0.02), Vector3(wide - 0.004, tall, 0.22), BOOKS[_rng.randi() % BOOKS.size()])
			x += wide
	tube(Vector3(0.45, 2.06, 0), 0.08, 0.06, 0.1, CLAY)
	_leaves(Vector3(0.45, 2.1, 0), 9, 0.22, LIME)
	rough(Vector3(0, 1.0, 0), Vector3(1.4, 2.0, 0.35))


func _vending() -> void:
	box(Vector3(0, 0.95, 0), Vector3(1.05, 1.9, 0.72), Color(0.82, 0.2, 0.22))
	box(Vector3(-0.08, 1.25, 0.362), Vector3(0.78, 1.05, 0.01), Color(0.95, 0.97, 1.0))
	for row in 3:
		for i in 6:
			tube(Vector3(-0.4 + i * 0.128, 0.9 + row * 0.33, 0.385), 0.035, 0.035, 0.17, BOOKS[(i + row * 2) % 6], Vector3.ZERO, true, 8)
		box(Vector3(-0.08, 0.79 + row * 0.33, 0.37), Vector3(0.78, 0.03, 0.03), DARK)
	box(Vector3(0.42, 1.2, 0.365), Vector3(0.12, 0.3, 0.012), DARK)
	box(Vector3(0.42, 1.28, 0.373), Vector3(0.08, 0.05, 0.005), Color(0.3, 1.0, 0.5))
	box(Vector3(0, 0.32, 0.365), Vector3(0.7, 0.2, 0.015), DARK)
	rough(Vector3(0, 0.95, 0), Vector3(1.05, 1.9, 0.74))


func _cooler() -> void:
	box(Vector3(0, 0.5, 0), Vector3(0.34, 1.0, 0.34), WHITE)
	tube(Vector3(0, 1.19, 0), 0.13, 0.13, 0.34, Color(0.45, 0.72, 0.92))
	tube(Vector3(0, 1.02, 0), 0.13, 0.06, 0.08, Color(0.45, 0.72, 0.92))
	box(Vector3(0, 0.75, 0.172), Vector3(0.24, 0.2, 0.01), DARK)
	for side: int in [-1, 1]:
		box(Vector3(0.05 * side, 0.8, 0.19), Vector3(0.03, 0.04, 0.04), Color.RED if side > 0 else Color(0.2, 0.45, 0.95))
	rough(Vector3(0, 0.65, 0), Vector3(0.34, 1.3, 0.34))


func _copier() -> void:
	box(Vector3(0, 0.45, 0), Vector3(0.75, 0.9, 0.62), WHITE)
	for i in 3:
		box(Vector3(0, 0.16 + i * 0.2, 0.313), Vector3(0.66, 0.17, 0.012), Color(0.78, 0.8, 0.83))
		box(Vector3(0, 0.2 + i * 0.2, 0.325), Vector3(0.2, 0.02, 0.015), DARK)
	box(Vector3(0, 0.95, -0.04), Vector3(0.75, 0.1, 0.54), DARK)
	box(Vector3(0.2, 0.95, 0.27), Vector3(0.28, 0.02, 0.12), Color(0.3, 0.65, 0.95), Vector3(0.4, 0, 0))
	box(Vector3(-0.48, 0.72, 0), Vector3(0.24, 0.02, 0.36), STEEL, Vector3(0, 0, -0.2))
	box(Vector3(-0.48, 0.74, 0), Vector3(0.2, 0.015, 0.29), WHITE.lightened(0.5), Vector3(0, 0, -0.2))
	rough(Vector3(0, 0.5, 0), Vector3(0.75, 1.0, 0.62))


func _bin() -> void:
	tube(Vector3(0, 0.17, 0), 0.15, 0.11, 0.34, STEEL)
	for i in 5:
		ball(Vector3(_rng.randf_range(-0.07, 0.07), 0.35, _rng.randf_range(-0.07, 0.07)), Vector3.ONE * 0.09, WHITE.lightened(0.4), Vector3(i, i, 0), true)


## 受付の机。係が座るのは +Z の側
func _reception() -> void:
	box(Vector3(0, 0.55, -0.25), Vector3(3.2, 1.1, 0.14), WALNUT)
	box(Vector3(0, 1.12, -0.25), Vector3(3.3, 0.05, 0.34), WHITE)
	box(Vector3(0, 0.74, 0.1), Vector3(3.2, 0.04, 0.62), OAK)
	for side: int in [-1, 1]:
		box(Vector3(1.57 * side, 0.37, 0.05), Vector3(0.06, 0.74, 0.6), WALNUT)
	for i in 9:
		box(Vector3(-1.44 + i * 0.36, 0.55, -0.325), Vector3(0.05, 1.0, 0.012), OAK)
	box(Vector3(-0.7, 1.0, 0.085), Vector3(0.54, 0.34, 0.028), DARK)
	box(Vector3(-0.7, 0.8, 0.06), Vector3(0.05, 0.12, 0.03), STEEL)
	_keyboard(-0.7, 0.28, 0.76)
	tube(Vector3(0.95, 1.21, -0.25), 0.045, 0.06, 0.14, Color(0.35, 0.6, 0.75))
	for i in 7:
		_flower(Vector3(0.95 + 0.025 * cos(i), 1.25, -0.25 + 0.025 * sin(i)), 0.16 + 0.03 * (i % 3), PETALS[i % 5])
	tube(Vector3(0.1, 1.16, -0.25), 0.03, 0.045, 0.035, Color(0.9, 0.75, 0.3))  # 呼び鈴
	rough(Vector3(0, 0.57, -0.25), Vector3(3.3, 1.14, 0.34))
	rough(Vector3(0, 0.38, 0.1), Vector3(3.2, 0.76, 0.62))


func _television() -> void:
	box(Vector3(0, 1.5, 0.02), Vector3(1.8, 1.05, 0.04), DARK)


func _server() -> void:
	box(Vector3(0, 1.0, 0), Vector3(0.7, 2.0, 0.8), DARK)
	for i in 11:
		box(Vector3(0, 0.2 + i * 0.16, 0.403), Vector3(0.6, 0.13, 0.01), Color(0.2, 0.22, 0.26))
		for k in 5:
			box(Vector3(-0.24 + k * 0.05, 0.2 + i * 0.16, 0.41), Vector3(0.02, 0.02, 0.006), [Color(0.2, 1, 0.5), Color(0.3, 0.75, 1), Color(1, 0.7, 0.2), Color(0.15, 0.3, 0.2)][_rng.randi() % 4])
	rough(Vector3(0, 1.0, 0), Vector3(0.7, 2.0, 0.8))


## 壁に付けるもの。原点は壁の面
func _clock() -> void:
	tube(Vector3(0, 0, 0.02), 0.2, 0.2, 0.04, DARK, Vector3(PI / 2, 0, 0), false, 24)
	tube(Vector3(0, 0, 0.025), 0.18, 0.18, 0.04, WHITE.lightened(0.5), Vector3(PI / 2, 0, 0), false, 24)
	box(Vector3(0.03, 0.05, 0.048), Vector3(0.015, 0.13, 0.004), DARK, Vector3(0, 0, -0.6), false)
	box(Vector3(-0.05, 0.03, 0.05), Vector3(0.01, 0.16, 0.004), DARK, Vector3(0, 0, 1.1), false)


func _painting() -> void:
	box(Vector3(0, 0, 0.015), Vector3(1.3, 0.85, 0.03), WALNUT, Vector3.ZERO, false)
	box(Vector3(0, 0, 0.032), Vector3(1.2, 0.75, 0.004), Color(0.7, 0.85, 0.93), Vector3.ZERO, false)
	box(Vector3(0, -0.24, 0.035), Vector3(1.2, 0.27, 0.004), Color(0.3, 0.55, 0.4), Vector3.ZERO, false)
	for i in 3:  # 山と太陽
		box(Vector3(-0.3 + i * 0.28, -0.1, 0.034 + i * 0.001), Vector3.ONE * Vector3(0.3, 0.3, 0.002), Color(0.35, 0.45, 0.6).lightened(0.12 * i), Vector3(0, 0, PI / 4), false)
	tube(Vector3(0.38, 0.2, 0.036), 0.08, 0.08, 0.004, Color(1, 0.8, 0.4), Vector3(PI / 2, 0, 0), false)


func _elevator() -> void:
	box(Vector3(0, 1.15, 0.02), Vector3(1.7, 2.3, 0.04), STEEL, Vector3.ZERO, false)
	for side: int in [-1, 1]:
		box(Vector3(0.36 * side, 1.08, 0.045), Vector3(0.7, 2.1, 0.02), Color(0.74, 0.76, 0.79), Vector3.ZERO, false)
	box(Vector3(0, 2.22, 0.045), Vector3(0.3, 0.1, 0.02), DARK, Vector3.ZERO, false)
	box(Vector3(0, 2.22, 0.056), Vector3(0.08, 0.05, 0.004), Color(1, 0.5, 0.2), Vector3.ZERO, false)
	box(Vector3(1.0, 1.1, 0.02), Vector3(0.12, 0.24, 0.02), STEEL, Vector3.ZERO, false)


## 天井の照明。原点は天井の面
func _lamp() -> void:
	box(Vector3(0, -0.02, 0), Vector3(1.3, 0.04, 0.34), STEEL, Vector3.ZERO, false)
	box(Vector3(0, -0.035, 0), Vector3(1.22, 0.03, 0.27), Color(1, 1, 0.96), Vector3.ZERO, false)


## 吹き抜けの真ん中の木
func _big_tree() -> void:
	tube(Vector3(0, 0.3, 0), 0.75, 0.62, 0.6, WHITE, Vector3.ZERO, true, 20)
	tube(Vector3(0, 0.6, 0), 0.68, 0.68, 0.03, SOIL, Vector3.ZERO, true, 20)
	tube(Vector3(0, 2.1, 0), 0.1, 0.16, 3.1, WALNUT, Vector3.ZERO, true, 10)
	for i in 5:
		var yaw := i * TAU / 5
		tube(Vector3(sin(yaw) * 0.35, 3.75, cos(yaw) * 0.35), 0.03, 0.06, 1.0, WALNUT, Vector3(0.75 * cos(yaw), 0, -0.75 * sin(yaw)), true, 6)
		for k in 3:
			ball(Vector3(sin(yaw + k * 0.4) * (0.5 + k * 0.22), 4.1 + k * 0.28, cos(yaw + k * 0.4) * (0.5 + k * 0.22)), Vector3(0.9, 0.6, 0.9), LEAF.lightened(0.08 * k))
	ball(Vector3(0, 4.9, 0), Vector3(1.3, 0.8, 1.3), LIME.darkened(0.1))
	for i in 12:
		_flower(Vector3(sin(i * TAU / 12) * 0.5, 0.6, cos(i * TAU / 12) * 0.5), 0.16, PETALS[i % 5])
	for i in 4:  # 人がぶつかるのは、丸に近い八角形
		_rough.append([Vector3(0, 0.3, 0), Vector3(1.5, 0.6, 0.62)] if i == 0 else [Vector3(0, 0.3, 0), Vector3(0.62, 0.6, 1.5)] if i == 1 \
				else [Vector3(0, 0.3, 0), Vector3(1.1, 0.6, 1.1)] if i == 2 else [Vector3(0, 2.0, 0), Vector3(0.28, 3.4, 0.28)])


func _tree() -> void:
	tube(Vector3(0, 1.1, 0), 0.09, 0.14, 2.2, WALNUT, Vector3.ZERO, true, 8)
	for i in 9:
		var yaw := i * 2.4
		ball(Vector3(sin(yaw) * 0.55, 2.5 + 0.17 * i, cos(yaw) * 0.55) * Vector3(1, 1, 1), Vector3(1.3, 0.9, 1.3) * (1.0 - i * 0.05), LEAF.lightened(0.03 * i))
	rough(Vector3(0, 1.1, 0), Vector3(0.26, 2.2, 0.26))


func _bench() -> void:
	for i in 4:
		box(Vector3(0, 0.45, -0.17 + i * 0.12), Vector3(1.8, 0.035, 0.1), OAK)
	for i in 2:
		box(Vector3(0, 0.66 + i * 0.16, -0.25 - i * 0.03), Vector3(1.8, 0.12, 0.03), OAK, Vector3(-0.18, 0, 0))
	for side: int in [-1, 1]:
		box(Vector3(0.75 * side, 0.22, 0), Vector3(0.05, 0.44, 0.4), DARK)
		box(Vector3(0.75 * side, 0.65, -0.27), Vector3(0.05, 0.45, 0.04), DARK, Vector3(-0.18, 0, 0))
	rough(Vector3(0, 0.24, 0), Vector3(1.8, 0.48, 0.5))


func _streetlight() -> void:
	tube(Vector3(0, 1.7, 0), 0.04, 0.06, 3.4, DARK, Vector3.ZERO, true, 8)
	tube(Vector3(0, 0.1, 0), 0.1, 0.13, 0.2, DARK, Vector3.ZERO, true, 10)
	ball(Vector3(0, 3.5, 0), Vector3.ONE * 0.34, Color(1, 0.97, 0.85), Vector3.ZERO, true)
	rough(Vector3(0, 1.7, 0), Vector3(0.16, 3.4, 0.16))

extends Node3D
## マップの土台。箱、明かり、的の置き方と、色の約束を全マップで共通にする。

const Target := preload("res://scripts/map/target.gd")
const Door := preload("res://scripts/map/door.gd")
const ControlZone := preload("res://scripts/match/control_zone.gd")

const HARD := Color(0.55, 0.57, 0.6)
const LOW := Color(0.35, 0.5, 0.42)
const FLOOR := Color(0.3, 0.31, 0.33)
const STEP := Color(0.62, 0.52, 0.3)
const WOOD := Color(0.5, 0.27, 0.13)  # 撃ち抜ける壁
const METAL := Color(0.36, 0.44, 0.55)   # コンテナ。撃ち抜けない
const DECK_COLOR := Color(0.44, 0.45, 0.47)
const DOOR := Color(0.72, 0.44, 0.2)     # 開け閉めできる木のドア。撃ち抜ける
const RISER := Color(0.75, 0.62, 0.25)   # スイッチでせり上がる壁
const HELICOPTER := preload("res://models/helicopter.scn")  # 長さ11m、高さ4m
const TANK := preload("res://models/tank.scn")              # 長さ6.4m、高さ2.6m
const BIKE := preload("res://models/bike.scn")              # 長さ1.8m、高さ1.3m
const PLANK := 0.05  # 新しいマップの板の厚さ(m)。薄いほど弾の威力が残る
const USE_REACH := 2.0
const LOW_HEIGHT := 1.25
const STEP_HEIGHT := 0.4  # ジャンプ(0.5m)だけで登れる

static var _planks: ImageTexture  # 板の模様。撃ち抜ける壁だけに付ける

var title := ""
var size := Vector2(40, 28)          # 床の広さ
var target_body := Target.Body.DUMMY  # 練習の的の見た目と当たり判定
var spawns: Array[Transform3D] = []  # 陣地の中心。0=西 1=東
var spread: Array[float] = [0.0, 1.3, -1.3, 2.6, -2.6]  # チームの何人目が、中心から右へ何mの所に立つか
var _floors: Array[StandardMaterial3D] = []  # 西、東の陣地の床
var zone: ControlZone                # なければ null
var doors: Array[Door] = []
var uses: Array[Dictionary] = []     # 触れるもの: {at: 位置の一覧, doors: 動かすドア, name: 名前}


## side の陣地で、チームの index 人目が立つ所
func spawn_spot(side: int, index := 0) -> Transform3D:
	var at := spawns[side]
	at.origin += at.basis.x * spread[index % spread.size()]
	return at


## 1人で練習するときだけ置く的
func add_practice_targets() -> void:
	pass


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 35, 0)
	sun.light_energy = 0.9
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.68, 0.75)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.55
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


func _box(at: Vector3, size: Vector3, color: Color, solid := true, density := 0.0) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	if density > 0.0:
		_plank_look(material)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = at
	add_child(visual)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		var body := StaticBody3D.new()
		body.position = at
		if density > 0.0:
			body.set_meta("density", density)
			body.set_meta("size", size)
		body.add_child(collider)
		add_child(body)


## 撃ち抜ける壁の見た目。縦の板を並べた模様で、撃ち抜けない壁と一目で区別できるようにする
static func _plank_look(material: StandardMaterial3D) -> void:
	if _planks == null:
		var image := Image.create_empty(64, 64, true, Image.FORMAT_RGB8)
		for x in 64:
			for y in 64:
				var board := x / 16
				var shade: float = [1.0, 0.86, 1.1, 0.93][board] + 0.05 * sin(y * 0.35 + board * 2.0 + sin(x * 1.3) * 1.5)
				if x % 16 == 0:
					shade = 0.45
				image.set_pixel(x, y, Color.WHITE * clampf(shade / 1.15, 0.0, 1.0))
		image.generate_mipmaps()
		_planks = ImageTexture.create_from_image(image)
	material.albedo_color = material.albedo_color.lightened(0.18)
	material.albedo_texture = _planks
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE * 1.2


## 薄い板の壁。撃ち抜ける
func _plank(x0: float, x1: float, z0: float, z1: float, height: float, base := 0.0) -> void:
	_pair(x0, x1, z0, z1, height, WOOD, 1.0, base)


## 窓のある板の壁。sill から top までが開いている
func _plank_window(x0: float, x1: float, z0: float, z1: float, sill: float, top: float, height: float, base := 0.0) -> void:
	if sill > 0.0:
		_plank(x0, x1, z0, z1, sill, base)
	_plank(x0, x1, z0, z1, height - top, base + top)


## x0..x1, z0..z1 の範囲に、base から上へ height の箱を置き、180度回した反対側にも同じものを置く
func _pair(x0: float, x1: float, z0: float, z1: float, height: float, color: Color,
		density := 0.0, base := 0.0) -> void:
	var at := Vector3((x0 + x1) / 2, base + height / 2, (z0 + z1) / 2)
	var size := Vector3(x1 - x0, height, z1 - z0)
	_box(at, size, color, true, density)
	_box(at * Vector3(-1, 1, -1), size, color, true, density)


## 物の当たり判定の層。壁や床は 1 だけ。乗り物は、人がぶつかる大まかな形と、弾が当たる見た目どおりの形を分ける
const ROUGH := 4
const EXACT := 8
static var _exact := {}  # 乗り物 -> 見た目どおりの形。作るのは1回だけ


## 乗り物を1つ作る。弾、グレネード、爆風、殴りは、見えている面だけに当たる
static func make_vehicle(scene: PackedScene) -> Node3D:
	var out: Node3D = scene.instantiate()
	out.get_node("solid").collision_layer = ROUGH
	if not _exact.has(scene):
		var faces := PackedVector3Array()
		for each: MeshInstance3D in out.find_children("*", "MeshInstance3D", true, false):
			faces.append_array(each.transform * each.mesh.get_faces())
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		shape.backface_collision = true
		_exact[scene] = shape
	var collider := CollisionShape3D.new()
	collider.shape = _exact[scene]
	var body := StaticBody3D.new()
	body.name = "exact"
	body.collision_layer = EXACT
	body.add_child(collider)
	out.add_child(body)
	return out


## 乗り物。撃ち抜けない。turn(度)=0 で前が -Z。反対側にも、180度回した同じものを置く
func _vehicle(scene: PackedScene, at: Vector3, turn: float) -> void:
	for side: int in [0, 1]:
		var each := make_vehicle(scene)
		each.position = at if side == 0 else at * Vector3(-1, 1, -1)
		each.rotation.y = deg_to_rad(turn) + PI * side
		add_child(each)


## 床、外周の壁、開始位置、自陣の色
func _shell(area: Vector2, wall: float, spawn_x: float, own_depth: float) -> void:
	size = area
	var half := size / 2.0
	_box(Vector3(0, -0.25, 0), Vector3(size.x, 0.5, size.y), FLOOR)
	for side: int in [-1, 1]:
		_box(Vector3((half.x + 0.25) * side, wall / 2, 0), Vector3(0.5, wall, size.y + 1), HARD)
		_box(Vector3(0, wall / 2, (half.y + 0.25) * side), Vector3(size.x, wall, 0.5), HARD)
	spawns = [Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-spawn_x, 0.01, 0)),
			Transform3D(Basis(Vector3.UP, PI / 2), Vector3(spawn_x, 0.01, 0))]
	_own_floors(half.x - own_depth / 2, own_depth, size.y)


## 両陣地の床。色は paint_sides で決める
func _own_floors(x: float, width: float, depth: float) -> void:
	for side: int in [-1, 1]:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(width, 0.006, depth)
		mesh.material = StandardMaterial3D.new()
		mesh.material.roughness = 1.0
		var floor_mark := MeshInstance3D.new()
		floor_mark.mesh = mesh
		floor_mark.position = Vector3(x * side, 0.003, 0)
		add_child(floor_mark)
		_floors.append(mesh.material)
	paint_sides(0)


## 自分たちの陣地を青、敵の陣地を赤にする。陣地はラウンドごとに入れ替わる
func paint_sides(mine: int) -> void:
	for i in _floors.size():
		_floors[i].albedo_color = Color(0.22, 0.32, 0.47) if i == mine else Color(0.46, 0.26, 0.25)


## 制圧エリア。sites を複数にすると同時に開き、rotate を秒数にすると順番に移る
func _zone(half: float, sites: Array[Vector3] = [Vector3.ZERO], names: Array[String] = ["中央"], rotate := 0.0) -> void:
	zone = ControlZone.new()
	zone.half_size = half
	zone.sites = sites
	zone.names = names
	zone.rotate_every = rotate
	add_child(zone)


## 窓のある壁。sill から top までが開いている。base は床の高さ
func _window(x0: float, x1: float, z0: float, z1: float, sill: float, top: float, height: float,
		color := HARD, base := 0.0) -> void:
	if sill > 0.0:
		_pair(x0, x1, z0, z1, sill, color, 0.0, base)
	_pair(x0, x1, z0, z1, height - top, color, 0.0, base + top)


## up の向き(x, z)へ上る坂。反対側にも、180度回した同じものを置く
func _ramp(x0: float, x1: float, z0: float, z1: float, height: float, up: Vector2, base := 0.0) -> void:
	for side: int in [1, -1]:
		var size := Vector3(x1 - x0, height, z1 - z0)
		var at := Vector3((x0 + x1) / 2 * side, base + height / 2, (z0 + z1) / 2 * side)
		var way := up * side
		var points := PackedVector3Array()
		var faces := PackedVector3Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var spot := Vector3(corner.x * size.x / 2, -height / 2, corner.y * size.z / 2)
			points.append(spot)
			if corner.dot(way) > 0.0:
				points.append(spot + Vector3.UP * height)
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		# 見た目は、当たり判定と同じ形の三角形から作る
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in points.size():
			for k in points.size():
				for m in points.size():
					if i == k or k == m or m == i or i > k or i > m:
						continue
					var normal := (points[m] - points[i]).cross(points[k] - points[i])
					if normal.length() < 0.0001:
						continue
					normal = normal.normalized()
					var outside := true
					for p in points:
						if (p - points[i]).dot(normal) > 0.0001:
							outside = false
							break
					if outside:
						for p: Vector3 in [points[i], points[k], points[m]]:
							tool.set_normal(normal)
							tool.add_vertex(p)
		var material := StandardMaterial3D.new()
		material.albedo_color = STEP
		material.roughness = 1.0
		var visual := MeshInstance3D.new()
		visual.mesh = tool.commit()
		visual.material_override = material
		visual.position = at
		add_child(visual)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		var body := StaticBody3D.new()
		body.position = at
		body.add_child(collider)
		add_child(body)


# ---- 動くもの ----

func _make_door(at: Vector3, size: Vector3, slide: Vector3, color: Color, density: float, open: bool) -> int:
	var door := Door.new()
	door.size = size
	door.closed_at = at
	door.slide = slide
	door.starts_open = open
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	if density > 0.0:
		_plank_look(material)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	door.add_child(visual)
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	door.add_child(collider)
	if density > 0.0:
		door.set_meta("density", density)
		door.set_meta("size", size)
	add_child(door)
	doors.append(door)
	return doors.size() - 1


## 引き戸。x0..x1, z0..z1 をふさぎ、slide(x, z)だけ滑って開く。反対側にも置く
func _door(x0: float, x1: float, z0: float, z1: float, height: float, slide: Vector2) -> void:
	for side: int in [1, -1]:
		var at := Vector3((x0 + x1) / 2 * side, height / 2, (z0 + z1) / 2 * side)
		var index := _make_door(at, Vector3(x1 - x0, height, z1 - z0), Vector3(slide.x, 0, slide.y) * side, DOOR, 1.0, false)
		uses.append({"at": [Vector3(at.x, 1.2, at.z)], "doors": [index], "name": "ドア"})


## 床からせり上がる壁と、それを動かすスイッチ。壁もスイッチも両側に置き、1つのスイッチで両方が動く
func _risers(x0: float, x1: float, z0: float, z1: float, height: float, switch_at: Vector3) -> void:
	var group := []
	var spots := []
	for side: int in [1, -1]:
		var at := Vector3((x0 + x1) / 2 * side, height / 2, (z0 + z1) / 2 * side)
		group.append(_make_door(at, Vector3(x1 - x0, height, z1 - z0), Vector3.DOWN * (height + 0.02), RISER, 0.0, true))
		var spot := switch_at * Vector3(side, 1, side)
		spots.append(spot)
		_box(spot, Vector3(0.3, 0.4, 0.3), RISER, false)
		_box(spot + Vector3.UP * 0.24, Vector3(0.12, 0.08, 0.12), Color(0.9, 0.2, 0.15), false)
	uses.append({"at": spots, "doors": group, "name": "壁"})


## 目の前にある、触れるものの番号。なければ -1
func find_use(eye: Vector3, look: Vector3) -> int:
	var best := -1
	var near := USE_REACH
	for i in uses.size():
		for at: Vector3 in uses[i].at:
			var to := (at - eye) * Vector3(1, 0, 1)
			var flat := (look * Vector3(1, 0, 1)).normalized()
			if absf(at.y - eye.y) < 1.5 and to.length() < near and (to.length() < 0.6 or to.normalized().dot(flat) > 0.4):
				near = to.length()
				best = i
	return best


func use_name(i: int) -> String:
	var open: bool = doors[uses[i].doors[0]].is_open
	if uses[i].name == "壁":
		return "壁を上げる" if open else "壁を下げる"
	return "ドアを閉める" if open else "ドアを開ける"


## 動かした後の状態。人を挟むなら、いまのまま
func want_use(i: int, people: Array) -> bool:
	var open: bool = doors[uses[i].doors[0]].is_open
	if open:
		for index: int in uses[i].doors:
			if doors[index].occupied(people):
				return true
	return not open


func set_use(i: int, open: bool) -> void:
	for index: int in uses[i].doors:
		doors[index].move_to(open)


func reset_doors() -> void:
	for door in doors:
		door.reset()


func _sign(text: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.pixel_size = 0.004
	label.outline_size = 12
	label.position = at
	add_child(label)


## turn=PI で +Z(初期位置の側)を向く
func _dummy_at(at: Vector3, eye: float, lean: float, turn := PI) -> Target:
	var dummy := Target.new()
	dummy.position = at
	dummy.body = target_body
	dummy.rotation.y = turn
	dummy.pose.eye_height = eye
	dummy.pose.crouch = 1.0 if eye < 1.2 else 0.0
	dummy.pose.lean = lean
	add_child(dummy)
	return dummy

extends Node3D
## マップの土台。箱、明かり、的の置き方と、色の約束を全マップで共通にする。

const Target := preload("res://scripts/map/target.gd")
const Door := preload("res://scripts/map/door.gd")
const Hatch := preload("res://scripts/map/hatch.gd")
const Breakable := preload("res://scripts/map/breakable.gd")
const Props := preload("res://scripts/map/props.gd")
const ControlZone := preload("res://scripts/match/control_zone.gd")

const HARD := Color(0.55, 0.57, 0.6)
const METAL_TRIM := Color(0.24, 0.27, 0.31)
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
var flags: Array[Vector3] = []       # コンクエストの地点の中心。A、B の順。なければコンクエストには使えない
var flag_half := 3.5                 # その中心から端まで(m)
## 途中で復活するモードの、復活できる場所。-basis.z が向き。180度回すと同じ並びに重なること。空なら陣地から復活する
var respawns: Array[Transform3D] = []
var doors: Array[Door] = []
var breakables: Array[Breakable] = []  # 窓ガラスとパソコンの画面。番号で相手に伝える
## 触れるもの: {at: 位置の一覧, doors: 動かすドア, name: 名前}。省いてよいもの:
##   texts: [閉じているときの案内, 開いているときの案内]  shoot: true なら撃っても開く  hold: 開いてから自動で閉じるまでの秒数
var uses: Array[Dictionary] = []
var time := 0.0                      # ラウンドが動き出してからの秒数。全員でほぼ同じなので、時刻で動く仕掛けに使う
var crowd := Callable()              # 呼ぶと、いま立っている全員とドローンの位置。人に反応する仕掛けに使う。main.gd が入れる
var _held := {}                      # uses の番号 -> 開いてからの秒数


## side の陣地で、チームの index 人目が立つ所
func spawn_spot(side: int, index := 0) -> Transform3D:
	var at := spawns[side]
	at.origin += at.basis.x * spread[index % spread.size()]
	return at


## 復活できる場所を足す。turn(度)=0 で -Z を向く。反対側にも置く
func _respawn(x: float, z: float, turn: float, y := 0.0) -> void:
	for side: int in [1, -1]:
		respawns.append(Transform3D(Basis(Vector3.UP, deg_to_rad(turn) + (0.0 if side == 1 else PI)), Vector3(x * side, y + 0.01, z * side)))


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
const BARREL := 1.82  # 虎丸の砲身の下端。身長 1.8 より高い
const TANK_SIGN: Array[AABB] = [  # 虎丸の「巡回中」の札と、それをつるす2つの輪
	AABB(Vector3(-0.03, 1.38, -3.27), Vector3(0.06, 0.41, 0.9)),
	AABB(Vector3(-0.2, 1.68, -3.17), Vector3(0.4, 0.5, 0.04)),
	AABB(Vector3(-0.2, 1.68, -2.5), Vector3(0.4, 0.5, 0.05))]
static var _exact := {}  # 乗り物 -> 見た目どおりの形。作るのは1回だけ


## 乗り物を1つ作る。弾、グレネード、爆風、殴りは、見えている面だけに当たる。
## 人には、角の立たない箱の集まりとしてぶつかる。とがった所に引っかからず、上にも立てる
static func make_vehicle(scene: PackedScene) -> Node3D:
	var out: Node3D = scene.instantiate()
	_box_up(out.get_node("solid"), scene)
	if not _exact.has(scene):
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(vehicle_faces(scene, out))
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


## 弾が当たる面。虎丸の砲身に下がった「巡回中」の札と、つるす輪は、飾りなので外す
static func vehicle_faces(scene: PackedScene, from: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for each: MeshInstance3D in from.find_children("*", "MeshInstance3D", true, false):
		var faces: PackedVector3Array = each.transform * each.mesh.get_faces()
		if scene != TANK:
			out.append_array(faces)
			continue
		for i in range(0, faces.size(), 3):
			if not TANK_SIGN.any(func(box: AABB) -> bool: return box.has_point(faces[i]) and box.has_point(faces[i + 1]) and box.has_point(faces[i + 2])):
				out.append_array(faces.slice(i, i + 3))
	return out


## 人がぶつかる形を、箱に置き換える。バイクは全体で1つ。虎丸は、砲身の下を立ったまま通れる
static func _box_up(body: StaticBody3D, scene: PackedScene) -> void:
	body.collision_layer = ROUGH
	var boxes: Array[AABB] = []
	for each: CollisionShape3D in body.get_children():
		var points: PackedVector3Array = each.shape.points
		var box := AABB(points[0], Vector3.ZERO)
		for point in points:
			box = box.expand(point)
		body.remove_child(each)
		each.free()
		if scene == BIKE and not boxes.is_empty():
			boxes[0] = boxes[0].merge(box)
			continue
		if scene == TANK and box.end.z < -1.4 and box.position.y > 1.4:
			if box.end.y < BARREL:  # 札
				continue
			box = AABB(Vector3(box.position.x, BARREL, box.position.z), Vector3(box.size.x, box.end.y - BARREL, box.size.z))
		boxes.append(box)
	for box in boxes:
		var shape := BoxShape3D.new()
		shape.size = box.size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = box.get_center()
		body.add_child(collider)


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


## up の向き(x, z)へ上る坂。反対側にも、180度回した同じものを置く。thick を入れると、その厚さの板になり、下が空く
func _ramp(x0: float, x1: float, z0: float, z1: float, height: float, up: Vector2, base := 0.0, thick := 0.0, color := STEP) -> void:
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
				if thick > 0.0:
					points[-2] = spot + Vector3.UP * (height - thick)
			elif thick > 0.0:
				points.append(spot + Vector3(way.x * size.x, 0, way.y * size.z) * thick / height)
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
		material.albedo_color = color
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
	if uses[i].has("texts"):
		return uses[i].texts[int(open)]
	if uses[i].name == "壁":
		return "壁を上げる" if open else "壁を下げる"
	if uses[i].name == "落とし戸":
		return "落とし戸を閉じる" if open else "落とし戸を開ける"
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


## hold の秒数が過ぎて、元に戻す時の来た仕掛けの番号。ホスト(1人のときは自分)だけが呼ぶ
func expired(delta: float) -> Array:
	var out := []
	for i in uses.size():
		if uses[i].has("hold"):
			_held[i] = _held.get(i, 0.0) + delta if doors[uses[i].doors[0]].is_open else 0.0
			if _held[i] >= uses[i].hold:
				out.append(i)
	return out


## ラウンドの初めの状態に戻す。割れた窓も元に戻る
func reset_doors() -> void:
	time = 0.0
	_held.clear()
	for door in doors:
		door.reset()
	for each in breakables:
		each.reset()


# ---- 割れるもの。割った側が番号を送り、全員の画面で割れる(main.gd の smash) ----

func _breakable(at: Vector3, size: Vector3, screen := false) -> Breakable:
	var each := Breakable.new()
	each.position = at
	each.size = size
	each.screen = screen
	each.set_meta("breakable", breakables.size())
	breakables.append(each)
	return each


## 窓ガラス。x0..x1, z0..z1, y0..y1。反対側にも置く。大きい窓は、割れる範囲を分けるために何枚かに区切る
func _glass(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float) -> void:
	var along_x := x1 - x0 > z1 - z0
	var long := maxf(x1 - x0, z1 - z0)
	var count := maxi(1, roundi(long / 1.7))
	var step := long / count
	for i in count:
		var mid := step * (i + 0.5)
		var at := Vector3(x0 + mid if along_x else (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2 if along_x else z0 + mid)
		var size := Vector3(step if along_x else 0.03, y1 - y0, 0.03 if along_x else step)
		for side: int in [1, -1]:
			add_child(_breakable(at * Vector3(side, 1, side), size))
		if i > 0:  # 区切りの桟
			var post := Vector3(x0 + step * i if along_x else at.x, at.y, at.z if along_x else z0 + step * i)
			_box(post, Vector3(0.05, y1 - y0, 0.05), METAL_TRIM)
			_box(post * Vector3(-1, 1, -1), Vector3(0.05, y1 - y0, 0.05), METAL_TRIM)


## from から to までの間にある、まだ割れていないガラスの番号
func glass_between(from: Vector3, to: Vector3) -> Array:
	var out := []
	var skip: Array[RID] = []
	var space := get_world_3d().direct_space_state
	while out.size() < 12:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Breakable.GLASS, skip))
		if hit.is_empty():
			break
		skip.append(hit.rid)
		if not hit.collider.broken:
			out.append(hit.collider.get_meta("breakable"))
	return out


## 爆風で割れるものの番号。壁の向こうは割れない
func glass_near(at: Vector3, reach: float) -> Array:
	var out := []
	var space := get_world_3d().direct_space_state
	var from := at + Vector3.UP * 0.08
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(at, from + Vector3.UP * 0.02, 1)).is_empty():
		from = at  # 天井のすぐ下。上げると天井の中に入り、上の階まで届いてしまう
	for i in breakables.size():
		var each := breakables[i]
		if each.broken or each.global_position.distance_to(at) > reach:
			continue
		var to := each.global_position + (at - each.global_position).normalized() * 0.1
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty():
			out.append(i)
	return out


## 落とし戸。2階の床 y に、x, z を中心に開ける。反対側にも置く。穴は呼ぶ側で空けておく
func _hatch(x: float, z: float, y: float, wide := 1.6) -> void:
	for side: int in [1, -1]:
		var each := Hatch.new()
		each.size = Vector3(wide, 0.07, wide)
		each.closed_at = Vector3(x * side, y - 0.035, z * side)
		each.use = uses.size()
		each.look = StandardMaterial3D.new()
		each.look.albedo_color = WOOD
		each.look.roughness = 1.0
		_plank_look(each.look)
		add_child(each)
		doors.append(each)
		uses.append({"at": [Vector3(x * side, y + 1.3, z * side), Vector3(x * side, y - 1.3, z * side)], "doors": [doors.size() - 1], "name": "落とし戸", "shoot": true})
		for edge: Array in [[0.0, 1.0], [0.0, -1.0], [1.0, 0.0], [-1.0, 0.0]]:  # 黄色い縁。床と天井の両方に出す
			for level: float in [y + 0.003, y - 0.253]:
				var far := wide / 2 + 0.05
				_box(each.closed_at * Vector3(1, 0, 1) + Vector3(edge[0] * far, level, edge[1] * far),
						Vector3(0.1 if edge[0] != 0.0 else wide + 0.2, 0.006, 0.1 if edge[1] != 0.0 else wide + 0.2), RISER, false)


## 小物。turn(度)=0 で正面が +Z。反対側にも、180度回した同じものを置く
func _prop(kind: String, x: float, z: float, turn := 0.0, y := 0.0) -> void:
	for side: int in [1, -1]:
		var each := Props.make(kind)
		each.position = Vector3(x * side, y, z * side)
		each.rotation.y = deg_to_rad(turn) + (0.0 if side == 1 else PI)
		add_child(each)
		for panel: Array in Props.screens(kind):
			var glass := _breakable(panel[0], panel[1], true)
			glass.picture = Props.picture(panel[2])
			each.add_child(glass)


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

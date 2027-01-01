extends "res://scripts/map/arena_office.gd"
## 軌道エレベーター。44m x 30m。空へ伸びるケーブルの根元にある、近未来の駅。道は3本。
##   左=研究棟(2階建て) / 中央=塔の広場 / 右=貨物デッキ(長い通り)。研究棟の2階と貨物デッキは、渡り廊下でつながる。
## 仕掛けは3つ。どれも「見える、見えない」を変えるだけで、人を動かしたり傷つけたりしない:
##   近づくと開く自動ドア / 操作盤で透明になる調光ガラス / 決まった間隔で消えるホログラムの壁。

const Parts := preload("res://scripts/map/orbit_props.gd")
const AutoDoor := preload("res://scripts/map/orbit_door.gd")
const Tint := preload("res://scripts/map/orbit_tint.gd")
const Holo := preload("res://scripts/map/orbit_holo.gd")

const OUT := 3.4         # 外の塀と、広場の壁の高さ
const LAB := Color(0.66, 0.7, 0.74)
const PLAZA := Color(0.58, 0.62, 0.67)
const CARGO := Color(0.55, 0.56, 0.62)
const CLEAR_TIME := 12.0  # 透明にしてから、くもりに戻るまで(秒)

var _trim := Parts.new()
var _tints: Array = [Tint.new(), Tint.new()]  # 西の研究棟、東の研究棟
var _climber: Node3D
var _boards: Array[Label3D] = []
var _shown := -1


func _ready() -> void:
	title = "軌道エレベーター"
	_shell(Vector2(44, 30), OUT, 20.0, 4.8)
	_walls()
	_upper()
	_glass_switches()
	_holos()
	_furnish()
	_floor_lines()
	_signs()
	_zone(3.7)
	_long_match()
	var trims: Mesh = _trim._finish()[0]
	for side: int in [0, 1]:
		var each := MeshInstance3D.new()
		each.mesh = trims
		each.rotation.y = PI * side
		add_child(each)
	_light()


func _prop(kind: String, x: float, z: float, turn := 0.0, y := 0.0) -> void:
	super(Parts.named(kind), x, z, turn, y)


## arena_office.gd の種類に、t=調光ガラスの窓 m=自動ドア を足す
func _run(along_x: bool, at: float, base: float, height: float, color: Color, parts: Array) -> void:
	for p: Array in parts:
		var x0: float = p[0] if along_x else at - T / 2
		var x1: float = p[1] if along_x else at + T / 2
		var z0: float = at - T / 2 if along_x else p[0]
		var z1: float = at + T / 2 if along_x else p[1]
		var first := breakables.size()
		var kind: String = {"t": "g", "m": "d"}.get(p[2], p[2])
		super(along_x, at, base, height, color, [[p[0], p[1], kind]])
		if p[2] == "t":
			for i in range(first, breakables.size()):
				_tints[(i - first) % 2].panes.append(breakables[i])
		elif p[2] == "m":
			_auto_door(along_x, at, p[0], p[1], base)
		if p[2] == "o":
			continue
		if kind != "d":
			_band(x0, x1, z0, z1, base, 0.16, Parts.PLATE)
		_band(x0, x1, z0, z1, base + height - 0.12, 0.12, Parts.PLATE)
		if kind == "d":
			var wide: float = p[1] - p[0] - 0.2
			_trim.glow(Vector3((x0 + x1) / 2, base + 2.4, (z0 + z1) / 2), Vector3(wide, 0.06, T + 0.04) if along_x else Vector3(T + 0.04, 0.06, wide), Parts.ICE if p[2] == "m" else Parts.BULB)
		elif kind == "w" and p[1] - p[0] > 1.5:  # 壁の継ぎ目。のっぺりさせない
			for i in range(1, int((p[1] - p[0]) / 1.5)):
				var along: float = p[0] + i * (p[1] - p[0]) / int((p[1] - p[0]) / 1.5)
				_trim.box(Vector3(along, base + height / 2, at) if along_x else Vector3(at, base + height / 2, along), Vector3(0.03, height - 0.3, T + 0.012) if along_x else Vector3(T + 0.012, height - 0.3, 0.03), color.darkened(0.25), Vector3.ZERO, false)


func _band(x0: float, x1: float, z0: float, z1: float, y: float, tall: float, color: Color) -> void:
	_trim.box(Vector3((x0 + x1) / 2, y + tall / 2, (z0 + z1) / 2), Vector3(x1 - x0 + 0.02, tall, z1 - z0 + 0.03), color, Vector3.ZERO, false)


func _auto_door(along_x: bool, at: float, from: float, to: float, base: float) -> void:
	var half := (to - from) / 2
	for side: int in [1, -1]:
		for leaf: int in [-1, 1]:
			var way := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
			var middle := (way * (from + half) + (Vector3(0, 0, at) if along_x else Vector3(at, 0, 0))) * side + Vector3.UP * base
			var door := AutoDoor.new()
			door.map = self
			door.middle = middle
			door.size = Vector3(half, 2.28, 0.1) if along_x else Vector3(0.1, 2.28, half)
			door.closed_at = middle + way * half / 2 * leaf + Vector3.UP * 1.15
			door.slide = way * (half - 0.06) * leaf
			door.chimes = leaf == 1
			add_child(door)
			doors.append(door)


# ---- 西の陣地から見て左(北)が研究棟、その奥(北東)が貨物デッキ ----

func _walls() -> void:
	# 陣地との境。出口は4つ
	_run(false, -17, 0, UP, LAB, [[-15, -13, "w"], [-13, -11.4, "m"], [-11.4, -6.125, "w"]])
	_run(false, -17, UP, TOP - UP, LAB, [[-15, -6.125, "w"]])
	_run(false, -17, 0, OUT, PLAZA, [[-6.125, -5.6, "w"], [-5.6, -4.0, "d"], [-4.0, 2.0, "w"], [2.0, 3.6, "d"], [3.6, 9.0, "w"], [9.0, 12.0, "d"], [12.0, 15, "w"]])
	# 広場との境
	_run(true, -6, 0, UP, LAB, [[-16.875, -14.6, "w"], [-14.6, -13.0, "d"], [-13.0, -11.6, "w"], [-11.6, -8.4, "t"], [-8.4, -5.2, "w"], [-5.2, -3.6, "m"], [-3.6, -2.4, "w"], [-2.4, 0.8, "t"], [0.8, 3.125, "w"]])
	_run(true, -6, UP, TOP - UP, LAB, [[-16.875, -14.8, "w"], [-14.8, -11.2, "t"], [-11.2, -8.2, "w"], [-8.2, -4.6, "t"], [-4.6, -1.8, "w"], [-1.8, 1.8, "t"], [1.8, 3.125, "w"]])
	_run(true, -6, 0, OUT, CARGO, [[3.125, 5.0, "w"], [5.0, 7.4, "o"], [7.4, 16.875, "w"]])
	# 研究棟の中の仕切りと、貨物デッキとの境
	_run(false, -7, 0, UP - SLAB, LAB, [[-15, -10.4, "w"], [-10.4, -8.8, "m"], [-8.8, -6.125, "w"]])
	_run(false, 3, 0, UP, LAB, [[-15, -13.6, "w"], [-13.6, -10.8, "t"], [-10.8, -9.8, "w"], [-9.8, -8.2, "m"], [-8.2, -6.125, "w"]])
	_run(false, 3, UP, TOP - UP, LAB, [[-15, -13.6, "w"], [-13.6, -10.4, "t"], [-10.4, -7.7, "w"], [-7.7, -6.125, "d"]])
	_run(false, -7, UP, TOP - UP, LAB, [[-13.4, -9.6, "w"]])
	# 外の塀より高い、研究棟の北の壁と屋根
	_pair(-17.125, 3.125, -15.25, -15, TOP - OUT, LAB, 0.0, OUT)
	_pair(-17.3, 3.3, -15.3, -5.7, 0.16, Parts.PLATE, 0.0, TOP)
	# 広場の案内板。両端の出入口どうしの見通しを切る
	_pair(-11.3, -10.9, -5.2, -2.4, 3.0, PLAZA)
	_band(-11.3, -10.9, -5.2, -2.4, 2.9, 0.12, Parts.PLATE)


func _upper() -> void:
	# 階段は研究棟の北の壁ぞい。下は詰まっている
	_ramp(-15.0, -9.0, -15.0, -13.5, UP, Vector2(1, 0), 0.0, 0.0, PLAZA)
	_slab(-16.875, 3.125, -13.5, -5.875)
	_slab(-9.0, 3.125, -15.0, -13.5)
	_rail(-15.0, -9.0, -13.5, -13.4)
	for i in 15:
		_trim.box(Vector3(-14.8 + i * 0.4, 0.1 + i * 0.2 + 0.006, -14.25), Vector3(0.05, 0.03, 1.48), Parts.ICE.darkened(0.3), Vector3.ZERO, false)
	# 渡り廊下と、貨物デッキへ下りる階段
	_slab(3.125, 9.3, -7.6, -5.875)
	_rail(3.125, 9.3, -7.6, -7.5)
	_rail(3.125, 9.3, -6.2, -6.1)
	_ramp(9.3, 15.3, -7.6, -6.125, UP, Vector2(-1, 0), 0.0, 0.0, CARGO)
	for i in 15:
		_trim.box(Vector3(15.1 - i * 0.4, 0.1 + i * 0.2 + 0.006, -6.86), Vector3(0.05, 0.03, 1.46), Parts.VIOLET.darkened(0.3), Vector3.ZERO, false)
	_carpet(-16.875, 2.875, -13.5, -6.125, CEILING, UP - SLAB - 0.004)
	_carpet(-9.0, 2.875, -15.0, -13.5, CEILING, UP - SLAB - 0.004)
	_carpet(-16.875, 2.875, -15.0, -6.125, CEILING, TOP - 0.004)
	_carpet(-16.875, 2.875, -13.4, -6.125, Color(0.4, 0.45, 0.5), UP)


## 操作盤は1階と2階に1つずつ。その建物の窓だけが変わる
func _glass_switches() -> void:
	for side in 2:
		var turn := Vector3(1, 1, 1) if side == 0 else Vector3(-1, 1, -1)
		_tints[side].name = "tint%d" % side
		add_child(_tints[side])
		doors.append(_tints[side])
		uses.append({"at": [Vector3(-3.0, 1.25, -6.3) * turn, Vector3(-3.2, UP + 1.25, -6.3) * turn], "doors": [doors.size() - 1], "name": "調光ガラス",
				"texts": ["窓ガラスを透明にする", "窓ガラスをくもらせる"], "hold": CLEAR_TIME})
	_prop("panel", -3.0, -6.125, 180)
	_prop("panel", -3.2, -6.125, 180, UP)


func _holos() -> void:
	_holo(7.6, -11.3, 7.3, 0.0, 0)
	_holo(12.4, -11.3, 7.3, 7.0, 1)
	_holo(-6.2, 4.0, 3.6, 3.5, 1)


## z の向きに広がる壁。反対側にも置く。付く時刻は同じ
func _holo(x: float, z: float, wide: float, phase: float, picture: int) -> void:
	for side: int in [1, -1]:
		var each := Holo.new()
		each.map = self
		each.wide = wide
		each.phase = phase
		each.picture = picture
		each.position = Vector3(x * side, 0, z * side)
		each.rotation.y = PI / 2 * side
		add_child(each)


func _furnish() -> void:
	add_child(Parts.make("tether"))
	_climber = Parts.make("climber")
	add_child(_climber)
	# エリアの中
	_prop("planter:2", -2.6, 1.5, 90)
	_prop("planter:2", 1.4, 2.8)
	# 広場
	_prop("holo_table", -8.0, 1.0, 90)
	_prop("planter:2.4", -7.6, -3.0, 90)
	_prop("pod:2.2:1.15", -13.4, 3.9, 90)
	_prop("tree", -14.3, 0.2)
	_prop("seat", -16.5, -1.4, 90)
	# 研究棟1階
	_prop("capsule", -11.2, -10.2)
	_prop("capsule", -11.2, -11.4)
	_prop("bench", -14.2, -8.6, 90)
	_prop("bench", -9.2, -10.6, 90)
	_prop("bench", -3.6, -12.4, 90)
	_prop("capsule", -0.4, -9.0)
	_prop("capsule", 0.8, -9.0)
	_prop("holo_table", 0.0, -12.8)
	# 2階
	_prop("holo_table", -11.5, -9.6, 0, UP)
	_prop("capsule", -4.4, -11.0, 0, UP)
	_prop("bench", -1.0, -11.8, 90, UP)
	_prop("seat", -15.8, -10.4, 90, UP)
	# 貨物デッキ
	_prop("pod:2.6:2.3", 9.9, -13.9)
	_prop("pod:2.2:1.15", 6.0, -11.2, 90)
	_prop("pod:2.2:1.15", 10.2, -9.9)
	_prop("pod:2.2:1.15", 14.4, -11.6, 90)
	# 陣地
	_prop("pod:2.6:2.3", -20.9, -8.2, 90)
	_prop("pod:2.2:1.15", -18.4, 6.8)
	_prop("tree", -20.9, 13.6)
	_prop("tree", -20.9, -13.6)
	_prop("seat", -21.5, 4.6, 90)
	# 塀の外の街
	_prop("city", 0, -34)
	for side: int in [1, -1]:
		var row := Parts.make("city")
		row.position = Vector3(-42 * side, 0, 0)
		row.rotation.y = PI / 2 * side
		add_child(row)


func _floor_lines() -> void:
	_carpet(-16.875, -7.125, -15, -6.125, Color(0.44, 0.49, 0.54))
	_carpet(-6.875, 2.875, -15, -6.125, Color(0.4, 0.47, 0.52))
	_carpet(3.125, 16.875, -15, -6.125, Color(0.38, 0.39, 0.45))
	_carpet(-16.875, 0, -5.875, 5.875, Color(0.43, 0.45, 0.48))
	for i in 12:  # 塔へ集まる光の線
		var yaw := (i + 0.5) * TAU / 24
		var way := Vector3(cos(yaw), 0, sin(yaw))
		_trim._lit = true
		_trim.box(way * 2.7 + Vector3.UP * 0.006, Vector3(1.5, 0.004, 0.05), Parts.ICE.darkened(0.3), Vector3(0, -yaw, 0), false)
		_trim._lit = false
	_trim.glow(Vector3(-5.2, 0.006, -5.5), Vector3(21.0, 0.004, 0.05), Parts.ICE.darkened(0.3))
	for z: float in [-8.1, -14.6]:  # 貨物デッキの通路の線
		_trim.glow(Vector3(10, 0.006, z), Vector3(13.4, 0.004, 0.06), Parts.VIOLET.darkened(0.25))
	for at: Array in [[-12, -9.8, UP - SLAB], [-2, -9.8, UP - SLAB], [-12, -9.8, TOP], [-2, -9.8, TOP]]:  # 天井の明かり
		for i: int in [-1, 1]:
			_trim.glow(Vector3(at[0], at[2] - 0.012, at[1] + i * 1.6), Vector3(5.5, 0.014, 0.12), Color(0.95, 0.98, 1.0))
	for z: float in [-5.9, -15.28]:  # 屋根の縁
		_trim.glow(Vector3(-7, TOP + 0.08, z + (0.21 if z > -10 else -0.03)), Vector3(20.4, 0.05, 0.02), Parts.ICE)


func _signs() -> void:
	const INK := Color(0.16, 0.22, 0.3)
	_glow_text("研究棟", -17.16, 2.66, -12.2, -90, 62, INK)
	_glow_text("塔の広場", -17.16, 2.85, -4.8, -90, 62, INK)
	_glow_text("塔の広場", -17.16, 2.85, 2.8, -90, 62, INK)
	_glow_text("貨物デッキ", -17.16, 2.85, 10.5, -90, 90, INK)
	_glow_text("軌道エレベーター", -17.16, 2.1, -1.0, -90, 130, INK)
	_glow_text("← 研究棟                    貨物デッキ →", -17.16, 1.45, -1.0, -90, 56, INK)
	_glow_text("研究棟", -7.0, 2.68, -5.85, 0, 90, INK)
	_glow_text("貨物デッキ", 10.6, 2.6, -5.85, 0, 110, INK)
	_glow_text("調光", -3.0, 1.75, -6.14, 180, 40, INK)
	_glow_text("調光", -3.2, UP + 1.75, -6.14, 180, 40, INK)
	for side: int in [1, -1]:  # 案内板。客室の高さ
		for face: int in [1, -1]:
			var board := Label3D.new()
			board.font_size = 64
			board.pixel_size = 0.0045
			board.outline_size = 0
			board.double_sided = false
			board.modulate = INK
			board.position = Vector3((-11.1 + 0.215 * face) * side, 1.9, -3.8 * side)
			board.rotation.y = PI / 2 * face * side
			add_child(board)
			_boards.append(board)


func _glow_text(text: String, x: float, y: float, z: float, turn: float, tall: int, color: Color) -> void:
	var first := get_child_count()
	_letters(text, x, y, z, turn, tall)
	for i in range(first, get_child_count()):
		(get_child(i) as Label3D).modulate = color


## 客室はケーブルをゆっくり昇り降りする。見た目だけ
func _process(_delta: float) -> void:
	var up := 11.0 + 27.0 * (0.5 - 0.5 * cos(time * TAU / 40.0))
	_climber.position.y = up
	if int(up) != _shown:
		_shown = int(up)
		for board in _boards:
			board.text = "宇宙行き\n客室の高さ %dm\nまもなく出発" % _shown


func _long_match() -> void:
	flags = [Vector3(0, 0, -10.6), Vector3(0, 0, 10.6)]
	flag_half = 2.3
	_respawn(-19.4, 0, -90)
	_respawn(-19.4, -11.4, -90)
	_respawn(-19.4, 12.0, -90)
	_respawn(-19.6, -4.6, -90)
	_respawn(-15.9, -7.2, 0)
	_respawn(-8.2, -12.0, 90)
	_respawn(15.8, -13.8, 90)
	_respawn(3.9, -13.9, -90)
	_respawn(-15.8, -12.4, -90, UP)
	_respawn(1.6, -13.9, 180, UP)


## 夕方前の澄んだ空。光る線が見え、人も見やすい明るさ
func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 34, 0)
	sun.light_color = Color(1.0, 0.95, 0.9)
	sun.light_energy = 0.85
	add_child(sun)
	var paint := ProceduralSkyMaterial.new()
	paint.sky_top_color = Color(0.2, 0.34, 0.62)
	paint.sky_horizon_color = Color(0.86, 0.74, 0.74)
	paint.sky_curve = 0.18
	paint.ground_horizon_color = Color(0.7, 0.64, 0.68)
	paint.ground_bottom_color = Color(0.3, 0.33, 0.42)
	paint.sun_angle_max = 0.0
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = paint
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.94, 0.97, 1.0)
	env.ambient_light_energy = 0.6
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(-5.0, UP, -7.4), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(6.4, 0, -2.6), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(8.8, 0, -12.0), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(-1.6, 0, -7.2), 1.65, 0.0, PI / 2)

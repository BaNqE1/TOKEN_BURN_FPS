extends "res://scripts/map/arena_office.gd"
## ゆうやけランド。50m x 32m の遊園地。チームデスマッチ用で、道は3本。
##   大通り(回転木馬のある真ん中) / 建物の中(鏡の館とゲームコーナー) / 2階どうしを結ぶ裏の通路とコースターのレール
## 仕掛け: 乗れるコースター / 床ごと回る木馬 / 割れる鏡 / 風船を撃つと下りる垂れ幕。落とし戸と割れる窓もある。

const Parts := preload("res://scripts/map/park_props.gd")
const Coaster := preload("res://scripts/map/park_coaster.gd")
const Carousel := preload("res://scripts/map/park_carousel.gd")
const Mirror := preload("res://scripts/map/park_mirror.gd")
const Banner := preload("res://scripts/map/park_banner.gd")

const PAVING := Color(0.5, 0.46, 0.43)
const STREET := Color(0.58, 0.52, 0.46)
const HOUSE := Color(0.64, 0.6, 0.66)      # 鏡の館の壁
const STATION := Color(0.72, 0.68, 0.58)   # 乗り場の壁
const DARKER := Color(0.42, 0.38, 0.48)
const IRONED := Color(0.28, 0.27, 0.3)
const BANNER_TIME := 12.0
const WHEEL := 11.0                        # 遠くの観覧車の半径

var _trim := Parts.new()  # 帯、しま模様、電球。1つの形にまとめ、両側に置く
var _wheels: Array[Node3D] = []
var _cabins := MultiMeshInstance3D.new()


func _ready() -> void:
	title = "ゆうやけランド"
	_shell(Vector2(50, 32), 3.4, 22.6, 4.2)
	spread = [0.0, 1.2, -1.2, 2.4, -2.4]
	_mirror_house()
	_station()
	_stairs_and_bridge()
	_avenue()
	_plazas()
	_furnish()
	_rides()
	_zone(3.9)
	_spots()
	_skyline()
	_signs()
	var trims: Mesh = _trim._finish()[0]
	for side: int in [0, 1]:
		var each := MeshInstance3D.new()
		each.mesh = trims
		each.rotation.y = PI * side
		add_child(each)
	_light()


# ---- 部品 ----

func _prop(kind: String, x: float, z: float, turn := 0.0, y := 0.0) -> void:
	super(Parts.named(kind), x, z, turn, y)


## arena_office.gd の種類に、m=鏡 c=ガラスのない窓 を足す。外の壁には帯と電球を巻く
func _run(along_x: bool, at: float, base: float, height: float, color: Color, parts: Array) -> void:
	super(along_x, at, base, height, color, parts)
	for p: Array in parts:
		var x0: float = p[0] if along_x else at - T / 2
		var x1: float = p[1] if along_x else at + T / 2
		var z0: float = at - T / 2 if along_x else p[0]
		var z1: float = at + T / 2 if along_x else p[1]
		match p[2]:
			"c":
				_pair(x0, x1, z0, z1, 1.0, color, 0.0, base)
				_pair(x0, x1, z0, z1, height - LINTEL, color, 0.0, base + LINTEL)
			"m":
				_pair(x0, x1, z0, z1, height - 2.4, color, 0.0, base + 2.4)
				_mirror(Vector3((x0 + x1) / 2, base + 1.2, (z0 + z1) / 2), Vector3(x1 - x0, 2.4, 0.03) if along_x else Vector3(0.03, 2.4, z1 - z0))
		if color == HOUSE or color == STATION:
			var stripe := Parts.PLUM if color == HOUSE else Parts.AQUA
			if p[2] in ["w", "g", "c"]:
				_band(x0, x1, z0, z1, base, 0.28, stripe)
			if p[2] in ["g", "c"]:
				_band(x0, x1, z0, z1, base + (0.82 if p[2] == "g" else 0.92), 0.1, Parts.CREAM)
			if p[2] != "w":
				_band(x0, x1, z0, z1, base + (2.3 if p[2] == "d" else LINTEL), 0.09, Parts.MUSTARD)
			_band(x0, x1, z0, z1, base + height - 0.16, 0.16, stripe)


## 壁をひと回り太く巻く帯。見た目だけ
func _band(x0: float, x1: float, z0: float, z1: float, y: float, tall: float, color: Color) -> void:
	_trim.box(Vector3((x0 + x1) / 2, y + tall / 2, (z0 + z1) / 2), Vector3(x1 - x0 + 0.02, tall, z1 - z0 + 0.03), color, Vector3.ZERO, false)


func _mirror(at: Vector3, area: Vector3, turn := 0.0) -> void:
	for side: int in [1, -1]:
		var each := Mirror.new()
		each.position = at * Vector3(side, 1, side)
		each.rotation.y = deg_to_rad(turn) + (0.0 if side == 1 else PI)
		each.size = area
		each.set_meta("breakable", breakables.size())
		breakables.append(each)
		add_child(each)


## 光って見える文字
func _glow_text(text: String, x: float, y: float, z: float, turn: float, tall: int, color := Parts.BULB) -> void:
	var first := get_child_count()
	_letters(text, x, y, z, turn, tall)
	for i in range(first, get_child_count()):
		(get_child(i) as Label3D).modulate = color


# ---- 鏡の館。西の陣地から見て左。x -14.5..-3, z -14..-6.2 ----

func _mirror_house() -> void:
	_run(false, -14.375, 0, UP, HOUSE, [[-14, -11.2, "w"], [-11.2, -9.7, "d"], [-9.7, -8.9, "w"], [-8.9, -7.2, "g"], [-7.2, -6.2, "w"]])
	_run(false, -3.125, 0, UP, HOUSE, [[-14, -11.6, "w"], [-11.6, -10.0, "d"], [-10.0, -9.2, "w"], [-9.2, -7.2, "g"], [-7.2, -6.2, "w"]])
	_run(true, -6.325, 0, UP, HOUSE, [[-14.25, -13.2, "w"], [-13.2, -11.6, "d"], [-11.6, -11.3, "w"], [-11.3, -9.3, "g"], [-9.3, -6.6, "w"], [-6.6, -5.0, "d"], [-5.0, -3.25, "w"]])
	_run(true, -13.875, 0, UP, HOUSE, [[-14.25, -5.8, "w"], [-5.8, -4.3, "d"], [-4.3, -3.25, "w"]])
	_run(false, -14.375, UP, TOP - UP, HOUSE, [[-14, -11.6, "w"], [-11.6, -8.2, "g"], [-8.2, -6.2, "w"]])
	_run(false, -3.125, UP, TOP - UP, HOUSE, [[-14, -11.6, "w"], [-11.6, -10.0, "d"], [-10.0, -9.2, "w"], [-9.2, -7.0, "g"], [-7.0, -6.2, "w"]])
	_run(true, -6.325, UP, TOP - UP, HOUSE, [[-14.25, -13.4, "w"], [-13.4, -10.2, "g"], [-10.2, -9.5, "w"], [-9.5, -7.9, "d"], [-7.9, -7.0, "w"], [-7.0, -4.0, "g"], [-4.0, -3.25, "w"]])
	_run(true, -13.875, UP, TOP - UP, HOUSE, [[-14.25, -6.0, "w"], [-6.0, -4.0, "g"], [-4.0, -3.25, "w"]])
	# 1階の迷路。3つの部屋はどれも出入口が2つ以上あり、鏡を割ると近道ができる
	_run(false, -8.6, 0, UP - SLAB, DARKER, [[-12.3, -12.0, "w"], [-12.0, -10.5, "d"], [-10.5, -9.0, "w"], [-9.0, -7.4, "m"], [-7.4, -6.45, "w"]])
	_run(true, -9.4, 0, UP - SLAB, DARKER, [[-8.475, -8.0, "w"], [-8.0, -6.4, "m"], [-6.4, -6.1, "w"], [-6.1, -4.6, "d"], [-4.6, -4.4, "w"], [-4.4, -3.25, "m"]])
	_mirror(Vector3(-10.3, 1.2, -8.0), Vector3(1.5, 2.4, 0.03), 45)
	# 2階。鏡の仕切りの北側は、階段から橋まで通り抜けられる
	_run(false, -7.1, UP, TOP - UP, DARKER, [[-9.9, -9.6, "w"], [-9.6, -8.1, "m"], [-8.1, -7.9, "w"], [-7.9, -6.45, "m"]])
	_slab(-14.25, -12.5, -13.75, -6.45)
	_slab(-12.5, -6.5, -12.3, -10.6)
	_slab(-12.5, -12.2, -10.6, -6.45)
	_slab(-10.6, -6.5, -10.6, -6.45)
	_slab(-12.2, -10.6, -10.6, -10.4)
	_slab(-12.2, -10.6, -8.8, -6.45)
	_hatch(-11.4, -9.6, UP)
	_slab(-6.5, -3.25, -13.75, -6.45)
	_pair(-14.7, -2.8, -14.2, -6.0, 0.2, Parts.PLUM, 0.0, TOP)
	_carpet(-14.25, -3.25, -13.75, -6.45, Color(0.45, 0.41, 0.46))
	_carpet(-14.25, -3.25, -12.3, -6.45, Color(0.47, 0.36, 0.38), UP, [[-11.4, -9.6]])
	_carpet(-14.25, -3.25, -12.3, -6.45, CEILING, UP - SLAB - 0.004, [[-11.4, -9.6]])
	_carpet(-14.25, -3.25, -13.75, -6.45, CEILING, TOP - 0.004)
	for i in 6:  # 1階の床の市松もよう
		for k in 4:
			_trim.box(Vector3(-13.4 + i * 1.8 + 0.9 * (k % 2), 0.005, -11.4 + k * 1.4), Vector3(0.9, 0.003, 1.4), Color(0.66, 0.62, 0.6), Vector3.ZERO, false)


# ---- コースターの乗り場。1階はゲームコーナー。x 4..14.5, z -13.8..-6.2 ----

func _station() -> void:
	_run(false, 4.125, 0, UP, STATION, [[-13.8, -12.4, "w"], [-12.4, -10.4, "g"], [-10.4, -9.2, "w"], [-9.2, -7.7, "d"], [-7.7, -6.2, "w"]])
	_run(false, 14.375, 0, UP, STATION, [[-13.8, -7.6, "w"], [-7.6, -6.45, "d"], [-6.45, -6.2, "w"]])
	_run(true, -6.325, 0, UP, STATION, [[4.25, 5.0, "w"], [5.0, 6.6, "d"], [6.6, 7.6, "w"], [7.6, 10.8, "c"], [10.8, 11.8, "w"], [11.8, 13.4, "d"], [13.4, 14.25, "w"]])
	_run(true, -13.675, 0, UP, STATION, [[4.25, 6.0, "w"], [6.0, 8.4, "g"], [8.4, 9.2, "w"], [9.2, 10.7, "d"], [10.7, 14.25, "w"]])
	_run(false, 4.125, UP, TOP - UP, STATION, [[-13.8, -11.6, "w"], [-11.6, -10.0, "d"], [-10.0, -9.2, "w"], [-9.2, -7.0, "g"], [-7.0, -6.2, "w"]])
	_run(false, 14.375, UP, TOP - UP, STATION, [[-13.8, -12.6, "w"], [-12.6, -9.6, "g"], [-9.6, -7.6, "w"], [-7.6, -6.2, "d"]])
	_run(true, -13.675, UP, TOP - UP, STATION, [[4.25, 6.4, "w"], [6.4, 9.2, "g"], [9.2, 10.0, "w"], [10.0, 12.8, "g"], [12.8, 14.25, "w"]])
	_slab(4.25, 11.8, -13.55, -6.45)
	_slab(13.4, 14.25, -13.55, -6.45)
	_slab(11.8, 13.4, -13.55, -11.3)
	_slab(11.8, 13.4, -9.7, -6.45)
	_hatch(12.6, -10.5, UP)
	_pair(4.0, 16.0, -6.2, -5.93, SLAB, Parts.MUSTARD, 0.0, UP - SLAB)  # 乗り場の縁
	for x: float in [4.2, 6.2, 12.3, 14.3]:
		_pair(x - 0.14, x + 0.14, -6.4, -6.12, TOP - UP, Parts.CREAM, 0.0, UP)
	_pair(3.6, 14.9, -14.1, -5.3, 0.2, Parts.AQUA.darkened(0.1), 0.0, TOP)
	_run(false, 10.9, 0, UP - SLAB, DARKER, [[-13.55, -10.2, "w"]])
	_carpet(4.25, 14.25, -13.55, -6.45, Color(0.4, 0.42, 0.46))
	_carpet(4.25, 14.25, -13.55, -6.0, Color(0.56, 0.47, 0.37), UP, [[12.6, -10.5]])
	_carpet(4.25, 14.25, -13.55, -6.45, CEILING, UP - SLAB - 0.004, [[12.6, -10.5]])
	_carpet(4.25, 14.25, -13.55, -6.2, CEILING, TOP - 0.004)
	for i in 23:  # 屋根の縁のしま模様と電球
		var x := 3.85 + i * 0.49
		_trim.box(Vector3(x, TOP - 0.1, -5.28), Vector3(0.49, 0.42, 0.05), Parts.CORAL if i % 2 == 0 else Parts.CREAM, Vector3.ZERO, false)
	_trim.bulbs(Vector3(3.7, TOP - 0.34, -5.26), Vector3(14.8, TOP - 0.34, -5.26), 0.45)
	_trim.bulbs(Vector3(4.2, UP + 0.3, -6.1), Vector3(4.2, TOP - 0.3, -6.1), 0.45)


func _stairs_and_bridge() -> void:
	# 鏡の館の中の階段
	_ramp(-12.5, -6.5, -13.75, -12.3, UP, Vector2(1, 0))
	_rail(-12.5, -6.5, -12.3, -12.2)
	_rail(-12.6, -12.5, -13.75, -12.3)
	# 乗り場の横の階段。裏から上る
	_ramp(14.5, 16.0, -13.6, -7.6, UP, Vector2(0, 1))
	_pair(14.5, 16.0, -7.6, -6.2, SLAB, DECK_COLOR, 0.0, UP - SLAB)
	_rail(15.9, 16.0, -7.6, -6.0)
	for i in 15:  # 段の縁
		_trim.box(Vector3(-12.3 + i * 0.4, 0.1 + i * 0.2 + 0.004, -13.03), Vector3(0.05, 0.03, 1.43), IRONED, Vector3.ZERO, false)
		_trim.box(Vector3(15.25, 0.1 + i * 0.2 + 0.004, -13.4 + i * 0.4), Vector3(1.47, 0.03, 0.05), IRONED, Vector3.ZERO, false)
	# 裏の橋
	_pair(-3.0, 4.0, -11.6, -10.0, SLAB, DECK_COLOR, 0.0, UP - SLAB)
	_rail(-3.0, 4.0, -11.6, -11.5)
	_rail(-3.0, 4.0, -10.1, -10.0)
	_trim.box(Vector3(0.5, UP - 0.14, -9.98), Vector3(7.0, 0.3, 0.04), Parts.PLUM, Vector3.ZERO, false)
	_trim.bulbs(Vector3(-2.9, UP - 0.14, -9.95), Vector3(3.9, UP - 0.14, -9.95), 0.35)
	# 2階の戸口から、少し低いレールの板へ
	_ramp(-9.5, -7.9, -6.2, -5.91, UP - Coaster.HIGH, Vector2(0, -1), Coaster.HIGH)


# ---- 外 ----

func _avenue() -> void:
	_carpet(-20.8, 0.0, -6.2, 6.2, STREET)
	_carpet(-3.0, 4.0, -16, -6.2, STREET.darkened(0.08))
	_carpet(-20.8, -14.5, -16, -6.2, PAVING)
	_carpet(14.5, 20.8, -16, -6.2, PAVING)
	_carpet(-14.5, -3.0, -16, -14.0, PAVING.darkened(0.15))
	_carpet(4.0, 14.5, -16, -13.8, PAVING.darkened(0.15))
	for i in 3:  # 大通りの帯もよう
		_carpet(-20.8, -4.6, -3.0 + i * 2.9, -2.8 + i * 2.9, Parts.MUSTARD.darkened(0.25), 0.002)
	_prop("gate", -16.6, 0, 90)
	_prop("booth", -13.9, 2.2)
	_prop("booth", -13.6, -3.0)
	_prop("popcorn", -10.9, -1.6, 70)
	_prop("teacup:0", -6.6, 2.3)
	_prop("teacup:1", -3.3, 3.3)
	_prop("teacup:2", -5.6, -2.7)
	_prop("flowerbed", -10.6, 3.6, 0)
	_prop("bench", -7.6, 5.85, 180)
	_prop("balloons", -15.4, 5.4)
	_prop("photo_board", -7.9, -4.6, 90)
	for at: Vector2 in [Vector2(-14.0, -5.2), Vector2(-9.8, -5.2), Vector2(-3.8, -5.2), Vector2(3.6, -5.2), Vector2(9.2, -5.2), Vector2(14.0, -5.2)]:
		_prop("pylon:2.78", at.x, at.y)
	for deg: float in [35.0, 145.0]:
		var at := Coaster.spot(2.0 * Coaster.LONG + PI * Coaster.WIDE * deg / 180.0)
		_prop("pylon:%.3f" % (at.y - 0.1), at.x, at.z, deg)


func _plazas() -> void:
	# 陣地の前の看板
	for z: Array in [[0.0, 3.4], [-7.2, 4.2], [7.2, 4.2], [-14.3, 3.4], [14.3, 3.4]]:
		_prop("fence:%.1f" % z[1], -20.9, z[0], 90)
	# 北西: サーカスのテント
	_prop("tent", -17.9, -11.3)
	_prop("suitcase", -17.6, -11.9, 30)
	_prop("flowerbed", -18.2, -7.4, 0)
	_prop("streetlight", -15.1, -6.9)
	_prop("fence:2.0", -15.5, -15.0, 90)
	# 北東: 点検中のゴンドラ
	_prop("gondola", 18.3, -11.6)
	_prop("gondola", 17.9, -8.1)
	_prop("bench", 19.4, -15.5)
	_prop("streetlight", 16.6, -15.4)
	_prop("balloons", 16.4, -6.3)
	# 建物の間の広場と裏の路地
	_prop("stall", 0.5, -14.6)
	_prop("flowerbed", 2.3, -7.7, 90)
	_prop("teacup:1", -0.9, -7.6)
	_prop("fence:1.3", -9.2, -14.7, 90)
	_prop("fence:1.3", 5.4, -15.3, 90)
	_prop("fence:1.2", 13.4, -14.5, 90)
	for side: int in [1, -1]:  # 外周の塀の帯
		for band: Array in [[0.25, 0.5, DARKER], [3.1, 0.35, Parts.MUSTARD.darkened(0.15)], [3.43, 0.14, DARKER]]:
			_box(Vector3(0, band[0], -15.985 * side), Vector3(50, band[1], 0.04), band[2], false)
			_box(Vector3(-24.985 * side, band[0], 0), Vector3(0.04, band[1], 32), band[2], false)
	for i in 30:  # 塀のひし形もよう
		_trim.box(Vector3(-24.2 + i * 1.66, 1.75, -15.99), Vector3(0.75, 0.75, 0.04), [Parts.AQUA, Parts.CREAM, Parts.PLUM][i % 3], Vector3(0, 0, PI / 4), false)
	_garland(Vector3(-3.0, 5.4, -7.5), Vector3(4.0, 5.4, -7.5))
	_garland(Vector3(-14.5, 5.6, -8.0), Vector3(-25.0, 3.6, -6.0))
	_garland(Vector3(-14.5, 5.6, -12.0), Vector3(-25.0, 3.6, -15.5))
	_garland(Vector3(-12.0, 5.7, -5.9), Vector3(-6.0, 5.5, 5.2))
	_garland(Vector3(-3.6, 5.7, -5.9), Vector3(-3.8, 5.5, 5.2))


## たるんだ綱に並ぶ、電球と三角の旗。弾も人も素通しする
func _garland(from: Vector3, to: Vector3) -> void:
	var count := roundi(from.distance_to(to) / 0.55)
	var last := from
	for i in range(1, count + 1):
		var t := float(i) / count
		var at := from.lerp(to, t) + Vector3.DOWN * 0.9 * sin(t * PI)
		_trim.box((at + last) / 2, Vector3(0.02, 0.02, at.distance_to(last)), IRONED, Basis.looking_at(at - last).get_euler(), false)
		_trim.bulb(at + Vector3.DOWN * 0.05, 0.09)
		if i % 2 == 0:
			var way := (at - last).normalized() * 0.16
			for hint: int in [-1, 1]:
				_trim.quad(last - way, last + way, last + Vector3.DOWN * 0.34, last + Vector3.DOWN * 0.34, way.cross(Vector3.UP) * hint, [Parts.CREAM, Parts.AQUA, Parts.MUSTARD, Parts.PINKY][i / 2 % 4], false)
		last = at


func _furnish() -> void:
	# 鏡の館
	_prop("suitcase", -13.7, -7.0, 90)
	_prop("plant", -3.8, -13.2)
	_prop("bench", -13.9, -8.6, 90, UP)
	_prop("flowerbed", -9.0, -10.2, 90, UP)
	_prop("suitcase", -5.6, -8.0, 20, UP)
	_prop("plant", -3.8, -13.2, 0, UP)
	_prop("plant", -13.8, -6.9, 0, UP)
	# ゲームコーナー
	_prop("targets", 7.6, -13.2)
	_prop("long_counter:3.4", 7.4, -10.4)
	for i in 3:
		_prop("arcade:%d" % i, 11.45, -12.9 + i * 0.95, 90)
		_prop("arcade:%d" % ((i + 1) % 3), 13.85, -11.4 + i * 1.05, -90)
	_prop("arcade:1", 9.2, -7.6, 180)
	_prop("arcade:0", 9.2, -8.5)
	# 乗り場
	_prop("barrier:3.0", 7.0, -8.6, 0, UP)
	_prop("barrier:2.4", 11.0, -8.0, 0, UP)
	_prop("long_counter:2.2", 8.6, -11.6, 90, UP)
	_prop("suitcase", 5.0, -12.8, 10, UP)
	_prop("bench", 11.4, -13.1, 0, UP)
	_prop("arcade:2", 13.8, -12.9, 0, UP)
	for at: Vector2 in [Vector2(-11.5, -11.2), Vector2(-5.8, -11.2), Vector2(-5.8, -7.9), Vector2(-11.8, -7.4)]:
		_prop("lamp_round", at.x, at.y, 0, UP - SLAB)
		_prop("lamp_round", at.x, at.y, 0, TOP)
	for at: Vector2 in [Vector2(6.5, -8.5), Vector2(11.5, -8.5), Vector2(7.5, -12), Vector2(12.6, -12.6)]:
		_prop("lamp_round", at.x, at.y, 0, UP - SLAB)
		_prop("lamp_round", at.x, at.y, 0, TOP)


# ---- 仕掛け ----

func _rides() -> void:
	var horses := Carousel.new()
	horses.map = self
	add_child(horses)
	var train := Coaster.new()
	train.map = self
	add_child(train)
	# 大通りの西と東の垂れ幕。ひもは、両わきの柱にある
	for side: int in [1, -1]:
		var each := Banner.new()
		each.closed_at = Vector3(-8.7 * side, 0, 0)
		each.size = Vector3(0.02, 2.6, 8.9)
		each.use = uses.size()
		add_child(each)
		doors.append(each)
		uses.append({"at": [Vector3(-8.7 * side, 1.2, 4.6), Vector3(-8.7 * side, 1.2, -4.6)], "doors": [doors.size() - 1], "name": "垂れ幕",
				"texts": ["垂れ幕を下ろす(%d秒)" % BANNER_TIME, "垂れ幕を上げる"], "shoot": true, "hold": BANNER_TIME})
	for z: float in [-4.6, 4.6]:
		_prop("rope_post", -8.7, z)


## 復活できる場所。壁や柵の陰で、通りの方を向く
func _spots() -> void:
	_respawn(-23.6, -9.0, -90)
	_respawn(-23.6, 9.0, -90)
	_respawn(-22.0, -3.0, -90)
	_respawn(-19.6, -14.6, -120)
	_respawn(-13.4, -11.6, -90)
	_respawn(-7.9, -8.4, -90)
	_respawn(-12.4, -15.1, -90)
	_respawn(4.6, -15.0, 90)
	_respawn(5.0, -7.0, 0)
	_respawn(12.9, -8.4, 60)
	_respawn(19.9, -14.2, 130)
	_respawn(-5.0, -12.6, 90, UP)
	_respawn(5.2, -9.6, -90, UP)


# ---- 遠くと空 ----

func _skyline() -> void:
	_prop("skyline", 0, -34)
	_cabins.multimesh = MultiMesh.new()
	_cabins.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_cabins.multimesh.use_colors = true
	_cabins.multimesh.mesh = Parts._made[Parts.named("far_gondola")][0]
	_cabins.multimesh.instance_count = 24
	_cabins.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 50, 120))
	_cabins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cabins)
	_prop("wheel_legs:15.5", -4, -28, 0, -2)
	for side: int in [1, -1]:
		var wheel := Parts.make("big_wheel:%f" % WHEEL)
		wheel.position = Vector3(-4 * side, 13.5, -28 * side)
		add_child(wheel)
		_wheels.append(wheel)
	for i in 24:
		_cabins.multimesh.set_instance_color(i, [Parts.CORAL, Parts.MUSTARD, Parts.AQUA, Parts.CREAM][i % 4])
	for i in 10:
		var tall := 3.0 + (i * 5 % 4)
		for side: int in [1, -1]:
			_box(Vector3((-43 + i * 9) * side, tall / 2 - 1, -50 * side), Vector3(6, tall, 4), Color(0.34, 0.33, 0.42).lightened(0.03 * (i % 3)), false)


func _process(_delta: float) -> void:
	for who in 2:  # 観覧車はゆっくり回り、ゴンドラはいつも下を向く
		_wheels[who].rotation.z = time * 0.05
		for i in 12:
			var a := time * 0.05 + i * TAU / 12
			_cabins.multimesh.set_instance_transform(who * 12 + i, Transform3D(Basis.IDENTITY, _wheels[who].position + Vector3(cos(a), sin(a), 0) * WHEEL))


func _signs() -> void:
	_glow_text("ゆうやけランド", -17.0, 3.15, 0, -90, 105)
	_glow_text("またきてね", -16.2, 3.15, 0, 90, 105)
	_glow_text("ミラーハウス", -14.53, 2.78, -10.45, -90, 75)
	_glow_text("ミラーハウス", -9.2, 5.72, -5.97, 0, 110)
	_glow_text("割ってもいいよ", -11.1, 2.62, -6.17, 0, 45, Parts.CREAM)
	_glow_text("ゲームコーナー", 9.2, 2.62, -6.17, 0, 70)
	_glow_text("コースターのりば", 9.25, 5.72, -5.24, 0, 80, Parts.PLUM.darkened(0.3))
	_glow_text("しゃてき", 7.6, 2.55, -12.95, 0, 70)


## 夕方の空。光は低く暖かいが、人が見えなくならないよう、暗くはしない
func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, 58, 0)
	sun.light_color = Color(1.0, 0.8, 0.6)
	sun.light_energy = 1.0
	add_child(sun)
	var paint := ProceduralSkyMaterial.new()
	paint.sky_top_color = Color(0.3, 0.33, 0.55)
	paint.sky_horizon_color = Color(0.98, 0.68, 0.48)
	paint.sky_curve = 0.22
	paint.ground_horizon_color = Color(0.85, 0.6, 0.48)
	paint.ground_bottom_color = Color(0.4, 0.34, 0.4)
	paint.sun_angle_max = 10.0
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = paint
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.95, 0.95)
	env.ambient_light_energy = 0.6
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


func add_practice_targets() -> void:
	target_body = Target.Body.PERSON
	_dummy_at(Vector3(-5.0, UP, -11.0), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(10.0, UP, -10.0), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(6.6, 0, 1.4), 1.65, 0.0, PI / 2)
	_dummy_at(Vector3(5.6, 0, -8.2), 1.65, 0.0, PI / 2)

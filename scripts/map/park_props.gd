extends "res://scripts/map/china_props.gd"
## ゆうやけランドの小物。作り方は props.gd と同じ。曲がった面と、光って見える部品(_lit)は china_props.gd のものを使う。

const CREAM := Color(0.86, 0.81, 0.7)
const AQUA := Color(0.24, 0.5, 0.52)
const CORAL := Color(0.72, 0.45, 0.36)     # 敵の赤と紛れないよう、くすませる
const MUSTARD := Color(0.83, 0.64, 0.31)
const PLUM := Color(0.37, 0.28, 0.43)
const PINKY := Color(0.82, 0.62, 0.62)
const IRON := Color(0.3, 0.32, 0.37)
const BULB := Color(1.0, 0.86, 0.55)
const CAR := Vector3(1.4, 0.9, 2.3)        # コースター1両の、幅、床からの壁の高さ、長さ
const CAR_FLOOR := 0.12                    # 車両の床の厚さ。レールの板から、乗り場の床までの段差
const DISC := 3.4                          # 回転木馬の床の半径


## まだ作っていなければ作り、make() に渡す名前を返す。ほかのマップの同じ名前の小物と混ざらないよう、頭に park/ を付ける
static func named(kind: String) -> String:
	var key := "park/" + kind
	if not _made.has(key):
		var part := kind.split(":")
		var build := new()
		build._rng.seed = hash(kind)
		build.callv("_" + part[0], Array(part.slice(1)).map(func(s: String) -> float: return float(s)))
		_made[key] = build._finish()
	return key


static func make(kind: String) -> Node3D:
	return Base.make(named(kind))


func bulb(at: Vector3, wide := 0.08) -> void:
	_lit = true
	box(at, Vector3.ONE * wide, BULB, Vector3.ZERO, false)
	_lit = false


## from から to まで、step おきに並ぶ電球
func bulbs(from: Vector3, to: Vector3, step := 0.4, wide := 0.07) -> void:
	var count := maxi(1, roundi(from.distance_to(to) / step))
	for i in count + 1:
		bulb(from.lerp(to, float(i) / count), wide)


## しま模様の四角錐の屋根。half は軒までの長さ、stripes は1辺のしまの数
func _canopy(half: Vector2, low: float, top: float, stripes: int, a: Color, b: Color) -> void:
	var tip := Vector3(0, top, 0)
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI / 2)
		var wide := half.x if side % 2 == 0 else half.y
		var deep := half.y if side % 2 == 0 else half.x
		for i in stripes:
			var p := turn * Vector3(lerpf(-wide, wide, float(i) / stripes), low, deep)
			var q := turn * Vector3(lerpf(-wide, wide, float(i + 1) / stripes), low, deep)
			var color := a if i % 2 == 0 else b
			quad(p, q, tip, tip, Vector3.UP, color)
			quad(p, q, tip, tip, Vector3.DOWN, color.darkened(0.15), false)
			box((p + q) / 2 + Vector3.DOWN * 0.12, turn.x.abs() * p.distance_to(q) + turn.z.abs() * 0.03 + Vector3.UP * 0.26, b if i % 2 == 0 else a, Vector3.ZERO, false)


# ---- 外の大きな物 ----

## サーカスのテント。四方が開いていて、中を通れる
func _tent() -> void:
	_canopy(Vector2(2.3, 2.3), 2.55, 4.1, 6, CORAL, CREAM)
	tube(Vector3(0, 4.3, 0), 0.03, 0.03, 0.6, IRON, Vector3.ZERO, false, 6)
	box(Vector3(0.25, 4.5, 0), Vector3(0.45, 0.2, 0.02), MUSTARD, Vector3.ZERO, false)
	for x: float in [-2.15, 2.15]:
		for z: float in [-2.15, 2.15]:
			tube(Vector3(x, 1.27, z), 0.06, 0.06, 2.54, CREAM, Vector3.ZERO, true, 8)
			ball(Vector3(x, 2.6, z), Vector3.ONE * 0.16, MUSTARD)
			rough(Vector3(x, 1.27, z), Vector3(0.14, 2.54, 0.14))


## 切符売り場。八角の小さな塔
func _booth() -> void:
	tube(Vector3(0, 0.1, 0), 1.25, 1.3, 0.2, IRON, Vector3(0, PI / 8, 0), true, 8)
	tube(Vector3(0, 0.6, 0), 1.15, 1.15, 0.8, AQUA, Vector3(0, PI / 8, 0), true, 8)
	tube(Vector3(0, 1.02, 0), 1.24, 1.24, 0.07, CREAM, Vector3(0, PI / 8, 0), true, 8)
	tube(Vector3(0, 1.6, 0), 1.1, 1.1, 1.1, PLUM.darkened(0.35), Vector3(0, PI / 8, 0), true, 8)
	tube(Vector3(0, 2.25, 0), 1.2, 1.2, 0.25, MUSTARD, Vector3(0, PI / 8, 0), true, 8)
	for i in 8:
		var turn := Basis(Vector3.UP, i * PI / 4)
		box(turn * Vector3(0, 1.6, 1.1).rotated(Vector3.UP, PI / 8), Vector3(0.1, 1.15, 0.1), CREAM, Vector3(0, i * PI / 4 + PI / 8, 0))
		box(turn * Vector3(0, 0.6, 1.07), Vector3(0.6, 0.5, 0.02), CREAM.darkened(0.1), Vector3(0, i * PI / 4, 0), false)
		bulb(turn * Vector3(0, 2.25, 1.14), 0.1)
		var a := turn * Vector3(0, 2.36, 1.55).rotated(Vector3.UP, PI / 8)
		var b := turn * Vector3(0, 2.36, 1.55).rotated(Vector3.UP, -PI / 8)
		quad(a, b, Vector3(0, 3.35, 0), Vector3(0, 3.35, 0), Vector3.UP, CORAL if i % 2 == 0 else CREAM)
		quad(a, b, Vector3(0, 2.36, 0), Vector3(0, 2.36, 0), Vector3.DOWN, PLUM)
	ball(Vector3(0, 3.4, 0), Vector3.ONE * 0.25, MUSTARD)
	rough(Vector3(0, 1.3, 0), Vector3(1.64, 2.6, 2.2))
	rough(Vector3(0, 1.3, 0), Vector3(2.2, 2.6, 1.64))


## 景品の並ぶ屋台。正面 +Z の台は乗り越えられる
func _stall() -> void:
	box(Vector3(0, 0.5, 0.85), Vector3(3.0, 1.0, 0.5), AQUA)
	box(Vector3(0, 1.03, 0.85), Vector3(3.1, 0.06, 0.62), CREAM)
	for i in 5:
		box(Vector3(-1.2 + i * 0.6, 0.5, 1.105), Vector3(0.3, 0.8, 0.012), CREAM, Vector3.ZERO, false)
	box(Vector3(0, 1.25, -0.95), Vector3(3.0, 2.5, 0.08), PLUM)
	for x: float in [-1.46, 1.46]:
		box(Vector3(x, 1.25, 1.02), Vector3(0.09, 2.5, 0.09), CREAM)
		box(Vector3(x, 1.25, -0.9), Vector3(0.09, 2.5, 0.16), CREAM)
	for row in 3:
		box(Vector3(0, 0.7 + row * 0.55, -0.74), Vector3(2.85, 0.03, 0.34), OAK)
		for i in 7:
			var at := Vector3(-1.2 + i * 0.4, 0.86 + row * 0.55, -0.72)
			var color: Color = [PINKY, MUSTARD, AQUA.lightened(0.3), CREAM, LIME][(i * 2 + row) % 5]
			ball(at, Vector3(0.22, 0.26, 0.2), color, Vector3.ZERO, true)  # ぬいぐるみ
			ball(at + Vector3(0, 0.2, 0.02), Vector3.ONE * 0.18, color)
			for ear: int in [-1, 1]:
				ball(at + Vector3(0.07 * ear, 0.29, 0.02), Vector3.ONE * 0.07, color.darkened(0.15))
	for i in 10:  # 日よけ
		var x0 := -1.65 + i * 0.33
		var color := MUSTARD if i % 2 == 0 else CREAM
		quad(Vector3(x0, 2.95, -1.0), Vector3(x0 + 0.33, 2.95, -1.0), Vector3(x0 + 0.33, 2.45, 1.5), Vector3(x0, 2.45, 1.5), Vector3.UP, color)
		quad(Vector3(x0, 2.94, -1.0), Vector3(x0 + 0.33, 2.94, -1.0), Vector3(x0 + 0.33, 2.44, 1.5), Vector3(x0, 2.44, 1.5), Vector3.DOWN, color.darkened(0.2), false)
		box(Vector3(x0 + 0.165, 2.36, 1.5), Vector3(0.33, 0.2, 0.02), color, Vector3.ZERO, false)
	bulbs(Vector3(-1.5, 2.42, 1.53), Vector3(1.5, 2.42, 1.53), 0.33, 0.06)
	rough(Vector3(0, 0.53, 0.85), Vector3(3.1, 1.06, 0.6))
	rough(Vector3(0, 1.25, -0.8), Vector3(3.0, 2.5, 0.4))
	for x: float in [-1.46, 1.46]:
		rough(Vector3(x, 1.25, 1.02), Vector3(0.1, 2.5, 0.1))


## ポップコーンの車
func _popcorn() -> void:
	box(Vector3(0, 0.72, 0), Vector3(1.7, 0.75, 0.85), CORAL)
	box(Vector3(0, 1.12, 0), Vector3(1.8, 0.06, 0.95), CREAM)
	box(Vector3(0, 0.72, 0.43), Vector3(1.3, 0.5, 0.012), CREAM, Vector3.ZERO, false)
	box(Vector3(0, 2.1, 0), Vector3(1.9, 0.1, 1.05), CORAL)
	_canopy(Vector2(1.0, 0.6), 2.15, 2.6, 6, MUSTARD, CREAM)
	for x: float in [-0.8, 0.8]:
		for z: float in [-0.38, 0.38]:
			box(Vector3(x, 1.6, z), Vector3(0.05, 0.95, 0.05), MUSTARD)
		tube(Vector3(x * 0.72, 0.35, 0.47), 0.35, 0.35, 0.05, MUSTARD, Vector3(PI / 2, 0, 0), true, 16)
		tube(Vector3(x * 0.72, 0.35, 0.49), 0.28, 0.28, 0.05, IRON, Vector3(PI / 2, 0, 0), false, 16)
		tube(Vector3(x * 0.72, 0.35, -0.47), 0.35, 0.35, 0.05, MUSTARD, Vector3(PI / 2, 0, 0), true, 16)
	for i in 34:  # はじけたコーン
		ball(Vector3(_rng.randf_range(-0.7, 0.7), 1.2 + _rng.randf() * 0.24, _rng.randf_range(-0.32, 0.32)), Vector3.ONE * _rng.randf_range(0.13, 0.2), Color(0.95, 0.9, 0.72).darkened(_rng.randf() * 0.1))
	box(Vector3(0, 1.28, 0), Vector3(1.5, 0.25, 0.7), Color(0.9, 0.85, 0.66))
	bulbs(Vector3(-0.9, 2.1, 0.54), Vector3(0.9, 2.1, 0.54), 0.3, 0.05)
	rough(Vector3(0, 0.72, 0), Vector3(1.8, 1.44, 1.0))


## 風船の束。見た目だけ
func _balloons() -> void:
	for i in 9:
		var at := Vector3(sin(i * 2.4) * 0.28 * sqrt(i), 1.9 + (i % 3) * 0.3 - i * 0.03, cos(i * 2.4) * 0.28 * sqrt(i))
		ball(at, Vector3(0.36, 0.44, 0.36), [CORAL, MUSTARD, AQUA.lightened(0.2), PINKY, CREAM][i % 5])
		tube(at * Vector3(0.5, 0.45, 0.5) + Vector3.UP * 0.05, 0.006, 0.006, at.y, CREAM, Vector3.ZERO, false, 4)
	tube(Vector3(0, 0.12, 0), 0.16, 0.2, 0.24, PLUM, Vector3.ZERO, false, 8)


## ティーカップ。しゃがむと隠れられる
func _teacup(tint := 0.0) -> void:
	var color: Color = [AQUA, MUSTARD, PINKY][int(tint)]
	tube(Vector3(0, 0.05, 0), 1.0, 1.05, 0.1, CREAM, Vector3.ZERO, true, 18)
	tube(Vector3(0, 0.14, 0), 0.5, 0.95, 0.1, color, Vector3.ZERO, true, 18)
	tube(Vector3(0, 0.66, 0), 0.82, 0.5, 0.95, color, Vector3.ZERO, true, 18)
	tube(Vector3(0, 1.14, 0), 0.86, 0.84, 0.08, CREAM, Vector3.ZERO, true, 18)
	tube(Vector3(0, 1.185, 0), 0.72, 0.72, 0.02, PLUM, Vector3.ZERO, false, 18)
	tube(Vector3(0, 1.24, 0), 0.2, 0.05, 0.12, MUSTARD, Vector3.ZERO, false, 10)
	for i in 9:
		ball(Vector3(sin(i * TAU / 9) * 0.74, 0.78, cos(i * TAU / 9) * 0.74), Vector3(0.17, 0.2, 0.17), CREAM)
	for i in 5:  # 取っ手
		var a := -PI / 2 + i * PI / 4
		box(Vector3(0.78 + cos(a) * 0.24, 0.72 + sin(a) * 0.26, 0), Vector3(0.1, 0.22, 0.1), CREAM, Vector3(0, 0, a))
	rough(Vector3(0, 0.6, 0), Vector3(1.3, 1.19, 1.3))


## 点検中の観覧車のゴンドラ。大きな遮蔽
func _gondola() -> void:
	tube(Vector3(0, 0.15, 0), 1.05, 0.8, 0.3, IRON, Vector3.ZERO, true, 12)
	tube(Vector3(0, 0.7, 0), 1.15, 1.05, 0.8, MUSTARD, Vector3.ZERO, true, 12)
	tube(Vector3(0, 1.45, 0), 1.05, 1.12, 0.75, PLUM.darkened(0.3), Vector3.ZERO, true, 12)
	tube(Vector3(0, 1.9, 0), 1.2, 1.2, 0.16, CREAM, Vector3.ZERO, true, 12)
	tube(Vector3(0, 2.25, 0), 0.25, 1.18, 0.55, MUSTARD, Vector3.ZERO, true, 12)
	tube(Vector3(0, 2.6, 0), 0.07, 0.07, 0.3, IRON, Vector3.ZERO, true, 8)
	for i in 6:
		box(Vector3(sin(i * PI / 3) * 1.1, 1.45, cos(i * PI / 3) * 1.1), Vector3(0.1, 0.8, 0.1), CREAM, Vector3(0, i * PI / 3, 0))
	rough(Vector3(0, 1.25, 0), Vector3(1.8, 2.5, 1.8))


## 看板つきの塀。長さ long、高さ 2.5
func _fence(long: float) -> void:
	box(Vector3(0, 1.2, 0), Vector3(long, 2.4, 0.16), PLUM.lightened(0.12))
	box(Vector3(0, 0.15, 0), Vector3(long + 0.04, 0.3, 0.24), IRON)
	box(Vector3(0, 2.45, 0), Vector3(long + 0.06, 0.1, 0.26), MUSTARD)
	var count := maxi(2, roundi(long / 0.5))
	for i in count:
		var at := -long / 2 + (i + 0.5) * long / count
		for side: int in [-1, 1]:
			box(Vector3(at, 1.15, 0.085 * side), Vector3(long / count * 0.5, 1.7, 0.012), CREAM.darkened(0.06) if i % 2 == 0 else AQUA, Vector3.ZERO, false)
	bulbs(Vector3(-long / 2 + 0.15, 2.56, 0), Vector3(long / 2 - 0.15, 2.56, 0), 0.5)
	rough(Vector3(0, 1.25, 0), Vector3(long, 2.5, 0.24))


## 園の入口の門。文字は arena_park.gd が付ける
func _gate() -> void:
	for side: int in [-1, 1]:
		box(Vector3(2.5 * side, 1.5, 0), Vector3(0.7, 3.0, 0.7), AQUA)
		box(Vector3(2.5 * side, 0.2, 0), Vector3(0.84, 0.4, 0.84), IRON)
		box(Vector3(2.5 * side, 2.9, 0), Vector3(0.84, 0.14, 0.84), CREAM)
		for face: int in [-1, 1]:
			for x: float in [-0.25, 0.25]:
				bulbs(Vector3(2.5 * side + x, 0.6, 0.37 * face), Vector3(2.5 * side + x, 2.7, 0.37 * face), 0.42, 0.06)
		rough(Vector3(2.5 * side, 1.5, 0), Vector3(0.76, 3.0, 0.76))
	box(Vector3(0, 3.15, 0), Vector3(5.7, 0.5, 0.3), PLUM)
	for i in 13:  # 半円の光の輪
		var a := i * PI / 12
		box(Vector3(cos(a) * 1.9, 3.4 + sin(a) * 0.75, 0), Vector3(0.3, 0.5, 0.2), MUSTARD if i % 2 == 0 else CORAL, Vector3(0, 0, a), false)
		bulb(Vector3(cos(a) * 1.9, 3.4 + sin(a) * 0.75, 0.12))
		bulb(Vector3(cos(a) * 1.9, 3.4 + sin(a) * 0.75, -0.12))


## コースターを支える柱。上の板まで届く
func _pylon(tall: float) -> void:
	tube(Vector3(0, tall / 2, 0), 0.13, 0.13, tall, CREAM, Vector3.ZERO, true, 10)
	box(Vector3(0, 0.12, 0), Vector3(0.5, 0.24, 0.5), IRON)
	box(Vector3(0, tall - 0.08, 0), Vector3(1.3, 0.1, 0.12), CREAM)
	for side: int in [-1, 1]:
		box(Vector3(0.32 * side, tall - 0.34, 0), Vector3(0.08, 0.75, 0.08), CREAM, Vector3(0, 0, -0.85 * side), false)
	for y: float in [0.9, 1.5]:
		tube(Vector3(0, y, 0), 0.14, 0.14, 0.25, CORAL, Vector3.ZERO, false, 10)
	rough(Vector3(0, tall / 2, 0), Vector3(0.26, tall, 0.26))


# ---- 乗り物 ----

## コースターの車両。前は -Z。左(-X、輪の内側)に壁があり、右は開いている。end: -1=先頭 1=最後尾 0=間
func _car(end: float) -> void:
	var half := CAR / 2
	box(Vector3(0, CAR_FLOOR / 2, 0), Vector3(CAR.x, CAR_FLOOR, CAR.z), IRON, Vector3.ZERO, false)
	box(Vector3(0.05, CAR_FLOOR + 0.003, 0), Vector3(CAR.x - 0.14, 0.01, CAR.z - 0.1), OAK.darkened(0.15), Vector3.ZERO, false)
	box(Vector3(-half.x + 0.04, CAR_FLOOR + half.y, 0), Vector3(0.08, CAR.y, CAR.z), CORAL, Vector3.ZERO, false)
	box(Vector3(-half.x + 0.04, CAR_FLOOR + CAR.y, 0), Vector3(0.12, 0.06, CAR.z + 0.02), MUSTARD, Vector3.ZERO, false)
	box(Vector3(-half.x - 0.005, 0.62, 0), Vector3(0.012, 0.2, CAR.z), CREAM, Vector3.ZERO, false)
	bulbs(Vector3(-half.x - 0.02, 0.4, -half.z + 0.2), Vector3(-half.x - 0.02, 0.4, half.z - 0.2), 0.38, 0.06)
	for z: float in [-0.75, 0.75]:
		for x: float in [-0.5, 0.5]:
			tube(Vector3(x, 0.03, z), 0.11, 0.11, 0.1, MUSTARD, Vector3(0, 0, PI / 2), false, 10)
	if end == 0.0:
		return
	var z := (half.z - 0.04) * end
	box(Vector3(0, CAR_FLOOR + half.y, z), Vector3(CAR.x, CAR.y, 0.08), CORAL, Vector3.ZERO, false)
	box(Vector3(0, CAR_FLOOR + CAR.y, z), Vector3(CAR.x + 0.02, 0.06, 0.12), MUSTARD, Vector3.ZERO, false)
	var nose := half.z * end
	ball(Vector3(0, 0.62, nose), Vector3(1.1, 0.75, 0.5), MUSTARD)
	for x: float in [-0.35, 0.35]:
		_lit = true
		ball(Vector3(x, 0.7, nose + 0.2 * end), Vector3.ONE * 0.16, BULB)
		_lit = false


## 回転木馬の床、真ん中の柱、屋根。当たり判定は park_carousel.gd
func _carousel() -> void:
	for i in 16:  # 床の放射もよう
		var a := Vector3(sin(i * TAU / 16), 0, cos(i * TAU / 16))
		var b := Vector3(sin((i + 1) * TAU / 16), 0, cos((i + 1) * TAU / 16))
		var up := Vector3.UP * 0.053
		quad(a * 0.8 + up, b * 0.8 + up, b * DISC + up, a * DISC + up, Vector3.UP, [OAK, OAK.darkened(0.16)][i % 2], false)
		quad(a * DISC, b * DISC, b * DISC + up, a * DISC + up, a + b, MUSTARD, false)
		var color := CORAL if i % 2 == 0 else CREAM
		quad(a * 3.72 + Vector3.UP * 3.05, b * 3.72 + Vector3.UP * 3.05, Vector3.UP * 4.35, Vector3.UP * 4.35, Vector3.UP, color, false)
		quad(a * 3.72 + Vector3.UP * 3.05, b * 3.72 + Vector3.UP * 3.05, Vector3.UP * 3.05, Vector3.UP * 3.05, Vector3.DOWN, PLUM.lightened(0.25), false)
		quad(a * 3.74 + Vector3.UP * 2.78, b * 3.74 + Vector3.UP * 2.78, b * 3.74 + Vector3.UP * 3.08, a * 3.74 + Vector3.UP * 3.08, a + b, MUSTARD if i % 2 == 0 else AQUA, false)
		quad(a * 3.72 + Vector3.UP * 2.78, b * 3.72 + Vector3.UP * 2.78, b * 3.72 + Vector3.UP * 3.08, a * 3.72 + Vector3.UP * 3.08, -a - b, CREAM, false)
		bulb(a * 3.73 + Vector3.UP * 2.9, 0.1)
		bulb((a + b) / 2 * 2.3 + Vector3.UP * 3.02)
	tube(Vector3(0, 1.55, 0), 0.9, 0.9, 3.0, CREAM, Vector3.ZERO, false, 12)
	for i in 6:  # 柱の飾り鏡と枠
		var turn := Vector3(0, i * PI / 3, 0)
		var way := Basis.from_euler(turn) * Vector3.BACK
		box(way * 0.88 + Vector3.UP * 1.6, Vector3(0.62, 1.7, 0.04), Color(0.55, 0.66, 0.7), turn, false)
		box(way * 0.87 + Vector3.UP * 2.55, Vector3(0.75, 0.14, 0.08), MUSTARD, turn, false)
		box(way * 0.87 + Vector3.UP * 0.62, Vector3(0.75, 0.3, 0.08), CORAL, turn, false)
		bulb(way * 0.95 + Vector3.UP * 2.55, 0.09)
	ball(Vector3(0, 4.4, 0), Vector3.ONE * 0.35, MUSTARD)
	tube(Vector3(0, 4.8, 0), 0.02, 0.03, 0.6, MUSTARD, Vector3.ZERO, false, 6)


## 木馬。-Z を向く。柱は天井まで
func _horse(tint := 0.0) -> void:
	var coat: Color = [CREAM, Color(0.56, 0.53, 0.68), Color(0.5, 0.6, 0.62)][int(tint)]
	var mane: Color = [MUSTARD, CREAM, CREAM][int(tint)]
	tube(Vector3(0, 1.5, 0), 0.03, 0.03, 3.4, MUSTARD, Vector3.ZERO, true, 8)
	ball(Vector3(0, 0.98, 0), Vector3(0.44, 0.5, 1.15), coat, Vector3.ZERO, true)
	ball(Vector3(0, 1.04, -0.42), Vector3(0.38, 0.48, 0.45), coat, Vector3.ZERO, true)
	ball(Vector3(0, 1.05, 0.42), Vector3(0.44, 0.5, 0.46), coat, Vector3.ZERO, true)
	box(Vector3(0, 1.38, -0.58), Vector3(0.2, 0.62, 0.3), coat, Vector3(-0.5, 0, 0))
	box(Vector3(0, 1.66, -0.86), Vector3(0.18, 0.22, 0.44), coat, Vector3(-0.45, 0, 0))
	for i in 6:
		ball(Vector3(0, 1.14 + i * 0.12, -0.34 - i * 0.055), Vector3(0.1, 0.2, 0.2), mane)
	for side: int in [-1, 1]:
		ball(Vector3(0.06 * side, 1.84, -0.7), Vector3(0.06, 0.16, 0.06), coat)
		for z: float in [-0.5, 0.5]:
			box(Vector3(0.13 * side, 0.65, z), Vector3(0.11, 0.5, 0.13), coat, Vector3(0.5 * signf(z), 0, 0))
			box(Vector3(0.13 * side, 0.38, z - 0.05 + 0.1 * signf(-z)), Vector3(0.09, 0.3, 0.1), coat.darkened(0.1), Vector3(-0.7 * signf(z), 0, 0))
	box(Vector3(0, 1.2, 0.04), Vector3(0.46, 0.12, 0.5), CORAL)
	box(Vector3(0, 1.0, 0.04), Vector3(0.48, 0.34, 0.36), AQUA)
	box(Vector3(0, 1.3, 0.26), Vector3(0.34, 0.12, 0.1), MUSTARD)
	ball(Vector3(0, 0.95, 0.72), Vector3(0.14, 0.55, 0.2), mane, Vector3(0.4, 0, 0))
	rough(Vector3(0, 1.0, -0.05), Vector3(0.44, 1.1, 1.3))


## 白鳥の馬車。しゃがむと隠れられる。床から離れない
func _swan() -> void:
	box(Vector3(0, 0.62, 0), Vector3(0.9, 1.0, 1.5), CREAM)
	box(Vector3(0, 1.14, 0), Vector3(0.98, 0.08, 1.58), MUSTARD)
	for side: int in [-1, 1]:
		for i in 3:
			ball(Vector3(0.46 * side, 0.75 - i * 0.13, -0.15 + i * 0.28), Vector3(0.12, 0.5, 0.75), CREAM.lightened(0.15 - i * 0.05), Vector3(0.5, 0, 0))
	for i in 7:  # 首
		ball(Vector3(0, 0.75 + i * 0.13, -0.82 - sin(i * 0.55) * 0.12), Vector3(0.22, 0.24, 0.24), CREAM.lightened(0.1))
	ball(Vector3(0, 1.64, -0.95), Vector3(0.2, 0.2, 0.34), CREAM.lightened(0.1))
	box(Vector3(0, 1.61, -1.14), Vector3(0.09, 0.06, 0.14), MUSTARD, Vector3.ZERO, false)
	rough(Vector3(0, 0.6, 0), Vector3(0.98, 1.18, 1.58))


# ---- 建物の中 ----

func _arcade(tint := 0.0) -> void:
	var color: Color = [AQUA, PLUM, MUSTARD][int(tint)]
	box(Vector3(0, 0.5, 0), Vector3(0.75, 1.0, 0.8), color)
	box(Vector3(0, 1.4, -0.12), Vector3(0.75, 0.85, 0.55), color)
	box(Vector3(0, 1.88, -0.02), Vector3(0.75, 0.22, 0.75), color.lightened(0.15))
	box(Vector3(0, 1.02, 0.28), Vector3(0.72, 0.06, 0.36), DARK, Vector3(0.18, 0, 0))
	box(Vector3(0, 1.43, 0.165), Vector3(0.6, 0.55, 0.02), DARK)
	_lit = true
	box(Vector3(0, 1.88, 0.36), Vector3(0.62, 0.15, 0.01), BULB.darkened(0.1), Vector3.ZERO, false)
	for i in 9:
		box(Vector3(-0.22 + (i % 5) * 0.11, 1.28 + (i * 5 % 7) * 0.055, 0.178), Vector3(0.05, 0.035, 0.004), [Color(0.4, 0.8, 0.75), Color(0.9, 0.75, 0.4), Color(0.8, 0.6, 0.8)][i % 3], Vector3.ZERO, false)
	_lit = false
	ball(Vector3(-0.2, 1.12, 0.28), Vector3.ONE * 0.07, MUSTARD)
	rough(Vector3(0, 1.0, 0), Vector3(0.75, 2.0, 0.84))


## 射的の的の棚。見た目と、撃ち抜けない遮蔽
func _targets() -> void:
	box(Vector3(0, 1.1, -0.1), Vector3(3.2, 2.2, 0.1), PLUM)
	box(Vector3(0, 2.25, 0), Vector3(3.3, 0.14, 0.4), MUSTARD)
	for row in 3:
		box(Vector3(0, 0.35 + row * 0.62, 0.08), Vector3(3.2, 0.14, 0.26), CREAM if row % 2 == 0 else AQUA)
		for i in 6:
			var at := Vector3(-1.3 + i * 0.52 + 0.12 * (row % 2), 0.62 + row * 0.62, 0.06)
			for k in 3:
				tube(at + Vector3.BACK * 0.012 * k, 0.17 - 0.055 * k, 0.17 - 0.055 * k, 0.03, [CREAM, CORAL, MUSTARD][k], Vector3(PI / 2, 0, 0), k == 0, 12)
	bulbs(Vector3(-1.5, 2.25, 0.21), Vector3(1.5, 2.25, 0.21), 0.3, 0.06)
	rough(Vector3(0, 1.12, 0), Vector3(3.2, 2.24, 0.4))


## 低い台。上に射的の銃とコルクが並ぶ
func _long_counter(long: float) -> void:
	box(Vector3(0, 0.48, 0), Vector3(long, 0.96, 0.5), AQUA)
	box(Vector3(0, 0.99, 0), Vector3(long + 0.08, 0.06, 0.6), OAK)
	for i in roundi(long / 0.6):
		for side: int in [-1, 1]:
			box(Vector3(-long / 2 + 0.3 + i * 0.6, 0.48, 0.256 * side), Vector3(0.3, 0.75, 0.012), CREAM, Vector3.ZERO, false)
	for i in int(long / 1.1):
		var at := Vector3(-long / 2 + 0.6 + i * 1.1, 1.05, 0)
		box(at, Vector3(0.7, 0.04, 0.05), WALNUT, Vector3(0, 0.25, 0))
		box(at + Vector3(0.33, -0.01, -0.09), Vector3(0.22, 0.05, 0.08), WALNUT, Vector3(0, 0.25, 0))
	rough(Vector3(0, 0.51, 0), Vector3(long, 1.02, 0.56))


## 乗り場の、並ぶ人のための柵。乗り越えられる
func _barrier(long: float) -> void:
	for x: float in [-long / 2, 0, long / 2]:
		tube(Vector3(x, 0.5, 0), 0.035, 0.035, 1.0, MUSTARD, Vector3.ZERO, true, 8)
		ball(Vector3(x, 1.02, 0), Vector3.ONE * 0.1, MUSTARD)
	for y: float in [0.45, 0.9]:
		box(Vector3(0, y, 0), Vector3(long, 0.06, 0.04), CREAM)
	box(Vector3(0, 0.67, 0), Vector3(long - 0.1, 0.3, 0.02), AQUA)
	rough(Vector3(0, 0.5, 0), Vector3(long, 0.98, 0.1))


func _suitcase() -> void:
	for i in 3:
		box(Vector3(0.05 * (i - 1), 0.2 + i * 0.34, 0), Vector3(1.0 - i * 0.14, 0.32, 0.55 - i * 0.05), [WALNUT, AQUA.darkened(0.15), CORAL.darkened(0.15)][i], Vector3(0, 0.12 * (i - 1), 0))
		for x: float in [-0.25, 0.25]:
			box(Vector3(x + 0.05 * (i - 1), 0.2 + i * 0.34, 0), Vector3(0.05, 0.335, 0.57 - i * 0.05), MUSTARD, Vector3(0, 0.12 * (i - 1), 0))
	rough(Vector3(0, 0.53, 0), Vector3(1.0, 1.06, 0.56))


func _lamp_round() -> void:
	tube(Vector3(0, -0.15, 0), 0.015, 0.015, 0.3, IRON, Vector3.ZERO, false, 6)
	_lit = true
	ball(Vector3(0, -0.4, 0), Vector3.ONE * 0.3, BULB)
	_lit = false
	tube(Vector3(0, -0.28, 0), 0.1, 0.2, 0.1, MUSTARD, Vector3.ZERO, false, 10)


# ---- 遠景。見た目だけ ----

## 観覧車の輪。ゴンドラは arena_park.gd が回す
func _big_wheel(r: float) -> void:
	for side: int in [-1, 1]:
		for i in 24:
			var a := i * TAU / 24
			var b := (i + 1) * TAU / 24
			var at := Vector3(cos(a + PI / 24), sin(a + PI / 24), 0) * r
			box(at + Vector3.BACK * 0.8 * side, Vector3(0.22, r * TAU / 24 + 0.05, 0.22), CREAM, Vector3(0, 0, (a + b) / 2), false)
			bulb(Vector3(cos(a) * r, sin(a) * r, 1.0 * side), 0.34)
			if i % 2 == 0:
				box(Vector3(cos(a), sin(a), 0) * r / 2 + Vector3.BACK * 0.8 * side, Vector3(0.1, r, 0.1), AQUA.lightened(0.25), Vector3(0, 0, a - PI / 2), false)
				bulb(Vector3(cos(a) * r * 0.6, sin(a) * r * 0.6, 0.9 * side), 0.26)
	tube(Vector3.ZERO, 1.0, 1.0, 2.4, MUSTARD, Vector3(PI / 2, 0, 0), false)


func _wheel_legs(tall: float) -> void:
	for side: int in [-1, 1]:
		for x: int in [-1, 1]:
			var long := Vector2(tall * 0.38, tall).length()
			box(Vector3(tall * 0.19 * x, tall / 2, 1.4 * side), Vector3(0.45, long, 0.45), CREAM, Vector3(0, 0, atan(0.38) * x), false)


func _far_gondola() -> void:
	tube(Vector3(0, -1.2, 0), 0.9, 0.7, 0.9, WHITE, Vector3.ZERO, false, 8)
	tube(Vector3(0, -0.55, 0), 0.75, 0.75, 0.5, Color(0.5, 0.5, 0.55), Vector3.ZERO, false, 8)
	tube(Vector3(0, -0.15, 0), 0.15, 0.95, 0.4, WHITE, Vector3.ZERO, false, 8)


## 園の外まで続く、大きなコースターの山と、テントの屋根
func _skyline() -> void:
	var last := Vector3.ZERO
	for i in 61:
		var x := -48 + i * 1.6
		var y := 5.5 + 5.0 * sin(i * 0.31) + 3.0 * sin(i * 0.13 + 1.0)
		var at := Vector3(x, y, -2.0 * sin(i * 0.2))
		if i > 0:
			var way := at - last
			var turn := Basis.looking_at(way).get_euler()
			for side: float in [-0.6, 0.6]:
				box((at + last) / 2 + Basis.from_euler(turn) * Vector3(side, 0, 0), Vector3(0.18, 0.18, way.length() + 0.05), CORAL, turn, false)
			box((at + last) / 2 - Vector3.UP * 0.3, Vector3(0.3, 0.3, way.length() + 0.05), CREAM, turn, false)
		if i % 3 == 0:
			for side: float in [-1.0, 1.0]:
				box(Vector3(x, y / 2 - 1.5, at.z + side), Vector3(0.18, y + 3, 0.18), CREAM.darkened(0.1), Vector3.ZERO, false)
		last = at
	for each: Array in [[-38, 6, 3.5, 7.0, PLUM], [-20, 9, 5.0, 10.0, AQUA], [22, 8, 4.5, 8.5, CORAL], [40, 7, 4.0, 9.5, PLUM]]:
		for i in 12:
			var a := Vector3(sin(i * TAU / 12), 0, cos(i * TAU / 12)) * float(each[1]) * 0.8
			var b := Vector3(sin((i + 1) * TAU / 12), 0, cos((i + 1) * TAU / 12)) * float(each[1]) * 0.8
			var root := Vector3(each[0], -1, 9)
			var color: Color = each[4] if i % 2 == 0 else CREAM
			quad(root + a + Vector3.UP * each[2], root + b + Vector3.UP * each[2], root + Vector3.UP * each[3], root + Vector3.UP * each[3], Vector3.UP, color, false)
			quad(root + a * 0.95, root + b * 0.95, root + b * 0.95 + Vector3.UP * each[2], root + a * 0.95 + Vector3.UP * each[2], a + b, color.darkened(0.12), false)


## 垂れ幕をつり上げている、大きな風船。弾が当たる
func _float_balloons() -> void:
	for i in 7:
		var at := Vector3(0.18 * (i % 2 * 2 - 1), 0.75 + 0.28 * (i % 3 % 2), -2.1 + i * 0.7)
		ball(at, Vector3(0.82, 0.96, 0.82), [MUSTARD, PINKY, AQUA.lightened(0.25), CREAM][i % 4], Vector3.ZERO, true)
		tube(Vector3(at.x / 2, at.y / 2 - 0.1, at.z), 0.008, 0.008, at.y - 0.3, CREAM, Vector3.ZERO, false, 4)


## 垂れ幕のひもが付いた柱
func _rope_post() -> void:
	tube(Vector3(0, 1.36, 0), 0.06, 0.07, 2.72, CREAM, Vector3.ZERO, true, 8)
	box(Vector3(0, 0.08, 0), Vector3(0.3, 0.16, 0.3), IRON)
	for side: int in [-1, 1]:
		tube(Vector3(0.1 * side, 1.9, 0), 0.012, 0.012, 1.3, MUSTARD, Vector3.ZERO, false, 5)
		ball(Vector3(0.1 * side, 1.22, 0), Vector3(0.1, 0.16, 0.1), CORAL)
	rough(Vector3(0, 1.36, 0), Vector3(0.16, 2.72, 0.16))


## 顔をはめて写真を撮る板。人の背より高い遮蔽
func _photo_board() -> void:
	box(Vector3(0, 1.1, 0), Vector3(1.9, 2.2, 0.12), CREAM)
	box(Vector3(0, 2.24, 0), Vector3(2.0, 0.1, 0.2), MUSTARD)
	box(Vector3(0, 0.08, 0), Vector3(2.0, 0.16, 0.5), IRON)
	for side: int in [-1, 1]:
		for who: int in [-1, 1]:
			var at := Vector3(0.45 * who, 0, 0.065 * side)
			tube(at + Vector3.UP * 1.55, 0.2, 0.2, 0.02, PLUM.darkened(0.4), Vector3(PI / 2, 0, 0), false)
			box(at + Vector3.UP * 0.75, Vector3(0.62, 1.1, 0.03), AQUA if who == 1 else CORAL, Vector3.ZERO, false)
			for ear: int in [-1, 1]:
				box(at + Vector3(0.13 * ear, 1.85, 0), Vector3(0.1, 0.3, 0.02), PINKY if who == 1 else MUSTARD, Vector3(0, 0, -0.15 * ear), false)
		bulbs(Vector3(-0.9, 2.24, 0.11 * side), Vector3(0.9, 2.24, 0.11 * side), 0.3, 0.06)
	rough(Vector3(0, 1.12, 0), Vector3(1.9, 2.24, 0.3))

extends "res://scripts/map/park_props.gd"
## 砂の街の小物。作り方は props.gd と同じ。

const SANDSTONE := Color(0.7, 0.61, 0.47)
const STUCCO := Color(0.76, 0.69, 0.56)
const SHADE := Color(0.5, 0.42, 0.32)
const OLIVE := Color(0.36, 0.4, 0.28)
const JAR := Color(0.55, 0.42, 0.3)
const CLOTH := Color(0.28, 0.45, 0.5)


static func named(kind: String) -> String:
	var key := "sand/" + kind
	if not _made.has(key):
		var part := kind.split(":")
		var build := new()
		build._rng.seed = hash(kind)
		build.callv("_" + part[0], Array(part.slice(1)).map(func(s: String) -> float: return float(s)))
		_made[key] = build._finish()
	return key


static func make(kind: String) -> Node3D:
	return Base.make(named(kind))


## 出入口の上のアーチ。高さ2.2mから3mまで。弾は見えている形に当たる
func _arch(wide: float) -> void:
	var count := 24
	for i in count:
		var u := ((i + 0.5) / count) * 2.0 - 1.0
		var low := 2.2 + 0.8 * sqrt(1.0 - u * u)
		if low < 2.99:
			box(Vector3(u * wide / 2, (low + 3.0) / 2, 0), Vector3(wide / count + 0.002, 3.0 - low, 0.44), SANDSTONE)
	for side: int in [-1, 1]:  # 石の縁取り
		box(Vector3((wide / 2 + 0.12) * side, 1.1, 0), Vector3(0.24, 2.2, 0.46), SANDSTONE, Vector3.ZERO, false)


## 木箱の縁。見た目だけ
func _crate_frame(tall: float, wide: float) -> void:
	var dark := Color(0.38, 0.2, 0.1)
	var e := wide / 2
	for a: int in [-1, 1]:
		for b: int in [-1, 1]:
			box(Vector3(a * e, tall / 2, b * e), Vector3(0.09, tall + 0.02, 0.09), dark, Vector3.ZERO, false)
		for y: float in [0.05, tall - 0.04]:
			box(Vector3(a * e, y, 0), Vector3(0.07, 0.1, wide), dark, Vector3.ZERO, false)
			box(Vector3(0, y, a * e), Vector3(wide, 0.1, 0.07), dark, Vector3.ZERO, false)


func _barrel() -> void:
	tube(Vector3(0, 0.5, 0), 0.34, 0.34, 1.0, OLIVE, Vector3.ZERO, true, 14)
	for y: float in [0.03, 0.35, 0.67, 0.99]:
		tube(Vector3(0, y, 0), 0.36, 0.36, 0.05, OLIVE.darkened(0.35), Vector3.ZERO, false, 14)
	rough(Vector3(0, 0.51, 0), Vector3(0.62, 1.02, 0.62))


## 広場の真ん中の井戸。立てば上から撃て、しゃがめば隠れられる
func _well() -> void:
	tube(Vector3(0, 0.55, 0), 0.95, 1.0, 1.1, SANDSTONE, Vector3.ZERO, true, 12)
	tube(Vector3(0, 1.14, 0), 1.06, 1.06, 0.12, STUCCO, Vector3.ZERO, true, 12)
	tube(Vector3(0, 1.205, 0), 0.72, 0.72, 0.012, Color(0.14, 0.26, 0.3), Vector3.ZERO, false, 12)
	for row in 3:
		tube(Vector3(0, 0.25 + row * 0.27, 0), 1.0, 1.0, 0.02, SHADE, Vector3.ZERO, false, 12)
	rough(Vector3(0, 0.6, 0), Vector3(1.96, 1.2, 1.0))
	rough(Vector3(0, 0.6, 0), Vector3(1.0, 1.2, 1.96))
	rough(Vector3(0, 0.6, 0), Vector3(1.55, 1.2, 1.55))


func _pot() -> void:
	tube(Vector3(0, 0.25, 0), 0.3, 0.17, 0.5, JAR, Vector3.ZERO, true, 12)
	tube(Vector3(0, 0.6, 0), 0.16, 0.3, 0.2, JAR, Vector3.ZERO, true, 12)
	tube(Vector3(0, 0.73, 0), 0.2, 0.17, 0.07, JAR.darkened(0.2), Vector3.ZERO, true, 12)
	rough(Vector3(0, 0.38, 0), Vector3(0.5, 0.76, 0.5))


## 土のう。長さ2m、腰の高さ
func _sandbags() -> void:
	for row in 4:
		for i in 5 - row % 2:
			ball(Vector3(-0.8 + (i + 0.5 * (row % 2)) * 0.4, 0.14 + row * 0.25, 0), Vector3(0.46, 0.34, 0.62), SANDSTONE.darkened(0.08 * ((i + row) % 3)), Vector3.ZERO, true)
	box(Vector3(0, 0.5, 0), Vector3(1.7, 0.95, 0.4), SHADE)
	rough(Vector3(0, 0.52, 0), Vector3(1.95, 1.04, 0.56))


func _palm() -> void:
	var at := Vector3.ZERO
	for i in 7:
		var next := at + Vector3(0.05 * i, 0.8, 0.02 * i)
		_limb(at, next, 0.16 - i * 0.01, WALNUT.lightened(0.15))
		at = next
	for i in 11:
		var yaw := i * TAU / 11 + _rng.randf_range(-0.15, 0.15)
		var way := Vector3(cos(yaw), 0, sin(yaw))
		ball(at + way * 0.7 + Vector3.UP * 0.12, Vector3(1.6, 0.05, 0.36), LEAF, Vector3(0, -yaw, 0.15))
		ball(at + way * 1.75 + Vector3.DOWN * 0.3, Vector3(1.3, 0.05, 0.28), LEAF.darkened(0.12), Vector3(0, -yaw, -0.75))
	rough(Vector3(0.1, 1.5, 0), Vector3(0.36, 3.0, 0.36))


## 壁から張った日よけ。-Z の端が壁。見た目だけ
func _awning(wide: float) -> void:
	var count := roundi(wide / 0.4)
	for i in count:
		var x := lerpf(-wide / 2, wide / 2, (i + 0.5) / count)
		box(Vector3(x, 2.95, 0.6), Vector3(wide / count, 0.03, 1.3), CLOTH if i % 2 == 0 else CREAM, Vector3(0.28, 0, 0), false)
		box(Vector3(x, 2.66, 1.22), Vector3(wide / count, 0.24, 0.02), CREAM if i % 2 == 0 else CLOTH, Vector3.ZERO, false)


## 窓のある家の上の階。塀の外に見えるだけ
func _houses() -> void:
	for i in 10:
		var wide := _rng.randf_range(5.5, 8.0)
		var tall := _rng.randf_range(5.5, 9.5)
		var at := Vector3(-36 + i * 8, tall / 2, _rng.randf_range(-3, 0))
		var color := STUCCO.darkened(_rng.randf_range(0.0, 0.22))
		box(at, Vector3(wide, tall, 5), color, Vector3.ZERO, false)
		box(at + Vector3.UP * (tall / 2 + 0.15), Vector3(wide + 0.3, 0.3, 5.3), color.darkened(0.2), Vector3.ZERO, false)
		for k in 3:
			box(at + Vector3((k - 1) * 1.7, tall / 2 - 1.3, 2.51), Vector3(0.75, 1.1, 0.04), SHADE.darkened(0.45), Vector3.ZERO, false)
		if i % 4 == 1:
			ball(at + Vector3.UP * (tall / 2 + 0.3), Vector3(4.2, 4.4, 4.2), CLOTH.lightened(0.15))
		if i % 4 == 3:
			tube(at + Vector3(0, tall / 2 + 3, 0), 0.7, 0.9, 6.0, STUCCO, Vector3.ZERO, false, 10)
			tube(at + Vector3(0, tall / 2 + 6.8, 0), 0.0, 1.0, 1.7, CLOTH, Vector3.ZERO, false, 10)

extends "res://scripts/map/brazil_mover.gd"
## 2つの水道橋の間を、時刻どおりに往復するゴンドラ。地点Aと地点Bを結ぶ、動く高台。
## 位置はマップの time だけで決まるので、全員の画面で同じ所にいる。2台はいつも180度回した位置にいて、真ん中ですれ違う。

const STOP := 4.0    # 乗り場で止まる秒数
const RUN := 5.5     # 端から端までの秒数
const LANE := 1.6    # 綱の x
const ENDS := 5.46   # 乗り場に着いたときの、中心の z
const FLOOR := 3.0   # 乗り場の高さ
const HUMP := 0.6    # 真ん中で、これだけ高くなる

var map: Node3D
var side := 1        # 1=北から出る  -1=南から出る
var _moving := false


func _init(of: Node3D, which: int) -> void:
	map = of
	side = which
	var half := Parts.CABIN / 2
	var boxes := [[Vector3(0, -0.09, 0), Vector3(Parts.CABIN.x, 0.18, Parts.CABIN.z)], [Vector3(0, 2.35, 0), Vector3(Parts.CABIN.x + 0.1, 0.2, Parts.CABIN.z + 0.1)]]
	for x: int in [-1, 1]:
		boxes.append([Vector3((half.x - 0.04) * x, half.y, 0), Vector3(0.1, Parts.CABIN.y, Parts.CABIN.z)])
		for z: int in [-1, 1]:
			boxes.append([Vector3((half.x - 0.22) * x, half.y, (half.z - 0.04) * z), Vector3(0.44, Parts.CABIN.y, 0.08)])
			boxes.append([Vector3((half.x - 0.05) * x, 1.6, (half.z - 0.05) * z), Vector3(0.08, 1.4, 0.08)])
	super("cabin", boxes)
	position = spot(0.0) * Vector3(side, 1, side)
	rotation.y = PI * float(side < 0)


## 北から出るゴンドラの位置。南のは、その反対
static func spot(time: float) -> Vector3:
	var t := fposmod(time, (STOP + RUN) * 2)
	var back := t >= STOP + RUN
	var gone := smoothstep(0.0, 1.0, clampf((fmod(t, STOP + RUN) - STOP) / RUN, 0.0, 1.0))
	return Vector3(-LANE, rise(gone), (ENDS if back else -ENDS) * (1.0 - 2.0 * gone))


static func rise(gone: float) -> float:
	return FLOOR + HUMP * pow(sin(gone * PI), 2.0)


func _physics_process(_delta: float) -> void:
	var to := spot(map.time) * Vector3(side, 1, side)
	if to != position and not _moving:
		Sfx.at("door", global_position + Vector3.UP * 2.0, 24.0)
	_moving = to != position
	go(to)

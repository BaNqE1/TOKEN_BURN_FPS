extends StaticBody3D
## 動く壁1枚。横へ滑るドアと、床からせり上がる壁の両方に使う。

const TIME := 0.3  # 開ききるまで(秒)

var size := Vector3.ONE
var closed_at := Vector3.ZERO
var slide := Vector3.ZERO     # 開いたときの移動
var starts_open := false
var is_open := false
var _t := 0.0


func _ready() -> void:
	reset()


func reset() -> void:
	is_open = starts_open
	_t = 1.0 if is_open else 0.0
	position = closed_at + slide * _t


func move_to(open: bool) -> void:
	if open != is_open:
		is_open = open
		Sfx.at("door", to_global(Vector3.ZERO), 18.0)


## 閉まる場所に人がいるか。挟まないように、その間は閉めない
func occupied(spots: Array) -> bool:
	var half := size * 0.5 + Vector3(0.38, 0, 0.38)
	for spot: Vector3 in spots:
		var d := spot + Vector3.UP * 0.9 - closed_at
		if absf(d.x) < half.x and absf(d.z) < half.z and absf(d.y) < half.y + 0.9:
			return true
	return false


func _physics_process(delta: float) -> void:
	var goal := 1.0 if is_open else 0.0
	if _t != goal:
		_t = move_toward(_t, goal, delta / TIME)
		position = closed_at + slide * _t

extends Node3D
## 中庭の空を回る、金と翡翠の二頭の龍。弾を止めるので、龍が通る間だけ、2階どうしの射線が切れる。
## 位置は map_base.gd の time だけから決まるので、全員の画面で同じ。人にはぶつからない。

const China := preload("res://scripts/map/china_props.gd")
const LOOP := 16.0      # 一周の秒数
const JOINTS := 13      # 頭と尾を含む節の数
const GAP := 0.66       # 節と節の間(m)
const WIDE := Vector2(8.9, 2.2)  # 回る輪の、x と z の半径
const LOW := 3.95       # いちばん低い所。下の人の頭には届かない
const CLIMB := 3.5      # 橋の屋根を越えるために上がる高さ

var _way := Curve3D.new()
var _parts: Array = [[], []]


func _ready() -> void:
	for i in 65:
		var a := i * TAU / 64
		_way.add_point(Vector3(cos(a) * WIDE.x, LOW + CLIMB * pow(absf(sin(a)), 6.0), sin(a) * WIDE.y))
	for who in 2:
		for i in JOINTS:
			var kind := "dragon_head" if i == 0 else "dragon_tail" if i == JOINTS - 1 else "dragon_body"
			var part := China.make("%s:%d" % [kind, who])
			if i > 0:  # 尾へ向けて細くする
				var slim := 1.0 - 0.45 * pow(float(i) / JOINTS, 2.0)
				part.get_child(0).scale = Vector3(slim, slim, 1)
			add_child(part)
			_parts[who].append(part)
	_place(0.0)


## time 秒での、who 番の龍の i 節目の位置
func spot(time: float, who: int, i: float) -> Vector3:
	var long := _way.get_baked_length()
	var at := _way.sample_baked(fposmod(time / LOOP * long + who * long / 2 - i * GAP, long))
	return at + Vector3.UP * sin(i * 0.85 - time * 2.6) * 0.24


func _place(time: float) -> void:
	for who in 2:
		for i in JOINTS:
			var part: Node3D = _parts[who][i]
			part.position = spot(time, who, i)
			part.basis = Basis.looking_at(spot(time, who, i - 0.5) - spot(time, who, i + 0.5))


func _physics_process(_delta: float) -> void:
	_place(get_parent().time)

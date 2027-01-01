extends "res://scripts/map/door.gd"
## 銅鑼。撃つか F で鳴る。影壁(動く壁)と同じ仕掛けの組に入れて、いっしょに動かす。自分は揺れて鳴るだけ。

const China := preload("res://scripts/map/china_props.gd")
const HANG := 1.86  # つり下げる高さ

var use := -1
var _disc: Node3D
var _swing := 0.0  # 鳴ってからの揺れの残り


func _ready() -> void:
	collision_layer = 0
	add_child(China.make("gong_frame"))
	_disc = China.make("gong_disc")
	_disc.position.y = HANG
	_disc.get_child(1).set_meta("hatch", use)
	add_child(_disc)
	reset()


func reset() -> void:
	super()
	_swing = 0.0
	_disc.rotation.x = 0.0


func move_to(open: bool) -> void:
	if open and not is_open:
		_swing = 1.0
		Sfx.at("clang", to_global(Vector3.UP * 1.2), 60.0, 3.0).pitch_scale = 0.28
	is_open = open


func occupied(_spots: Array) -> bool:
	return false


func _physics_process(delta: float) -> void:
	if _swing > 0.0:
		_swing = maxf(0.0, _swing - delta / 3.0)
		_disc.rotation.x = sin((1.0 - _swing) * 26.0) * 0.4 * _swing * _swing

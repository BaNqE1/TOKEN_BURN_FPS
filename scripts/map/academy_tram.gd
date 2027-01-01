extends AnimatableBody3D
## 時刻どおりに通りを往復する、無人の路面電車。動く遮蔽になり、2階のひさしから屋根に飛び乗れる。
## 位置はマップの time だけで決まるので、全員の画面で同じ所にいる。人はひかず、押しのける。

const Parts := preload("res://scripts/map/academy_props.gd")
const STOP := 3.0    # 停留所で止まる秒数
const RUN := 7.0     # 端から端までの秒数
const ENDS := 10.0   # 停まる所の x(中心)

var map: Node3D
var side := 1        # 1=北の通り(西から出る)  -1=南の通り(東から出る)
var lane := -13.6
var _moving := false


func _ready() -> void:
	sync_to_physics = false
	add_child(Parts.make("tram"))
	var shape := BoxShape3D.new()
	shape.size = Parts.TRAM
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = Parts.TRAM.y / 2
	add_child(collider)
	position = Vector3(x_at(map.time) * side, 0, lane * side)


## 北の電車の x。南の電車は、その反対
static func x_at(time: float) -> float:
	var t := fposmod(time, (STOP + RUN) * 2)
	var back := t >= STOP + RUN
	var gone := smoothstep(0.0, 1.0, clampf((fmod(t, STOP + RUN) - STOP) / RUN, 0.0, 1.0))
	return (ENDS if back else -ENDS) * (1.0 - 2.0 * gone)


func _physics_process(_delta: float) -> void:
	var x := x_at(map.time) * side
	var moving := absf(x) < ENDS - 0.001
	if moving and not _moving:
		Sfx.at("door", global_position, 26.0)  # 扉が閉まって発車
	_moving = moving
	if x == position.x:
		return
	position.x = x
	_push()


## 重なった人を、近い側の外へ出す。停まる所の先と線路の脇は、いつも人1人分より広く空いている
func _push() -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = (get_child(1) as CollisionShape3D).shape
	query.transform = Transform3D(Basis.IDENTITY, position + Vector3.UP * Parts.TRAM.y / 2)
	query.collision_mask = 2
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 8):
		var body: Node3D = hit.collider
		var d := body.global_position - position
		if d.y > Parts.TRAM.y - 0.35:  # 屋根に乗っている
			continue
		var out_x := Parts.TRAM.x / 2 + 0.34 - absf(d.x)
		var out_z := Parts.TRAM.z / 2 + 0.34 - absf(d.z)
		if out_x < out_z:
			body.global_position.x += out_x * (1.0 if d.x >= 0.0 else -1.0)
		else:
			body.global_position.z += out_z * (1.0 if d.z >= 0.0 else -1.0)

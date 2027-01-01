extends AnimatableBody3D
## 人を乗せて動く物の胴。ロープウェイのゴンドラと、カーニバルの山車に使う。
## 人は大まかな箱(この体)に、弾は見えている形(中の小物)に当たる。

const Parts := preload("res://scripts/map/brazil_props.gd")
const ROUGH := 4

var hull := Vector3.ZERO  # 0でなければ、この大きさの台の中に入った人を外へ出す


func _init(kind: String, boxes: Array, push := Vector3.ZERO) -> void:
	sync_to_physics = false
	collision_layer = ROUGH
	collision_mask = 0
	hull = push
	add_child(Parts.make(kind))
	for each: Array in boxes:
		var shape := BoxShape3D.new()
		shape.size = each[1]
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = each[0]
		add_child(collider)


func go(to: Vector3) -> void:
	if position == to:
		return
	position = to
	if hull != Vector3.ZERO:
		_push()


## 重なった人を、近い側の外へ出す。通り道の脇は、いつも人1人分より広く空けておくこと。台の上の人は乗せたまま
func _push() -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = BoxShape3D.new()
	query.shape.size = hull
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * hull.y / 2)
	query.collision_mask = 2
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 8):
		var body: Node3D = hit.collider
		var d := body.global_position - global_position
		if d.y > hull.y - 0.35:
			continue
		var out_x := hull.x / 2 + 0.34 - absf(d.x)
		var out_z := hull.z / 2 + 0.34 - absf(d.z)
		if out_x < out_z:
			body.global_position.x += out_x * (1.0 if d.x >= 0.0 else -1.0)
		else:
			body.global_position.z += out_z * (1.0 if d.z >= 0.0 else -1.0)

extends Node3D
## 飛んでいる榴弾1発。放物線で飛び、壁か人に当たった所で爆発する。当たったかを決めるのは撃った側だけ。

signal burst(at: Vector3)
signal flew(from: Vector3, to: Vector3)  # 途中の窓を割る

const WORLD_MASK := 1 | 8  # 壁と、map_base.gd の EXACT
const GrenadeData := preload("res://scripts/weapons/grenade_data.gd")
const JOIN := 0.25         # 砲口から出て、実際の弾道に重なるまで(秒)。見た目だけ

var data: GrenadeData
var velocity := Vector3.ZERO
var mine := true
var fuse := 4.0
var struck: Node           # 直撃した相手
var muzzle := Vector3.INF  # 見た目の出どころ
var _model: Node3D
var _time := 0.0


func _ready() -> void:
	_model = make_model()
	add_child(_model)


static func make_model() -> Node3D:
	var root := Node3D.new()
	for each: Array in [[CapsuleMesh.new(), 0.055, 0.24, Color(0.2, 0.23, 0.3), 0.0], [CylinderMesh.new(), 0.057, 0.03, Color(1.0, 0.75, 0.3), 0.05],
			[SphereMesh.new(), 0.05, 0.1, Color(1.0, 0.6, 0.25), 0.13]]:
		var mesh: PrimitiveMesh = each[0]
		for field: String in ["top_radius", "bottom_radius"] if mesh is CylinderMesh else ["radius"]:
			mesh.set(field, each[1])
		mesh.set("height", each[2])
		var material := StandardMaterial3D.new()
		material.albedo_color = each[3]
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if mesh is SphereMesh else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		mesh.material = material
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.rotation.x = PI / 2
		part.position.z = each[4]
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(part)
	return root


## 秒ごとの位置。画面の目盛りもこれを使う
static func path(from: Vector3, start: Vector3, gravity: float, time: float) -> Vector3:
	return from + start * time + Vector3.DOWN * gravity * time * time * 0.5


func _physics_process(delta: float) -> void:
	if fuse <= -1.5:  # 撃った人の、爆発の知らせが来なかった
		queue_free()
	if fuse <= 0.0 and not mine:
		fuse -= delta
		return
	fuse -= delta
	var before := global_position
	var next := path(before, velocity, data.gravity, delta)
	velocity.y -= data.gravity * delta
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(before, next, WORLD_MASK))
	var way := (next - before).normalized()
	var reach: float = before.distance_to(next) if hit.is_empty() else before.distance_to(hit.position)
	var stop := not hit.is_empty()
	if mine:
		for target: Node in get_tree().get_nodes_in_group("targets"):
			var body: Dictionary = target.raycast(before, way) if target.reachable() else {}
			if not body.is_empty() and body.distance <= reach:
				reach = body.distance
				struck = target
				stop = true
	global_position = before + way * (maxf(0.0, reach - 0.05) if stop else reach)
	if mine and reach > 0.005:
		flew.emit(before, global_position)
	if stop or fuse <= 0.0:
		fuse = minf(fuse, 0.0)
		visible = mine
		if mine:
			burst.emit(global_position)


func _process(delta: float) -> void:
	_time += delta
	look_at(global_position + velocity, Vector3.UP if absf(velocity.normalized().y) < 0.99 else Vector3.RIGHT)
	if muzzle != Vector3.INF:
		_model.global_position = global_position + muzzle * maxf(0.0, 1.0 - _time / JOIN)

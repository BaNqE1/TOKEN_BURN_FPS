extends StaticBody3D
## 撃つと割れるもの1つ。窓ガラスは人だけを止め、弾は素通しで割れる。パソコンの画面は弾を止め、黒くひび割れる。

const GLASS := 16   # 層。人だけがぶつかる。弾、グレネード、爆風、殴りは、割りながら通る
const SCREEN := 8   # map_base.gd の EXACT と同じ。弾が止まる

var size := Vector3.ONE
var screen := false
var picture: Texture2D     # 画面に映っているもの
var broken := false
var broken_at := 0         # 割れた時刻(ミリ秒)
var _whole := MeshInstance3D.new()
var _rest := MeshInstance3D.new()  # 割れた後に残るもの
static var _pane: StandardMaterial3D
static var _shard: StandardMaterial3D


func _ready() -> void:
	collision_layer = SCREEN if screen else GLASS
	collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)
	var mesh := BoxMesh.new()
	mesh.size = size
	_whole.mesh = mesh
	for each: MeshInstance3D in [_whole, _rest]:
		each.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(each)
	if _pane == null:
		_pane = _glassy(Color(0.7, 0.9, 1.0, 0.1))
		_shard = _glassy(Color(0.8, 0.95, 1.0, 0.5))
	if screen:
		var lit := StandardMaterial3D.new()
		lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lit.albedo_texture = picture
		lit.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		lit.uv1_scale = Vector3(3, 2, 1)  # 箱の1面は、画像の 1/3 × 1/2 を使う
		_whole.material_override = lit
	else:
		_whole.material_override = _pane
	_rest.mesh = _cracks() if screen else _teeth()
	_rest.visible = false


static func _glassy(color: Color) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	out.albedo_color = color
	out.roughness = 0.1
	out.metallic_specular = 0.8
	out.cull_mode = BaseMaterial3D.CULL_DISABLED
	return out


## 初めて割れたときだけ true
func smash() -> bool:
	if broken:
		return false
	broken = true
	broken_at = Time.get_ticks_msec()
	_whole.visible = false
	_rest.visible = true
	if not screen:
		collision_layer = 0
	_burst()
	Sfx.at("glass", global_position, 20.0 if screen else 32.0, -8.0 if screen else 0.0)
	return true


func reset() -> void:
	broken = false
	_whole.visible = true
	_rest.visible = false
	collision_layer = SCREEN if screen else GLASS


## 面の中の位置 (u, v) を、薄い向きを除いた2つの軸に置く
func _on_face(u: float, v: float) -> Vector3:
	return Vector3(u, v, 0) if size.z <= size.x else Vector3(0, v, u)


func _wide() -> float:
	return maxf(size.x, size.z)


## 枠に残る、とがった破片
func _teeth() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(position.abs().snappedf(0.01))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(_shard)
	tool.set_normal(Vector3.BACK if size.z <= size.x else Vector3.RIGHT)
	var w := _wide() / 2.0
	var h := size.y / 2.0
	for edge: Array in [[Vector2(-w, -h), Vector2(w, -h), Vector2.DOWN * -1.0], [Vector2(-w, h), Vector2(w, h), Vector2.UP],
			[Vector2(-w, -h), Vector2(-w, h), Vector2.RIGHT], [Vector2(w, -h), Vector2(w, h), Vector2.LEFT]]:
		var long: float = edge[0].distance_to(edge[1])
		var t := 0.0
		while t < long:
			var next := minf(long, t + rng.randf_range(0.08, 0.28))
			if rng.randf() < 0.75:
				var a: Vector2 = edge[0].lerp(edge[1], t / long)
				var b: Vector2 = edge[0].lerp(edge[1], next / long)
				var tip: Vector2 = a.lerp(b, rng.randf()) + edge[2] * rng.randf_range(0.03, 0.17)
				for p: Vector2 in [a, b, tip]:
					tool.add_vertex(_on_face(p.x, p.y))
			t = next
	return tool.commit()


## 黒い画面と、中心から広がるひび
func _cracks() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var dark := BoxMesh.new()
	dark.size = size
	dark.material = StandardMaterial3D.new()
	dark.material.albedo_color = Color(0.03, 0.03, 0.04)
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dark.get_mesh_arrays())
	out.surface_set_material(0, dark.material)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(_shard)
	for i in 9:
		var way := Vector2.from_angle(i * TAU / 9 + rng.randf_range(-0.3, 0.3))
		var far := way * Vector2(size.x, size.y) * 0.46
		var wide := way.orthogonal() * 0.004
		for p: Vector2 in [-wide, wide, far]:
			tool.add_vertex(Vector3(p.x, p.y, size.z / 2 + 0.002))
	tool.commit(out)
	return out


func _burst() -> void:
	var chip := PrismMesh.new()
	chip.size = Vector3(0.05, 0.07, 0.004)
	chip.material = _shard
	var burst := CPUParticles3D.new()
	burst.mesh = chip
	burst.amount = 10 if screen else clampi(int(_wide() * size.y * 22.0), 16, 60)
	burst.lifetime = 0.8
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	burst.emission_box_extents = size / 2.0
	burst.direction = Vector3.DOWN
	burst.spread = 180.0
	burst.initial_velocity_min = 0.4
	burst.initial_velocity_max = 2.2
	burst.gravity = Vector3.DOWN * 9.8
	burst.angle_max = 360.0
	burst.angular_velocity_max = 500.0
	burst.scale_amount_min = 0.4
	burst.scale_amount_max = 1.5
	add_child(burst)
	burst.emitting = true
	get_tree().create_timer(1.0).timeout.connect(burst.queue_free)

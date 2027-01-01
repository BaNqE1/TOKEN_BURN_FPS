extends CPUParticles3D
## 燃えている人の体に付く炎。腰の高さに置く。体の色と名前が見えるように、まばらにして薄くする。

static var _mesh: QuadMesh


## 先に作っておく。初めて誰かが燃えたときに、画面が止まらないように
static func prepare() -> void:
	if _mesh == null:
		_mesh = _make_mesh()


func _init() -> void:
	prepare()
	mesh = _mesh
	amount = 34
	lifetime = 0.55
	randomness = 0.4
	emission_shape = EMISSION_SHAPE_BOX
	emission_box_extents = Vector3(0.19, 0.5, 0.15)
	direction = Vector3.UP
	spread = 12.0
	gravity = Vector3(0, 1.5, 0)
	initial_velocity_min = 0.5
	initial_velocity_max = 1.1
	scale_amount_min = 0.6
	scale_amount_max = 1.2
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.5))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1, 0.15))
	scale_amount_curve = shrink
	var ramp := Gradient.new()
	ramp.offsets = [0.0, 0.3, 0.7, 1.0]
	ramp.colors = [Color(1, 0.85, 0.4, 0.0), Color(1, 0.62, 0.12, 0.8), Color(1, 0.36, 0.04, 0.6), Color(0.6, 0.15, 0.02, 0.0)]
	color_ramp = ramp
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 出ている炎が消えるのを待って片付ける
func stop() -> void:
	emitting = false
	get_tree().create_timer(lifetime).timeout.connect(queue_free)


## 下がふくらみ、上がとがった炎の形。いつもカメラを向く
static func _make_mesh() -> QuadMesh:
	const SIZE := 64
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for x in SIZE:
		for y in SIZE:
			var at := Vector2(x + 0.5, y + 0.5) / SIZE * 2.0 - Vector2.ONE  # 上が -1
			var wide := 0.62 * sqrt(clampf((at.y + 0.95) / 1.3, 0.0, 1.0))
			var far := Vector2(at.x / maxf(wide, 0.01), maxf(0.0, at.y - 0.3) / 0.6).length()
			image.set_pixel(x, y, Color(1, 1, 1, smoothstep(1.0, 0.2, far) if at.y > -0.95 else 0.0))
	image.generate_mipmaps()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = ImageTexture.create_from_image(image)
	var out := QuadMesh.new()
	out.size = Vector2(0.26, 0.36)
	out.material = material
	return out

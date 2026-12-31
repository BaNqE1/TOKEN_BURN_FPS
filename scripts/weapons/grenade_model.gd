extends Node3D
## うさぎのしっぽに、安全ピンを付けたグレネード。原点は毛玉の中心、金具が上。

const RADIUS := 0.056
const FLUFF := 0.017
const LAYERS := 18
const METAL := Color(0.72, 0.74, 0.78)
const GOLD := Color(0.95, 0.76, 0.32)

var first_person := false
var pinned := true  # false ならピンとレバーが外れている


func _ready() -> void:
	for i in LAYERS:
		var t := i / float(LAYERS - 1)
		var ball := SphereMesh.new()
		ball.radius = RADIUS + FLUFF * t
		ball.height = ball.radius * 2.0
		var hair := ShaderMaterial.new()
		hair.shader = preload("res://shaders/fluff.gdshader")
		hair.set_shader_parameter("layer", t)
		hair.set_shader_parameter("near", 0.2 if first_person else 1.0)
		_put(ball, Vector3.ZERO, hair)
	var neck := CylinderMesh.new()
	neck.top_radius = 0.014
	neck.bottom_radius = 0.019
	neck.height = 0.034
	_put(neck, Vector3(0, 0.077, 0), _paint(METAL))
	var cap := CylinderMesh.new()
	cap.top_radius = 0.011
	cap.bottom_radius = 0.018
	cap.height = 0.012
	_put(cap, Vector3(0, 0.099, 0), _paint(GOLD))
	if pinned:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.0165
		ring.outer_radius = 0.0215
		_put(ring, Vector3(-0.038, 0.09, 0), _paint(GOLD)).rotation_degrees = Vector3(90, 0, 0)
		var pin := BoxMesh.new()
		pin.size = Vector3(0.04, 0.005, 0.005)
		_put(pin, Vector3(0, 0.09, 0), _paint(GOLD))
		var lever := BoxMesh.new()
		lever.size = Vector3(0.006, 0.062, 0.016)
		_put(lever, Vector3(0.05, 0.075, 0), _paint(METAL)).rotation_degrees.z = 55


func _paint(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.3
	material.roughness = 0.35
	material.use_z_clip_scale = first_person
	material.z_clip_scale = 0.2
	return material


func _put(mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part

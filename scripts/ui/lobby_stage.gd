extends SubViewportContainer
## 待機画面に飾る舞台。ゲーム本体の空間とは別なので、当たり判定や音には関係しない。

const Dummy := preload("res://scripts/player/dummy.gd")
const SPOTS := [Vector3(0.45, 0, 0), Vector3(1.95, 0, -0.35)]  # 自分、相手

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _people: Array[Dummy] = []
var _rings: Array[Node3D] = []
var _shadow := StandardMaterial3D.new()
var _time := 0.0
var _paired := false


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	_build_world()
	_shadow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow.albedo_color = Color(0.3, 0.5, 0.72)
	for i in 2:
		var each := Dummy.new()
		each.body = Dummy.Body.PERSON
		each.position = SPOTS[i]
		each.rotation.y = PI + (0.35 if i == 0 else -0.3)
		_view.add_child(each)
		each.hold(i)  # 相手の装備は、試合が始まるまで分からない
		_people.append(each)
	show_opponent(false)


func _build_world() -> void:
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.25, 0.6, 0.95)
	sky.sky_horizon_color = Color(0.8, 0.93, 1.0)
	sky.ground_horizon_color = Color(0.8, 0.93, 1.0)
	sky.ground_bottom_color = Color(0.5, 0.76, 0.96)
	sky.sun_angle_max = 0.0
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.7
	var world := WorldEnvironment.new()
	world.environment = env
	_view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 25, 0)
	_view.add_child(sun)
	# 丸い舞台と、後ろでゆっくり回る輪
	for disc: Array in [[1.9, 0.0, Color(0.93, 0.97, 1.0)], [2.05, -0.03, Color(0.35, 0.72, 0.98)]]:
		var mesh := CylinderMesh.new()
		mesh.top_radius = disc[0]
		mesh.bottom_radius = disc[0]
		mesh.height = 0.06
		mesh.radial_segments = 96
		_put(mesh, Vector3(1.2, disc[1] - 0.03, -0.15), disc[2])
	for ring: Array in [[1.55, 0.03, Color(1, 1, 1, 0.8)], [1.75, 0.012, Color(1, 1, 1, 0.6)]]:
		var mesh := TorusMesh.new()
		mesh.inner_radius = ring[0]
		mesh.outer_radius = ring[0] + ring[1]
		mesh.rings = 96
		var node := _put(mesh, Vector3(1.2, 1.25, -2.2), ring[2])
		node.rotation.x = PI / 2
		_rings.append(node)
	for i in 14:  # 舞うかけら
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE * (0.04 + 0.03 * (i % 3))
		var node := _put(mesh, Vector3(1.2 + 2.6 * cos(i * 2.4), 0.4 + 0.17 * i, -1.6 - 0.12 * i), Color(1, 1, 1, 0.55))
		_rings.append(node)
	_camera.fov = 32
	_camera.position = Vector3(0.1, 1.02, 5.3)
	_view.add_child(_camera)


func _put(mesh: PrimitiveMesh, at: Vector3, color: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_view.add_child(node)
	return node


## 左のキャラに、選んだ装備を持たせる。盾なら拳銃も構える
func show_loadout(primary: Resource, sidearm: Resource) -> void:
	if _people.is_empty():
		return
	_people[0].hold(sidearm.model if primary.shield else primary.model)
	_people[0].guard = 0.0 if primary.shield else -1.0


## 相手がいない間は、右のキャラを影にする
func show_opponent(here: bool) -> void:
	if _people.is_empty():
		return
	_paired = here
	var person := _people[1]
	person.paint(here)  # 敵は赤
	for mesh: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false):
		if not person.parts.has(str(mesh.name)):
			mesh.material_override = null if here else _shadow


## 選ばれているキャラに着替える
func show_character() -> void:
	for person in _people:
		person.rebuild()
	show_opponent(_paired)


## 名前を出す場所(足元。画面の座標)
func name_spot(i: int) -> Vector2:
	return _camera.unproject_position(SPOTS[i] + Vector3(0, -0.02, 0.35)) if _camera.is_inside_tree() else Vector2.ZERO


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	for i in 2:
		var pose := _people[i].pose
		pose.eye_height = 1.65 + 0.008 * sin(_time * 2.0 + i)  # 息づかい
		pose.pitch = -0.32 + 0.03 * sin(_time * 0.9 + i * 2.0)  # 銃は軽く下げておく
		pose.lean = 0.12 * sin(_time * 0.6 + i * 2.5)
		_people[i].apply_pose()
	for i in _rings.size():
		_rings[i].rotate_object_local(Vector3.UP if i < 2 else Vector3(1, 1, 0).normalized(), delta * (0.2 + 0.03 * i))
		if i >= 2:
			_rings[i].position.y += sin(_time * 0.8 + i) * delta * 0.06

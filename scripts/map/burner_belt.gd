extends StaticBody3D
## ベルトコンベヤー。乗った人を運び、コインの箱が流れてくる。箱は床から上がり、終わりで床へ沈む。
## 箱の位置はラウンドの時刻だけで決まるので、全員の画面で同じになる。自分の -X の向きへ流れる。

const Parts := preload("res://scripts/map/burner_props.gd")
const SPEED := 2.2
const LONG := 12.0
const WIDE := 1.9
const TOP := 0.03
const GAP := 4.05      # 箱と箱の間
const COUNT := 3
const EDGE := 0.7      # 端から、箱の中心がいちばん近づく所まで
const LIFT := 1.0      # 上がりきる、沈みきるまでに流れる長さ

static var _look: ShaderMaterial
var map: Node3D
var crates: Array[AnimatableBody3D] = []


func _ready() -> void:
	constant_linear_velocity = global_basis * Vector3(-SPEED, 0, 0)
	var shape := BoxShape3D.new()
	shape.size = Vector3(LONG, 0.3, WIDE)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = TOP - 0.15
	add_child(collider)
	if _look == null:
		var shader := Shader.new()
		shader.code = "shader_type spatial;
uniform float run = 0.0;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float arrow = fract((at.x - abs(at.z) * 0.7 + run) / 1.5);
	float seam = step(0.94, fract((at.x + run) / 0.5));
	vec3 color = mix(vec3(0.17, 0.18, 0.2), vec3(0.09), seam);
	color = mix(color, vec3(0.72, 0.5, 0.16), step(arrow, 0.16) * step(abs(at.z), 0.62));
	ALBEDO = color * color;
	ROUGHNESS = 0.9;
}"
		_look = ShaderMaterial.new()
		_look.shader = shader
	var mesh := BoxMesh.new()
	mesh.size = shape.size
	mesh.material = _look
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = collider.position
	add_child(visual)
	for i in COUNT:
		var crate := AnimatableBody3D.new()
		crate.sync_to_physics = false
		crate.collision_layer = 4
		crate.collision_mask = 0
		var box := BoxShape3D.new()
		box.size = Parts.CRATE
		var solid := CollisionShape3D.new()
		solid.shape = box
		solid.position.y = Parts.CRATE.y / 2
		crate.add_child(solid)
		crate.add_child(Parts.make("crate"))
		add_child(crate)
		crates.append(crate)
	_place()


## 時刻 t の、i 番目の箱の位置(自分から見た)
static func spot(i: int, t: float) -> Vector3:
	var gone := fposmod(t * SPEED + i * GAP, GAP * COUNT)
	var run := LONG - EDGE * 2
	var up := minf(smoothstep(0.0, LIFT, gone), 1.0 - smoothstep(run - LIFT, run, gone))
	return Vector3(LONG / 2 - EDGE - minf(gone, run), lerpf(-Parts.CRATE.y - 0.02, TOP, up), 0)


func _place() -> void:
	for i in crates.size():
		var to := spot(i, map.time)
		if crates[i].position != to:
			crates[i].position = to
			_push(crates[i])


func _physics_process(_delta: float) -> void:
	_look.set_shader_parameter("run", map.time * SPEED)
	_place()


## 箱にめり込んだ人を、近い側の外へ出す。箱の上の人は乗せたまま
func _push(crate: Node3D) -> void:
	var top := crate.global_position.y + Parts.CRATE.y
	if top < 0.1:
		return
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = BoxShape3D.new()
	query.shape.size = Parts.CRATE
	query.transform = Transform3D(Basis.IDENTITY, crate.global_position + Vector3.UP * Parts.CRATE.y / 2)
	query.collision_mask = 2
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 8):
		var body: Node3D = hit.collider
		var d := body.global_position - crate.global_position
		if body.global_position.y > top - 0.35:
			body.global_position.y = maxf(body.global_position.y, top)
			continue
		var out_x := Parts.CRATE.x / 2 + 0.34 - absf(d.x)
		var out_z := Parts.CRATE.z / 2 + 0.34 - absf(d.z)
		if out_x < out_z:
			body.global_position.x += out_x * (1.0 if d.x >= 0.0 else -1.0)
		else:
			body.global_position.z += out_z * (1.0 if d.z >= 0.0 else -1.0)

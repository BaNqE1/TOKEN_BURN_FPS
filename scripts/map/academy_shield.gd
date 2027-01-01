extends "res://scripts/map/door.gd"
## 光の盾。スイッチを入れると(is_open)張られ、時間がたつと消える。向こうは見えるが、弾も人も通さない。
## 張られた瞬間に重なっていた人は、離れるまで素通しする(埋まらない)。

var _bullets := StaticBody3D.new()
var _people := StaticBody3D.new()
var _visual := MeshInstance3D.new()
var _shape := BoxShape3D.new()


func _ready() -> void:
	collision_layer = 0
	_shape.size = size
	for body: StaticBody3D in [_bullets, _people]:
		var collider := CollisionShape3D.new()
		collider.shape = _shape
		body.add_child(collider)
		body.collision_mask = 0
		add_child(body)
	var mesh := BoxMesh.new()
	mesh.size = size
	var shader := Shader.new()
	shader.code = "shader_type spatial; render_mode unshaded, cull_disabled, shadows_disabled;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	vec2 p = vec2(at.x + at.z, at.y);
	float line = smoothstep(0.93, 1.0, abs(sin((p.x + p.y) * 7.0))) + smoothstep(0.93, 1.0, abs(sin((p.x - p.y) * 7.0)));
	float sweep = smoothstep(0.96, 1.0, sin(p.y * 2.2 - TIME * 3.0));
	ALBEDO = mix(vec3(0.35, 0.8, 0.9), vec3(1.0, 0.95, 0.8), sweep);
	ALPHA = 0.1 + 0.2 * min(line, 1.0) + 0.25 * sweep;
}"
	var look := ShaderMaterial.new()
	look.shader = shader
	mesh.material = look
	_visual.mesh = mesh
	_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_visual)
	reset()


func reset() -> void:
	is_open = starts_open
	_t = 1.0 if is_open else 0.0
	position = closed_at
	_people.collision_layer = 0
	_show()


## 消すだけなので、人を挟むことはない
func occupied(_spots: Array) -> bool:
	return false


func _show() -> void:
	_visual.visible = _t > 0.0
	_visual.scale.y = maxf(_t, 0.01)
	_visual.position.y = -size.y / 2 * (1.0 - _t)
	_bullets.collision_layer = 8 if is_open else 0


func _physics_process(delta: float) -> void:
	var goal := 1.0 if is_open else 0.0
	if _t != goal:
		_t = move_toward(_t, goal, delta / TIME)
		_show()
	if not is_open:
		_people.collision_layer = 0
	elif _people.collision_layer == 0:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = _shape
		query.transform = global_transform
		query.collision_mask = 2
		if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			_people.collision_layer = 4

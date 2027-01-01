extends "res://scripts/map/door.gd"
## 調光ガラスの切り替え。1つの建物の窓をまとめて受け持つ。開いた状態が「透明」、閉じた状態が「くもり」。
## くもっていても、弾は素通しで、撃てば割れる。

static var _mist: ShaderMaterial
var panes: Array[StaticBody3D] = []   # breakable.gd の窓


func _ready() -> void:
	collision_layer = 0
	if _mist == null:
		var shader := Shader.new()
		shader.code = "shader_type spatial; render_mode cull_disabled;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float along = at.x + at.z;
	float line = smoothstep(0.02, 0.0, abs(fract(along * 2.0) - 0.5) * 0.5);
	vec3 color = mix(vec3(0.56, 0.68, 0.76), vec3(0.72, 0.82, 0.88), 0.5 + 0.5 * sin(at.y * 2.3 + along * 0.7));
	color = mix(color, vec3(0.8, 0.9, 0.95), line * 0.5);
	ALBEDO = color * color;
	EMISSION = color * color * 0.12;
	ROUGHNESS = 0.5;
}"
		_mist = ShaderMaterial.new()
		_mist.shader = shader
	reset()


func reset() -> void:
	is_open = starts_open
	_show()


func move_to(open: bool) -> void:
	if open != is_open:
		is_open = open
		_show()
		Sfx.at("zone_open" if open else "locked", panes[0].global_position, 26.0, -8.0)


func occupied(_spots: Array) -> bool:
	return false


func _show() -> void:
	for pane in panes:
		pane._whole.material_override = pane._pane if is_open else _mist


func _physics_process(_delta: float) -> void:
	pass

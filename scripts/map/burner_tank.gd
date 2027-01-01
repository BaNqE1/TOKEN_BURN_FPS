extends "res://scripts/map/breakable.gd"
## コインの詰まったガラスの水槽。向こうは見えないが、弾は素通しで、撃つとコインが流れ落ちて向こうが見える。
## 割れた後は窓と同じで、乗り越えられる。

const Parts := preload("res://scripts/map/burner_props.gd")
static var _look: ShaderMaterial
var _spill := CPUParticles3D.new()


func _ready() -> void:
	super()
	if _look == null:
		var shader := Shader.new()
		shader.code = "shader_type spatial; render_mode cull_disabled;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = vec2(at.x + at.z, at.y) * 7.0;
	p.x += 0.5 * mod(floor(p.y), 2.0);
	vec2 cell = floor(p);
	float luck = fract(sin(dot(cell, vec2(12.9, 78.2))) * 43758.5);
	vec2 c = fract(p) - 0.5;
	c.y *= 1.0 + luck * 0.6;
	float r = length(c);
	vec3 color = mix(vec3(0.3, 0.2, 0.07), vec3(0.8, 0.6, 0.22) * (0.75 + luck * 0.3), smoothstep(0.5, 0.45, r));
	color = mix(color, vec3(0.52, 0.36, 0.12), smoothstep(0.3, 0.27, r) - smoothstep(0.24, 0.21, r));
	ALBEDO = color * color;
	EMISSION = color * color * 0.18;
	ROUGHNESS = 0.35;
}"
		_look = ShaderMaterial.new()
		_look.shader = shader
	_whole.material_override = _look
	var coin := CylinderMesh.new()
	coin.top_radius = 0.06
	coin.bottom_radius = 0.06
	coin.height = 0.015
	coin.radial_segments = 8
	coin.rings = 0
	coin.material = StandardMaterial3D.new()
	coin.material.albedo_color = Parts.COIN
	coin.material.emission_enabled = true
	coin.material.emission = Parts.COIN * 0.3
	_spill.mesh = coin
	_spill.amount = 150
	_spill.lifetime = 0.9
	_spill.one_shot = true
	_spill.explosiveness = 0.85
	_spill.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_spill.emission_box_extents = size / 2
	_spill.spread = 180.0
	_spill.initial_velocity_min = 0.4
	_spill.initial_velocity_max = 2.2
	_spill.angular_velocity_max = 500.0
	_spill.angle_max = 360.0
	_spill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spill.emitting = false
	add_child(_spill)


func smash() -> bool:
	if not super():
		return false
	_spill.restart()
	Sfx.at("shell", global_position, 30.0, 4.0)
	return true


func reset() -> void:
	super()
	_spill.emitting = false

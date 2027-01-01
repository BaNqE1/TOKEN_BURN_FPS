extends "res://scripts/map/breakable.gd"
## ミラーハウスの鏡。向こうは見えないが、弾は素通しで割れる。割れると向こうが見え、歩いて通れるようになる。
## 映り込みは描かない。見る向きで変わる、それらしい色だけ。

const Parts := preload("res://scripts/map/park_props.gd")
static var _look: ShaderMaterial
static var _frames := {}


func _ready() -> void:
	super()
	if _look == null:
		var shader := Shader.new()
		shader.code = "shader_type spatial; render_mode unshaded, cull_disabled, shadows_disabled;
varying vec3 at;
varying vec3 facing;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	vec3 back = reflect(normalize(at - CAMERA_POSITION_WORLD), facing);
	back.y += 0.05 * sin(at.y * 5.0 + back.x * 4.0);
	vec3 color = mix(vec3(0.34, 0.33, 0.38), vec3(0.66, 0.68, 0.68), smoothstep(-0.25, 0.2, back.y));
	color = mix(color, vec3(0.8, 0.77, 0.7), smoothstep(0.35, 0.5, back.y));
	float glint = smoothstep(0.97, 1.0, sin((at.x + at.z + at.y * 0.6) * 2.6 + back.x * 2.0 + back.z * 2.0));
	ALBEDO = color * color + 0.16 * glint;
}"
		_look = ShaderMaterial.new()
		_look.shader = shader
	_whole.material_override = _look
	if not _frames.has(size):
		_frames[size] = _frame()
	var frame := MeshInstance3D.new()
	frame.mesh = _frames[size]
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(frame)


## 割れても残る、電球の付いた金の枠
func _frame() -> Mesh:
	var build := Parts.new()
	var w := _wide() / 2
	var h := size.y / 2
	var out := Vector3.BACK if size.z <= size.x else Vector3.RIGHT
	build.box(_on_face(0, h - 0.04), _on_face(w * 2, 0.08) + out * 0.1, Parts.MUSTARD, Vector3.ZERO, false)
	for side: int in [-1, 1]:
		build.box(_on_face((w - 0.03) * side, 0), _on_face(0.06, size.y) + out * 0.1, Parts.MUSTARD, Vector3.ZERO, false)
		for i in 8:
			for face: int in [-1, 1]:
				build.bulb(_on_face((w - 0.03) * side, lerpf(-h + 0.15, h - 0.1, i / 7.0)) + out * 0.06 * face, 0.04)
	return build._finish()[0]

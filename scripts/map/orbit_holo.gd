extends Node3D
## ホログラムの広告の壁。向こうは見えないが、人も弾も素通しする。決まった間隔で消える。
## 付く、消えるは時刻だけで決まるので、全員の画面で同じになる。自分の X の向きに広がる。

const Parts := preload("res://scripts/map/orbit_props.gd")
const ON := 9.0
const OFF := 5.0
const BLINK := 1.0    # 消える前、付く前にちらつく秒数
const TALL := 2.9

static var _shader: Shader
var map: Node3D
var wide := 4.0
var phase := 0.0      # 何秒ずらすか
var picture := 0      # 絵柄
var _sheet := MeshInstance3D.new()
var _ghost := MeshInstance3D.new()
var _look := ShaderMaterial.new()


func _ready() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = "shader_type spatial; render_mode cull_disabled, unshaded;
uniform float run = 0.0;
uniform float wide = 4.0;
uniform vec3 tint = vec3(0.1, 0.4, 0.5);
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	vec2 p = vec2(at.x, at.y);
	vec3 color = mix(tint * 0.42, tint * 0.75, 0.5 + 0.5 * sin(p.y * 1.3 - run * 0.5));
	vec2 h = p * 3.2;  // 六角形のます目
	vec2 s = vec2(1.0, 1.7320508);
	vec2 a = mod(h, s) - s * 0.5;
	vec2 b = mod(h + s * 0.5, s) - s * 0.5;
	vec2 c = dot(a, a) < dot(b, b) ? a : b;
	vec2 cell = h - c;
	float luck = fract(sin(dot(floor(cell * 4.0 + 0.5), vec2(12.9, 78.2))) * 43758.5);
	float edge = smoothstep(0.44, 0.49, max(abs(c.x), dot(abs(c), s * 0.5)));
	color = mix(color, tint * 1.25, edge * 0.35);
	color *= 0.9 + 0.22 * step(0.82, luck) * (0.5 + 0.5 * sin(run * 1.5 + luck * 40.0));
	float d = length(p - vec2(0.0, 0.15));
	float ring = smoothstep(0.05, 0.0, abs(d - 0.95)) + smoothstep(0.04, 0.0, abs(d - 0.6)) * step(0.0, sin(atan(p.y - 0.15, p.x) * 3.0 + run));
	color = mix(color, tint * 1.5 + 0.1, clamp(ring, 0.0, 1.0) * 0.7);
	color *= 0.93 + 0.07 * step(0.5, fract(p.y * 24.0 + run));
	ALBEDO = color;
}"
	_look.shader = _shader
	_look.set_shader_parameter("wide", wide)
	_look.set_shader_parameter("tint", [Vector3(0.1, 0.42, 0.52), Vector3(0.3, 0.24, 0.56)][picture % 2])
	var face := QuadMesh.new()
	face.size = Vector2(wide, TALL)
	_sheet.mesh = face
	_sheet.material_override = _look
	_sheet.position.y = TALL / 2 + 0.06
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sheet)
	# 床と上の投影機。消えている間も、壁の場所が分かる
	var build := Parts.new()
	for y: float in [0.02, TALL + 0.12]:
		build.box(Vector3(0, y, 0), Vector3(wide, 0.05 if y < 1.0 else 0.14, 0.24), Parts.PLATE, Vector3.ZERO, false)
		build.glow(Vector3(0, y, 0), Vector3(wide - 0.2, 0.06 if y < 1.0 else 0.15, 0.07), Parts.ICE if picture % 2 == 0 else Parts.VIOLET)
	for side: int in [-1, 1]:
		build.box(Vector3((wide / 2 - 0.04) * side, TALL / 2, 0), Vector3(0.08, TALL + 0.1, 0.08), Parts.PLATE, Vector3.ZERO, false)
	_ghost.mesh = build._finish()[0]
	add_child(_ghost)
	_process(0.0)


## 時刻 t に見えているか。切り替わる前は、1秒ちらつく
static func shown(t: float) -> bool:
	var at := fposmod(t, ON + OFF)
	var blink := fmod(at, 0.16) < 0.08
	if at < ON - BLINK:
		return true
	if at < ON:
		return blink
	return at > ON + OFF - BLINK and blink


func _process(_delta: float) -> void:
	_sheet.visible = shown(map.time + phase)
	if _sheet.visible:
		_look.set_shader_parameter("run", map.time)

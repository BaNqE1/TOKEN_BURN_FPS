extends Node3D
## コンクエストの地点1つ。持ち主、確保のゲージ、床の印と光の柱。

const Rules := preload("res://scripts/match/rules.gd")
const MatchConfig := preload("res://scripts/match/match_config.gd")
const TALL := 11.0
const BLUE := Color(0.3, 0.65, 1)
const RED := Color(1, 0.3, 0.25)

var config: MatchConfig = preload("res://data/match.tres")
var letter := "A"
var half := 3.5
var owner_team := -1     # 持っているチーム。-1 なら誰の物でもない
var by := -1             # ゲージを進めたチーム
var part := 0.0          # ゲージ 0..1
var counts := [0, 0]     # 中にいる人数
var clock := 0.0         # 次の1点までの時計
var _paint: Array[StandardMaterial3D] = []
var _letter := Label3D.new()
static var _fade: GradientTexture2D


func _ready() -> void:
	_plate(Vector3(half * 2, 0.004, half * 2), Vector3(0, 0.014, 0), 0.14)
	for side: int in [-1, 1]:
		_plate(Vector3(half * 2 + 0.12, 0.014, 0.12), Vector3(0, 0.016, half * side), 0.9)
		_plate(Vector3(0.12, 0.014, half * 2 + 0.12), Vector3(half * side, 0.016, 0), 0.9)
	_letter.text = letter
	_letter.font_size = 256
	_letter.pixel_size = 0.009
	_letter.outline_size = 0
	_letter.rotation = Vector3(-PI / 2, -PI / 2 if letter == "A" else PI / 2, 0)
	_letter.position.y = 0.03
	_letter.double_sided = false
	add_child(_letter)
	# 光の柱: 上へいくほど薄い。中にいても邪魔にならないよう、細くして真ん中に立てる
	if _fade == null:
		_fade = GradientTexture2D.new()
		_fade.gradient = Gradient.new()
		_fade.gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		_fade.gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		_fade.fill_to = Vector2(0, 1)
	var tube := CylinderMesh.new()
	tube.top_radius = 0.5
	tube.bottom_radius = 0.5
	tube.height = TALL
	tube.cap_top = false
	tube.cap_bottom = false
	var glow := _plate(Vector3.ONE, Vector3(0, 2.2 + TALL / 2, 0), 0.24)
	glow.mesh = tube
	var material: StandardMaterial3D = _paint[-1]
	material.albedo_texture = _fade
	material.uv1_scale.y = 2.0  # 筒の横は、画像の上半分だけを使う
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	tube.material = material
	_show()


func _plate(size: Vector3, at: Vector3, alpha: float) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color.a = alpha
	_paint.append(material)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func restart() -> void:
	owner_team = -1
	by = -1
	part = 0.0
	counts = [0, 0]
	clock = 0.0


## 高さも見る。低い台の上と、跳んでいる間は含み、2階や橋の上は含まない
func contains(at: Vector3) -> bool:
	var local := at - global_position
	return absf(local.x) <= half and absf(local.z) <= half and local.y > -0.5 and local.y < 2.2


## 人数の差 n での、確保の速さ。1人差で1倍、そこから1人ごとに flag_extra を足す
func speed(n: int) -> float:
	return 1.0 + config.flag_extra * (n - 1) if n > 0 else 0.0


func stopped() -> bool:
	return counts[0] > 0 and counts[0] == counts[1]


## a, b: 中にいるチーム0と1の人数。持ち主が変わった瞬間だけ true
func step(delta: float, a: int, b: int) -> bool:
	counts = [a, b]
	if a == b:
		if a == 0:  # 誰もいない。ゆっくり戻る
			part = maxf(0.0, part - delta / (config.flag_time * config.flag_fade))
		return false
	var team := 0 if a > b else 1
	var gain := delta * speed(absi(a - b)) / (config.flag_time * Rules.hold_scale(team))
	if part > 0.0 and by != team:  # まず、相手の途中のゲージを消す
		part -= gain
		if part > 0.0:
			return false
		gain = -part
		part = 0.0
	if owner_team == team:
		return false
	by = team
	part += gain
	if part < 1.0 - 0.000001:
		return false
	owner_team = team
	part = 0.0
	clock = 0.0
	return true


func tint() -> Color:
	return Color.WHITE if owner_team < 0 else BLUE if owner_team == Net.side() else RED


func _show() -> void:
	for material in _paint:
		material.albedo_color = Color(tint(), material.albedo_color.a)
	_letter.modulate = Color(tint(), 0.85)


func _process(_delta: float) -> void:
	_show()

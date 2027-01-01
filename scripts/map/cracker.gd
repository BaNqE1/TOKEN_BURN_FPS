extends "res://scripts/map/door.gd"
## 爆竹。撃つか F で爆ぜ、煙がしばらく目隠しになる。煙は人も弾も通す。
## 開いている = 火がついた後。REARM 秒たつとホストが閉じて、新しい爆竹が下がる。

const China := preload("res://scripts/map/china_props.gd")
const POP := 1.5       # 爆ぜ続ける秒数
const SMOKE := 9.0     # 煙が消えるまで
const REARM := 24.0
const PUFFS := 26
const REACH := 2.5     # 煙の広がり(m)

static var _cloud: StandardMaterial3D

var use := -1
var smoke_at := Vector3.ZERO  # 煙の中心。竿から見た位置
var age := INF                # 火がついてからの秒数
var _string: Node3D
var _smoke := MultiMeshInstance3D.new()
var _sparks := CPUParticles3D.new()
var _spots: Array[Vector3] = []
var _bang := 0.0


func _ready() -> void:
	collision_layer = 0
	add_child(China.make("cracker_pole"))
	_string = China.make("crackers")
	_string.position = Vector3(0, 2.5, 0.5)
	_string.get_child(1).set_meta("hatch", use)
	add_child(_string)
	if _cloud == null:
		_cloud = _soft()
	var sheet := QuadMesh.new()
	sheet.material = _cloud
	_smoke.multimesh = MultiMesh.new()
	_smoke.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_smoke.multimesh.use_colors = true
	_smoke.multimesh.mesh = sheet
	_smoke.multimesh.instance_count = PUFFS
	_smoke.position = smoke_at
	_smoke.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 6, 8))
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_smoke)
	var rng := RandomNumberGenerator.new()  # 煙の形は全員の画面で同じ
	rng.seed = 11
	for i in PUFFS:
		var way := i * 2.4
		var far := sqrt((i + 0.5) / PUFFS)
		_spots.append(Vector3(sin(way) * far, rng.randf(), cos(way) * far))
	_make_sparks()
	reset()


## 縁がぼけた、丸い煙のひとかたまり
static func _soft() -> StandardMaterial3D:
	var image := Image.create_empty(64, 64, true, Image.FORMAT_RGBA8)
	for x in 64:
		for y in 64:
			var far := Vector2(x - 31.5, y - 31.5).length() / 32.0
			image.set_pixel(x, y, Color(1, 1, 1, smoothstep(1.0, 0.35, far + 0.07 * sin(x * 0.5) * cos(y * 0.43))))
	image.generate_mipmaps()
	var out := StandardMaterial3D.new()
	out.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	out.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	out.albedo_texture = ImageTexture.create_from_image(image)
	out.vertex_color_use_as_albedo = true
	out.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	out.billboard_keep_scale = true
	out.cull_mode = BaseMaterial3D.CULL_DISABLED
	return out


func _make_sparks() -> void:
	var bit := BoxMesh.new()
	bit.size = Vector3.ONE * 0.035
	bit.material = StandardMaterial3D.new()
	bit.material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bit.material.albedo_color = Color(1, 0.85, 0.45)
	_sparks.mesh = bit
	_sparks.amount = 70
	_sparks.lifetime = 0.5
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_sparks.emission_box_extents = Vector3(0.1, 0.65, 0.1)
	_sparks.position = Vector3(0, 1.6, 0.5)
	_sparks.spread = 180.0
	_sparks.initial_velocity_min = 2.0
	_sparks.initial_velocity_max = 5.0
	_sparks.gravity = Vector3.DOWN * 9.8
	_sparks.emitting = false
	add_child(_sparks)


func reset() -> void:
	super()
	age = INF
	_show()


func move_to(open: bool) -> void:
	if open and not is_open:
		age = 0.0
		_bang = 0.0
	is_open = open
	if not open:
		age = INF
	_show()


## 次の爆竹が下がるまでは、F を押しても何も起きない
func occupied(_spots: Array) -> bool:
	return is_open and age < REARM - 0.5


func smoking() -> bool:
	return age < SMOKE


func _show() -> void:
	_string.visible = not is_open
	_string.get_child(1).collision_layer = 0 if is_open else 8
	_sparks.emitting = age < POP
	_smoke.visible = smoking()


func _physics_process(delta: float) -> void:
	if age == INF:
		return
	age += delta
	_bang -= delta
	if age < POP and _bang <= 0.0:
		_bang = randf_range(0.05, 0.12)
		Sfx.at("impact", to_global(_sparks.position), 45.0, 2.0).pitch_scale = randf_range(1.3, 2.1)
	_sparks.emitting = age < POP
	_smoke.visible = smoking()
	if _smoke.visible:
		_billow()


func _billow() -> void:
	var grow := 1.0 - pow(1.0 - clampf(age / 1.3, 0.0, 1.0), 2.0)
	var fade := clampf((SMOKE - age) / 2.0, 0.0, 1.0)
	for i in PUFFS:
		var spot := _spots[i]
		var drift := Vector3(sin(age * 0.7 + i), 0.3 * sin(age * 0.9 + i * 2.0), cos(age * 0.6 + i * 1.7)) * 0.16
		var at := Vector3(spot.x * REACH * grow, 0.45 + spot.y * 1.9 * grow, spot.z * REACH * grow) + drift
		_smoke.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (0.7 + 1.5 * grow)), at))
		var shade := 0.66 + 0.16 * spot.y + 0.06 * (i % 3)
		_smoke.multimesh.set_instance_color(i, Color(shade, shade * 0.95, shade * 0.88, 0.96 * fade * grow))

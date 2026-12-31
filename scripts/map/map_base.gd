extends Node3D
## マップの土台。箱、明かり、的の置き方と、色の約束を全マップで共通にする。

const Target := preload("res://scripts/map/target.gd")
const ControlZone := preload("res://scripts/match/control_zone.gd")

const HARD := Color(0.55, 0.57, 0.6)
const LOW := Color(0.35, 0.5, 0.42)
const FLOOR := Color(0.3, 0.31, 0.33)
const STEP := Color(0.62, 0.52, 0.3)
const WOOD := Color(0.5, 0.27, 0.13)  # 撃ち抜ける壁
const LOW_HEIGHT := 1.25
const STEP_HEIGHT := 0.4  # ジャンプ(0.5m)だけで登れる

var title := ""
var target_body := Target.Body.DUMMY  # 練習の的の見た目と当たり判定
var spawns: Array[Transform3D] = []  # 0=ホスト(1人のときの自分) 1=相手
var zone: ControlZone                # なければ null


## 1人で練習するときだけ置く的
func add_practice_targets() -> void:
	pass


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 35, 0)
	sun.light_energy = 0.9
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.68, 0.75)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.55
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


func _box(at: Vector3, size: Vector3, color: Color, solid := true, density := 0.0) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = at
	add_child(visual)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		var body := StaticBody3D.new()
		body.position = at
		if density > 0.0:
			body.set_meta("density", density)
			body.set_meta("size", size)
		body.add_child(collider)
		add_child(body)


## x0..x1, z0..z1 の範囲に、base から上へ height の箱を置き、180度回した反対側にも同じものを置く
func _pair(x0: float, x1: float, z0: float, z1: float, height: float, color: Color,
		density := 0.0, base := 0.0) -> void:
	var at := Vector3((x0 + x1) / 2, base + height / 2, (z0 + z1) / 2)
	var size := Vector3(x1 - x0, height, z1 - z0)
	_box(at, size, color, true, density)
	_box(at * Vector3(-1, 1, -1), size, color, true, density)


func _sign(text: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.pixel_size = 0.004
	label.outline_size = 12
	label.position = at
	add_child(label)


## turn=PI で +Z(初期位置の側)を向く
func _dummy_at(at: Vector3, eye: float, lean: float, turn := PI) -> Target:
	var dummy := Target.new()
	dummy.position = at
	dummy.body = target_body
	dummy.rotation.y = turn
	dummy.pose.eye_height = eye
	dummy.pose.crouch = 1.0 if eye < 1.2 else 0.0
	dummy.pose.lean = lean
	add_child(dummy)
	return dummy

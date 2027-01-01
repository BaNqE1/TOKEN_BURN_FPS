extends Node3D
## 銃の見た目の土台。原点は狙いの中心、前が -Z。形は ar_model.gd / pistol_model.gd で作る。

const METAL := Color(0.13, 0.14, 0.15)
const FURNITURE := Color(0.22, 0.23, 0.24)
const GLOVE := Color(0.16, 0.17, 0.19)
const SLEEVE := Color(0.2, 0.45, 0.75)

var first_person := false
var quiet := false               # 発射の光を出さない
var muzzle := Vector3.ZERO
var hip := Vector3.ZERO          # 腰だめで構える位置(カメラから)
var aim := Vector3.ZERO          # ADSの位置
var held := Vector3.ZERO         # 人形に持たせるときのずらし。握りを手に合わせる
var reach := Vector3.ZERO        # 人形の両手を、ふつうの構えからずらす量
var support := Vector3.ZERO      # 人形の左手だけを、さらにずらす量
var barrel := 0.0                # 握りから銃口までの長さ(m)。0より大きい銃は、壁の前で人形が銃口を上げる
var tilt_move := Vector3(-0.05, 0.1, -0.16)  # リロード: 弾倉の口を見せる傾け方
var tilt_turn := Vector3(0.3, 0.3, -0.75)
var at_mag := Vector3.ZERO       # リロード: 左手が弾倉をつかむまでの移動
var mag_drop := Vector3(-0.09, -0.34, 0.1)  # リロード: 弾倉を持っていく先。画面の外
var at_bolt := Vector3.ZERO      # リロード: 左手がボルト(スライド)をつかむまでの移動
var flash: MeshInstance3D
var mag := Node3D.new()          # 弾倉。リロードで動かす
var slide := Node3D.new()        # 拳銃のスライド。撃つと下がる
var left_hand := Node3D.new()    # 自分の画面でだけ見える手


func _ready() -> void:
	add_child(mag)
	add_child(slide)
	add_child(left_hand)
	_build()
	var ball := SphereMesh.new()
	ball.radius = 0.03
	ball.height = 0.06
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1, 0.8, 0.4)
	flash = _add(ball, muzzle + Vector3(0, 0, -0.03), glow)
	flash.visible = false


func _build() -> void:
	pass


## 自分の画面での材質。壁に近づいても銃がめり込んで見えない
func _own_view(source: StandardMaterial3D) -> Material:
	var material: StandardMaterial3D = source.duplicate()
	material.use_z_clip_scale = true
	material.z_clip_scale = 0.2
	return material


## 1発撃った。2丁の銃は、ここで撃つ側を替える
func shoot() -> void:
	pass


## 手に持つ弾の色を替える。弾の種類を選べる銃だけ
func show_shell(_fiery: bool) -> void:
	pass


## 銃ごとの動き。reload はリロードの進み具合 0..1、負ならしていない
func animate(_delta: float, _reload: float) -> void:
	pass


## 変換済みのモデルを取り付ける。mag と slide は動く部品へ付ける
func _use(scene: PackedScene, body: Node3D = self, clip: Node3D = mag) -> void:
	var model: Node3D = scene.instantiate()
	for part: MeshInstance3D in model.get_children():
		model.remove_child(part)
		part.owner = null
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if first_person:
			for i in part.mesh.get_surface_count():
				part.set_surface_override_material(i, _own_view(part.mesh.surface_get_material(i)))
		var into: Node3D = {"mag": clip, "slide": slide}.get(String(part.name), body)
		into.add_child(part)
	model.free()


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	if first_person:
		# 壁に近づいても、銃が壁にめり込んで見えない
		material.use_z_clip_scale = true
		material.z_clip_scale = 0.2
	return material


## 手と前腕。球とカプセルだけ
func _arm(parent: Node3D, hand: Vector3, elbow: Vector3) -> void:
	var palm := SphereMesh.new()
	palm.radius = 0.034
	palm.height = 0.062
	_add(palm, hand, _material(GLOVE), parent)
	var sleeve := CapsuleMesh.new()
	sleeve.radius = 0.03
	sleeve.height = hand.distance_to(elbow)
	var part := _add(sleeve, (hand + elbow) * 0.5, _material(SLEEVE), parent)
	part.basis = Basis(Quaternion(Vector3.UP, (hand - elbow).normalized()))


func _add(mesh: Mesh, at: Vector3, material: Material, parent: Node3D = self) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


func _box(at: Vector3, size: Vector3, color: Color, tilt := 0.0, parent: Node3D = self) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add(mesh, at, _material(color), parent).rotation_degrees.x = tilt


func _tube(at: Vector3, radius: float, length: float, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	_add(mesh, at, _material(color)).rotation_degrees.x = 90

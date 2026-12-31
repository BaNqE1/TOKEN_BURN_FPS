extends Node3D
## アロナの体。人形と同じ姿勢(BodyPose)を受け取り、骨を動かす。
## 当たり判定も、動かした後の骨の位置から作るので、見た目についてくる。

const BodyPose := preload("res://scripts/player/body_pose.gd")
const SCALE := 1.27                       # 立ったときの目線が人形とそろう大きさ
const SKULL := Vector3(0, 1.30, -0.04)        # モデルの中での頭の中心。プレイヤーの視点と重なる
const TURN := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))  # モデルは +Z 向き
const HAND := 0.05                        # 手首から手のひらまで
const ANKLE := 0.095                      # 人形より足首が高い分

## 部位名 -> 半径(m)。長さは骨で決まる
const RADIUS := {
	"head": 0.185, "chest": 0.13, "belly": 0.115, "skirt": 0.18,
	"upper_arm_l": 0.06, "upper_arm_r": 0.06, "forearm_l": 0.065, "forearm_r": 0.065,
	"thigh_l": 0.075, "thigh_r": 0.075, "shin_l": 0.06, "shin_r": 0.06, "foot_l": 0.05, "foot_r": 0.05,
}

const SKIRT := ["SkirtF00", "SkirtF_L_00", "SkirtF_R_00", "SkirtL00", "SkirtR00", "SkirtB00", "SkirtB_L_00", "SkirtB_R_00"]
## リボンの両端を寝かせる角度 [左右(rad), 前後(rad)]。髪の輪郭からはみ出さず、遮蔽から頭より先に見えない
const RIBBON := {"Bone079": [1.2, 0.4], "Bone083": [-1.7, -0.5]}
const SHORTS := Color(0.13, 0.2, 0.36)
const ENEMY_SHORTS := Color(0.36, 0.08, 0.1)
const ENEMY_PAINT := {"Object_7": 1.6, "Object_15": 3.2, "Object_17": 1.0}  # 服、髪、輪 -> 赤くする強さ

var halo: Node3D
var _shorts := {}   # スカートの下にはかせる、不透明なショートパンツ
var _skeleton: Skeleton3D
static var _enemy := {}  # 敵の色の材質。全員で使い回す
var _to_body := Transform3D(TURN.scaled(Vector3.ONE * SCALE), Vector3.ZERO)
var _index := {}
var _rest := {}     # 骨の番号 -> 初期姿勢(モデル全体から見た)
var _now := {}      # 骨の番号 -> いまの姿勢


func _init() -> void:
	var scene: Node3D = preload("res://models/arona.scn").instantiate()
	scene.transform = _to_body
	add_child(scene)
	_skeleton = scene.find_children("*", "Skeleton3D")[0]
	halo = _skeleton.get_node("Object_17")
	for i in _skeleton.get_bone_count():
		var title := _skeleton.get_bone_name(i)
		_index[title.left(title.rfind("_"))] = i
		_rest[i] = _skeleton.get_bone_global_rest(i)
	for title in ["hips", "l", "r"]:
		var mesh := CapsuleMesh.new()
		mesh.radius = 0.095 if title == "hips" else 0.088
		mesh.height = 0.29 if title == "hips" else 0.34
		mesh.material = StandardMaterial3D.new()
		mesh.material.albedo_color = SHORTS
		mesh.material.roughness = 1.0
		var part := MeshInstance3D.new()
		part.mesh = mesh
		add_child(part)
		_shorts[title] = part
	for mesh: GeometryInstance3D in scene.find_children("*", "MeshInstance3D"):
		mesh.extra_cull_margin = 1.0  # しゃがみや倒れた姿で、画面端で消えないように


## 敵なら服と髪を赤くする。味方は元の青
func paint(enemy: bool) -> void:
	for title: String in ENEMY_PAINT:
		var mesh: MeshInstance3D = _skeleton.get_node(title)
		if not _enemy.has(title):
			var made := ShaderMaterial.new()
			made.shader = preload("res://shaders/enemy.gdshader")
			made.set_shader_parameter("paint", mesh.get_active_material(0).albedo_texture)
			made.set_shader_parameter("gain", ENEMY_PAINT[title])
			_enemy[title] = made
		mesh.set_surface_override_material(0, _enemy[title] if enemy else null)
	for part: MeshInstance3D in _shorts.values():
		part.mesh.material.albedo_color = ENEMY_SHORTS if enemy else SHORTS


## 姿勢を反映し、部位名 -> [始点, 終点](足元が原点、前が -Z)を返す
func apply(pose: BodyPose) -> Dictionary:
	_now.clear()
	var dummy := pose.segments()
	var to_model := _to_body.affine_inverse()
	var torso := TURN * pose.torso_basis() * TURN
	var skull := to_model * pose.head()
	var hips: Transform3D = _rest[_index["Hips"]]
	_place("Hips", torso * hips.basis, skull - torso * (SKULL - hips.origin))

	var view := Basis(Vector3.BACK, -pose.lean * pose.lean_angle * 0.4) * Basis(Vector3.RIGHT, clampf(pose.pitch, -0.8, 0.8))
	view = TURN * view * TURN
	var head: Transform3D = _rest[_index["Head"]]
	_place("Head", view * head.basis, skull - view * (SKULL - head.origin))

	var out := {
		"head": [pose.head(), pose.head()],
		"chest": _spine(torso, skull, 1.10, 1.04),
		"belly": _spine(torso, skull, 0.97, 0.92),
		"skirt": _spine(torso, skull, 0.82, 0.76),
	}
	var raise := 0.0  # 脚がどれだけ前へ上がっているか。スカートの前を持ち上げる
	for side: String in ["l", "r"]:
		var name_side := "Left" if side == "l" else "Right"
		var sign := -1.0 if side == "l" else 1.0
		var pole := TURN * Vector3(lerpf(0.5, -0.1, absf(pose.lean)) * sign, -1, 0.2)
		var arm := _limb(name_side + " arm", name_side + " elbow", name_side + " wrist",
				to_model * (dummy["forearm_" + side][1] as Vector3), pole, HAND)
		out["upper_arm_" + side] = [_to_body * arm[0], _to_body * arm[1]]
		out["forearm_" + side] = [_to_body * arm[1], _to_body * arm[2]]
		var foot: Vector3 = dummy["shin_" + side][1] + Vector3.UP * ANKLE
		var leg := _limb(name_side + " leg", name_side + " knee", name_side + " ankle",
				to_model * foot, TURN * Vector3(0.15 * sign, 0.4, -1), 0.0)
		var ankle: Transform3D = _rest[_index[name_side + " ankle"]]
		_place(name_side + " ankle", ankle.basis, leg[2])
		var toe: Vector3 = leg[2] + (_rest[_index[name_side + " toe"]].origin - ankle.origin)
		out["thigh_" + side] = [_to_body * leg[0], _to_body * leg[1]]
		out["shin_" + side] = [_to_body * leg[1], _to_body * leg[2]]
		out["foot_" + side] = [_to_body * (leg[2] + Vector3(0, -0.07, 0)), _to_body * (toe + Vector3(0, 0.03, 0.02))]
		var thigh: Vector3 = leg[1] - leg[0]
		raise = maxf(raise, atan2(thigh.z, -thigh.y))
		var along := (thigh * SCALE).normalized()
		_shorts[side].transform = Transform3D(Basis(Quaternion(Vector3.UP, TURN * -along)), _to_body * leg[0] + TURN * along * 0.12)
	var pelvis: Vector3 = (out.thigh_l[0] + out.thigh_r[0]) * 0.5
	_shorts.hips.transform = Transform3D(Basis(Vector3.BACK, PI / 2), pelvis + Vector3(0, 0, -0.02))
	# スカートは体が傾いても下へ垂れる。前だけは、上がった脚に押されて少し持ち上がる
	for title: String in SKIRT:
		var lift := minf(raise, 1.0) * (0.45 if title.begins_with("SkirtF") else 0.0)
		_place(title, Basis(Vector3.RIGHT, -lift) * _rest[_index[title]].basis, _global(_index[title]).origin)
	for title: String in RIBBON:
		var fold := TURN * Basis(Vector3.RIGHT, RIBBON[title][1]) * Basis(Vector3.BACK, RIBBON[title][0]) * TURN
		var ribbon := _global(_index[title])
		_place(title, view * fold * view.inverse() * ribbon.basis, ribbon.origin)
	halo.visible = pose.crouch < 0.3  # しゃがんで隠れているとき、輪で居場所がばれないように
	return out


func _spine(torso: Basis, skull: Vector3, top: float, bottom: float) -> Array:
	return [_to_body * (skull + torso * (Vector3(0, top, 0) - SKULL)), _to_body * (skull + torso * (Vector3(0, bottom, 0) - SKULL))]


## 付け根、関節、先端の骨を target へ伸ばす。戻り値は3点の位置
func _limb(root: String, middle: String, tip: String, target: Vector3, pole: Vector3, reach: float) -> Array:
	var a: Transform3D = _rest[_index[root]]
	var b: Transform3D = _rest[_index[middle]]
	var c: Transform3D = _rest[_index[tip]]
	var from := _global(_index[root]).origin
	var upper := a.origin.distance_to(b.origin)
	var lower := b.origin.distance_to(c.origin)
	var bend := BodyPose._two_bone(from, target, upper, lower + reach, pole)
	var first := Basis(Quaternion((b.origin - a.origin).normalized(), (bend[0] - from).normalized()))
	var second := Basis(Quaternion((c.origin - b.origin).normalized(), (bend[1] - bend[0]).normalized()))
	_place(root, first * a.basis, from)
	_place(middle, second * b.basis, bend[0])
	var end: Vector3 = bend[0] + (bend[1] - bend[0]).normalized() * lower
	_place(tip, second * c.basis, end)
	return [from, bend[0], bend[1] if reach > 0.0 else end]


func _global(bone: int) -> Transform3D:
	if not _now.has(bone):
		var parent := _skeleton.get_bone_parent(bone)
		_now[bone] = _rest[bone] if parent < 0 else _global(parent) * _skeleton.get_bone_rest(bone)
	return _now[bone]


func _place(title: String, basis: Basis, origin: Vector3) -> void:
	var bone: int = _index[title]
	var parent := _global(_skeleton.get_bone_parent(bone))
	_now[bone] = Transform3D(basis.orthonormalized(), origin)
	var local: Transform3D = parent.affine_inverse() * _now[bone]
	_skeleton.set_bone_pose_position(bone, local.origin)
	_skeleton.set_bone_pose_rotation(bone, local.basis.get_rotation_quaternion())

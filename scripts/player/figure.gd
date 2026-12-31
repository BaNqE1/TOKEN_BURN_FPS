extends Node3D
## キャラの体。寸法と骨の名前は characters.gd にある。人形と同じ姿勢(BodyPose)を受け取り、骨を動かす。
## 当たり判定も、動かした後の骨の位置から作るので、見た目についてくる。

const BodyPose := preload("res://scripts/player/body_pose.gd")
const Characters := preload("res://scripts/player/characters.gd")
const TURN := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))  # モデルは +Z 向き
const LIMB_BONE := {"upper_arm": " arm", "forearm": " elbow", "thigh": " leg", "shin": " knee", "foot": " ankle"}
const SHORTS := Color(0.13, 0.2, 0.36)
const ENEMY_SHORTS := Color(0.36, 0.08, 0.1)
const RED := Color(0.95, 0.16, 0.14)
const BLUE := Color(0.2, 0.5, 1.0)
# 長い髪とコートが、真下から外へ開く角度の上限(rad)。遮蔽からはみ出さないように
const HAIR_ANGLE := 0.2
const COAT_ANGLE := 0.02

var title := Characters.current   # characters.gd の名前
var who: Dictionary = Characters.LIST[title]
var _halo: Array[Node3D] = []
var _hang := {}     # 垂れるもの(髪、裾)の骨 -> 根元から先までの向きと長さ
var _shorts := {}   # スカートの下にはかせる、不透明なショートパンツ
var _skeleton: Skeleton3D
static var _scenes := {}  # 一度読んだモデルは持っておき、替えるたびに止まらないようにする
static var _paints := {}  # 敵と味方の色の材質。全員で使い回す
var _scale: float = who.scale
var _skull: Vector3 = who.skull  # モデルの中での頭の中心。プレイヤーの視点と重なる
var _to_body := Transform3D(TURN.scaled(Vector3.ONE * _scale), Vector3.ZERO)
var _index := {}
var _rest := {}     # 骨の番号 -> 初期姿勢(モデル全体から見た)
var _now := {}      # 骨の番号 -> いまの姿勢


func _init() -> void:
	if not _scenes.has(title):
		_scenes[title] = load(who.scene)
	var scene: Node3D = _scenes[title].instantiate()
	scene.transform = _to_body
	add_child(scene)
	_skeleton = scene.find_children("*", "Skeleton3D")[0]
	_hang = _skeleton.get_meta("hang", {})
	for i in _skeleton.get_bone_count():
		var bone := _skeleton.get_bone_name(i)
		if title == "arona":  # 名前の後ろに番号が付いている
			bone = bone.left(bone.rfind("_"))
		_index[bone] = i
		_rest[i] = _skeleton.get_bone_global_rest(i)
	for part_name: String in ["hips", "l", "r"] if who.has("shorts") else []:
		var mesh := CapsuleMesh.new()
		mesh.radius = who.shorts[0] if part_name == "hips" else who.shorts[1]
		mesh.height = 0.29 if part_name == "hips" else 0.34
		mesh.material = StandardMaterial3D.new()
		mesh.material.albedo_color = SHORTS
		mesh.material.roughness = 1.0
		var part := MeshInstance3D.new()
		part.mesh = mesh
		add_child(part)
		_shorts[part_name] = part
	for mesh: GeometryInstance3D in scene.find_children("*", "MeshInstance3D"):
		mesh.extra_cull_margin = 1.0  # しゃがみや倒れた姿で、画面端で消えないように
		if _role(mesh) == "halo":
			_halo.append(mesh)


## 服、髪、輪のどれか。それ以外は空
func _role(mesh: Node) -> String:
	if title == "arona":
		return {"Object_7": "cloth", "Object_15": "hair", "Object_17": "halo"}.get(str(mesh.name), "")
	return str(mesh.name).get_slice("_", 0)


## 敵なら服と髪を赤くする。味方は元の色のまま(元が赤いキャラは青くする)
func paint(enemy: bool) -> void:
	for mesh: MeshInstance3D in _skeleton.find_children("*", "MeshInstance3D", false):
		var how: Array = who.enemy.get(_role(mesh), []) if enemy else who.get("ally", {}).get(_role(mesh), [])
		if how.is_empty():
			mesh.set_surface_override_material(0, null)
			continue
		var key := [title, mesh.name, enemy]
		if not _paints.has(key):
			var made := ShaderMaterial.new()
			made.shader = preload("res://shaders/enemy.gdshader")
			made.set_shader_parameter("paint", mesh.mesh.surface_get_material(0).albedo_texture)
			made.set_shader_parameter("color", RED if enemy else BLUE)
			made.set_shader_parameter("gain", how[0])
			made.set_shader_parameter("wash", how[1])
			_paints[key] = made
		mesh.set_surface_override_material(0, _paints[key])
	for part: MeshInstance3D in _shorts.values():
		part.mesh.material.albedo_color = ENEMY_SHORTS if enemy else SHORTS


func show_halo(on: bool) -> void:
	for each in _halo:
		each.visible = on


## 姿勢を反映し、部位名 -> [始点, 終点](足元が原点、前が -Z)を返す
func apply(pose: BodyPose) -> Dictionary:
	_now.clear()
	var dummy := pose.segments()
	var to_model := _to_body.affine_inverse()
	var torso := TURN * pose.torso_basis() * TURN
	var skull := to_model * pose.head()
	var hips: Transform3D = _rest[_index["Hips"]]
	_place("Hips", torso * hips.basis, skull - torso * (_skull - hips.origin))

	var view := Basis(Vector3.BACK, -pose.lean * pose.lean_angle * 0.4) * Basis(Vector3.RIGHT, clampf(pose.pitch, -0.8, 0.8))
	view = TURN * view * TURN
	var head: Transform3D = _rest[_index["Head"]]
	_place("Head", view * head.basis, skull - view * (_skull - head.origin))

	var out := {
		"head": [pose.head(), pose.head()],
	}
	for part: String in who.spine:
		var line: Array = who.spine[part]
		out[part] = [_to_body * (skull + torso * ((line[0] as Vector3) - _skull)), _to_body * (skull + torso * ((line[1] as Vector3) - _skull))]
	var raise := 0.0  # 脚がどれだけ前へ上がっているか。スカートの前を持ち上げる
	for side: String in ["l", "r"]:
		var name_side := "Left" if side == "l" else "Right"
		var sign := -1.0 if side == "l" else 1.0
		var pole := TURN * Vector3(lerpf(0.5, -0.1, absf(pose.lean)) * sign, -1, 0.2)
		_limb(name_side + " arm", name_side + " elbow", name_side + " wrist",
				to_model * (dummy["forearm_" + side][1] as Vector3), pole, who.hand)
		var foot: Vector3 = dummy["shin_" + side][1] + Vector3.UP * who.ankle
		var leg := _limb(name_side + " leg", name_side + " knee", name_side + " ankle",
				to_model * foot, TURN * Vector3(0.15 * sign, 0.4, -1), 0.0)
		var ankle: Transform3D = _rest[_index[name_side + " ankle"]]
		_place(name_side + " ankle", ankle.basis, leg[2])
		for part: String in LIMB_BONE:
			var bone: int = _index[name_side + LIMB_BONE[part]]
			var moved: Transform3D = _to_body * (_now[bone] as Transform3D) * (_rest[bone] as Transform3D).affine_inverse()
			var line: Array = who.limbs[part]
			var flip := Vector3(-sign, 1, 1)
			out[part + "_" + side] = [moved * ((line[0] as Vector3) * flip), moved * ((line[1] as Vector3) * flip)]
		var thigh: Vector3 = leg[1] - leg[0]
		raise = maxf(raise, atan2(thigh.z, -thigh.y))
		var along := (thigh * _scale).normalized()
		if _shorts:
			_shorts[side].transform = Transform3D(Basis(Quaternion(Vector3.UP, TURN * -along)), _to_body * leg[0] + TURN * along * 0.12)
	if _shorts:
		var pelvis := _to_body * ((_global(_index["Left leg"]).origin + _global(_index["Right leg"]).origin) * 0.5)
		_shorts.hips.transform = Transform3D(Basis(Vector3.BACK, PI / 2), pelvis + Vector3(0, 0, -0.02))
	# スカートは体が傾いても下へ垂れる。前だけは、上がった脚に押されて少し持ち上がる
	for bone: String in who.get("skirt", []):
		var lift := minf(raise, 1.0) * (0.45 if bone.begins_with("SkirtF") else 0.0)
		_place(bone, Basis(Vector3.RIGHT, -lift) * _rest[_index[bone]].basis, _global(_index[bone]).origin)
	for bone: String in _hang:
		_drop(bone, raise)
	for bone: String in who.get("ribbon", {}):
		var angles: Array = who.ribbon[bone]
		var fold := TURN * Basis(Vector3.RIGHT, angles[1]) * Basis(Vector3.BACK, angles[0]) * TURN
		var ribbon := _global(_index[bone])
		_place(bone, view * fold * view.inverse() * ribbon.basis, ribbon.origin)
	show_halo(pose.crouch < 0.3)  # しゃがんで隠れているとき、輪で居場所がばれないように
	return out


## 髪やコートの裾を、体の傾きに関係なく下へ垂らす。床に届くときは縮める
func _drop(title_: String, raise: float) -> void:
	var bone: int = _index[title_]
	var from := _global(bone).origin
	var line: Vector3 = _hang[title_]
	var out := Vector3(line.x, 0, line.z)
	var angle := atan2(out.length(), -line.y)
	if not title_.begins_with("Skirt"):
		angle = minf(angle, HAIR_ANGLE if title_.begins_with("Hair") else COAT_ANGLE)
	var aim := out.normalized() * sin(angle) + Vector3.DOWN * cos(angle)
	if title_.begins_with("SkirtA") and title_ != "SkirtAB":  # 前の裾は、上がった脚に押される
		aim = Basis(Vector3.RIGHT, -minf(raise, 1.0) * 0.6) * aim
	var room := ((_to_body * from).y - 0.04) / (line.length() * _scale * maxf(-aim.y, 0.1))
	_place(title_, Basis(Quaternion(line.normalized(), aim)), from)
	_skeleton.set_bone_pose_scale(bone, Vector3(1, clampf(room, 0.1, 1.0), 1))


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

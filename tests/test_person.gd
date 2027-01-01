extends Node
## 選べるキャラ全員の当たり判定が、見えている体と合っているかを確かめる。

const Dummy := preload("res://scripts/player/dummy.gd")
const POSES := {  # 目線, リーン, 仰角, 歩幅, 位相, 銃
	"立ち": [1.65, 0, 0, 0, 0, 0], "歩き": [1.65, 0, 0, 0.4, 1.4, 0], "しゃがみ": [1.05, 0, 0, 0, 0, 0],
	"滑り": [0.85, 0, 0, 0, 0, 0], "リーン": [1.65, 1, 0, 0, 0, 0], "拳銃": [1.65, 0, 0, 0, 0, 1],
}
const LOOSE := ["Skirt", "Bone", "Holo", "Hair", "Coat"]  # 髪、リボン、裾、輪。判定に入れない
const Characters := preload("res://scripts/player/characters.gd")

var failed := 0


func check(ok: bool, text: String) -> void:
	print("OK   " if ok else "NG   ", text)
	failed += 0 if ok else 1


func _ready() -> void:
	for title: String in Characters.LIST:
		_check(title)
	_change()
	Characters.current = "arona"
	var ar: Resource = load("res://data/weapons/ar.tres")
	check(ar.part_damage("skirt") == ar.belly_damage and ar.part_damage("foot_l") == ar.chest_damage * ar.limb_scale, "腰は腹、足は手足と同じダメージ")
	for pose: Array in [["立ち", 1.65, 0.0, 0.0], ["しゃがみ", 1.05, 0.0, 0.0], ["右リーン", 1.65, 1.0, 0.0], ["左リーン", 1.65, -1.0, 0.0],
			["しゃがみリーン", 1.05, 1.0, 0.0], ["見上げ", 1.65, 0.0, 0.6], ["見下ろし", 1.65, 0.0, -0.6]]:
		var out := _ribbon_out(pose[1], pose[2], pose[3])
		check(out[0] < 0.02 and out[1] < 0.02 and out[2] < 0.02, "%s: リボンが髪の輪郭から出ない(正面%.3f 横%.3f 上%.3f m)" % [pose[0], out[0], out[1], out[2]])
	print("失敗: %d件" % failed)
	get_tree().quit(failed)


func _check(who: String) -> void:
	Characters.current = who
	var name_: String = Characters.LIST[who].name
	check(Characters.radii(who).head <= 0.17, "%s: 頭の判定は半径17cm以下 (%.1fcm)" % [name_, Characters.radii(who).head * 100])
	var config: Resource = load("res://data/movement.tres")
	var dummy := Dummy.new()
	dummy.body = Dummy.Body.PERSON
	add_child(dummy)
	for title: String in POSES:
		var q: Array = POSES[title]
		dummy.pose.set_stance(q[0], config)
		dummy.pose.lean = q[1]
		dummy.pose.pitch = q[2]
		dummy.pose.stride = q[3]
		dummy.pose.phase = q[4]
		dummy.hold(q[5])
		dummy.apply_pose()
		var eye: Vector3 = dummy.pose.head()
		check(dummy.raycast(eye + Vector3(0, 0, -5), Vector3.BACK).get("part") == "head", name_ + " " + title + ": 目線の高さを撃つと頭に当たる")
		check(dummy.raycast(eye + Vector3(0, 0.25, -5), Vector3.BACK).is_empty(), name_ + " " + title + ": リボンと輪には当たらない")
		var gaps := _gaps(dummy)
		gaps.sort()
		var most := 0.065 if who in ["miyu", "saori"] else 0.05  # 双眼鏡、ポーチ、コートの肩は判定に入れない
		check(gaps[int(gaps.size() * 0.95)] < most, "%s %s: 体の95%%が判定から%.1fcm以内 (95%% %.1fcm, 最大 %.1fcm)" % [name_, title, most * 100, gaps[int(gaps.size() * 0.95)] * 100, gaps[-1] * 100])
		var hits := {}
		for x in range(-20, 21):
			for y in range(0, 100):
				var part: String = dummy.raycast(Vector3(eye.x + x * 0.02, y * 0.02, -5), Vector3.BACK).get("part", "")
				if part != "":
					hits[part] = hits.get(part, 0) + 1
		print("     正面から見える面積(cm2) ", hits.keys().map(func(k: String) -> String: return "%s %d" % [k, hits[k] * 4]))
		check(hits.get("chest", 0) * 4 >= (100 if title == "しゃがみ" else 150), name_ + " " + title + ": 正面から胸を狙える")
		var over := _over_head(dummy)
		check(over < 0.02, "%s %s: 頭の判定が、見えている頭からはみ出さない (%.1fcm)" % [name_, title, over * 100])
	dummy.free()


## 頭の球の輪郭が、正面と横から見て、頭のモデル(髪と帽子を含む)の外へどれだけ出ているか
func _over_head(dummy: Dummy) -> float:
	const STEPS := 16
	var most := 0.0
	var points := _points(dummy, func(bone: String) -> bool: return bone.begins_with("Head") or bone.begins_with("Bone"), false)
	for side: int in [0, 2]:
		var edge := PackedFloat32Array()
		edge.resize(STEPS)
		for p: Vector3 in points:
			var q := p - dummy.pose.head()
			var k := int((atan2(q.y, q[side]) + PI) / TAU * STEPS) % STEPS
			edge[k] = maxf(edge[k], Vector2(q[side], q.y).length())
		for k in STEPS:
			if k >= STEPS / 2:  # 上半分だけ。下は首
				var seen := maxf(edge[k], minf(edge[(k + 1) % STEPS], edge[k - 1]))
				most = maxf(most, dummy._radius.head - seen)
	return most


## 着替えても、数と形がそのキャラのものになる
func _change() -> void:
	Characters.current = "arona"
	var dummy := Dummy.new()
	dummy.body = Dummy.Body.PERSON
	add_child(dummy)
	dummy.paint(true)
	for who: String in ["saori", "miyu", "aris", "aru", "arona"]:
		Characters.current = who
		dummy.rebuild()
		check(dummy._figure.title == who and dummy._radius == Characters.radii(who) and dummy.parts.size() == dummy._radius.size()
				and dummy._segments.size() == dummy._radius.size() and dummy.get_child_count() == dummy.parts.size() + 2, Characters.LIST[who].name + "に着替えられる")
	dummy.free()


## 皮膚と服の各頂点が、いちばん近い判定からどれだけはみ出しているか
func _gaps(dummy: Dummy) -> Array:
	var out := []
	var points := _points(dummy, func(bone: String) -> bool: return not LOOSE.any(func(head: String) -> bool: return bone.begins_with(head)), true)
	for i in range(0, points.size(), 5):
		var gap := INF
		for part: String in dummy._segments:
			var on := Geometry3D.get_closest_point_to_segment(points[i], dummy._segments[part][0], dummy._segments[part][1])
			gap = minf(gap, points[i].distance_to(on) - dummy._radius[part])
		out.append(maxf(gap, 0.0))
	return out


## 動かした後の頂点の位置。wanted が真になる骨に、7割以上ついているものだけ。only_body なら髪と輪のメッシュを除く
func _points(dummy: Dummy, wanted: Callable, only_body: bool) -> PackedVector3Array:
	var out := PackedVector3Array()
	var skeleton: Skeleton3D = dummy._figure._skeleton
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", false):
		var role: String = dummy._figure._role(mesh)
		if role == "halo" or (only_body and (role == "hair" or (dummy._figure.title == "arona" and not str(mesh.name) in ["Object_7", "Object_13"]))):
			continue
		var arrays := mesh.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		if bones.is_empty():
			continue
		var each := bones.size() / verts.size()
		var turn := {}
		var good := {}
		for i in mesh.skin.get_bind_count():
			var bone := mesh.skin.get_bind_bone(i)
			if bone < 0:
				bone = skeleton.find_bone(mesh.skin.get_bind_name(i))
			turn[i] = skeleton.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(i)
			good[i] = wanted.call(skeleton.get_bone_name(bone))
		for v in verts.size():
			var at := Vector3.ZERO
			var share := 0.0
			for k in each:
				var weight := weights[v * each + k]
				at += (turn[bones[v * each + k]] * verts[v]) * weight
				share += weight if good[bones[v * each + k]] else 0.0
			if share >= 0.7:
				out.append(dummy._figure._to_body * at)
	return out


## リボンが髪の輪郭からどれだけ外へ出ているか(m)。[正面から見て, 横から見て, 頭のてっぺんより上へ]
func _ribbon_out(eye: float, lean: float, pitch: float) -> Array:
	const RIBBON := ["Bone079", "Bone080", "Bone081", "Bone083", "Bone084", "Bone085"]
	const STEPS := 48
	var who := Dummy.new()
	who.body = Dummy.Body.PERSON
	add_child(who)
	who.pose.set_stance(eye, load("res://data/movement.tres"))
	who.pose.lean = lean
	who.pose.pitch = pitch
	who.apply_pose()
	var skeleton: Skeleton3D = who._figure._skeleton
	var head := who.pose.head()
	var points := {true: [], false: []}  # リボンか -> 頭の中心から見た位置
	for mesh_name: String in ["Object_7", "Object_15"]:  # 体とリボン、髪
		var mesh: MeshInstance3D = skeleton.get_node(mesh_name)
		var arrays := mesh.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var each := bones.size() / verts.size()
		for v in verts.size():
			var at := Vector3.ZERO
			var ribbon := false
			for q in each:
				var weight := weights[v * each + q]
				if weight <= 0.0:
					continue
				var bind := bones[v * each + q]
				var bone := mesh.skin.get_bind_bone(bind)
				if bone < 0:
					bone = skeleton.find_bone(mesh.skin.get_bind_name(bind))
				ribbon = ribbon or skeleton.get_bone_name(bone).left(7) in RIBBON
				at += skeleton.get_bone_global_pose(bone) * (mesh.skin.get_bind_pose(bind) * verts[v]) * weight
			if ribbon or mesh_name == "Object_15":
				points[ribbon].append(who._figure._to_body * at - head)
	who.free()
	var out := []
	for side: int in [0, 2]:
		var edge := PackedFloat32Array()
		edge.resize(STEPS)
		var step := func(p: Vector3) -> int: return int((atan2(p.y, p[side]) + PI) / TAU * STEPS) % STEPS
		for p: Vector3 in points[false]:
			edge[step.call(p)] = maxf(edge[step.call(p)], Vector2(p[side], p.y).length())
		var most := -1.0
		for p: Vector3 in points[true]:
			var k: int = step.call(p)
			var around := maxf(edge[k], minf(edge[(k + 1) % STEPS], edge[(k + STEPS - 1) % STEPS]))
			most = maxf(most, Vector2(p[side], p.y).length() - around)
		out.append(most)
	var top := func(list: Array) -> float: return list.map(func(p: Vector3) -> float: return p.y).max()
	out.append(top.call(points[true]) - top.call(points[false]))
	return out

extends SceneTree
## 手足の当たり判定を、モデルの肉付きから測る。characters.gd の "limbs" に書き写す値を出す。
## 使い方: Godot --headless --path . --script res://tools/models/limbs.gd

const PARTS := {  # 部位 -> [骨, 線の始点の骨, 終点の骨]
	"upper_arm": ["arm", "arm", "elbow"], "forearm": ["elbow", "elbow", "wrist"],
	"thigh": ["leg", "leg", "knee"], "shin": ["knee", "knee", "ankle"], "foot": ["ankle", "ankle", "toe"],
}


func _initialize() -> void:
	var characters: GDScript = load("res://scripts/player/characters.gd")
	for title: String in characters.LIST:
		var who: Dictionary = characters.LIST[title]
		var scene: Node3D = load(who.scene).instantiate()
		var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D")[0]
		var names := {}
		for i in skeleton.get_bone_count():
			var bone := skeleton.get_bone_name(i)
			names[bone.left(bone.rfind("_")) if title == "arona" else bone] = i
		var owner := {}  # 骨 -> 部位を持つ骨の名前
		for i in skeleton.get_bone_count():
			var at := i
			while at >= 0 and names.find_key(at) not in ["Left arm", "Left elbow", "Left wrist", "Left leg", "Left knee", "Left ankle", "Left toe"]:
				at = skeleton.get_bone_parent(at)
			owner[i] = names.find_key(at) if at >= 0 else ""
		var spots := {}  # 骨の名前 -> [[位置, 面積], ...]
		for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", false):
			_collect(mesh, skeleton, owner, spots)
		print('\t\t# ', title, '\n\t\t"limbs": {')
		for part: String in PARTS:
			var how: Array = PARTS[part]
			var a: Vector3 = skeleton.get_bone_global_rest(names["Left " + how[1]]).origin
			var b: Vector3 = skeleton.get_bone_global_rest(names["Left " + how[2]]).origin
			var list: Array = spots.get("Left " + how[0], []) + (spots.get("Left toe", []) if part == "foot" else [])
			if part == "foot":  # かかとからつま先まで
				var low := Vector3.INF
				var high := -Vector3.INF
				for spot: Array in list:
					low = low.min(spot[0])
					high = high.max(spot[0])
				var thick: float = 0.045 / who.scale
				var x := _middle(list.map(func(s: Array) -> Array: return [s[0].x, s[1]]), 0.5)
				_say(part, Vector3(x, low.y + thick, low.z + thick), Vector3(x, low.y + thick, high.z - thick), 0.045)
				continue
			var line := (b - a).normalized()
			var side := line.cross(Vector3.BACK).normalized()
			var front := side.cross(line).normalized()
			var offs := []
			for axis: Vector3 in [side, front]:
				var along := list.map(func(s: Array) -> Array: return [(s[0] - a).dot(axis), s[1]])
				offs.append((_middle(along, 0.05) + _middle(along, 0.95)) * 0.5)
			var shift: Vector3 = side * offs[0] + front * offs[1]
			var around := list.map(func(s: Array) -> Array:
				var d: Vector3 = s[0] - a - shift
				return [(d - line * d.dot(line)).length(), s[1]])
			_say(part, a + shift, b + shift + (line * who.hand if part == "forearm" else Vector3.ZERO), _middle(around, 0.7) * who.scale)
		print("\t\t},")
		scene.free()
	quit()


func _say(part: String, a: Vector3, b: Vector3, radius: float) -> void:
	print('\t\t\t"%s": [Vector3%s, Vector3%s, %.3f],' % [part, a.snappedf(0.001), b.snappedf(0.001), radius])


## 重みつきの順位。0.5 で真ん中
func _middle(list: Array, rank: float) -> float:
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var total := 0.0
	for each: Array in list:
		total += each[1]
	var sum := 0.0
	for each: Array in list:
		sum += each[1]
		if sum >= total * rank:
			return each[0]
	return 0.0


func _collect(mesh: MeshInstance3D, skeleton: Skeleton3D, owner: Dictionary, spots: Dictionary) -> void:
	var arrays := mesh.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if bones.is_empty():
		return
	var each := bones.size() / verts.size()
	var turn := {}
	var name_of := {}
	for i in mesh.skin.get_bind_count():
		var bone := mesh.skin.get_bind_bone(i)
		if bone < 0:
			bone = skeleton.find_bone(mesh.skin.get_bind_name(i))
		turn[i] = skeleton.get_bone_global_rest(bone) * mesh.skin.get_bind_pose(i)
		name_of[i] = owner[bone]
	var at := PackedVector3Array()
	var whose := []
	for v in verts.size():
		var sum := Vector3.ZERO
		var top := 0
		for k in each:
			sum += (turn[bones[v * each + k]] * verts[v]) * weights[v * each + k]
			if weights[v * each + k] > weights[v * each + top]:
				top = k
		at.append(sum)
		whose.append(name_of[bones[v * each + top]])
	for t in range(0, index.size(), 3):
		if whose[index[t]] == "" or whose[index[t]] != whose[index[t + 1]] or whose[index[t]] != whose[index[t + 2]]:
			continue
		var a := at[index[t]]
		var b := at[index[t + 1]]
		var c := at[index[t + 2]]
		spots.get_or_add(whose[index[t]], []).append([(a + b + c) / 3.0, (b - a).cross(c - a).length()])

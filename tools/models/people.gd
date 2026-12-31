extends SceneTree
## people.py から呼ばれ、共通の骨組みに載せ替えたキャラを models/*.scn に保存する。


func _initialize() -> void:
	var work: String = OS.get_cmdline_user_args()[0]
	var people: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(work + "/people.json"))
	for title: String in people:
		var root := _person(people[title], work)
		root.name = title
		_own(root, root)
		var packed := PackedScene.new()
		packed.pack(root)
		print(title, " 保存 ", error_string(ResourceSaver.save(packed, "res://models/%s.scn" % title, ResourceSaver.FLAG_COMPRESS)))
		root.free()
	quit()


func _person(data: Dictionary, work: String) -> Node3D:
	var root := Node3D.new()
	var skeleton := Skeleton3D.new()
	skeleton.name = "skeleton"
	root.add_child(skeleton)
	var skin := Skin.new()
	for i in data.bones.size():
		var bone: Array = data.bones[i]
		var at := _vector(bone[2])
		skeleton.add_bone(bone[0])
		var parent := int(bone[1])
		if parent >= 0:
			skeleton.set_bone_parent(i, parent)
			at -= _vector(data.bones[parent][2])
		skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, at))
		skin.add_bind(i, Transform3D(Basis.IDENTITY, -_vector(bone[2])))
	skeleton.reset_bone_poses()
	var hang := {}
	for title: String in data.hang:
		hang[title] = _vector(data.hang[title])
	skeleton.set_meta("hang", hang)
	skeleton.set_meta("reach", data.reach)
	for k in data.surfaces.size():
		var each: Dictionary = data.surfaces[k]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _vectors(each.pos)
		arrays[Mesh.ARRAY_NORMAL] = _vectors(each.nor)
		var uv := PackedVector2Array()
		for i in range(0, each.uv.size(), 2):
			uv.append(Vector2(each.uv[i], each.uv[i + 1]))
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_BONES] = PackedInt32Array(each.bone)
		arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(each.weight)
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(each.index)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		if each.has("image"):
			var image := Image.load_from_file(work + "/" + each.image)
			image.generate_mipmaps()
			var texture := PortableCompressedTexture2D.new()
			texture.keep_compressed_buffer = true
			texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, 0.9)
			material.albedo_texture = texture
		else:
			material.albedo_color = Color(each.color[0], each.color[1], each.color[2])
		mesh.surface_set_material(0, material)
		var node := MeshInstance3D.new()
		node.name = "%s_%d" % [each.role, k]
		node.mesh = mesh
		node.skin = skin
		skeleton.add_child(node)
		node.skeleton = NodePath("..")
	return root


func _vector(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _vectors(a: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, a.size(), 3):
		out.append(Vector3(a[i], a[i + 1], a[i + 2]))
	return out


func _own(node: Node, root: Node) -> void:
	for child in node.get_children():
		child.owner = root
		_own(child, root)

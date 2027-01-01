extends SceneTree
## build.py と mech.py から呼ばれ、読み取った形を models/*.scn に保存する。


func _initialize() -> void:
	var work: String = OS.get_cmdline_user_args()[0]
	var guns: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(work + "/guns.json"))
	for title: String in guns:
		_save(_gun(guns[title], work), title)
	if FileAccess.file_exists(work + "/arona.glb"):  # mech.py から呼ばれたときはない
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		document.append_from_file(work + "/arona.glb", state)
		var scene := document.generate_scene(state)
		_save(scene, "arona")
	quit()


func _gun(data: Dictionary, work: String) -> Node3D:
	var materials := {}
	for title: String in data.images:
		var image := Image.load_from_file(work + "/" + data.images[title] + ".png")
		image.generate_mipmaps()
		var material := StandardMaterial3D.new()
		material.albedo_texture = ImageTexture.create_from_image(image)
		material.roughness = 0.7
		materials[title] = material
	for title: String in data.get("tints", {}):
		var tint: Array = data.tints[title]
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(tint[0], tint[1], tint[2]).linear_to_srgb()
		material.roughness = 0.6
		materials[title] = material
	var root := Node3D.new()
	var meshes := {}
	for each: Dictionary in data.parts:
		if not meshes.has(each.part):
			meshes[each.part] = {}
		var by: Dictionary = meshes[each.part]
		if not by.has(each.material):
			by[each.material] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array()]
		var into: Array = by[each.material]
		for i in range(0, each.pos.size(), 3):
			into[0].append(Vector3(each.pos[i], each.pos[i + 1], each.pos[i + 2]))
			into[1].append(Vector3(each.nor[i], each.nor[i + 1], each.nor[i + 2]).normalized())
		for i in range(0, each.uv.size(), 2):
			into[2].append(Vector2(each.uv[i], each.uv[i + 1]))
	for title: String in meshes:
		var mesh := ArrayMesh.new()
		for material: String in meshes[title]:
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = meshes[title][material][0]
			arrays[Mesh.ARRAY_NORMAL] = meshes[title][material][1]
			arrays[Mesh.ARRAY_TEX_UV] = meshes[title][material][2]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var paint: Material = materials.get(material)
			if paint == null:
				paint = StandardMaterial3D.new()
				paint.albedo_color = Color(0.15, 0.15, 0.17)
			mesh.surface_set_material(mesh.get_surface_count() - 1, paint)
		var node := MeshInstance3D.new()
		node.name = title
		node.mesh = mesh
		root.add_child(node)
	if data.has("hulls"):  # 弾と人が当たる形
		var body := StaticBody3D.new()
		body.name = "solid"
		for flat: Array in data.hulls:
			var points := PackedVector3Array()
			for i in range(0, flat.size(), 3):
				points.append(Vector3(flat[i], flat[i + 1], flat[i + 2]))
			var shape := ConvexPolygonShape3D.new()
			shape.points = points
			var collider := CollisionShape3D.new()
			collider.shape = shape
			body.add_child(collider)
		root.add_child(body)
	return root


func _save(node: Node, title: String) -> void:
	node.name = title
	_own(node, node)
	var packed := PackedScene.new()
	packed.pack(node)
	var error := ResourceSaver.save(packed, "res://models/%s.scn" % title, ResourceSaver.FLAG_COMPRESS)
	print(title, " 保存 ", error_string(error))
	node.free()


func _own(node: Node, root: Node) -> void:
	for child in node.get_children():
		child.owner = root
		_own(child, root)

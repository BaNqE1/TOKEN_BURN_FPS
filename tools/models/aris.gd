extends SceneTree
## aris.py から呼ばれ、部品ごとに面を減らし、組ごとに画像の貼り方(UV)を決める。


func _initialize() -> void:
	var work: String = OS.get_cmdline_user_args()[0]
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(work + "/plan.json"))
	for group: String in plan:
		var pos := PackedVector3Array()
		var part := PackedVector2Array()
		var index := PackedInt32Array()
		for k in plan[group].size():
			var file: String = work + "/" + plan[group][k][0]
			var flat := FileAccess.get_file_as_bytes(file + ".pos").to_float32_array()
			var tri := FileAccess.get_file_as_bytes(file + ".tri").to_int32_array()
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in range(0, flat.size(), 3):
				tool.add_vertex(Vector3(flat[i], flat[i + 1], flat[i + 2]))
			for i in tri:
				tool.add_index(i)
			var less := tool.generate_lod(0.05, int(plan[group][k][1]) * 3)
			print(group, " ", k, " ", tri.size() / 3, " -> ", less.size() / 3, " 面")
			var seen := {}
			for i in less:
				if not seen.has(i):
					seen[i] = pos.size()
					pos.append(Vector3(flat[i * 3], flat[i * 3 + 1], flat[i * 3 + 2]))
					part.append(Vector2(k, 0))
				index.append(seen[i])
		var normal := PackedVector3Array()
		normal.resize(pos.size())
		for i in range(0, index.size(), 3):
			var n := (pos[index[i + 1]] - pos[index[i]]).cross(pos[index[i + 2]] - pos[index[i]])
			for q in 3:
				normal[index[i + q]] += n
		for i in normal.size():
			normal[i] = normal[i].normalized()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = pos
		arrays[Mesh.ARRAY_NORMAL] = normal
		arrays[Mesh.ARRAY_TEX_UV] = part
		arrays[Mesh.ARRAY_INDEX] = index
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		print(group, " 展開 ", error_string(mesh.lightmap_unwrap(Transform3D.IDENTITY, 0.002)))
		arrays = mesh.surface_get_arrays(0)
		var ids := PackedInt32Array()
		for uv: Vector2 in arrays[Mesh.ARRAY_TEX_UV]:
			ids.append(roundi(uv.x))
		_write(work + "/" + group + ".opos", (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array())
		_write(work + "/" + group + ".ouv", (arrays[Mesh.ARRAY_TEX_UV2] as PackedVector2Array).to_byte_array())
		_write(work + "/" + group + ".opart", ids.to_byte_array())
		_write(work + "/" + group + ".otri", (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array())
	quit()


func _write(path: String, bytes: PackedByteArray) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_buffer(bytes)

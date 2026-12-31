extends Node
## 弾の線と弾痕。

const MAX_MARKS := 160
var _marks: Array[Node] = []


func show_shot(shot: Dictionary, muzzle: Vector3) -> void:
	for mark in shot.marks:
		var quad := BoxMesh.new()
		quad.size = Vector3(0.035, 0.035, 0.004)
		var node := _spawn(quad, Color(0.04, 0.04, 0.04))
		var up := Vector3.RIGHT if absf(mark[1].y) > 0.9 else Vector3.UP
		node.look_at_from_position(mark[0], mark[0] + mark[1], up)
		_marks.append(node)
		if _marks.size() > MAX_MARKS:
			_marks.pop_front().queue_free()
	var length := muzzle.distance_to(shot.end)
	if length < 1.5 or shot.dir.dot(shot.end - muzzle) <= 0.0:
		return
	var line := BoxMesh.new()
	line.size = Vector3(0.012, 0.012, length - 0.8)
	var tracer := _spawn(line, Color(1.0, 0.85, 0.45, 0.55))
	var dir := (shot.end as Vector3 - muzzle) / length
	var up := Vector3.RIGHT if absf(dir.y) > 0.99 else Vector3.UP
	tracer.look_at_from_position(muzzle + dir * (length + 0.8) * 0.5, shot.end, up)
	get_tree().create_timer(0.035).timeout.connect(tracer.queue_free)


func _spawn(mesh: Mesh, color: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

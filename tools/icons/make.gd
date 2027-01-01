extends SceneTree
## キルログに出す武器の絵を、ゲームの3Dモデルを真横から写して作る。銃口が右。
## Godot_v4.8-stable_win64_console.exe --path . --script res://tools/icons/make.gd [-- shell]

const GunModels := preload("res://scripts/weapons/gun_models.gd")
const BOX := Vector2(156, 46)  # 画面に出す大きさの2倍


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var things := {}
	for kind in GunModels.MODELS.size():
		if kind != GunModels.SHIELD:
			things[str(kind)] = GunModels.create(kind)
	things["melee"] = preload("res://scripts/weapons/melee.gd").make_cake()
	things["grenade"] = preload("res://scripts/weapons/grenade_model.gd").new()
	things["shell"] = preload("res://scripts/weapons/shell.gd").make_model()
	things["drone"] = preload("res://models/drone.scn").instantiate()
	things["uav"] = preload("res://models/uav.scn").instantiate()  # 選ぶサークルにだけ出す
	things["uav"].get_node("rotor").position = Vector3(0, 0, -0.825)
	things["uav"].get_node("tail").position = Vector3(0.221, 0.941, 3.366)
	var mech: Node3D = load("res://scripts/player/mech.gd").new()  # 音を使うので、始まってから読む
	mech._bubble.visible = false
	mech._beam.visible = false
	mech.boarding = 0.0
	things["mech"] = mech  # 選ぶサークルにだけ出す。背が高いので、絵も大きく作る
	var only := OS.get_cmdline_user_args()  # 名前を付けると、その絵だけ作る
	for title: String in things.keys():
		if not only.is_empty() and not title in only:
			things[title].free()
			things.erase(title)
	var view := SubViewport.new()
	view.size = Vector2i(1024, 1024)
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 60, 0)
	view.add_child(sun)
	for title: String in things:
		var it: Node3D = things[title]
		view.add_child(it)
		if "flash" in it:
			it.flash.visible = false
		if title == "melee":
			it.rotation_degrees = Vector3(0, -48, 0)  # 切り口の渦が見える向き
		if title == "mech":
			it.rotation_degrees = Vector3(0, -60, 0)
		await process_frame
		var bounds := AABB()
		for mesh: MeshInstance3D in it.find_children("*", "MeshInstance3D", true, false):
			if mesh.is_visible_in_tree():
				var box := mesh.global_transform * mesh.get_aabb()
				bounds = box if bounds.size == Vector3.ZERO else bounds.merge(box)
		camera.size = maxf(bounds.size.y, bounds.size.z) * 1.06
		var middle := bounds.get_center()
		camera.look_at_from_position(middle + Vector3(3, 0.0, 0.0), middle)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		image = image.get_region(image.get_used_rect())
		var fit := minf(BOX.x / image.get_width(), BOX.y * (2.0 if title == "mech" else 1.0) / image.get_height())
		image.resize(maxi(1, roundi(image.get_width() * fit)), maxi(1, roundi(image.get_height() * fit)), Image.INTERPOLATE_LANCZOS)
		# 暗い銃でも見えるように、明るい灰色から白の濃淡にする
		for x in image.get_width():
			for y in image.get_height():
				var c := image.get_pixel(x, y)
				var v := lerpf(0.3 if title == "melee" else 0.62, 1.0, sqrt(clampf(c.get_luminance(), 0.0, 1.0)))
				image.set_pixel(x, y, Color(v, v, v, c.a))
		var file := "res://models/icons/%s.res" % title
		print(file, " ", image.get_size(), " ", error_string(ResourceSaver.save(ImageTexture.create_from_image(image), file)))
		it.free()
	quit()

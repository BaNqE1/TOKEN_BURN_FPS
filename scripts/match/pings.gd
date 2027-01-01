extends Node3D
## 味方に場所を教える印(PING)。狙った所に立ち、壁越しにも見えて、数秒で消える。見えるのは味方だけ。
## 1人につき1つ。立て直すと、前の印は消える。

const Look := preload("res://scripts/ui/look.gd")
const WORLD_MASK := 1 | 8
const STAY := 3.0       # 立ってから消えるまで(秒)
const FADE := 0.5
const WAIT := 0.4       # 続けて立てられる間隔(秒)
const REACH := 120.0
const COLOR := Look.YELLOW

var marks := {}         # 立てた人 -> {at, left, root}。minimap.gd も読む
var _main: Node
var _wait := 0.0


func setup(main: Node) -> void:
	_main = main
	main.grenades.cleared.connect(clear)
	main.player.ping_pressed.connect(press)
	Net.event_received.connect(_on_event)


func clear() -> void:
	for who: int in marks.keys():
		_drop(who)


func press() -> void:
	if _wait > 0.0 or _main.player.dead or Net.spectating() or (_main.online() and not _main.game.running()):
		return
	_wait = WAIT
	var at := _aimed()
	if at == Vector3.INF:
		return
	if _main.online():
		Net.send_event("ping_at", [_main.game.round_id, at])
	show_at(Net.my_id(), at)


## 狙っている所。敵に重なっていれば、その体の所
func _aimed() -> Vector3:
	var from: Vector3 = _main.player.eye_position()
	var dir: Vector3 = _main.player.aim_basis() * Vector3.FORWARD
	var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * REACH, WORLD_MASK))
	var far: float = REACH if wall.is_empty() else from.distance_to(wall.position)
	var out: Vector3 = Vector3.INF if wall.is_empty() else wall.position + wall.normal * 0.05
	for each: Node3D in get_tree().get_nodes_in_group("targets"):
		var body: Dictionary = each.raycast(from, dir)
		if not body.is_empty() and body.distance < far:
			far = body.distance
			out = from + dir * far
	return out


func show_at(who: int, at: Vector3) -> void:
	_drop(who)
	var root := Node3D.new()
	add_child(root)
	root.global_position = at
	for row: Array in [["◆", 60, 0.0], [Net.name_of(who) if who != Net.my_id() else "", 26, 34.0], ["", 26, -40.0]]:
		var label := Label3D.new()
		label.text = row[0]
		label.font_size = row[1]
		label.outline_size = 12
		label.offset.y = row[2]
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.fixed_size = true
		label.pixel_size = 0.0009
		label.modulate = COLOR
		label.render_priority = 5
		label.outline_render_priority = 4
		root.add_child(label)
	var beam := MeshInstance3D.new()  # どの高さの、どの床を指しているかが分かる細い柱
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.012
	mesh.bottom_radius = 0.012
	mesh.height = 1.2
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.no_depth_test = true
	paint.albedo_color = Color(COLOR, 0.6)
	mesh.material = paint
	beam.mesh = mesh
	beam.position.y = 0.6
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)
	root.create_tween().tween_property(root, "scale", Vector3.ONE, 0.18).from(Vector3.ONE * 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	marks[who] = {"at": at, "left": STAY, "root": root}
	Sfx.own("ping", -5.0)


func _drop(who: int) -> void:
	if marks.has(who):
		marks[who].root.queue_free()
		marks.erase(who)


func _process(delta: float) -> void:
	_wait = maxf(0.0, _wait - delta)
	var eye: Vector3 = _main.player._camera.global_position
	for who: int in marks.keys():
		var each: Dictionary = marks[who]
		each.left -= delta
		if each.left <= 0.0:
			_drop(who)
			continue
		for part: GeometryInstance3D in each.root.get_children():
			part.transparency = 1.0 - clampf(each.left / FADE, 0.0, 1.0)
		each.root.get_child(2).text = "%dm" % roundi(eye.distance_to(each.at))


func _on_event(title: String, d: Array, who: int) -> void:
	if title != "ping_at" or d.size() != 2 or not d[0] is int or not d[1] is Vector3 or not d[1].is_finite() or d[0] != _main.game.round_id \
			or not _main.game.running() or not Net.team_of(who) in [0, 1] or not (Net.spectating() or Net.team_of(who) == Net.side()):
		return
	if marks.has(who) and STAY - marks[who].left < WAIT * 0.5:  # 続けて届いても、音が重ならないようにする
		return
	show_at(who, d[1].clamp(Vector3.ONE * -200.0, Vector3.ONE * 200.0))

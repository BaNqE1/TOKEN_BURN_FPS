extends Node3D
## 倒れた所に残す、目がバッテンの顔の印。体は消えるので、どこで誰が倒れたかはこれで分かる。弾にも足にも当たらない。
## 色は味方が青、敵が赤。味方の印だけは名前が付き、壁越しにも見える。

const WORLD_MASK := 1 | 8
const WAIT := 0.4       # 倒れてから印を落とすまで。体が倒れ込む時間(remote_player.gd)に合わせる
const STAY := 12.0      # 復活のあるモードで残る秒数。1本勝負では、次のラウンドまで残る
const FADE := 1.0
const SIZE := 0.42      # 印の高さ(m)
const HIGH := 0.34      # 床から印の中心まで
const NEAR := 1.1       # カメラがこれより近い印は隠す。倒れた自分の目の前をふさがない
const Modes := preload("res://scripts/match/modes.gd")
const ART := '<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 64 64"><path d="M32 8C15 8 5 19 5 34c0 15 11 25 27 25s27-10 27-25C59 19 49 8 32 8z" fill="#fff" stroke="#10141c" stroke-width="4.5"/><path d="M26 9c-2-5 2-8 6-5 1 2 0 4-1 5" fill="#fff" stroke="#10141c" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round"/><ellipse cx="13.5" cy="42" rx="5" ry="3.2" fill="#ff8fa8"/><ellipse cx="50.5" cy="42" rx="5" ry="3.2" fill="#ff8fa8"/><path d="M14 25l11 11M25 25L14 36M39 25l11 11M50 25L39 36" stroke="#10141c" stroke-width="5" stroke-linecap="round"/><path d="M26 43h12c0 7-2 10-6 10s-6-3-6-10z" fill="#10141c" stroke="#10141c" stroke-width="2.5" stroke-linejoin="round"/><path d="M28.5 49.500c1-2 6-2 7 0-1 2-2 2.500-3.500 2.500s-2.500-.5-3.500-2.500z" fill="#ff6f8c"/></svg>'

static var _art: Texture2D

var _main: Node
var _waiting := {}  # 人 -> 倒れてからの秒数。印を落とした後は INF


func setup(main: Node) -> void:
	_main = main
	main.grenades.cleared.connect(clear)


## ラウンドやマップが変わった
func clear() -> void:
	_waiting.clear()
	for each in get_children():
		each.free()


func _process(delta: float) -> void:
	if _main.game.running():
		_watch(Net.my_id(), _main.player, true, delta)
		for id: int in _main.remotes:
			_watch(id, _main.remotes[id], _main.remotes[id].visible, delta)
	var eye: Vector3 = _main.player._camera.global_position
	for each: Node3D in get_children():
		each.visible = each.global_position.distance_to(eye) > NEAR
		if Modes.respawning():
			each.set_meta("left", each.get_meta("left") - delta)
			var left: float = each.get_meta("left")
			for part: GeometryInstance3D in each.get_children():
				part.transparency = clampf(1.0 - left / FADE, 0.0, 1.0)
			if left <= 0.0:
				each.queue_free()


func _watch(id: int, body: Node3D, shown: bool, delta: float) -> void:
	if not body.dead or Net.team_of(id) == Net.WATCH:
		_waiting.erase(id)
		return
	if not shown:  # 抜けた人や、途中から入って、まだどこにいるか届いていない人
		return
	_waiting[id] = _waiting.get(id, 0.0) + delta
	if _waiting[id] >= WAIT and _waiting[id] < INF:
		_waiting[id] = INF
		drop(body.global_position, Net.team_of(id) == Net.side(), Net.name_of(id))


## at の真下の床に印を置く
func drop(at: Vector3, friend: bool, who: String) -> void:
	var hit := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN * 12.0, WORLD_MASK))
	var tint := Color(0.5, 0.82, 1.0) if friend else Color(1.0, 0.5, 0.45)
	var root := Node3D.new()
	root.set_meta("left", STAY)
	root.set_meta("friend", friend)
	add_child(root)
	root.global_position = at if hit.is_empty() else hit.position
	var skull := Sprite3D.new()
	skull.texture = art()
	skull.pixel_size = SIZE / skull.texture.get_height()
	skull.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	skull.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	skull.modulate = tint.lightened(0.4)
	skull.no_depth_test = friend
	skull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(skull)
	var disc := MeshInstance3D.new()
	var round_mesh := CylinderMesh.new()
	round_mesh.top_radius = 0.34
	round_mesh.bottom_radius = 0.34
	round_mesh.height = 0.01
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color(tint, 0.45)
	disc.mesh = round_mesh
	disc.material_override = paint
	disc.position.y = 0.012
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	if friend:
		var label := Label3D.new()
		label.text = who
		label.font_size = 38
		label.outline_size = 12
		label.fixed_size = true
		label.pixel_size = 0.0006
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.modulate = tint
		label.position.y = HIGH + SIZE * 0.5 + 0.1
		root.add_child(label)
	var pop := root.create_tween().set_parallel()
	pop.tween_property(skull, "position:y", HIGH, 0.3).from(0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(skull, "scale", Vector3.ONE, 0.25).from(Vector3.ONE * 0.1)
	pop.tween_property(disc, "scale", Vector3.ONE, 0.25).from(Vector3(0.1, 1, 0.1))


static func art() -> Texture2D:
	if _art == null:
		var image := Image.new()
		image.load_svg_from_string(ART)
		image.generate_mipmaps()
		_art = ImageTexture.create_from_image(image)
	return _art

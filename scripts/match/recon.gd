extends Node
## 味方の誰かに見えている敵。ミニマップ(minimap.gd)が読む。
## 見えているかは、それぞれの人が自分の画面で確かめ、敵の番号だけを味方へ知らせる。

const Dummy := preload("res://scripts/player/dummy.gd")
const LOOK_EVERY := 24      # 物理120Hzの24回に1回 = 毎秒5回
const HOLD := 0.5           # 見えなくなっても、これだけは残す(秒)。知らせが1つ欠けても途切れない
const WORLD_MASK := 1 | 8   # 弾と同じ。ガラスの向こうは見える

var _main: Node
var _seen := {}             # 敵の人形 -> 残り秒数
var _tick := 0


func setup(main: Node) -> void:
	_main = main
	main.grenades.cleared.connect(func() -> void: _seen.clear())
	Net.event_received.connect(_on_event)


## いま立っている敵の人形。練習では的。観戦中は誰も敵ではないので、空
func foes() -> Array:
	if _main.online():
		if Net.spectating():
			return []
		return _main.remotes.values().filter(func(each: Node) -> bool:
			return Net.team_of(each.id) == 1 - Net.side() and each.playing and each.visible and not each.dead)
	return get_tree().get_nodes_in_group("targets").filter(func(each: Node) -> bool: return each is Dummy and each.reachable())


## 味方の誰かに見えている敵
func seen() -> Array:
	return foes().filter(func(each: Node) -> bool: return _seen.has(each))


func _physics_process(delta: float) -> void:
	for each: Variant in _seen.keys():
		_seen[each] -= delta
		if not is_instance_valid(each) or _seen[each] <= 0.0:
			_seen.erase(each)
	_tick += 1
	if _tick % LOOK_EVERY != 0 or _main.player.dead or _main.lobby.visible or (_main.online() and not _main.game.running()):
		return
	var ids := PackedInt32Array()
	for each: Node in foes():
		if _in_sight(each):
			_seen[each] = HOLD
			if _main.online():
				ids.append(each.id)
	if not ids.is_empty() and Net.members(Net.side()).size() > 1:
		Net.send_event("seen", [_main.game.round_id, ids], false)


## 画面に入っていて、体のどこかまで壁にさえぎられていないか
func _in_sight(each: Dummy) -> bool:
	var player: Node3D = _main.player
	var eye: Vector3 = player.eye_position()
	var look: Basis = player.aim_basis().inverse()
	var high := tan(deg_to_rad(player._camera.fov) * 0.5)  # 狙っている間は狭くなる
	var view := player.get_viewport().get_visible_rect().size
	var wide := high * view.x / view.y
	var space := player.get_world_3d().direct_space_state
	for spot: Vector3 in each.parts_in_world():
		var to := look * (spot - eye)
		if to.z < 0.0 and absf(to.x) < -to.z * wide and absf(to.y) < -to.z * high \
				and space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, spot, WORLD_MASK)).is_empty():
			return true
	return false


func _on_event(title: String, d: Array, who: int) -> void:
	if title != "seen" or d.size() != 2 or not d[0] is int or not d[1] is PackedInt32Array or d[0] != _main.game.round_id \
			or not _main.game.running() or Net.spectating() or Net.team_of(who) != Net.side():
		return
	for id: int in d[1].slice(0, 16):
		if _main.remotes.has(id) and Net.team_of(id) == 1 - Net.side():
			_seen[_main.remotes[id]] = HOLD

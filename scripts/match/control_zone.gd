extends Node3D
## 中央の制圧エリア。踏んだ時間は人ごとに貯まり、離れても消えない。
## 2人とも中にいる間は、どちらも進まない。

signal captured(who: int)

const MatchConfig := preload("res://scripts/match/match_config.gd")

var config: MatchConfig = preload("res://data/match.tres")
var half_size := config.zone_half_size  ## 中心から端まで(m)。マップが上書きできる
var time := 0.0
var progress := [0.0, 0.0]  # 0=自分 1=相手
var inside := [false, false]
var winner := -1

var _materials: Array[StandardMaterial3D] = []


func _ready() -> void:
	var s := half_size
	_plate(Vector3(s * 2, 0.004, s * 2), Vector3(0, 0.006, 0), 0.22)
	for side: int in [-1, 1]:
		_plate(Vector3(s * 2 + 0.08, 0.012, 0.08), Vector3(0, 0.008, s * side), 0.9)
		_plate(Vector3(0.08, 0.012, s * 2 + 0.08), Vector3(s * side, 0.008, 0), 0.9)
	restart()


func _plate(size: Vector3, at: Vector3, alpha: float) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color.a = alpha
	_materials.append(material)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func restart() -> void:
	time = 0.0
	progress = [0.0, 0.0]
	inside = [false, false]
	winner = -1
	visible = false


func open() -> bool:
	return time >= config.zone_appear_time


func contains(at: Vector3) -> bool:
	var local := at - global_position
	return absf(local.x) <= half_size and absf(local.z) <= half_size and local.y < 1.0


## spots: 自分、相手の順の足元の位置。1人なら1つだけ
func tick(delta: float, spots: Array) -> void:
	if winner >= 0:
		return
	time += delta
	if open() and not visible:
		Sfx.own("zone_open", -4.0)
	visible = open()
	if not open():
		return
	for i in 2:
		inside[i] = i < spots.size() and contains(spots[i])
	if inside[0] != inside[1]:
		var who := 0 if inside[0] else 1
		var before: float = progress[who]
		progress[who] += delta
		if floorf(before) != floorf(progress[who]) and progress[who] < config.zone_hold_time:
			Sfx.own("zone_tick", -8.0)  # 1秒ごと。相手が踏んでいるときも鳴る
		if progress[who] >= config.zone_hold_time:
			winner = who
			Sfx.own("zone_done", -4.0)
			captured.emit(who)
	_paint()


func _paint() -> void:
	var color := Color.WHITE
	if inside[0] and inside[1]:
		color = Color(1, 0.85, 0.2)
	elif inside[0]:
		color = Color(0.3, 0.65, 1)
	elif inside[1]:
		color = Color(1, 0.3, 0.25)
	for material in _materials:
		material.albedo_color = Color(color, material.albedo_color.a)


## 対戦の参加側: ホストが決めた状態をそのまま映す
func follow(now_time: float, now_progress: Array, now_inside: Array) -> void:
	time = now_time
	if open() and not visible:
		Sfx.own("zone_open", -4.0)
	visible = open()
	for i in 2:
		if floorf(progress[i]) != floorf(now_progress[i]):
			Sfx.own("zone_tick", -8.0)
	progress = now_progress
	inside = now_inside
	_paint()


func describe() -> String:
	if winner >= 0:
		return "制圧!" if winner == 0 else "制圧された"
	if not open():
		return "中央エリアまで %d秒" % ceili(config.zone_appear_time - time)
	var text := "中央エリア  自分 %.1f / %.0f" % [progress[0], config.zone_hold_time]
	if progress[1] > 0.0:
		text += "   相手 %.1f" % progress[1]
	if inside[0] and inside[1]:
		text += "   2人とも中にいるので停止中"
	return text

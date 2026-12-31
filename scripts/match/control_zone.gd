extends Node3D
## 制圧エリア。踏んだ時間はチームごとに貯まり、離れても消えない。何人で踏んでも速さは同じ。
## 両チームが同じエリアの中にいる間は、そのエリアでは進まない。
##
## エリアは1つのマップに複数置ける。
##   rotate_every = 0 : すべて同時に開く。別々のエリアを踏めば、両チームとも進む
##   rotate_every > 0 : 1か所だけが開き、この秒数ごとに順番に移る(CODのハードポイント)

signal captured(who: int)

const Rules := preload("res://scripts/match/rules.gd")
const MatchConfig := preload("res://scripts/match/match_config.gd")

var config: MatchConfig = preload("res://data/match.tres")
var half_size := config.zone_half_size  ## 中心から端まで(m)。マップが上書きできる
var sites: Array[Vector3] = [Vector3.ZERO]  ## 各エリアの中心(床の高さ)
var names: Array[String] = ["中央"]
var rotate_every := 0.0
var time := 0.0
var progress := [0.0, 0.0]  # チームごと。1人の練習では0が自分
var where := [0, 0]         # チームごとに、いま踏んでいるエリア。i番目を踏んでいれば 1 << i の桁が立つ
var mine := 0               # 自分のチーム。表示だけに使う
var duel := true            # 1対1か。表示だけに使う
var watched := false        # 観戦している人の画面か。表示だけに使う
var winner := -1

var _plates: Array[Node3D] = []
var _marks: Array[Label3D] = []
var _materials: Array = []  # エリアごとの材質
var _last_active := -1


func _ready() -> void:
	var s := half_size
	for at in sites:
		var root := Node3D.new()
		root.position = at
		add_child(root)
		_plates.append(root)
		var paint: Array[StandardMaterial3D] = []
		_materials.append(paint)
		_plate(root, paint, Vector3(s * 2, 0.004, s * 2), Vector3(0, 0.006, 0), 0.22)
		for side: int in [-1, 1]:
			_plate(root, paint, Vector3(s * 2 + 0.08, 0.012, 0.08), Vector3(0, 0.008, s * side), 0.9)
			_plate(root, paint, Vector3(0.08, 0.012, s * 2 + 0.08), Vector3(s * side, 0.008, 0), 0.9)
		if sites.size() > 1:  # どこが開いているか、壁越しにも分かる目印
			var mark := Label3D.new()
			mark.text = "◆"
			mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			mark.no_depth_test = true
			mark.fixed_size = true
			mark.pixel_size = 0.0011
			mark.font_size = 30
			mark.outline_size = 8
			mark.position.y = 2.9
			root.add_child(mark)
			_marks.append(mark)
	restart()


func _plate(root: Node3D, paint: Array[StandardMaterial3D], size: Vector3, at: Vector3, alpha: float) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color.a = alpha
	paint.append(material)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)


func restart() -> void:
	time = 0.0
	progress = [0.0, 0.0]
	where = [0, 0]
	winner = -1
	visible = false
	_last_active = -1


func open() -> bool:
	return time >= config.zone_appear_time


## 開いているエリアの番号。順番に移る形でないときは -1(すべて)
func active() -> int:
	if rotate_every <= 0.0 or not open():
		return -1
	return int((time - config.zone_appear_time) / rotate_every) % sites.size()


func site_at(at: Vector3) -> int:
	for i in sites.size():
		if active() >= 0 and i != active():
			continue
		var local := at - global_position - sites[i]
		if absf(local.x) <= half_size and absf(local.z) <= half_size and local.y > -0.5 and local.y < 1.0:
			return i
	return -1


func contains(at: Vector3) -> bool:
	return site_at(at) >= 0


## そのチームがエリアを取るのに必要な秒数。人数差のハンデで短くなる
func hold_time(who: int) -> float:
	return config.zone_hold_time * Rules.hold_scale(who)


func contested() -> bool:
	return where[0] & where[1] != 0


## spots: チームごとの足元の位置の一覧。1人だけのチームは、一覧にせず位置だけでもよい
func tick(delta: float, spots: Array) -> void:
	if winner >= 0:
		return
	time += delta
	_announce()
	if not open():
		return
	for i in 2:
		where[i] = 0
		if i < spots.size():
			for at: Vector3 in (spots[i] if spots[i] is Array else [spots[i]]):
				var site := site_at(at)
				if site >= 0:
					where[i] |= 1 << site
	for who in 2:
		if where[who] & ~where[1 - who] == 0:  # 踏んでいないか、踏んでいる全部に相手チームもいる
			continue
		var before: float = progress[who]
		progress[who] += delta
		if floorf(before) != floorf(progress[who]) and progress[who] < hold_time(who):
			Sfx.own("zone_tick", -8.0)  # 1秒ごと。相手が踏んでいるときも鳴る
	# 別々のエリアで同時に貯まりきったら、必要な秒数を多く超えたほう。まったく同じなら差がつくまで続ける
	var part := [progress[0] / hold_time(0), progress[1] / hold_time(1)]
	if maxf(part[0], part[1]) >= 1.0 and part[0] != part[1]:
		winner = 0 if part[0] > part[1] else 1
		Sfx.own("zone_done", -4.0)
		captured.emit(winner)
	_paint()


## 開いた瞬間と、場所が移った瞬間
func _announce() -> void:
	if open() and (not visible or active() != _last_active):
		Sfx.own("zone_open", -4.0)
		_last_active = active()
	visible = open()
	if visible:
		for i in _plates.size():
			_plates[i].visible = active() < 0 or active() == i


func _paint() -> void:
	for i in sites.size():
		var color := Color.WHITE
		var bit := 1 << i
		if where[0] & where[1] & bit:
			color = Color(1, 0.85, 0.2)
		elif where[mine] & bit:
			color = Color(0.3, 0.65, 1)
		elif where[1 - mine] & bit:
			color = Color(1, 0.3, 0.25)
		for material: StandardMaterial3D in _materials[i]:
			material.albedo_color = Color(color, material.albedo_color.a)
		if not _marks.is_empty():
			_marks[i].modulate = color


## 対戦の参加側: ホストが決めた状態をそのまま映す
func follow(now_time: float, now_progress: Array, now_where: Array) -> void:
	time = now_time
	_announce()
	for i in 2:
		if floorf(progress[i]) != floorf(now_progress[i]):
			Sfx.own("zone_tick", -8.0)
	progress = now_progress
	where = now_where
	_paint()


## 画面に出す文。貯まった時間は hud.gd が棒で出す
func describe() -> String:
	if winner >= 0:
		return "制圧!" if watched or winner == mine else "制圧された"
	if not open():
		return "%sまで %d秒" % ["エリア開放" if sites.size() > 1 else "中央エリア", ceili(config.zone_appear_time - time)]
	var title := "中央エリア" if sites.size() == 1 else "エリア%dか所" % sites.size()
	if active() >= 0:
		var left := rotate_every - fmod(time - config.zone_appear_time, rotate_every)
		title = "エリア: %s(%d秒後に%sへ)" % [names[active()], ceili(left), names[(active() + 1) % sites.size()]]
	if contested():
		title += "   %s中にいるので停止中" % ("2人とも" if duel else "両チームが")
	return title

extends Control
## キルストリークを選ぶサークル。キーを押している間だけ開き、マウスの向きで選んで、離すと使う。
## 短く押したときは開いたままになり、左クリックで使い、右クリックかもう一度キーで閉じる。
## 開いている間も歩ける。視点は動かず、弾は出ない。

const Look := preload("res://scripts/ui/look.gd")
const Rules := preload("res://scripts/match/rules.gd")
const Streak := preload("res://scripts/match/streak.gd")
const OUTER := 215.0
const INNER := 84.0
const DEAD_ZONE := 34.0  # マウスをこれだけ動かすまでは、何も選ばない
const REACH := 90.0      # 覚えておく動きの長さ。短いほど、向きを変えやすい
const TAP := 0.22        # これより短く押したら、開いたままにする
const GAP := 0.035       # 隣との隙間(ラジアン)

var streaks: Node
var player: Node
var pull := Vector2.ZERO  # 開いてからのマウスの動き
var _age := 0.0
var _stay := false
var _icons := {}  # 持っておかないと、描く前に捨てられて白い四角になる


func setup(hud: Node, from: Node) -> void:
	streaks = from
	player = hud.player
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	for each: Streak in streaks.list:
		_icons[each] = load("res://models/icons/%s.res" % each.info.icon)
	player.streak_key.connect(_on_key)
	player.pick_moved.connect(func(by: Vector2) -> void: pull = (pull + by).limit_length(REACH))
	player.pick_clicked.connect(_finish)


func _on_key(down: bool) -> void:
	if visible:
		if down:
			_finish(false)
		elif _age < TAP and chosen() < 0:
			_stay = true
		elif not _stay:
			_finish(true)
		return
	if not down or player.dead or Net.spectating():
		return
	if not Rules.streaks_allowed():
		streaks.list[0].told.emit("このルールではキルストリークは使えません(体力%d以上のルールで使えます)" % Rules.TOUGH_HEALTH, 0)
		Sfx.own("locked", -6.0)
		return
	pull = Vector2.ZERO
	_age = 0.0
	_stay = false
	visible = true
	player.picking = true
	Sfx.own("draw", -12.0)


## use: 選んでいるものを使う。何も選んでいなければ閉じるだけ
func _finish(use: bool) -> void:
	if not visible:
		return
	var index := chosen()
	visible = false
	player.picking = false
	if use and index >= 0:
		streaks.list[index].press()


## 選んでいる番号。まだなら -1。0番が真上で、時計回り
func chosen() -> int:
	if pull.length() < DEAD_ZONE:
		return -1
	var count: int = streaks.list.size()
	return posmod(roundi((pull.angle() + PI / 2) / (TAU / count)), count)


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	if player.dead or not Settings.mouse_held():
		_finish(false)
	queue_redraw()


func _draw() -> void:
	var middle := size * 0.5
	var open := 1.0 - pow(1.0 - clampf(_age / 0.12, 0.0, 1.0), 3.0)
	var practice: bool = not streaks.get_parent().online()
	var pick := chosen()
	draw_circle(middle, INNER - 8, Color(0.05, 0.08, 0.13, 0.82 * open), true, -1, true)
	for i: int in streaks.list.size():
		_draw_part(middle, i, i == pick, open, practice)
	if open < 1.0:
		return
	if pick < 0:
		_text(middle + Vector2(0, -4), "マウスで選ぶ", 18, Color.WHITE)
		_text(middle + Vector2(0, 22), "クリックで使う" if _stay else "離すと使う", 15, Color(1, 1, 1, 0.7))
	else:
		var each: Streak = streaks.list[pick]
		_text(middle + Vector2(0, -4), _state(each, practice), 20, _tint(each, practice))
		_text(middle + Vector2(0, 22), "%d人で使える" % each.info.kills_needed, 15, Color(1, 1, 1, 0.7))
	draw_line(middle + pull.normalized() * (INNER - 22), middle + pull.normalized() * (INNER - 10), Color.WHITE, 4, true)


func ready_now(each: Streak, practice: bool) -> bool:
	return not each.active() and (practice or each.held)


func _state(each: Streak, practice: bool) -> String:
	return "使用中" if each.active() else "使える" if ready_now(each, practice) else "あと%d人" % each.left


func _tint(each: Streak, practice: bool) -> Color:
	return Look.BLUE.lightened(0.45) if each.active() else Look.YELLOW if ready_now(each, practice) else Color(1, 1, 1, 0.55)


func _draw_part(middle: Vector2, index: int, picked: bool, open: float, practice: bool) -> void:
	var each: Streak = streaks.list[index]
	var ready := ready_now(each, practice)
	var step: float = TAU / streaks.list.size()
	var at := index * step - PI / 2
	var outer := lerpf(INNER + 40.0, OUTER + (14.0 if picked else 0.0), open)
	var from := at - step / 2 + GAP
	var to := at + step / 2 - GAP
	var points := PackedVector2Array()
	for k in 33:
		points.append(middle + Vector2.from_angle(lerpf(from, to, k / 32.0)) * outer)
	for k in 33:
		points.append(middle + Vector2.from_angle(lerpf(to, from, k / 32.0)) * INNER)
	var tint := _tint(each, practice)
	var back := Color(0.05, 0.08, 0.13, 0.78)
	if picked:
		back = Color(Look.BLUE.darkened(0.15), 0.92) if ready else Color(0.25, 0.28, 0.34, 0.9)
	draw_colored_polygon(points, Color(back, back.a * open))
	points.append(points[0])
	draw_polyline(points, Color(tint, (1.0 if picked else 0.6) * open), 3.0 if picked else 1.5, true)
	if open < 1.0:
		return
	var spot := middle + Vector2.from_angle(at) * (INNER + OUTER) * 0.5
	var icon: Texture2D = _icons[each]
	var big := icon.get_size() * minf(104.0 / icon.get_width(), (60.0 if icon.get_height() > 50 else 46.0) / icon.get_height())
	draw_texture_rect(icon, Rect2(spot - big * 0.5 - Vector2(0, 28), big), false, Color(1, 1, 1, 1.0 if ready or each.active() else 0.45))
	_text(spot + Vector2(0, 22), each.info.title, 17, Color(1, 1, 1, 1.0 if ready or each.active() else 0.65))
	var need: int = each.info.kills_needed
	for i in need:
		var dot := spot + Vector2((i - (need - 1) * 0.5) * 17, 42)
		var full: bool = ready or i < need - each.left
		draw_circle(dot, 5.5, Color(tint if ready else Look.BLUE.lightened(0.15)) if full else Color(0, 0, 0, 0.5), true, -1, true)
		draw_arc(dot, 5.5, 0, TAU, 20, Color(1, 1, 1, 0.7), 1.2, true)


func _text(at: Vector2, text: String, letter: int, color: Color) -> void:
	var font := get_theme_default_font()
	at.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letter).x * 0.5
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letter, 5, Color(0, 0, 0, 0.75 * color.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letter, color)

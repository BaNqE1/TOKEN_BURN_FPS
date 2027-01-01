extends Control
## キルストリーク全部に共通の表示。続けて倒した数、呼べるときの案内、使っている間の残り、知らせの文。

const Look := preload("res://scripts/ui/look.gd")
const Rules := preload("res://scripts/match/rules.gd")
const Streak := preload("res://scripts/match/streak.gd")
const NOTE_TIME := 2.6
const ROW := 30.0

var streaks: Node
var player: Node
var _notes: Array = []  # [文, 種類, 残り秒数]。敵と味方の知らせは、重なったら縦に並べる


func setup(hud: Node, from: Node) -> void:
	streaks = from
	player = hud.player
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for each: Streak in streaks.list:
		each.told.connect(_note)


func _note(text: String, kind: int) -> void:
	_notes = _notes.filter(func(old: Array) -> bool: return (old[1] != 0 or kind != 0) and old[0] != text)  # 案内は、いつも最後の1つだけ
	_notes.append([text, kind, NOTE_TIME])
	if _notes.size() > 3:
		_notes.pop_front()


func _process(delta: float) -> void:
	for each: Array in _notes:
		each[2] -= delta
	_notes = _notes.filter(func(each: Array) -> bool: return each[2] > 0.0)
	queue_redraw()


func _text(at: Vector2, text: String, letter: int, color := Color.WHITE, align := 0.0) -> float:
	var font := get_theme_default_font()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letter).x
	at.x -= width * align
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letter, 5, Color(0, 0, 0, 0.75 * color.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letter, color)
	return width


func _draw() -> void:
	var y := 150.0
	for each: Array in _notes:
		y = _draw_note(each, y)
	if Rules.streaks_allowed() and not Net.spectating():
		_draw_rows()


## 戻り値: 次の知らせを置く高さ
func _draw_note(note: Array, y: float) -> float:
	var alpha := clampf(note[2] / 0.4, 0.0, 1.0)
	var big: bool = note[1] != 0
	var letter := 30 if big else 20
	var tint: Color = [Look.RED, Look.SHADE, Look.BLUE][note[1] + 1]
	var at := y if big else size.y * 0.5 + 130.0
	var width := get_theme_default_font().get_string_size(note[0], HORIZONTAL_ALIGNMENT_LEFT, -1, letter).x + 56
	draw_style_box(Look.flat(Color(tint, (0.82 if big else 0.75) * alpha), 10, 0), Rect2(size.x / 2 - width / 2, at, width, letter + 24))
	_text(Vector2(size.x / 2, at + letter + 6), note[0], letter, Color(1, 1, 1, alpha), 0.5)
	return y + 62.0 if big else y


func _diamond(at: Vector2, r: float, color: Color, filled: bool) -> void:
	var points := PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.8, 0), at + Vector2(0, r), at + Vector2(-r * 0.8, 0), at + Vector2(0, -r)])
	draw_colored_polygon(points.slice(0, 4), color if filled else Color(0, 0, 0, 0.45))
	draw_polyline(points, Color(1, 1, 1, 0.9 if filled else 0.5), 1.5, true)


## 体力の上に、下から順に並べる。メカに乗っている間は、シールドの表示の上へずらす。倒れている間は、使っている物の残りだけ
func _draw_rows() -> void:
	var main: Node = streaks.get_parent()
	var practice: bool = not main.online()
	if not practice and not main.game.running():
		return
	var at := Vector2(40, size.y - (190 if player.mech else 122))
	var hint := false
	for each: Streak in streaks.list:
		if each.active():
			if each.status() != "":
				_text(at + Vector2(-10, 7), each.status(), 19, Look.BLUE.lightened(0.45))
				at.y -= ROW
		elif not player.dead and not player.mech or each.held and not player.dead:
			_draw_row(each, at, practice)
			hint = hint or practice or each.held
			at.y -= ROW
	if hint:
		_text(at + Vector2(-10, 4), "%s を押しながらマウスで選ぶ%s" % [Settings.key_name("streak"), "(練習ではいつでも)" if practice else ""], 15, Color(1, 1, 1, 0.85))


func _draw_row(each: Streak, at: Vector2, practice: bool) -> void:
	var ready := practice or each.held
	var need: int = each.info.kills_needed
	var beat := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006) if ready else 1.0
	for i in need:
		_diamond(at, 10.0, Color(Look.YELLOW, beat) if ready else Look.BLUE.lightened(0.15), ready or i < need - each.left)
		at.x += 23
	if ready:
		_text(at + Vector2(0, 7), each.info.title, 19, Look.YELLOW)
	else:
		_text(at + Vector2(0, 6), each.info.title, 15, Color(1, 1, 1, 0.6))

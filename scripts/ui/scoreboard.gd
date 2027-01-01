extends Control
## 成績表。「成績」のキーを押している間と、試合が終わった画面に出す。左が自分の側(青)、右が相手(赤)。

const Look := preload("res://scripts/ui/look.gd")
const Maps := preload("res://scripts/map/maps.gd")
const Modes := preload("res://scripts/match/modes.gd")
const WIDE := 590.0   # 片方のチームの幅
const GAP := 16.0
const ROW := 34.0
const TOP := 158.0    # エリアの棒より下で、キルログが5行でも表に重ならない。4対4でも5対5でも、照準にはかからない
const HEAD := 46.0
const COLUMNS := [["キル", 318.0], ["デス", 374.0], ["アシスト", 444.0], ["ダメージ", 530.0]]  # 名前と、数字の真ん中の位置

var _game: Node
var _top := TOP


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()


## 毎フレーム呼ぶ。below: 案内の文の下の端。出ていなければ 0
func show_for(game: Node, free: bool, below: float) -> void:
	_game = game
	visible = free and game.running() and (game.phase == game.Phase.DONE or Input.is_action_pressed("scores"))
	_top = maxf(TOP, below + 12.0)
	if visible:
		queue_redraw()


func _draw() -> void:
	var middle := size.x / 2
	_draw_head(middle)
	for side: int in [-1, 1]:
		_draw_team(side, Vector2(middle + (GAP / 2 if side > 0 else -GAP / 2 - WIDE), _top + HEAD + 8))


## 得点、ラウンド、マップ
func _draw_head(middle: float) -> void:
	var mine: int = _game.score[_game.me()]
	var theirs: int = _game.score[1 - _game.me()]
	var words := "%s   %s" % [Modes.NAMES[Modes.current] if Modes.respawning() else "ラウンド %d" % maxi(1, _game.round_id), Maps.LIST[_game._main.map_name][0]]
	var wide := 132.0 + _width(words, 19) + 32.0
	var x := middle - wide / 2
	draw_style_box(Look.flat(Color(Look.SHADE, 0.72), 10, 0), Rect2(x, _top, wide, HEAD))
	_text(Vector2(x + 38, _top + 33), str(mine), 28, Look.BLUE.lightened(0.35), 0.5)
	_text(Vector2(x + 66, _top + 31), "-", 22, Color.WHITE, 0.5)
	_text(Vector2(x + 94, _top + 33), str(theirs), 28, Look.RED.lightened(0.3), 0.5)
	_text(Vector2(x + 132, _top + 30), words, 19)


func _draw_team(side: int, at: Vector2) -> void:
	var team: int = _game.me() if side < 0 else 1 - _game.me()
	var tint := Look.BLUE if side < 0 else Look.RED
	var people: Array = _game.stats.ranking(team)
	draw_style_box(Look.flat(Color(Look.SHADE, 0.72), 10, 0), Rect2(at, Vector2(WIDE, ROW * (people.size() + 1) + 6)))
	var band := Look.flat(Color(tint, 0.85), 10, 0)
	band.corner_radius_bottom_left = 0
	band.corner_radius_bottom_right = 0
	draw_style_box(band, Rect2(at, Vector2(WIDE, ROW)))
	var title: String = ["自分", "相手"][int(side > 0)] if _game._main.duel() else ["味方", "敵"][int(side > 0)]
	if Net.spectating():
		title = ["青チーム", "赤チーム"][team]
	_text(at + Vector2(16, 24), title, 18)
	for column: Array in COLUMNS:
		_text(at + Vector2(column[1], 23), column[0], 15, Color(1, 1, 1, 0.95), 0.5)
	for i in people.size():
		_draw_row(people[i], at + Vector2(0, ROW * (i + 1) + 3), tint)


func _draw_row(id: int, at: Vector2, tint: Color) -> void:
	var me := id == Net.my_id()
	if me:
		draw_style_box(Look.flat(Color(Look.YELLOW, 0.2), 6, 0), Rect2(at + Vector2(5, 1), Vector2(WIDE - 10, ROW - 2)))
		draw_style_box(Look.flat(Look.YELLOW, 2, 0), Rect2(at + Vector2(5, 5), Vector2(4, ROW - 10)))
	var alpha := 0.45 if Net.roster[id].away else 1.0  # 待機画面へ抜けている人
	_text(at + Vector2(16, 24), Net.name_of(id), 17, Color(Color.WHITE if me else tint.lightened(0.6), alpha))
	var numbers: Array = _game.stats.of(id)
	for i in COLUMNS.size():
		_text(at + Vector2(COLUMNS[i][1], 24), str(numbers[i]), 19, Color(1, 1, 1, alpha), 0.5)


func _width(text: String, font_size: int) -> float:
	return get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## align: 0 なら at から右へ、0.5 なら at が真ん中
func _text(at: Vector2, text: String, font_size: int, color := Color.WHITE, align := 0.0) -> void:
	at.x -= _width(text, font_size) * align
	draw_string_outline(get_theme_default_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0, 0, 0, 0.6 * color.a))
	draw_string(get_theme_default_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

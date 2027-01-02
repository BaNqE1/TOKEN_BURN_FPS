extends RefCounted
## 画面の見た目の約束。待機画面とメニューで共通。
## 色の意味は、画面でもキャラクターでも同じ: 青=自分と味方、赤=敵、黄=注意。

const INK := Color(0.16, 0.24, 0.36)
const BLUE := Color(0.1, 0.55, 0.92)
const RED := Color(0.88, 0.22, 0.2)
const YELLOW := Color(1.0, 0.82, 0.25)
const SOFT := Color(0.42, 0.5, 0.6)
const SHADE := Color(0.05, 0.08, 0.13, 0.62)  # 試合中の文字の下敷き


static func flat(color: Color, round_by: int, margin: float) -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = color
	out.set_corner_radius_all(round_by)
	out.set_content_margin_all(margin)
	return out


static func theme() -> Theme:
	var out := Theme.new()
	out.default_font_size = 20
	out.set_stylebox("panel", "PanelContainer", flat(Color(1, 1, 1, 0.96), 18, 30))
	out.set_color("font_color", "Label", INK)
	for state: Array in [["normal", Color(0.87, 0.93, 0.98)], ["hover", Color(0.77, 0.89, 0.99)],
			["pressed", Color(0.66, 0.82, 0.96)], ["disabled", Color(0.9, 0.91, 0.93)]]:
		for kind in ["Button", "OptionButton"]:
			out.set_stylebox(state[0], kind, flat(state[1], 10, 9))
	for kind in ["Button", "OptionButton", "CheckButton"]:
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			out.set_color(state, kind, INK)
	out.set_color("font_disabled_color", "Button", Color(INK, 0.5))
	out.set_color("font_disabled_color", "OptionButton", Color(INK, 0.75))
	var focus := flat(Color.TRANSPARENT, 10, 12)
	focus.set_border_width_all(2)
	focus.border_color = BLUE
	for kind in ["Button", "OptionButton", "CheckButton"]:
		out.set_stylebox("focus", kind, focus)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		out.set_stylebox(state, "CheckButton", flat(Color.TRANSPARENT, 0, 4))
	var field := flat(Color.WHITE, 10, 10)
	field.set_border_width_all(2)
	field.border_color = Color(0.7, 0.8, 0.9)
	out.set_stylebox("normal", "LineEdit", field)
	out.set_stylebox("focus", "LineEdit", focus)
	out.set_color("font_color", "LineEdit", INK)
	out.set_color("caret_color", "LineEdit", INK)
	out.set_color("font_placeholder_color", "LineEdit", Color(INK, 0.5))
	for state in ["", "_hover", "_pressed", "_disabled"]:
		out.set_icon("up" + state, "SpinBox", _arrow(true))
		out.set_icon("down" + state, "SpinBox", _arrow(false))
	# 音量のつまみ。左から値までを青く塗る
	for part: Array in [["slider", Color(0.8, 0.87, 0.93)], ["grabber_area", BLUE], ["grabber_area_highlight", BLUE]]:
		out.set_stylebox(part[0], "HSlider", flat(part[1], 4, 4))
	for icon in ["grabber", "grabber_highlight", "grabber_disabled"]:
		out.set_icon(icon, "HSlider", _knob())
	out.set_icon("arrow", "OptionButton", _arrow(false))
	out.set_constant("arrow_margin", "OptionButton", 12)
	for state in ["", "_disabled"]:
		out.set_icon("checked" + state, "CheckButton", _switch(true))
		out.set_icon("unchecked" + state, "CheckButton", _switch(false))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		out.set_color(state, "CheckBox", INK)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		out.set_stylebox(state, "CheckBox", flat(Color(0.77, 0.89, 0.99) if state.begins_with("hover") else Color.TRANSPARENT, 6, 4))
	out.set_stylebox("focus", "CheckBox", focus)
	out.set_icon("checked", "CheckBox", _tick(true))
	out.set_icon("unchecked", "CheckBox", _tick(false))
	# スクロールの棒
	for part: Array in [["scroll", Color(0.87, 0.92, 0.96)], ["grabber", Color(0.5, 0.72, 0.92)], ["grabber_highlight", BLUE], ["grabber_pressed", BLUE]]:
		out.set_stylebox(part[0], "VScrollBar", flat(part[1], 5, 5))
	# 選択肢の一覧
	var list := flat(Color.WHITE, 10, 8)
	list.set_border_width_all(1)
	list.border_color = Color(0.7, 0.8, 0.9)
	out.set_stylebox("panel", "PopupMenu", list)
	out.set_stylebox("hover", "PopupMenu", flat(Color(0.77, 0.89, 0.99), 6, 4))
	out.set_color("font_color", "PopupMenu", INK)
	out.set_color("font_hover_color", "PopupMenu", INK)
	out.set_color("font_disabled_color", "PopupMenu", Color(INK, 0.4))
	out.set_constant("v_separation", "PopupMenu", 8)
	for icon in ["radio_checked", "radio_unchecked"]:
		out.set_icon(icon, "PopupMenu", _dot(BLUE if icon == "radio_checked" else Color(INK, 0.15)))
	# 見出しの切り替え
	out.set_stylebox("panel", "TabContainer", flat(Color.TRANSPARENT, 0, 12))
	var chosen := flat(BLUE, 10, 9)
	chosen.content_margin_left = 22
	chosen.content_margin_right = 22
	var other: StyleBoxFlat = chosen.duplicate()
	other.bg_color = Color(0.87, 0.93, 0.98)
	var over: StyleBoxFlat = chosen.duplicate()
	over.bg_color = Color(0.77, 0.89, 0.99)
	out.set_stylebox("tab_selected", "TabContainer", chosen)
	out.set_stylebox("tab_unselected", "TabContainer", other)
	out.set_stylebox("tab_hovered", "TabContainer", over)
	out.set_stylebox("tab_focus", "TabContainer", StyleBoxEmpty.new())
	out.set_stylebox("tabbar_background", "TabContainer", StyleBoxEmpty.new())
	out.set_constant("side_margin", "TabContainer", 0)
	out.set_constant("tab_separation", "TabContainer", 8)
	out.set_color("font_selected_color", "TabContainer", Color.WHITE)
	out.set_color("font_unselected_color", "TabContainer", INK)
	out.set_color("font_hovered_color", "TabContainer", INK)
	return out


static func _dot(color: Color) -> ImageTexture:
	var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	for x in 16:
		for y in 16:
			image.set_pixel(x, y, Color(color, color.a * clampf(5.5 - Vector2(x - 7.5, y - 7.5).length(), 0.0, 1.0)))
	return ImageTexture.create_from_image(image)


static func _knob() -> ImageTexture:
	var image := Image.create_empty(24, 24, false, Image.FORMAT_RGBA8)
	for x in 24:
		for y in 24:
			var off := Vector2(x - 11.5, y - 11.5).length()
			image.set_pixel(x, y, Color(BLUE.lerp(Color.WHITE, clampf(8.5 - off, 0.0, 1.0)), clampf(11.5 - off, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)


## 選んだ印の四角
static func _tick(on: bool) -> ImageTexture:
	var image := Image.create_empty(22, 22, false, Image.FORMAT_RGBA8)
	for x in 22:
		for y in 22:
			var at := Vector2(x, y)
			var edge := maxf(absf(x - 10.5), absf(y - 10.5))
			var color := Color.TRANSPARENT if edge > 10.0 else BLUE if on else Color(0.6, 0.7, 0.8) if edge > 8.0 else Color.WHITE
			if on:
				var off := minf(at.distance_to(Geometry2D.get_closest_point_to_segment(at, Vector2(5, 11), Vector2(9, 15))),
						at.distance_to(Geometry2D.get_closest_point_to_segment(at, Vector2(9, 15), Vector2(16.5, 6.5))))
				color = color.lerp(Color.WHITE, clampf(2.0 - off, 0.0, 1.0))
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


## 矢印。上向きか下向き
static func _arrow(up: bool) -> ImageTexture:
	var image := Image.create_empty(14, 10, false, Image.FORMAT_RGBA8)
	for x in 14:
		for y in 10:
			var at := 9 - y if up else y
			var off := absf(at - (8.0 - absf(x - 6.5)))
			image.set_pixel(x, y, Color(INK, clampf(1.8 - off, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)


## 入り切りのスイッチ。入=青で右、切=灰色で左
static func _switch(on: bool) -> ImageTexture:
	var image := Image.create_empty(44, 24, false, Image.FORMAT_RGBA8)
	var base := BLUE if on else Color(0.68, 0.73, 0.79)
	var knob := Vector2(31.5 if on else 11.5, 11.5)
	for x in 44:
		for y in 24:
			var at := Vector2(x, y)
			var body := clampf(12.0 - at.distance_to(Vector2(clampf(x, 11.5, 31.5), 11.5)), 0.0, 1.0)
			var tint := base.lerp(Color.WHITE, clampf(9.0 - at.distance_to(knob), 0.0, 1.0))
			image.set_pixel(x, y, Color(tint, body))
	return ImageTexture.create_from_image(image)


## 中身が増えたらスクロールする入れ物。大事なボタンは、この外(下)に置いて、いつも見えるようにする
static func scroll(content: Control) -> ScrollContainer:
	var out := ScrollContainer.new()
	out.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	out.follow_focus = true
	var margin := MarginContainer.new()  # スクロールの棒と重ならないように
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_child(content)
	out.add_child(margin)
	return out


static func label(text: String, font_size: int, color := INK) -> Label:
	var out := Label.new()
	out.text = text
	out.add_theme_font_size_override("font_size", font_size)
	out.add_theme_color_override("font_color", color)
	return out


static func button(text: String, pressed: Callable, main := false) -> Button:
	var out := Button.new()
	out.text = text
	out.pressed.connect(pressed)
	if main:
		out.add_theme_font_size_override("font_size", 26)
		for state: Array in [["normal", BLUE], ["hover", BLUE.lightened(0.15)], ["pressed", BLUE.darkened(0.15)]]:
			out.add_theme_stylebox_override(state[0], flat(state[1], 10, 14))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			out.add_theme_color_override(state, Color.WHITE)
	return out


static func row(items: Array, gap := 8) -> HBoxContainer:
	var out := HBoxContainer.new()
	out.add_theme_constant_override("separation", gap)
	for item: Control in items:
		if item is LineEdit or not items[0] is LineEdit:
			item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		out.add_child(item)
	return out


## 左に名前、右に操作する部品
## ルールの一覧と、体力を選ぶルールのときだけ出る体力の欄を並べる
static func rule_row(list: OptionButton, health: SpinBox, changed: Callable) -> HBoxContainer:
	health.min_value = 100
	health.max_value = 1000
	health.step = 50
	health.prefix = "体力"
	health.custom_minimum_size.x = 130
	health.value_changed.connect(func(v: float) -> void: changed.call(int(v)))
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.clip_text = true
	var out := HBoxContainer.new()
	out.add_child(list)
	out.add_child(health)
	return out


static func show_rule(list: OptionButton, health: SpinBox, tough: bool, value: int) -> void:
	list.selected = int(tough)
	health.visible = tough
	health.editable = not list.disabled
	if not health.get_line_edit().has_focus():  # 数字を打っている途中で書き換えない
		health.set_value_no_signal(value)


static func choice(title: String, part: Control, title_width := 80.0) -> HBoxContainer:
	if part is OptionButton:
		part.get_popup().max_size.y = 640  # 選べる物が増えても画面からはみ出さず、一覧の中でスクロールする
	var name_label := label(title, 18)
	name_label.custom_minimum_size.x = title_width
	part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var out := HBoxContainer.new()
	out.add_child(name_label)
	out.add_child(part)
	return out

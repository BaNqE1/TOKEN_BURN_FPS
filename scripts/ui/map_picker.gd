extends Control
## 試合で使うマップを選ぶ画面。モードで使えるものだけを出す。1枚なら毎ラウンド同じ、2枚以上ならその中からランダムに変わる。
## 待機画面とEscのメニューの両方から開く。

signal chosen(pool: Array)

const Maps := preload("res://scripts/map/maps.gd")
const Look := preload("res://scripts/ui/look.gd")
const Modes := preload("res://scripts/match/modes.gd")
const EDGE := 30.0      # 画面の端から空ける幅
const COLUMN := 430.0   # 1列の幅
const KINDS := {"cqb": "CQB(近い距離)", "large": "通常(広い)"}

var _boxes := {}     # マップ名 -> CheckBox
var _items := {}     # マップ名 -> 印と説明の1組
var _columns := {}   # 種類 -> 見出しと一覧
var _grids := {}     # 種類 -> 一覧
var _panel := PanelContainer.new()
var _list := HBoxContainer.new()  # スクロールする中身
var _scroll: ScrollContainer
var _shortcuts: Control
var _note := Look.label("", 17, Look.SOFT)
var _ok: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Look.theme()
	hide()
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.06, 0.1, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 860
	box.add_theme_constant_override("separation", 14)
	_panel.add_child(box)
	box.add_child(Look.label("試合で使うマップ", 30, Look.BLUE))
	_shortcuts = Look.row([Look.button("全部", func() -> void: mark(Maps.playable())),
			Look.button("CQBだけ", func() -> void: mark(Maps.of_kind("cqb"))),
			Look.button("広いマップだけ", func() -> void: mark(Maps.of_kind(Maps.LARGE)))])
	box.add_child(_shortcuts)
	_list.add_theme_constant_override("separation", 30)
	_scroll = Look.scroll(_list)
	box.add_child(_scroll)
	for kind: String in KINDS:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list.add_child(column)
		_columns[kind] = column
		column.add_child(Look.label(KINDS[kind], 20, Look.BLUE))
		var grid := GridContainer.new()
		grid.add_theme_constant_override("h_separation", 20)
		grid.add_theme_constant_override("v_separation", 6)
		column.add_child(grid)
		_grids[kind] = grid
		for each: String in Maps.of_kind(kind):
			var item := VBoxContainer.new()
			item.custom_minimum_size.x = COLUMN
			item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			item.add_theme_constant_override("separation", 0)
			grid.add_child(item)
			_items[each] = item
			var tick := CheckBox.new()
			tick.text = Maps.LIST[each][0]
			tick.toggled.connect(func(_on: bool) -> void: _count())
			item.add_child(tick)
			_boxes[each] = tick
			var about := Look.label(Maps.LIST[each][2], 14, Look.SOFT)
			about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var indent := MarginContainer.new()
			indent.add_theme_constant_override("margin_left", 32)
			indent.add_child(about)
			item.add_child(indent)
	box.add_child(_note)
	_ok = Look.button("このマップで決定", func() -> void:
		hide()
		chosen.emit(marked()), true)
	box.add_child(Look.row([Look.button("やめる", hide), _ok]))
	_list.minimum_size_changed.connect(_fit)
	resized.connect(_fit)


## 一覧は、画面に入る高さまで。入りきらない分はスクロールし、下の決定ボタンはいつも見えている
func _fit() -> void:
	var others := _panel.get_combined_minimum_size().y - _scroll.custom_minimum_size.y
	_scroll.custom_minimum_size.y = maxf(120.0, minf(_list.get_combined_minimum_size().y, size.y - EDGE * 2 - others))


func open(pool: Array) -> void:
	var usable := Modes.maps(Modes.current)
	for each: String in _boxes:
		_boxes[each].visible = each in usable
		_items[each].visible = each in usable
	var shown := 0
	for kind: String in _columns:
		var count := Maps.of_kind(kind).filter(func(each: String) -> bool: return each in usable).size()
		_columns[kind].visible = count > 0
		_grids[kind].columns = 2 if count > 8 else 1  # 多い種類は2列に並べる
		shown += int(count > 0)
	for i in [1, 2]:  # 種類が1つだけなら、「全部」で足りる
		_shortcuts.get_child(i).visible = shown > 1
	_scroll.scroll_vertical = 0
	mark(pool)
	show()
	_fit()


func mark(pool: Array) -> void:
	for each: String in _boxes:
		_boxes[each].set_pressed_no_signal(each in pool and _boxes[each].visible)
	_count()


func marked() -> Array:
	return _boxes.keys().filter(func(each: String) -> bool: return _boxes[each].button_pressed)


func _count() -> void:
	var count := marked().size()
	_ok.disabled = count == 0
	if count > 0 and Modes.respawning():
		_note.text = "このマップで戦います" if count == 1 else "%d枚の中から、試合ごとにランダムで変わります" % count
		return
	_note.text = "1枚以上選んでください" if count == 0 else "毎ラウンド同じマップで戦います" if count == 1 \
			else "%d枚の中から、ラウンドごとにランダムで変わります。全部出るまで同じマップは出ません" % count


## ボタンに出す短い名前
static func summary(pool: Array) -> String:
	if pool.size() == 1:
		return Maps.LIST[pool[0]][0]
	if Modes.respawning():
		return "ランダム: %d枚" % pool.size()
	for each: Array in [[Maps.playable(), "全部"], [Maps.of_kind("cqb"), "CQBだけ"], [Maps.of_kind(Maps.LARGE), "広いマップだけ"]]:
		if pool.size() == each[0].size() and pool.all(func(k: String) -> bool: return k in each[0]):
			return "ランダム: %s(%d枚)" % [each[1], pool.size()]
	return "ランダム: 選んだ%d枚" % pool.size()

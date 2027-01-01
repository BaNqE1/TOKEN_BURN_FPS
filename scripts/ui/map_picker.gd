extends Control
## 試合で使うマップを選ぶ画面。モードで使えるものだけを出す。1枚なら毎ラウンド同じ、2枚以上ならその中からランダムに変わる。
## 待機画面とEscのメニューの両方から開く。

signal chosen(pool: Array)

const Maps := preload("res://scripts/map/maps.gd")
const Look := preload("res://scripts/ui/look.gd")
const Modes := preload("res://scripts/match/modes.gd")
const KINDS := {"cqb": "CQB(近い距離)", "large": "通常(広い)"}

var _boxes := {}     # マップ名 -> CheckBox
var _abouts := {}    # マップ名 -> 説明
var _columns := {}   # 種類 -> 列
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
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 860
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	box.add_child(Look.label("試合で使うマップ", 30, Look.BLUE))
	box.add_child(Look.row([Look.button("全部", func() -> void: mark(Maps.playable())),
			Look.button("CQBだけ", func() -> void: mark(Maps.of_kind("cqb"))),
			Look.button("広いマップだけ", func() -> void: mark(Maps.of_kind(Maps.LARGE)))]))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 30)
	box.add_child(columns)
	for kind: String in KINDS:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(column)
		_columns[kind] = column
		column.add_child(Look.label(KINDS[kind], 20, Look.BLUE))
		for each: String in Maps.of_kind(kind):
			var tick := CheckBox.new()
			tick.text = Maps.LIST[each][0]
			tick.toggled.connect(func(_on: bool) -> void: _count())
			column.add_child(tick)
			_boxes[each] = tick
			var about := Look.label("       " + Maps.LIST[each][2], 14, Look.SOFT)
			column.add_child(about)
			_abouts[each] = about
	box.add_child(_note)
	_ok = Look.button("決定", func() -> void:
		hide()
		chosen.emit(marked()), true)
	box.add_child(Look.row([Look.button("やめる", hide), _ok]))


func open(pool: Array) -> void:
	var usable := Modes.maps(Modes.current)
	for each: String in _boxes:
		_boxes[each].visible = each in usable
		_abouts[each].visible = each in usable
	for kind: String in _columns:
		_columns[kind].visible = Maps.of_kind(kind).any(func(each: String) -> bool: return each in usable)
	mark(pool)
	show()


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

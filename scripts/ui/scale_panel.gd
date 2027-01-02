extends Control
## 体力を選ぶルールの、ダメージの倍率を決める画面。待機画面とEscのメニューの両方から開く。
## 参加した人は、見るだけで変えられない。

signal chosen(scales: Array)

const Rules := preload("res://scripts/match/rules.gd")
const Look := preload("res://scripts/ui/look.gd")

var _spins: Array[SpinBox] = []
var _reset: Button
var _ok: Button
var _note := Look.label("", 15, Look.SOFT)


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
	box.custom_minimum_size.x = 640
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(Look.label("ダメージの倍率", 30, Look.BLUE))
	for each: Array in Rules.SCALES:
		var spin := SpinBox.new()
		spin.step = 0.1
		spin.min_value = each[2] / 100.0
		spin.max_value = each[3] / 100.0
		spin.suffix = "倍"
		_spins.append(spin)
		box.add_child(Look.choice(each[0], spin, 420))
		box.add_child(Look.label(each[4], 14, Look.SOFT))
	box.add_child(_note)
	_reset = Look.button("標準に戻す", func() -> void: _show(Rules.standard()))
	_ok = Look.button("この倍率で決定", func() -> void:
		for spin in _spins:
			spin.apply()  # 打っている途中の数字も使う
		hide()
		chosen.emit(values()), true)
	box.add_child(Look.row([Look.button("閉じる", hide), _reset, _ok]))


func open(scales: Array, free: bool) -> void:
	_show(scales)
	for spin in _spins:
		spin.editable = free
	_reset.visible = free
	_ok.visible = free
	_note.text = "「頭は一撃」のルールでは効きません" if free else "部屋を作った人が選びます"
	show()


func _show(scales: Array) -> void:
	for i in _spins.size():
		_spins[i].set_value_no_signal(scales[i] / 100.0)


func values() -> Array:
	return _spins.map(func(spin: SpinBox) -> int: return roundi(spin.value * 100.0))

extends CanvasLayer
## 待機画面。部屋を作る・参加する・準備を合わせる。右側にアロナを飾る。
## 左のアロナが自分、右のアロナが敵チーム。敵チームに誰か入るまで、右は影になっている。

signal practice_pressed
signal settings_pressed
signal ready_pressed
signal team_pressed
signal loadout_changed
signal map_chosen(which: String)
signal shuffle_chosen
signal rule_chosen(tough: bool)

const Stage := preload("res://scripts/ui/lobby_stage.gd")
const Loadout := preload("res://scripts/weapons/loadout.gd")
const Rules := preload("res://scripts/match/rules.gd")
const Maps := preload("res://scripts/map/maps.gd")
const MatchConfig := preload("res://scripts/match/match_config.gd")
const INK := Color(0.16, 0.24, 0.36)
const BLUE := Color(0.1, 0.55, 0.92)
const PANEL_WIDTH := 500.0

var stage := Stage.new()
var _config: MatchConfig = preload("res://data/match.tres")
var _root := Control.new()
var _start := VBoxContainer.new()    # まだつないでいない
var _waiting := VBoxContainer.new()  # 相手待ち
var _together := VBoxContainer.new() # 2人以上いる
var _status := Label.new()
var _join := LineEdit.new()
var _address := LineEdit.new()
var _code := Label.new()
var _code_box := VBoxContainer.new()
var _copy: Button
var _ready_button: Button
var _practice: Button
var _teams: Array[Label] = [Label.new(), Label.new()]
var _team_button: Button
var _share: Button
var _note := Label.new()
var waiting_next := false  # 試合の途中で来て、次のラウンドを待っている
var _names: Array[Label] = [Label.new(), Label.new()]
var _gear: Array[OptionButton] = []
var _map := OptionButton.new()
var _map_note := Label.new()
var _rule := OptionButton.new()


func _ready() -> void:
	layer = 0  # 設定画面(HUD)より下
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = _make_theme()
	add_child(_root)
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(stage)
	_build_panel()
	for label in _names:
		label.add_theme_font_size_override("font_size", 26)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_outline_color", INK)
		label.add_theme_constant_override("outline_size", 10)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(label)
	Net.room_ready.connect(func(code: String) -> void:
		_code.text = code
		refresh())
	Net.status_changed.connect(func(_text: String) -> void: refresh())
	refresh()


func _build_panel() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_left = 60
	panel.offset_top = 30
	panel.offset_bottom = -30
	panel.custom_minimum_size.x = PANEL_WIDTH
	_root.add_child(panel)
	var box := _column(panel, 10)

	var title := _label("CQB", 48, BLUE)
	box.add_child(title)
	var intro := _label("%d本先取。相手を全滅させるか、%d秒後に開くエリアを\n累計%d秒踏むとラウンド獲得(両チームが中にいる間は停止)" % [
			_config.win_score, _config.zone_appear_time, _config.zone_hold_time], 17)
	box.add_child(intro)
	box.add_child(HSeparator.new())

	# ---- マップと装備
	for each: String in Maps.playable():
		_map.add_item(Maps.LIST[each][0])
	_map.add_item(Maps.SHUFFLE)
	_map.item_selected.connect(func(index: int) -> void:
		if index == Maps.playable().size():
			shuffle_chosen.emit()
		else:
			map_chosen.emit(Maps.playable()[index])
		refresh())
	_map_note.add_theme_font_size_override("font_size", 15)
	for item: Array in [["主武器", Loadout.PRIMARY_NAMES, "primary"], ["サブ", Loadout.SIDEARM_NAMES, "sidearm"]]:
		var list := OptionButton.new()
		for each: String in item[1]:
			list.add_item(each)
		list.item_selected.connect(func(index: int) -> void:
			Settings.set(item[2], index)
			Settings.save()
			loadout_changed.emit()
			refresh())
		_gear.append(list)
		box.add_child(_choice(item[0], list))
	box.add_child(_choice("マップ", _map))
	box.add_child(_map_note)
	for each in Rules.NAMES:
		_rule.add_item(each)
	_rule.item_selected.connect(func(index: int) -> void:
		rule_chosen.emit(index == 1)
		refresh())
	box.add_child(_choice("ルール", _rule))
	box.add_child(HSeparator.new())

	# ---- まだつないでいない
	_start.add_theme_constant_override("separation", 12)
	box.add_child(_start)
	_start.add_child(_button("部屋を作る", Net.host_steam, true))
	_start.add_child(_label("友人の部屋に入る", 17))
	_join.placeholder_text = "もらったコードを貼り付け"
	_join.text_submitted.connect(func(text: String) -> void: Net.join_steam(text))
	_start.add_child(_row([_join, _button("参加", func() -> void: Net.join_steam(_join.text))]))
	var other := VBoxContainer.new()
	other.visible = false
	other.add_theme_constant_override("separation", 8)
	_start.add_child(_button("Steamでつながらないとき", func() -> void:
		other.visible = not other.visible
		intro.visible = not other.visible))  # 小さい画面でも全部入るように
	_start.add_child(other)
	other.add_child(_label("Tailscale か同じLANで、IPアドレスを使ってつなぎます", 15))
	_address.placeholder_text = "相手のIPアドレス"
	other.add_child(_row([_address, _button("参加", func() -> void: Net.join_ip(_address.text)),
			_button("待ち受ける", func() -> void: Net.host_ip())]))

	# ---- 相手待ち
	_waiting.add_theme_constant_override("separation", 12)
	box.add_child(_waiting)
	_code_box.add_theme_constant_override("separation", 8)
	_waiting.add_child(_code_box)
	_code_box.add_child(_label("このコードを友人に送ってください(%d人まで)" % Net.MAX_PLAYERS, 17))
	_code.add_theme_font_size_override("font_size", 34)
	_code.add_theme_color_override("font_color", BLUE)
	_code_box.add_child(_code)
	_copy = _button("コードをコピー", func() -> void:
		DisplayServer.clipboard_set(_code.text)
		_copy.text = "コピーしました", true)
	_code_box.add_child(_copy)
	_waiting.add_child(_button("やめる", func() -> void: Net.leave()))

	# ---- 2人以上いる
	_together.add_theme_constant_override("separation", 12)
	box.add_child(_together)
	var lists := _row([_teams[0], _teams[1]])
	for label in _teams:
		label.add_theme_font_size_override("font_size", 17)
		label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		label.size_flags_vertical = Control.SIZE_FILL
		label.clip_text = true
	_together.add_child(lists)
	_note.add_theme_font_size_override("font_size", 15)
	_together.add_child(_note)
	_ready_button = _button("準備OK", func() -> void: ready_pressed.emit(), true)
	_together.add_child(_ready_button)
	_team_button = _button("チームを替える", func() -> void: team_pressed.emit())
	_share = _button("コードをコピー", func() -> void: DisplayServer.clipboard_set(_code.text))
	_together.add_child(_row([_team_button, _share, _button("部屋を出る", func() -> void: Net.leave())]))

	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 18)
	box.add_child(_status)
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(space)
	_practice = _button("1人で練習する", func() -> void: practice_pressed.emit())
	box.add_child(_practice)
	box.add_child(_row([_button("設定と操作", func() -> void: settings_pressed.emit()),
			_button("終了", func() -> void: get_tree().quit())]))


## チームの一覧。準備ができた人には印を付ける
func _team_text(team: int) -> String:
	var lines := ["チーム%s" % ["A", "B"][team]]
	for id: int in Net.members(team):
		lines.append("%s %s%s" % ["✓" if Net.roster[id].ready else "・", Net.name_of(id), "(自分)" if id == Net.my_id() else ""])
	return "\n".join(lines)


func refresh() -> void:
	if not is_node_ready():
		return
	var paired := Net.paired()
	var me: Dictionary = Net.roster.get(Net.my_id(), {"ready": false, "team": 0})
	var ready: bool = paired and me.ready
	var busy := Net.active()
	if not Net.is_host:
		_code.text = ""
	_start.visible = not busy and not paired
	_waiting.visible = busy and not paired
	_together.visible = paired
	_practice.visible = not paired
	_practice.text = "待っている間に練習する" if busy else "1人で練習する"
	_code_box.visible = _code.text != ""
	if _start.visible:
		_copy.text = "コードをコピー"
	for team in 2:
		_teams[team].text = _team_text(team)
	_gear[0].selected = Settings.primary
	var sidearm := Loadout.sidearm_for(Settings.primary, Settings.sidearm)
	_gear[1].selected = sidearm
	_gear[1].disabled = Loadout.PRIMARY[Settings.primary].shield  # 盾はホシノの拳銃と組
	var which: String = get_parent().map_name if get_parent() else "arena"
	_map.selected = Maps.playable().find(which)  # 射撃場にいるときは -1
	_map.disabled = paired and not Net.is_host
	_rule.disabled = _map.disabled
	_rule.selected = int(Rules.tough if _rule.disabled else Settings.tough)
	var shuffle: bool = get_parent().shuffle if _map.disabled else Settings.shuffle
	if shuffle:
		_map.selected = Maps.playable().size()
	_map_note.text = ("%d枚を順不同で。同じマップは続かない" % Maps.playable().size() if shuffle else Maps.LIST[which][2] if Maps.LIST.has(which) else "") + ("\nマップとルールは部屋を作った人が選びます" if _map.disabled else "")
	stage.show_loadout(Loadout.PRIMARY[Settings.primary], Loadout.SIDEARM[sidearm])
	var enemies: Array = Net.members(1 - me.team) if paired else []
	_ready_button.disabled = ready or waiting_next
	_ready_button.text = "次のラウンドから入ります" if waiting_next else "全員の準備を待っています" if ready else "準備OK"
	_team_button.disabled = waiting_next or Net.members(1 - me.team).size() >= Net.TEAM_SIZE
	_share.visible = _code.text != ""
	_note.text = "試合が進行中です" if waiting_next else "両方のチームに1人以上必要です" if enemies.is_empty() else "全員が準備OKを押すと始まります(%d対%d)" % [
			Net.members(0).size(), Net.members(1).size()]
	_status.text = "" if paired else Net.status
	_status.visible = _status.text != ""
	_names[0].text = (Net.name_of(Net.my_id()) if paired else "自分" if Net.my_name() == "" else Net.my_name()) + ("\n準備OK" if ready else "")
	_names[1].text = "" if not busy else "相手を待っています" if enemies.is_empty() else Net.name_of(enemies[0]) + (" ほか%d人" % (enemies.size() - 1) if enemies.size() > 1 else "") \
			+ ("\n準備OK" if enemies.all(func(id: int) -> bool: return Net.roster[id].ready) else "")
	stage.show_opponent(not enemies.is_empty())


func _process(_delta: float) -> void:
	if not visible:
		return
	for i in 2:
		var at := stage.name_spot(i)
		_names[i].size = _names[i].get_combined_minimum_size()
		_names[i].position = at - Vector2(_names[i].size.x / 2, 0)


# ---- 見た目 ----

func _make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 20
	theme.set_stylebox("panel", "PanelContainer", _flat(Color(1, 1, 1, 0.92), 18, 30))
	theme.set_color("font_color", "Label", INK)
	for state: Array in [["normal", Color(0.87, 0.93, 0.98)], ["hover", Color(0.77, 0.89, 0.99)],
			["pressed", Color(0.66, 0.82, 0.96)], ["disabled", Color(0.9, 0.91, 0.93)]]:
		for kind in ["Button", "OptionButton"]:
			theme.set_stylebox(state[0], kind, _flat(state[1], 10, 9))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(state, "Button", INK)
		theme.set_color(state, "OptionButton", INK)
	theme.set_color("font_disabled_color", "Button", Color(INK, 0.5))
	theme.set_color("font_disabled_color", "OptionButton", INK)
	var focus := _flat(Color.TRANSPARENT, 10, 12)
	focus.set_border_width_all(2)
	focus.border_color = BLUE
	theme.set_stylebox("focus", "Button", focus)
	theme.set_stylebox("focus", "OptionButton", focus)
	var field := _flat(Color.WHITE, 10, 12)
	field.set_border_width_all(2)
	field.border_color = Color(0.7, 0.8, 0.9)
	theme.set_stylebox("normal", "LineEdit", field)
	theme.set_stylebox("focus", "LineEdit", focus)
	theme.set_color("font_color", "LineEdit", INK)
	theme.set_color("caret_color", "LineEdit", INK)
	theme.set_color("font_placeholder_color", "LineEdit", Color(INK, 0.5))
	return theme


func _flat(color: Color, round_by: int, margin: float) -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = color
	out.set_corner_radius_all(round_by)
	out.set_content_margin_all(margin)
	return out


func _column(parent: Control, gap: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	parent.add_child(box)
	return box


func _label(text: String, font_size: int, color := INK) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _choice(title: String, list: OptionButton) -> HBoxContainer:
	var name_label := _label(title, 18)
	name_label.custom_minimum_size.x = 80
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_child(name_label)
	row.add_child(list)
	return row


func _button(text: String, pressed: Callable, main := false) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(pressed)
	if main:
		button.add_theme_font_size_override("font_size", 26)
		for state: Array in [["normal", BLUE], ["hover", BLUE.lightened(0.15)], ["pressed", BLUE.darkened(0.15)]]:
			button.add_theme_stylebox_override(state[0], _flat(state[1], 10, 14))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(state, Color.WHITE)
	return button


func _row(items: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for item: Control in items:
		if item is LineEdit or not items[0] is LineEdit:
			item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(item)
	return row

extends CanvasLayer
## 待機画面。部屋を作る・参加する・準備を合わせる。右側にキャラを飾る。
## 左のキャラが自分、右のキャラが敵チーム。敵チームに誰か入るまで、右は影になっている。

signal practice_pressed
signal settings_pressed
signal ready_pressed(on: bool)
signal rejoin_pressed
signal team_pressed
signal seat_pressed(partner: int)  # 観戦と試合を行き来する。partner は交代する相手、0 なら自分だけ
signal loadout_changed
signal pool_chosen(pool: Array)
signal character_chosen(title: String)
signal mode_chosen(mode: int)
signal rule_chosen(tough: bool)
signal health_chosen(value: int)
signal scales_chosen(scales: Array)
signal handicap_chosen(kind: int)

const Stage := preload("res://scripts/ui/lobby_stage.gd")
const Loadout := preload("res://scripts/weapons/loadout.gd")
const Rules := preload("res://scripts/match/rules.gd")
const Characters := preload("res://scripts/player/characters.gd")
const Maps := preload("res://scripts/map/maps.gd")
const MatchConfig := preload("res://scripts/match/match_config.gd")
const Look := preload("res://scripts/ui/look.gd")
const MapPicker := preload("res://scripts/ui/map_picker.gd")
const ScalePanel := preload("res://scripts/ui/scale_panel.gd")
const Modes := preload("res://scripts/match/modes.gd")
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
var _watchers := Label.new()  # 観戦する人の一覧
var _seats := HBoxContainer.new()  # 観戦に回る、試合に出る、交代する
var _seat_key := []
var _share: Button
var _note := Label.new()
var away := false          # 試合を抜けて、部屋に残ったまま待機画面にいる
var waiting_next := false  # 試合の途中で来て、次のラウンドを待っている
var _names: Array[Label] = [Label.new(), Label.new()]
var _gear: Array[OptionButton] = []
var _map: Button           # 押すとマップを選ぶ画面が開く
var picker := MapPicker.new()
var scale_panel := ScalePanel.new()
var _scales: Button
var _scales_row: Control
var _map_note := Label.new()
var _mode := OptionButton.new()
var _goal := Look.label("", 17)  # 今の人数での目標。チームデスマッチのときだけ出す
var _character := OptionButton.new()
var _rule := OptionButton.new()
var _health := SpinBox.new()
var _handicap := OptionButton.new()
var _handicap_row: Control  # 2人以上いるときだけ出す
var _title := Look.label("CQB", 32, Look.BLUE)
var _intro: Label
var _line: HSeparator
var _other: Control  # Steamでつながらないときの欄


func _ready() -> void:
	layer = 0  # 設定画面(HUD)より下
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = Look.theme()
	add_child(_root)
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(stage)
	_build_panel()
	_build_character()
	for label in _names:
		label.add_theme_font_size_override("font_size", 26)
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_outline_color", Look.INK)
		label.add_theme_constant_override("outline_size", 10)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(label)
	_root.add_child(picker)
	_root.add_child(scale_panel)
	Net.room_ready.connect(func(code: String) -> void:
		_code.text = code
		refresh())
	Net.status_changed.connect(func(_text: String) -> void: refresh())
	refresh()


## キャラの選択。飾ってあるキャラの右上に置く
func _build_character() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.offset_right = -30
	panel.offset_top = 30
	panel.custom_minimum_size.x = 380
	_root.add_child(panel)
	for each: String in Characters.LIST:
		_character.add_item(Characters.LIST[each].name)
	_character.item_selected.connect(func(index: int) -> void:
		character_chosen.emit(Characters.LIST.keys()[index])
		refresh())
	panel.add_child(Look.choice("キャラ(全員共通)", _character, 150))


func _build_panel() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_left = 60
	panel.offset_top = 30
	panel.offset_bottom = -30
	panel.custom_minimum_size.x = PANEL_WIDTH
	_root.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(outer)
	var box := VBoxContainer.new()  # 中身。入りきらなければスクロールする
	box.add_theme_constant_override("separation", 8)
	var scroll := Look.scroll(box)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)

	box.add_child(_title)
	var intro := Look.label(Modes.describe(Modes.ROUNDS), 17)
	box.add_child(intro)
	_intro = intro
	_line = HSeparator.new()
	box.add_child(_line)

	# ---- マップと装備
	_map = Look.button("", func() -> void: picker.open(get_parent().shown_pool()))
	_map.alignment = HORIZONTAL_ALIGNMENT_LEFT
	picker.chosen.connect(func(pool: Array) -> void:
		pool_chosen.emit(pool)
		refresh())
	_map_note.add_theme_font_size_override("font_size", 15)
	_map_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
		box.add_child(Look.choice(item[0], list))
	for i in Modes.NAMES.size():
		_mode.add_item(Modes.NAMES[i])
		_mode.set_item_disabled(i, not Modes.usable(i))
	_mode.item_selected.connect(func(index: int) -> void:
		mode_chosen.emit(index)
		refresh())
	var modes := Look.row([_mode, _goal])
	_goal.size_flags_horizontal = Control.SIZE_SHRINK_END
	box.add_child(Look.choice("モード", modes))
	box.add_child(Look.choice("マップ", _map))
	box.add_child(_map_note)
	for each in Rules.NAMES:
		_rule.add_item(each)
	_rule.item_selected.connect(func(index: int) -> void:
		rule_chosen.emit(index == 1)
		refresh())
	box.add_child(Look.choice("ルール", Look.rule_row(_rule, _health, health_chosen.emit)))
	_scales = Look.button("", func() -> void: scale_panel.open(Rules.scales if _map.disabled else Settings.scales, not _map.disabled))
	_scales.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_scales.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_scales_row = Look.choice("倍率", _scales)
	box.add_child(_scales_row)
	scale_panel.chosen.connect(func(scales: Array) -> void:
		scales_chosen.emit(scales)
		refresh())
	for each in Rules.HANDICAPS:
		_handicap.add_item(each)
	_handicap.item_selected.connect(func(index: int) -> void:
		handicap_chosen.emit(index)
		refresh())
	_handicap_row = Look.choice("人数差", _handicap)
	box.add_child(_handicap_row)
	box.add_child(HSeparator.new())

	# ---- まだつないでいない
	_start.add_theme_constant_override("separation", 12)
	box.add_child(_start)
	_start.add_child(Look.button("部屋を作る", Net.host_steam, true))
	_start.add_child(Look.label("友人の部屋に入る", 17))
	_join.placeholder_text = "コード(空なら、コピーしたものを使う)"
	_join.text_submitted.connect(func(_text: String) -> void: _join_room())
	_start.add_child(Look.row([_join, Look.button("参加", _join_room)]))
	var other := VBoxContainer.new()
	other.visible = false
	_other = other
	other.add_theme_constant_override("separation", 8)
	_start.add_child(Look.button("Steamでつながらないとき", func() -> void:
		other.visible = not other.visible
		intro.visible = not other.visible  # 小さい画面でも全部入るように
		if other.visible:  # 開いた欄が隠れていたら、そこまで動かす
			for i in 2:
				await get_tree().process_frame
			scroll.ensure_control_visible(other)))
	_start.add_child(other)
	other.add_child(Look.label("Tailscale か同じLANで、IPアドレスを使ってつなぎます", 15))
	_address.placeholder_text = "相手のIPアドレス"
	other.add_child(Look.row([_address, Look.button("参加", func() -> void: Net.join_ip(_address.text)),
			Look.button("待ち受ける", func() -> void: Net.host_ip())]))

	# ---- 相手待ち
	_waiting.add_theme_constant_override("separation", 12)
	box.add_child(_waiting)
	_code_box.add_theme_constant_override("separation", 8)
	_waiting.add_child(_code_box)
	_code_box.add_child(Look.label("このコードを友人に送ってください(%d人まで)" % Net.MAX_PLAYERS, 17))
	_code.add_theme_font_size_override("font_size", 34)
	_code.add_theme_color_override("font_color", Look.BLUE)
	_code_box.add_child(_code)
	_copy = Look.button("コードをコピー", func() -> void:
		DisplayServer.clipboard_set(_code.text)
		_copy.text = "コピーしました", true)
	_code_box.add_child(_copy)
	_waiting.add_child(Look.button("やめる", func() -> void: Net.leave()))

	# ---- 2人以上いる
	_together.add_theme_constant_override("separation", 12)
	box.add_child(_together)
	var lists := Look.row([_teams[0], _teams[1]])
	for label in _teams:
		label.add_theme_font_size_override("font_size", 17)
		label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		label.size_flags_vertical = Control.SIZE_FILL
		label.clip_text = true
		label.add_theme_color_override("font_color", Look.BLUE if label == _teams[0] else Look.RED)
	_together.add_child(lists)
	_watchers.add_theme_font_size_override("font_size", 17)
	_watchers.add_theme_color_override("font_color", Look.SOFT)
	_watchers.clip_text = true
	_together.add_child(_watchers)
	_note.add_theme_font_size_override("font_size", 15)
	_ready_button = Look.button("準備OK", func() -> void:
		if away:
			rejoin_pressed.emit()
		else:
			ready_pressed.emit(not _is_ready()), true)
	_seats.add_theme_constant_override("separation", 8)
	_together.add_child(_seats)
	_team_button = Look.button("チームを替える", func() -> void: team_pressed.emit())
	_share = Look.button("コードをコピー", func() -> void:
		DisplayServer.clipboard_set(_code.text)
		_share.text = "コピーしました"
		await get_tree().create_timer(1.5).timeout
		_share.text = "コードをコピー")
	_together.add_child(Look.row([_team_button, _share, Look.button("部屋を出る", func() -> void: Net.leave())]))

	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 18)
	box.add_child(_status)

	# ---- ここから下は、いつも見えている
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outer.add_child(_note)
	outer.add_child(_ready_button)
	_practice = Look.button("1人で練習する", func() -> void: practice_pressed.emit())
	outer.add_child(_practice)
	outer.add_child(Look.row([Look.button("設定と操作", func() -> void: settings_pressed.emit()),
			Look.button("終了", func() -> void: get_tree().quit())]))


## 参加。欄が空なら、コピーしてあるコードを使う
func _join_room() -> void:
	if _join.text.strip_edges() == "":
		_join.text = DisplayServer.clipboard_get().strip_edges().left(20)
	Net.join_steam(_join.text)


func _is_ready() -> bool:
	return Net.paired() and Net.roster.has(Net.my_id()) and Net.roster[Net.my_id()].ready


## チームの一覧。左が自分のチーム、右が敵
func _team_text(team: int, title: String) -> String:
	var ids: Array = Net.members(team)
	var lines := ["%s  %d人" % [title, ids.size()]]
	for id: int in ids:
		lines.append("%s %s%s%s" % ["✓" if Net.roster[id].ready else "・", Net.name_of(id),
				"(自分)" if id == Net.my_id() else "", " 待機中" if Net.roster[id].away else ""])
	return "\n".join(lines)


## 観戦のボタン。出ている人には「観戦に回る」、観戦している人には「試合に出る」。
## 両方に人がいれば、1回押すだけで入れ替われるボタンも並べる
func _show_seats() -> void:
	var watching := Net.spectating()
	var others: Array = (Net.members(0) + Net.members(1)) if watching else Net.members(Net.WATCH)
	var off := waiting_next or away
	var key := [watching, off, others.map(func(id: int) -> Array: return [id, Net.name_of(id)])]
	if key == _seat_key:  # 押している途中で作り直さない
		return
	_seat_key = key
	for old in _seats.get_children():
		_seats.remove_child(old)
		old.queue_free()
	var rows := [["試合に出る" if watching else "観戦に回る", 0]]
	for id: int in others.slice(0, 2):
		rows.append(["%sと交代" % Net.name_of(id), id])
	for row: Array in rows:
		var button := Look.button(row[0], func() -> void: seat_pressed.emit(row[1]))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.clip_text = true
		button.tooltip_text = row[0]
		button.add_theme_font_size_override("font_size", 17)
		button.disabled = off
		_seats.add_child(button)


func refresh() -> void:
	if not is_node_ready():
		return
	var paired := Net.paired()
	var me: Dictionary = Net.roster.get(Net.my_id(), {"ready": false, "team": 0})
	var ready := _is_ready()
	var busy := Net.active()
	if not Net.is_host:
		_code.text = ""
	_start.visible = not busy and not paired
	_waiting.visible = busy and not paired
	_together.visible = paired
	_practice.visible = not paired
	_note.visible = paired
	_ready_button.visible = paired
	_practice.text = "待っている間に練習する" if busy else "1人で練習する"
	_code_box.visible = _code.text != ""
	if _start.visible:
		_copy.text = "コードをコピー"
	var watching := paired and Net.spectating()
	var mine := Net.side()
	_teams[0].text = _team_text(mine, "青チーム" if watching else "味方")
	_teams[1].text = _team_text(1 - mine, "赤チーム" if watching else "敵")
	var seated: Array = Net.members(Net.WATCH)
	_watchers.visible = not seated.is_empty()
	_watchers.text = "観戦  " + "、".join(seated.map(func(id: int) -> String: return Net.name_of(id) + ("(自分)" if id == Net.my_id() else "")))
	_show_seats()
	_gear[0].selected = Settings.primary
	var sidearm := Loadout.sidearm_for(Settings.primary, Settings.sidearm)
	_gear[1].selected = sidearm
	_gear[1].disabled = Loadout.PRIMARY[Settings.primary].shield  # 盾はホシノの拳銃と組
	var which: String = get_parent().map_name if get_parent() else "arena"
	var pool: Array = get_parent().shown_pool() if get_parent() else [which]
	_map.text = MapPicker.summary(pool)
	_map.disabled = paired and not Net.is_host
	_rule.disabled = _map.disabled
	_mode.disabled = _map.disabled
	_mode.selected = Modes.current
	_goal.visible = Modes.current == Modes.DEATHMATCH and paired
	_goal.text = "先に%dキル" % (Modes.kills if get_parent() and get_parent().game.running() else Modes.kills_for(Net.active_members(0).size(), Net.active_members(1).size()))
	_intro.text = Modes.describe(Modes.current)
	_character.disabled = _map.disabled
	_character.selected = Characters.LIST.keys().find(Characters.current)
	_handicap.disabled = _map.disabled
	_handicap.selected = Rules.handicap if _map.disabled else Settings.handicap
	_handicap_row.visible = paired
	_title.visible = not paired
	_line.visible = not paired
	_intro.visible = not paired and not _other.visible  # 一覧が全部入るように
	Look.show_rule(_rule, _health, Rules.tough if _rule.disabled else Settings.tough, Rules.health if _rule.disabled else Settings.health)
	_scales_row.visible = Rules.tough if _map.disabled else Settings.tough
	_scales.text = Rules.scale_words(Rules.scales if _map.disabled else Settings.scales)
	if _map.disabled:
		picker.hide()
	_map_note.text = (Maps.LIST[pool[0]][2] if pool.size() == 1 else "、".join(pool.map(func(k: String) -> String: return Maps.LIST[k][0])) if pool.size() <= 3 else "%sごとに変わります。同じマップは続きません" % ("試合" if Modes.respawning() else "ラウンド")) + ("\nキャラ、モード、マップ、ルールは部屋を作った人が選び、全員共通です" if _map.disabled else "")
	stage.show_loadout(Loadout.PRIMARY[Settings.primary], Loadout.SIDEARM[sidearm])
	var enemies: Array = Net.members(1 - mine) if paired else []
	_ready_button.disabled = waiting_next or watching and not away
	_ready_button.text = "次のラウンドから入ります" if waiting_next else "観戦に戻る" if away and watching else "試合に戻る" if away else "観戦します" if watching else "準備を取り消す" if ready else "準備OK"
	_team_button.visible = not watching
	_team_button.disabled = waiting_next or away or Net.members(1 - mine).size() >= Net.TEAM_SIZE
	_share.visible = _code.text != ""
	_note.text = "試合が進行中です。部屋にはつながったままです" if waiting_next or away else "両方のチームに1人以上必要です" if enemies.is_empty() or Net.members(mine).is_empty() else "出る人の準備がそろうと始まります。押さなくても観戦できます" if watching else "ほかの人の準備を待っています" if ready else "全員が準備OKを押すと始まります"
	_status.text = "" if paired else Net.status
	_status.visible = _status.text != ""
	var front: Array = Net.members(mine) if watching else [Net.my_id()]
	_names[0].text = "" if front.is_empty() else (Net.name_of(front[0]) if paired else "自分" if Net.my_name() == "" else Net.my_name()) + ("\n準備OK" if paired and Net.roster[front[0]].ready else "")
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

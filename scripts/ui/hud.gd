extends CanvasLayer
## 照準、動作の表示、Escで開く設定。

const Target := preload("res://scripts/map/target.gd")
const Player := preload("res://scripts/player/player.gd")
const STATE_NAMES := ["地上", "空中", "スライディング", "乗り越え"]
const Loadout := preload("res://scripts/weapons/loadout.gd")
const Rules := preload("res://scripts/match/rules.gd")
const Characters := preload("res://scripts/player/characters.gd")
const Maps := preload("res://scripts/map/maps.gd")
const Look := preload("res://scripts/ui/look.gd")
const Scoreboard := preload("res://scripts/ui/scoreboard.gd")
const MapPicker := preload("res://scripts/ui/map_picker.gd")
const ScalePanel := preload("res://scripts/ui/scale_panel.gd")
const Synth := preload("res://scripts/audio/synth.gd")
const Modes := preload("res://scripts/match/modes.gd")
const GOLD := Color(1.0, 0.78, 0.25)  # 頭に当たった印
const MARK_TIME := 0.22
const KILL_TIME := 0.9
const STREAK_TIME := 10.0  # この間に続けて倒すと、連続撃破に数える
const KillInfo := preload("res://scripts/match/kill_info.gd")
const ZONE_BAR := 210.0   # エリアの棒の長さ
const FEED_TIME := 5.0

@export var player: Player

var _bgm_switch: CheckButton
var _bgm_note := Label.new()
var _bgm_timer := Timer.new()
var _status := Label.new()
var _play := Control.new()   # 遊んでいる間だけ出すもの
var _cross := Control.new()
var _board := Control.new()  # 得点、エリア、体力、弾、撃破の知らせ
var _hit := Label.new()
var _mark := 0.0
var _mark_head := false
var _mark_wall := false
var _kill := 0.0           # 撃破の印の残り秒数
var _kill_text := ""
var _streak := 0
var _streak_left := 0.0
var _hit_time := 0.0
var _show_hitboxes := false
var _headline := Label.new()    # 大きい知らせ
var _subline := Label.new()     # その下の小さい説明
var _banner := PanelContainer.new()
var _watch := Label.new()       # 観戦中の相手
var _scores := Scoreboard.new()  # 成績表
var _pain := 0.0           # 撃たれた直後の赤み
var _pain_from := Vector3.ZERO
var _feed: Array[Dictionary] = []  # 撃破の知らせ。新しいものが後ろ
var _slayer := ""          # 自分を倒した人
var _menu := Control.new()
var _tabs := TabContainer.new()
var _levels: Array[Callable] = []  # 音量のつまみを、いまの設定に合わせ直す
var _tried := 0  # 最後に試し聴きした時刻(ミリ秒)
var _map_choice := OptionButton.new()  # 練習中: その場で移る
var _map_row: Control
var _pool_button: Button               # 対戦中: 次からのラウンドで使うマップ
var _pool_row: Control
var _picker := MapPicker.new()
var _scale_panel := ScalePanel.new()
var _scales: Button
var _scales_row: Control
var _map_note := Look.label("", 15, Look.SOFT)
var _rule_choice := OptionButton.new()
var _health := SpinBox.new()
var _character_choice := OptionButton.new()
var _handicap_choice := OptionButton.new()
var _back: Button
var _resume: Button
var _use_hint := Label.new()
var _keys := {}              # 操作 -> 割り当てボタン2つ
var _capture := []           # 入力を待っている [操作, 何番目]
var _gear: Array[OptionButton] = []


func _ready() -> void:
	_play.set_anchors_preset(Control.PRESET_FULL_RECT)
	_play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_play)
	_cross.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(_draw_cross)
	_play.add_child(_cross)
	_board.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.draw.connect(_draw_board)
	_play.add_child(_board)
	for item in [[_status, 15], [_hit, 18], [_headline, 40], [_subline, 20], [_use_hint, 22], [_watch, 22]]:
		var label: Label = item[0]
		label.add_theme_font_size_override("font_size", item[1])
		label.add_theme_constant_override("outline_size", 5)
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		if label not in [_headline, _subline]:
			_play.add_child(label)
	_status.position = Vector2(20, 240)  # ミニマップ(minimap.gd)の下
	_status.modulate.a = 0.85
	_hit.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 120)
	_hit.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_play.add_child(_banner)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 150)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var lines := VBoxContainer.new()
	_banner.add_child(lines)
	for label: Label in [_headline, _subline]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(label)
	_play.add_child(_scores)
	_watch.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 40)
	_watch.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_watch.add_theme_stylebox_override("normal", Look.flat(Look.SHADE, 8, 10))
	var band := Look.flat(Look.SHADE, 14, 14)
	band.content_margin_left = 36
	band.content_margin_right = 36
	_banner.add_theme_stylebox_override("panel", band)
	_use_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 250)
	_use_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_use_hint.add_theme_stylebox_override("normal", Look.flat(Look.SHADE, 8, 8))
	player.was_hurt.connect(func(_damage: float, from: Vector3) -> void:
		_pain = 1.0
		_pain_from = from)
	player.weapon.fired.connect(_on_fired)
	_build_menu()
	set_menu(false)
	_bgm_note.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 24)
	_bgm_note.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bgm_note.add_theme_stylebox_override("normal", Look.flat(Look.SHADE, 8, 10))
	_bgm_note.hide()
	add_child(_bgm_note)
	_bgm_timer.one_shot = true
	_bgm_timer.timeout.connect(_bgm_note.hide)
	add_child(_bgm_timer)


## メカの表示(mech_hud.gd)や、モードの表示(mode_hud.gd)を載せる。from は、表示の元になるもの
func add_view(view: Control, from: Node) -> void:
	_play.add_child(view)
	view.setup(self, from)


func _build_menu() -> void:
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.theme = Look.theme()
	add_child(_menu)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.06, 0.1, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var outer := VBoxContainer.new()
	outer.custom_minimum_size.x = 680
	outer.add_theme_constant_override("separation", 14)
	panel.add_child(outer)
	outer.add_child(Look.label("メニュー", 30, Look.BLUE))
	outer.add_child(_tabs)

	# ---- 装備とルール。待機画面では、同じものがすでに出ているので隠す
	var box := _tab(_tabs, "装備とルール")
	for item: Array in [["主武器", Loadout.PRIMARY_NAMES, "primary"], ["サブ", Loadout.SIDEARM_NAMES, "sidearm"]]:
		var list := OptionButton.new()
		for each: String in item[1]:
			list.add_item(each)
		list.item_selected.connect(func(index: int) -> void:
			Settings.set(item[2], index)
			get_parent().apply_loadout()
			get_parent().lobby.refresh())
		_gear.append(list)
		box.add_child(Look.choice(item[0], list, 110))
	box.add_child(Look.label("持ち替えはその場で反映されます", 15, Look.SOFT))
	box.add_child(HSeparator.new())
	for each: String in Maps.LIST:
		_map_choice.add_item(Maps.LIST[each][0])
	_map_choice.item_selected.connect(func(index: int) -> void: get_parent().choose_map(Maps.LIST.keys()[index]))
	_pool_button = Look.button("", func() -> void: _picker.open(get_parent().shown_pool()))
	_pool_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_picker.chosen.connect(func(pool: Array) -> void: get_parent().choose_pool(pool))
	for each in Rules.NAMES:
		_rule_choice.add_item(each)
	_rule_choice.item_selected.connect(func(index: int) -> void: get_parent().choose_rule(index == 1))
	for each: String in Characters.LIST:
		_character_choice.add_item(Characters.LIST[each].name)
	_character_choice.item_selected.connect(func(index: int) -> void: get_parent().choose_character(Characters.LIST.keys()[index]))
	box.add_child(Look.choice("キャラ(全員)", _character_choice, 110))
	_map_row = Look.choice("マップ", _map_choice, 110)
	box.add_child(_map_row)
	_pool_row = Look.choice("マップ", _pool_button, 110)
	box.add_child(_pool_row)
	box.add_child(Look.choice("ルール", Look.rule_row(_rule_choice, _health, func(v: int) -> void: get_parent().choose_health(v)), 110))
	_scales = Look.button("", func() -> void:
		var own: bool = get_parent().can_choose_map()
		_scale_panel.open(Settings.scales if own else Rules.scales, own))
	_scales.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_scales.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_scales_row = Look.choice("ダメージ倍率", _scales, 110)
	box.add_child(_scales_row)
	_scale_panel.chosen.connect(func(scales: Array) -> void: get_parent().choose_scales(scales))
	for each in Rules.HANDICAPS:
		_handicap_choice.add_item(each)
	_handicap_choice.item_selected.connect(func(index: int) -> void: get_parent().choose_handicap(index))
	box.add_child(Look.choice("人数差ハンデ", _handicap_choice, 110))
	box.add_child(_map_note)

	box = _tab(_tabs, "設定")
	_add_number(box, "マウス感度(CSと同じ値)", 0.05, 10.0, 0.01, Settings.sensitivity,
			func(v: float) -> void: Settings.sensitivity = v)
	_add_number(box, "視野角(水平)", 70, 110, 1, Settings.fov,
			func(v: float) -> void: Settings.fov = v)
	_add_switch(box, "ダッシュは1回押すと走り続ける(オフ: 長押し)", Settings.sprint_toggle,
			func(on: bool) -> void: Settings.sprint_toggle = on)
	_add_switch(box, "リーンは1回押すと傾いたまま(オフ: 長押し)", Settings.lean_toggle,
			func(on: bool) -> void: Settings.lean_toggle = on)
	_add_switch(box, "斜めの乗り越えは進行方向へ(オフ: まっすぐ)", Settings.vault_along_movement,
			func(on: bool) -> void: Settings.vault_along_movement = on)
	_add_switch(box, "速さや姿勢も画面に出す", Settings.details,
			func(on: bool) -> void: Settings.details = on)
	_build_sound(_tabs)
	_build_keys(_tabs)

	_resume = Look.button("ゲームに戻る", func() -> void: set_menu(false), true)
	outer.add_child(_resume)
	_back = Look.button("待機画面に戻る", func() -> void: get_parent().back_to_lobby())
	outer.add_child(Look.row([_back, Look.button("ゲームを終了", func() -> void: get_tree().quit())]))
	_menu.add_child(_picker)
	_menu.add_child(_scale_panel)


func _tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.custom_minimum_size.y = 400
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	var margin := MarginContainer.new()  # スクロールの棒と重ならないように
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_child(box)
	scroll.add_child(margin)
	return box


# ---- 音の設定 ----

func _build_sound(tabs: TabContainer) -> void:
	var box := _tab(tabs, "音")
	_add_level(box, "全体", func() -> float: return Settings.volume, func(v: float) -> void:
		Settings.volume = v
		Sfx.apply_volume()
		_try_level("gun"))
	_add_level(box, "背景音(BGM)", func() -> float: return Settings.music_volume, func(v: float) -> void:
		Settings.music_volume = v
		Sfx.apply_volume())
	for kind: String in Settings.LEVELS:
		_add_level(box, Settings.LEVELS[kind], func() -> float: return Settings.levels[kind], func(v: float) -> void:
			Settings.levels[kind] = v
			_try_level(kind))
	box.add_child(Look.button("種類ごとの音量を初期値に戻す", func() -> void:
		Settings.reset_levels()
		_show_levels()))
	box.add_child(HSeparator.new())
	_add_choice(box, "銃声(選ぶと鳴ります)", Synth.STYLES, Settings.gun_sound, func(index: int) -> void:
		Settings.gun_sound = index
		Sfx.change_gun_sound())
	_add_choice(box, "撃破音(選ぶと鳴ります)", Synth.KILLS + ["なし"], Settings.kill_sound, func(index: int) -> void:
		Settings.kill_sound = index
		Sfx.change_kill_sound())
	_bgm_switch = _add_switch(box, "背景音(BGM)", Settings.bgm, _set_bgm)
	_add_switch(box, "試合中と撃ち合いの間は、激しい曲に変える", Settings.battle_music,
			func(on: bool) -> void: Settings.battle_music = on)
	_add_choice(box, "ふだんの曲", Sfx.MUSIC, Settings.music, func(index: int) -> void:
		Settings.music = index
		Sfx.play_music())


## 名前、つまみ、数字の1行
func _add_level(box: Control, title: String, now: Callable, changed: Callable) -> void:
	var slider := HSlider.new()
	slider.max_value = 100
	slider.step = 5
	slider.scrollable = false  # ホイールは一覧を動かすのに使う
	slider.custom_minimum_size.y = 28
	var number := Look.label("", 18)
	number.custom_minimum_size.x = 44
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(v: float) -> void:
		number.text = str(int(v))
		changed.call(v))
	_levels.append(func() -> void:
		slider.set_value_no_signal(now.call())
		number.text = str(int(slider.value)))
	_levels[-1].call()
	var row := Look.choice(title, slider, 230)
	row.add_theme_constant_override("separation", 12)
	row.add_child(number)
	box.add_child(row)


func _show_levels() -> void:
	for show: Callable in _levels:
		show.call()


## つまみを動かしている間、鳴りすぎないように間を空けて試し聴きする
func _try_level(kind: String) -> void:
	var now := Time.get_ticks_msec()
	if now - _tried >= 160:
		_tried = now
		Sfx.sample_level(kind)


# ---- キー設定 ----

func _build_keys(tabs: TabContainer) -> void:
	var box := _tab(tabs, "キー")
	var note := Label.new()
	note.text = "変えたい欄を押してから、キーかマウスのボタンを押します\nサイドボタンとホイールも使えます。Esc で取り消し、Delete で空にします"
	box.add_child(note)
	for action: String in Settings.ACTIONS:
		var row := HBoxContainer.new()
		var title := Label.new()
		title.text = Settings.ACTIONS[action][0]
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		_keys[action] = []
		for i in Settings.SLOTS:
			var button := Button.new()
			button.custom_minimum_size.x = 170
			button.focus_mode = Control.FOCUS_NONE  # 決定キーを割り当てても、押し直しにならない
			button.pressed.connect(func() -> void:
				_capture = [action, i]
				_show_keys())
			row.add_child(button)
			_keys[action].append(button)
		box.add_child(row)
	var reset := Button.new()
	reset.text = "キーを初期設定に戻す"
	reset.pressed.connect(func() -> void:
		Settings.reset_binds()
		_show_keys())
	box.add_child(reset)
	_show_keys()


func _show_keys() -> void:
	for action: String in _keys:
		for i in Settings.SLOTS:
			_keys[action][i].text = "キーを押す…" if _capture == [action, i] else Settings.code_name(Settings.binds[action][i])


## 割り当て待ちの間の入力。使ったら true
func _take_key(event: InputEvent) -> bool:
	if _capture.is_empty() or not (event is InputEventKey or event is InputEventMouseButton):
		return false
	var code := Settings.code_of(event)
	if code == 0:
		return true
	if code != KEY_ESCAPE:
		Settings.bind(_capture[0], _capture[1], 0 if code == KEY_DELETE else code)
	_capture = []
	_show_keys()
	return true


func _add_switch(box: Control, title: String, value: bool, changed: Callable) -> CheckButton:
	var button := CheckButton.new()
	button.text = title
	button.button_pressed = value
	button.toggled.connect(changed)
	button.add_theme_font_size_override("font_size", 18)
	box.add_child(button)
	return button


func _set_bgm(on: bool) -> void:
	Settings.bgm = on
	Sfx.play_music()


## 文字の入力欄や、キーの割り当てで使われた分は来ない
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("music") and not event.is_echo():
		_bgm_switch.button_pressed = not _bgm_switch.button_pressed
		Settings.save()
		_bgm_note.text = "BGM オン" if Settings.bgm else "BGM オフ"
		_bgm_note.show()
		_bgm_timer.start(1.5)


func _add_number(box: Control, title: String, low: float, high: float, step: float,
		value: float, changed: Callable) -> void:
	var spin := SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.step = step
	spin.value = value
	spin.value_changed.connect(changed)
	box.add_child(Look.choice(title, spin, 260))


func _add_choice(box: Control, title: String, names: Array, value: int, changed: Callable) -> void:
	var choice := OptionButton.new()
	for each: String in names:
		choice.add_item(each)
	choice.selected = value
	choice.item_selected.connect(changed)
	box.add_child(Look.choice(title, choice, 260))


func _in_lobby() -> bool:
	return get_parent().lobby.visible and get_parent().lobby.is_inside_tree()


func set_menu(open: bool) -> void:
	_menu.visible = open
	_picker.hide()
	_scale_panel.hide()
	_tabs.set_tab_hidden(0, _in_lobby())
	if open:
		_tabs.current_tab = 1 if _in_lobby() else 0
	_resume.text = "閉じる" if _in_lobby() else "ゲームに戻る"
	_capture = []
	_show_keys()
	if not open:
		Settings.save()
	if DisplayServer.get_name() != "headless":
		Settings.hold_mouse(not open and not _in_lobby())


func _input(event: InputEvent) -> void:
	if _take_key(event):
		get_viewport().set_input_as_handled()
		return
	var open := [_picker, _scale_panel, get_parent().lobby.picker, get_parent().lobby.scale_panel].filter(func(each: Control) -> bool: return each.visible)
	if event.is_action_pressed("menu") and not open.is_empty():
		for each: Control in open:
			each.hide()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("menu"):
		set_menu(not _menu.visible)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("hitboxes"):
		_show_hitboxes = not _show_hitboxes


func _on_fired(shot: Dictionary) -> void:
	if shot.has("target"):
		show_hit(shot)


## 当たったときの印と説明。グレネードもここへ来る
func show_hit(shot: Dictionary) -> void:
	_mark = MARK_TIME
	_hit_time = 2.5
	_mark_head = shot.part in ["head", "mech_head"]
	_mark_wall = shot.walls > 0
	var downs: int = shot.hits.filter(func(each: Dictionary) -> bool: return each.killed).size() if shot.has("hits") else int(shot.killed)
	if downs > 0:
		_show_down(shot, downs)
	if shot.part == "shield" and shot.get("stagger", 0.0) > 0.0:
		_hit.text = "盾に防がれたが、のけぞらせた"
		return
	if shot.part == "shield":
		_mark = 0.0
		_hit.text = "盾に防がれた  脚か、横と後ろを狙う"
		return
	if shot.part == "shield_break":
		_hit.text = "盾をのけぞらせた  いまなら体に当たる"
		return
	var instant: bool = shot.part == "head" and shot.damage >= Rules.max_health()
	var text := "%s  %s  %.1fm" % [Target.part_name(shot.part),
			"即死" if instant else "%.1f ダメージ" % shot.damage, shot.distance]
	if shot.walls > 0:
		text += "  壁抜き(威力%.0f%%)" % (shot.wall * 100.0)
	_hit.text = text + ("  撃破" if shot.killed else "  残り %.0f" % shot.get("left", shot.target.health))


## 倒した: 大きい印と、音。続けて倒すと数が出て、音も高くなる
func _show_down(shot: Dictionary, count: int) -> void:
	_streak = count if _streak_left <= 0.0 else _streak + count
	_streak_left = STREAK_TIME
	_kill = KILL_TIME
	var info := KillInfo.of(shot)
	_kill_text = KillInfo.words(info, shot.part)
	if not _mark_head:
		_kill_text = (_kill_text + " " + {"grenade": "グレネード", "melee": "ロールケーキ", "shell": "メカの榴弾", "drone": "シロコのドローン"}.get(shot.part, "撃破")).strip_edges()
	if not get_parent().online():  # 練習でも、ログの見え方を試せる
		for i in count:
			_add_feed(["自分", Look.BLUE.lightened(0.35)], ["練習の的", Look.RED.lightened(0.3)], shot.part, info, 1)
	if _streak > 1:
		_kill_text += "  ×%d" % _streak
	Sfx.kill(_mark_head, _streak)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not _in_lobby():
		set_menu(true)


func _process(delta: float) -> void:
	_play.visible = not _in_lobby()
	var main := get_parent()
	var game: Node = main.game
	_update_menu(main, game)
	_update_status()
	var watching: bool = game.running() and player.dead and is_instance_valid(player.watching)
	_watch.visible = watching
	if watching:
		var seen: Node = player.watching
		_watch.text = "観戦中  %s   %s   %s     %s で切り替え" % [Net.name_of(seen.id),
				"シールド %d" % ceili(seen.mech.shield) if seen.mech else "体力 %d" % ceili(seen.health),
				"メカ" if seen.mech else KillInfo.weapon_name(seen.gun_kind, ""), Settings.key_name("fire")]
	var words: String = _slayer if game.phase == game.Phase.LIVE and player.dead and not watching and not Net.spectating() else game.headline()
	_banner.visible = words != ""
	_headline.text = words.get_slice("\n", 0)
	_subline.text = words.substr(_headline.text.length() + 1)
	_subline.visible = _subline.text != ""
	_banner.reset_size()
	_scores.show_for(game, not _menu.visible, _banner.get_rect().end.y if _banner.visible else 0.0)
	_pain = maxf(0.0, _pain - delta / 0.7)
	var use: int = main.map.find_use(player.eye_position(), player.aim_basis() * Vector3.FORWARD) if main.map and not player.dead else -1
	_use_hint.text = "%s   %s" % [Settings.key_name("use"), main.map.use_name(use)] if use >= 0 else ""
	_use_hint.visible = use >= 0
	_mark = maxf(0.0, _mark - delta)
	_kill = maxf(0.0, _kill - delta)
	_streak_left = maxf(0.0, _streak_left - delta)
	_hit_time = maxf(0.0, _hit_time - delta)
	_hit.visible = _hit_time > 0.0
	for each in _feed:
		each.left -= delta
	_feed = _feed.filter(func(each: Dictionary) -> bool: return each.left > 0.0)
	_cross.queue_redraw()
	_board.queue_redraw()


func _update_menu(main: Node, game: Node) -> void:
	_back.visible = _play.visible
	var host_match: bool = main.online() and Net.is_host
	_back.text = "全員で待機画面に戻る" if host_match else "待機画面に戻る(部屋には残る)" if main.online() else "待機画面に戻る"
	var free: bool = main.can_choose_map()
	_rule_choice.disabled = not free
	_handicap_choice.disabled = not free
	_character_choice.disabled = not free
	_character_choice.selected = Characters.LIST.keys().find(Settings.character if free else Characters.current)
	_handicap_choice.selected = Settings.handicap if free else Rules.handicap
	Look.show_rule(_rule_choice, _health, Settings.tough if free else Rules.tough, Settings.health if free else Rules.health)
	_scales_row.visible = Settings.tough if free else Rules.tough
	_scales.text = Rules.scale_words(Settings.scales if free else Rules.scales)
	_map_row.visible = not main.online()
	_pool_row.visible = main.online()
	_pool_button.disabled = not free
	if not free:
		_picker.hide()
	_pool_button.text = MapPicker.summary(main.shown_pool())
	_map_choice.selected = Maps.LIST.keys().find(main.map_name)
	_map_note.text = "部屋を作った人が選びます" if not free else ("次の試合から変わります" if Modes.respawning() else "次のラウンドから変わります") if game.running() else ""
	_gear[0].selected = Settings.primary
	_gear[1].selected = Loadout.sidearm_for(Settings.primary, Settings.sidearm)
	_gear[1].disabled = Loadout.PRIMARY[Settings.primary].shield


func _update_status() -> void:
	_status.text = "%d fps" % Engine.get_frames_per_second()
	if Net.paired():
		_status.text += "   ping %.0f ms" % Net.ping_ms
		if Net.route != "":
			_status.text += "(%s)" % Net.route
		if Net.loss >= 0.03:
			_status.text += "   通信が不安定です(欠落 %.0f%%)" % (Net.loss * 100.0)
	else:
		_status.text += "   練習中   %s でやり直し   Esc でメニュー" % Settings.key_name("respawn")
		if Net.status != "":
			_status.text += "\n" + Net.status
	if Settings.details:
		var pose: String = STATE_NAMES[player.state]
		if player.state == Player.State.GROUND:
			pose = "ダッシュ" if player.sprinting else ("しゃがみ" if player.crouched else "立ち")
		_status.text += "\n%.1f m/s   %s   %s" % [player.horizontal_speed(), pose, "射撃可" if player.can_fire() else "射撃不可"]


## 誰が誰を、何でどう倒したか
func show_kill(who: int, victim: int, part: String, info: int) -> void:
	_add_feed([Net.name_of(who), _tint_of(who)] if who != victim else [], [Net.name_of(victim), _tint_of(victim)], part, info,
			1 if who == Net.my_id() and who != victim else -1 if victim == Net.my_id() else 0)
	if victim == Net.my_id():
		var how := "   ".join([KillInfo.weapon_name(info, part), KillInfo.words(info, part)]).strip_edges()
		_slayer = ("自分の榴弾で倒れた" if part == "shell" else "自分のグレネードで倒れた") if who == victim else "%s に倒された\n%s" % [Net.name_of(who), how]


func _tint_of(id: int) -> Color:
	return Look.BLUE.lightened(0.35) if Net.team_of(id) == Net.side() else Look.RED.lightened(0.3)


## killer と victim は [名前, 色]。自爆なら killer は空。mine: 1=自分が倒した -1=自分が倒れた
func _add_feed(killer: Array, victim: Array, part: String, info: int, mine: int) -> void:
	_feed.append({"killer": killer, "victim": victim, "icon": KillInfo.icon(info, part), "gun": KillInfo.weapon_name(info, part),
			"marks": KillInfo.marks(info, part), "mine": mine, "left": FEED_TIME})
	if _feed.size() > 5:
		_feed.pop_front()


# ---- 得点、エリア、体力、弾 ----

func _text(at: Vector2, text: String, size: int, color := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	var font := _board.get_theme_default_font()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	at.x -= width * {HORIZONTAL_ALIGNMENT_LEFT: 0.0, HORIZONTAL_ALIGNMENT_CENTER: 0.5, HORIZONTAL_ALIGNMENT_RIGHT: 1.0}[align]
	_board.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.75))
	_board.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	return width


func _box(rect: Rect2, color: Color, round_by := 8) -> void:
	_board.draw_style_box(Look.flat(color, round_by, 0), rect)


func _draw_board() -> void:
	var main := get_parent()
	var game: Node = main.game
	var middle := _board.size.x / 2
	if game.running():
		_draw_score(main, game, middle)
		if not player.dead:
			_draw_health()
	var zone: Node3D = main.map.zone if main.map else null
	if zone and not Modes.respawning() and (not main.online() or game.phase == game.Phase.LIVE):
		_draw_zone(zone, middle)
	if not player.dead and player.mech == null:
		_draw_ammo()
	_draw_feed()


func _draw_score(main: Node, game: Node, middle: float) -> void:
	_box(Rect2(middle - 62, 12, 124, 50), Look.SHADE)
	var left := ceili(game.time_left)
	_text(Vector2(middle, 47), "%d:%02d" % [left / 60, left % 60], 28,
			Look.YELLOW if left <= 10 and game.phase == game.Phase.LIVE else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	for side: int in [-1, 1]:
		var team: int = game.me() if side < 0 else 1 - game.me()
		var tint := Look.BLUE if side < 0 else Look.RED
		_box(Rect2(middle + (66 if side > 0 else -130), 12, 64, 50), Color(tint, 0.9))
		_text(Vector2(middle + 98 * side, 50), str(game.score[team]), 34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		var title: String = ["自分", "相手"][int(side > 0)] if main.duel() else ["味方", "敵"][int(side > 0)]
		if Net.spectating():
			title = game.side_name(team)
		_text(Vector2(middle + 142 * side, 34), title, 17, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT if side > 0 else HORIZONTAL_ALIGNMENT_RIGHT)
		# 1人1つの丸。倒れた人は輪だけになる
		var count: int = Net.active_members(team).size()
		for i in count:
			var at := Vector2(middle + (148 + 18 * i) * side, 51)
			_board.draw_circle(at, 6.5, Color(0, 0, 0, 0.6))
			if i < main.living(team):
				_board.draw_circle(at, 5.0, tint.lightened(0.2))
			else:
				_board.draw_arc(at, 4.5, 0, TAU, 20, Color(1, 1, 1, 0.45), 1.5, true)


func _draw_zone(zone: Node3D, middle: float) -> void:
	var stopped: bool = zone.contested()
	_text(Vector2(middle, 88), zone.describe(), 18, Look.YELLOW if stopped else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	if not zone.open():
		return
	for side: int in [-1, 1]:  # 真ん中から外へ伸びる。左が自分たち、右が敵
		var team: int = zone.mine if side < 0 else 1 - zone.mine
		var full: float = zone.hold_time(team)
		var part := clampf(zone.progress[team] / full, 0.0, 1.0)
		var tint := Look.BLUE if side < 0 else Look.RED
		var from := middle + 3 if side > 0 else middle - 3 - ZONE_BAR
		_box(Rect2(from, 98, ZONE_BAR, 10), Look.SHADE, 5)
		if part > 0.0:
			var wide := maxf(10.0, ZONE_BAR * part)
			_box(Rect2(middle + 3 if side > 0 else middle - 3 - wide, 98, wide, 10), tint, 5)
			_text(Vector2(middle + (ZONE_BAR + 12) * side, 109), "%.1f / %s秒" % [zone.progress[team], String.num(full, 1).trim_suffix(".0")], 15, Color.WHITE,
					HORIZONTAL_ALIGNMENT_LEFT if side > 0 else HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_health() -> void:
	var y := _board.size.y - 34
	var part := clampf(player.health / Rules.max_health(Net.side()), 0.0, 1.0)
	var low := part <= 0.35
	var wide := _text(Vector2(30, y - 12), str(ceili(player.health)), 42, Color(1, 0.4, 0.35) if low else Color.WHITE)
	_text(Vector2(38 + wide, y - 12), "体力", 17, Color(1, 1, 1, 0.8))
	_box(Rect2(30, y, 260, 12), Look.SHADE, 6)
	if part > 0.0:
		_box(Rect2(30, y, maxf(12.0, 260 * part), 12), Color(1, 0.35, 0.3) if low else Color(0.95, 0.98, 1.0), 6)


func _draw_ammo() -> void:
	var data: Resource = player.weapon.data
	var at := Vector2(_board.size.x - 30, _board.size.y - 30)
	_text(at - Vector2(0, 52), data.display_name, 19, Color(1, 1, 1, 0.9), HORIZONTAL_ALIGNMENT_RIGHT)
	if player.weapon.has_choice():  # いまの弾の種類と、替えるキー
		var tint := Color(1.0, 0.62, 0.22) if data.burns else Color(1, 1, 1, 0.9)
		_text(at - Vector2(0, 80), "弾を入れ替え中" if player.weapon.changing() else "%s  %s" % [Settings.key_name("ammo"), data.ammo_name], 19,
				Look.YELLOW if player.weapon.changing() else tint, HORIZONTAL_ALIGNMENT_RIGHT)
	if not data.shield:
		if player.weapon.reloading():
			_text(at, "リロード中", 30, Look.YELLOW, HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			var few: bool = player.weapon.ammo <= data.magazine * 0.25
			var wide := _text(at, "/ %d" % data.magazine, 20, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_RIGHT)
			_text(at - Vector2(wide + 8, 0), str(player.weapon.ammo), 42, Look.YELLOW if few else Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	var has: bool = player.grenades > 0
	_text(at - Vector2(190, 0), "%s  グレネード %d" % [Settings.key_name("grenade"), player.grenades], 17,
			Color(1, 1, 1, 0.9 if has else 0.4), HORIZONTAL_ALIGNMENT_RIGHT)
	_text(at - Vector2(190, 28), "%s  ロールケーキ" % Settings.key_name("melee"), 17, Color(1, 1, 1, 0.9), HORIZONTAL_ALIGNMENT_RIGHT)


## キルログ。左から: 倒した人、武器の絵と名前、倒し方の印、倒れた人。自分が関わったものは縁取る
func _draw_feed() -> void:
	const GAP := 10.0
	const HIGH := 34.0
	var font := _board.get_theme_default_font()
	var wide := func(text: String, size: int) -> float: return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var y := 16.0
	for each in _feed:
		var alpha := clampf(each.left / 0.5, 0.0, 1.0)
		var picture: Vector2 = each.icon.get_size() * 0.5
		var width: float = GAP * 4 + picture.x + 6 + wide.call(each.gun, 13) + wide.call(each.victim[0], 17) + each.marks.size() * 33.0
		if not each.killer.is_empty():
			width += wide.call(each.killer[0], 17) + GAP
		var rect := Rect2(_board.size.x - 24 - width, y, width, HIGH)
		var back := Look.flat(Color(Look.SHADE, (0.88 if each.mine != 0 else 0.55) * alpha), 6, 0)
		if each.mine != 0:
			back.set_border_width_all(2)
			back.border_color = Color(Look.BLUE.lightened(0.2) if each.mine > 0 else Look.RED, alpha)
		_board.draw_style_box(back, rect)
		var x := rect.position.x + GAP
		if not each.killer.is_empty():
			x += _text(Vector2(x, y + 23), each.killer[0], 17, Color(each.killer[1], alpha)) + GAP
		_board.draw_texture_rect(each.icon, Rect2(Vector2(x, y + (HIGH - picture.y) / 2), picture), false, Color(1, 1, 1, alpha))
		x += picture.x + 6
		x += _text(Vector2(x, y + 22), each.gun, 13, Color(0.8, 0.85, 0.9, alpha)) + GAP
		for mark: String in each.marks:
			_draw_badge(mark, Vector2(x + 13, y + HIGH / 2), alpha)
			x += 33.0
		_text(Vector2(x, y + 23), each.victim[0], 17, Color(each.victim[1], alpha))
		y += HIGH + 5


## 倒し方の印。直径およそ22
func _draw_badge(mark: String, c: Vector2, alpha: float) -> void:
	var white := Color(1, 1, 1, alpha)
	var dark := Color(0.05, 0.08, 0.12, alpha)
	match mark:
		"head":  # 頭と肩。左から来た弾が頭に当たる
			var gold := Color(GOLD, alpha)
			_board.draw_circle(c + Vector2(5, -3), 7.0, gold, true, -1.0, true)
			_board.draw_colored_polygon(PackedVector2Array([c + Vector2(-5, 11), c + Vector2(-2, 5.5), c + Vector2(12, 5.5), c + Vector2(15, 11)]), gold)
			_board.draw_line(c + Vector2(-14, -3), c + Vector2(-5, -3), white, 2.4, true)
			_board.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -7.5), c + Vector2(1.5, -3), c + Vector2(-6, 1.5)]), dark)
			_board.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -6.5), c + Vector2(0, -3), c + Vector2(-6, 0.5)]), white)
		"wall":  # 板を矢印が抜ける
			var wood := Color(0.85, 0.58, 0.32, alpha)
			for i in 3:
				_board.draw_rect(Rect2(c + Vector2(-5, -11 + i * 7.6), Vector2(10, 6.6)), wood)
			_board.draw_line(c + Vector2(-13, 0), c + Vector2(13, 0), dark, 5.0)
			_board.draw_line(c + Vector2(-13, 0), c + Vector2(8, 0), white, 2.2, true)
			_board.draw_colored_polygon(PackedVector2Array([c + Vector2(7, -4.5), c + Vector2(14, 0), c + Vector2(7, 4.5)]), white)
		"fire":  # 炎。外がだいだい、中が黄色
			for layer: Array in [[1.0, Color(1.0, 0.45, 0.1, alpha)], [0.52, Color(1.0, 0.85, 0.35, alpha)]]:
				var foot := c + Vector2(0, 11)
				var flame: Array = [Vector2(0, 0), Vector2(-7, -3), Vector2(-9, -9), Vector2(-6, -14), Vector2(-4, -11), Vector2(0, -23), Vector2(5, -14), Vector2(7, -16), Vector2(9, -9), Vector2(7, -3)]
				_board.draw_colored_polygon(PackedVector2Array(flame.map(func(v: Vector2) -> Vector2: return foot + v * (layer[0] as float))), layer[1])
		"noscope":  # スコープの円と十字に、斜めの線
			_board.draw_arc(c, 9.0, 0, TAU, 32, white, 2.0, true)
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				_board.draw_line(c + d * 2.5, c + d * 9, white, 1.5)
			_board.draw_line(c + Vector2(-9.5, 9.5), c + Vector2(9.5, -9.5), dark, 6.0)
			_board.draw_line(c + Vector2(-9.5, 9.5), c + Vector2(9.5, -9.5), Color(1, 0.36, 0.3, alpha), 3.0, true)


func _draw_cross() -> void:
	var c := _cross.size * 0.5
	# 角度1あたりの画素数。照準の開きは実際の拡散と一致する
	var camera := get_viewport().get_camera_3d()
	var scale := c.y / tan(deg_to_rad(camera.fov) * 0.5)
	if _show_hitboxes and not get_parent().online():  # 対戦中は使えない
		_draw_hitboxes(c, camera)
	if player.weapon.data.scope and player.ads > 0.9 and not player.third_person and not player.dead:
		_draw_scope(c)
	if _pain > 0.0:
		_draw_pain(c)
	if get_parent().fires.burning(player):
		_draw_fire()
	_draw_marks(c)  # 相打ちでも見えるように、倒れていても出す
	if player.dead or player.mech:
		return
	if player.ads_refused:
		var font := _board.get_theme_default_font()
		var words := "止まるか、しゃがむと狙えます"
		var at := c + Vector2(-font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x / 2, 64)
		_cross.draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color(0, 0, 0, 0.8))
		_cross.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Look.YELLOW)
	if (player.ads > 0.6 and player.weapon.data.ads_spread == 0.0 or player.weapon.data.shield) and not player.third_person:
		return  # 銃のサイトで狙う。盾は撃てない
	var gap := maxf(4.0, tan(deg_to_rad(player.weapon.spread(player) + player.weapon.data.pellet_spread)) * scale)
	var color := Color(0.2, 1, 0.4) if player.can_fire() else Color(1, 0.35, 0.3, 0.6)
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_cross.draw_line(c + d * gap, c + d * (gap + 8), Color(0, 0, 0, 0.7), 4)
		_cross.draw_line(c + d * gap, c + d * (gap + 8), color, 2)


## 当たった印は白、頭は金。倒すと赤く大きくはじけて、輪が広がる
func _draw_marks(c: Vector2) -> void:
	if _kill > 0.0:
		var t := 1.0 - _kill / KILL_TIME
		var pop := 1.0 + 0.9 * exp(-t * 22.0)  # 出た瞬間だけ大きい
		var alpha := clampf(_kill / 0.3, 0.0, 1.0)
		var tint := Color(GOLD if _mark_head else Color(1, 0.2, 0.15), alpha)
		_draw_x(c, 10.0 * pop, 24.0 * pop, 4.5, Color(1, 0.2, 0.15, alpha))
		var spread := 1.0 - pow(1.0 - minf(1.0, t * 2.6), 3.0)
		if spread < 1.0:
			_cross.draw_arc(c, 20.0 + 46.0 * spread, 0, TAU, 48, Color(tint, 1.0 - spread), 5.0 * (1.0 - spread) + 1.0, true)
			for i in 8:
				var d := Vector2.from_angle(TAU * (i + 0.5) / 8.0)
				_cross.draw_line(c + d * (30 + 40 * spread), c + d * (38 + 56 * spread), Color(tint, 1.0 - spread), 3.0, true)
		var font := _board.get_theme_default_font()
		var size := int(26 * (1.0 + 0.35 * exp(-t * 20.0)))
		var at := c + Vector2(-font.get_string_size(_kill_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2, 92)
		_cross.draw_string_outline(font, at, _kill_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 7, Color(0, 0, 0, 0.8 * alpha))
		_cross.draw_string(font, at, _kill_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tint if _mark_head else Color(1, 1, 1, alpha))
	elif _mark > 0.0:
		var t := 1.0 - _mark / MARK_TIME
		var push := 1.0 + 0.45 * exp(-t * 9.0)
		var tint := Color(GOLD if _mark_head else Color.WHITE, clampf(_mark / 0.08, 0.0, 1.0))
		_draw_x(c, 7.0 * push, (17.0 if _mark_head else 14.0) * push, 3.0 if _mark_head else 2.5, tint)
		if _mark_wall:  # 壁越しに当たったことが分かるように、両脇に縦の線を添える
			for side: int in [-1, 1]:
				_cross.draw_line(c + Vector2(24 * side, -10), c + Vector2(24 * side, 10), Color(0, 0, 0, tint.a * 0.7), 5.0)
				_cross.draw_line(c + Vector2(24 * side, -9), c + Vector2(24 * side, 9), tint, 2.5)


func _draw_x(c: Vector2, from: float, to: float, width: float, tint: Color) -> void:
	for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		_cross.draw_line(c + d * (from - 1), c + d * (to + 1), Color(0, 0, 0, tint.a * 0.7), width + 2.5)
		_cross.draw_line(c + d * from, c + d * to, tint, width, true)


## 狙撃銃のスコープ: 丸い視界の外を黒くし、細い十字と中心の点を出す
func _draw_scope(c: Vector2) -> void:
	var r := c.y * 0.94
	var wide := c.length() * 1.2
	_cross.draw_arc(c, r + wide / 2, 0, TAU, 128, Color.BLACK, wide)
	_cross.draw_arc(c, r, 0, TAU, 128, Color(0.35, 0.12, 0.2), 3.0, true)
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_cross.draw_line(c + d * 9, c + d * r, Color(0, 0, 0, 0.85), 1.5)
		_cross.draw_line(c + d * r * 0.45, c + d * r, Color(0, 0, 0, 0.9), 4.0)
	if player.weapon.data.still_ads:  # 対戦車ライフル: 目盛りと、上の三角
		for i in range(1, 6):
			for d: Vector2 in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				var side := Vector2(d.y, d.x) * (9.0 if i % 2 == 0 else 5.0)
				_cross.draw_line(c + d * r * 0.08 * i - side, c + d * r * 0.08 * i + side, Color(0, 0, 0, 0.85), 2.0)
		_cross.draw_arc(c, r * 0.16, 0, TAU, 64, Color(1.0, 0.55, 0.1, 0.8), 1.5, true)
	_cross.draw_circle(c, 2.0, Color(1, 0.2, 0.3))


## 撃たれたとき: 画面の縁を赤くし、撃ってきた方向に弧を出す
func _draw_pain(c: Vector2) -> void:
	for i in 6:
		var edge := 10.0 + i * 14.0
		_cross.draw_rect(Rect2(Vector2.ONE * edge * 0.5, _cross.size - Vector2.ONE * edge),
				Color(0.9, 0.05, 0.05, _pain * 0.35 * (1.0 - i / 6.0)), false, 14.0)
	var to := _pain_from - player.global_position
	var angle := atan2(to.x, -to.z) + player.yaw - PI / 2  # 画面の上が正面
	_cross.draw_arc(c, 90.0, angle - 0.35, angle + 0.35, 16, Color(1, 0.15, 0.1, _pain), 6.0, true)


## 自分が燃えている間: 画面の縁に、揺れるだいだい色。下ほど濃い
func _draw_fire() -> void:
	var size := _cross.size
	var flicker := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.017)
	var hot := Color(1.0, 0.5, 0.08, 0.34 * flicker)
	var clear := Color(1.0, 0.5, 0.08, 0.0)
	var inner := Rect2(Vector2(90, 50), size - Vector2(180, 190))
	var out := [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	var within := [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]
	for i in 4:
		var j := (i + 1) % 4
		_cross.draw_polygon([out[i], out[j], within[j], within[i]], [hot, hot, clear, clear])


## 確認用: 画面中央付近に実際の命中計算を並べ、当たる所に点を打つ
func _draw_hitboxes(c: Vector2, camera: Camera3D) -> void:
	var targets := get_tree().get_nodes_in_group("targets")
	for x in range(-168, 169, 7):
		for y in range(-168, 169, 7):
			var at := c + Vector2(x, y)
			var from := camera.project_ray_origin(at)
			var dir := camera.project_ray_normal(at)
			var best := {}
			for target in targets:
				var hit: Dictionary = target.raycast(from, dir)
				if not hit.is_empty() and (best.is_empty() or hit.distance < best.distance):
					best = hit
			if not best.is_empty():
				var tint: Color = {"head": Color.RED, "chest": Color.YELLOW, "belly": Color.CYAN}.get(best.part, Color.WHITE)
				_cross.draw_rect(Rect2(at - Vector2.ONE, Vector2(3, 3)), tint)

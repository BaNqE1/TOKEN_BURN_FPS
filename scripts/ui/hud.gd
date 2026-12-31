extends CanvasLayer
## 照準、動作の表示、Escで開く設定。

const Target := preload("res://scripts/map/target.gd")
const Player := preload("res://scripts/player/player.gd")
const STATE_NAMES := ["地上", "空中", "スライディング", "乗り越え"]
const Loadout := preload("res://scripts/weapons/loadout.gd")
const Rules := preload("res://scripts/match/rules.gd")
const Maps := preload("res://scripts/map/maps.gd")

@export var player: Player

var _status := Label.new()
var _play := Control.new()   # 遊んでいる間だけ出すもの
var _cross := Control.new()
var _ammo := Label.new()
var _hit := Label.new()
var _mark := 0.0
var _killed := false
var _hit_time := 0.0
var _show_hitboxes := false
var _zone := Label.new()
var _score := Label.new()
var _headline := Label.new()
var _health := Label.new()
var _pain := 0.0           # 撃たれた直後の赤み
var _pain_from := Vector3.ZERO
var _map_choice := OptionButton.new()
var _map_note := Label.new()
var _rule_choice := OptionButton.new()
var _back: Button
var _menu := PanelContainer.new()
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
	for item in [[_status, 20], [_ammo, 36], [_hit, 20], [_zone, 24], [_score, 28],
			[_headline, 44], [_health, 36], [_use_hint, 22]]:
		var label: Label = item[0]
		label.add_theme_font_size_override("font_size", item[1])
		label.add_theme_constant_override("outline_size", 6)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		_play.add_child(label)
	_status.position = Vector2(20, 16)
	_ammo.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 30)
	_ammo.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_ammo.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hit.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 120)
	_hit.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_zone.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 56)
	_zone.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_score.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 12)
	_score.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_headline.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 120)
	_headline.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_use_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 250)
	_use_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_health.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 30)
	_health.grow_vertical = Control.GROW_DIRECTION_BEGIN
	player.was_hurt.connect(func(_damage: float, from: Vector3) -> void:
		_pain = 1.0
		_pain_from = from)
	player.weapon.fired.connect(_on_fired)
	_build_menu()
	set_menu(false)


func _build_menu() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.add_child(_menu)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	_menu.add_child(margin)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.1, 0.12, 0.16, 0.96)
	back.set_corner_radius_all(12)
	_menu.add_theme_stylebox_override("panel", back)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 560
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	var outer := box
	var tabs := TabContainer.new()
	outer.add_child(tabs)
	box = _tab(tabs, "設定")
	_add_number(box, "マウス感度(CSと同じ値)", 0.05, 10.0, 0.01, Settings.sensitivity,
			func(v: float) -> void: Settings.sensitivity = v)
	_add_number(box, "音量", 0, 100, 5, Settings.volume,
			func(v: float) -> void:
				Settings.volume = v
				Sfx.apply_volume())
	var guns := HBoxContainer.new()
	var guns_title := Label.new()
	guns_title.text = "銃声(選ぶと鳴ります)"
	guns_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guns.add_child(guns_title)
	var choice := OptionButton.new()
	for title in ["乾いた", "重い", "室内で響く"]:
		choice.add_item(title)
	choice.selected = Settings.gun_sound
	choice.item_selected.connect(func(index: int) -> void:
		Settings.gun_sound = index
		Sfx.change_gun_sound())
	guns.add_child(choice)
	box.add_child(guns)
	_add_number(box, "視野角(水平)", 70, 110, 1, Settings.fov,
			func(v: float) -> void: Settings.fov = v)
	_add_switch(box, "リーンをトグル式にする(オフ: 長押し)", Settings.lean_toggle,
			func(on: bool) -> void: Settings.lean_toggle = on)
	_add_switch(box, "斜めの乗り越えは進行方向へ(オフ: まっすぐ)", Settings.vault_along_movement,
			func(on: bool) -> void: Settings.vault_along_movement = on)
	_build_keys(tabs)
	box = outer
	for item: Array in [["主武器", Loadout.PRIMARY_NAMES, "primary"], ["サブ", Loadout.SIDEARM_NAMES, "sidearm"]]:
		var row := HBoxContainer.new()
		var title := Label.new()
		title.text = item[0]
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		var list := OptionButton.new()
		for each: String in item[1]:
			list.add_item(each)
		list.item_selected.connect(func(index: int) -> void:
			Settings.set(item[2], index)
			get_parent().apply_loadout()
			get_parent().lobby.refresh())
		_gear.append(list)
		row.add_child(list)
		box.add_child(row)
	for each: String in Maps.LIST:
		_map_choice.add_item("マップ: " + Maps.LIST[each][0])
	_map_choice.add_item("マップ: " + Maps.SHUFFLE)
	_map_choice.item_selected.connect(func(index: int) -> void:
		if index == Maps.LIST.size():
			get_parent().choose_shuffle()
		else:
			get_parent().choose_map(Maps.LIST.keys()[index]))
	for each in Rules.NAMES:
		_rule_choice.add_item("ルール: " + each)
	_rule_choice.item_selected.connect(func(index: int) -> void: get_parent().choose_rule(index == 1))
	_map_note.text = "マップとルールは、次のラウンドから変わります"
	_map_note.add_theme_font_size_override("font_size", 15)
	box.add_child(_map_note)
	box.add_child(_map_choice)
	box.add_child(_rule_choice)
	for item in [["閉じる", func() -> void: set_menu(false)], ["待機画面に戻る", func() -> void: get_parent().back_to_lobby()], ["終了", func() -> void: get_tree().quit()]]:
		var button := Button.new()
		button.text = item[0]
		button.pressed.connect(item[1])
		box.add_child(button)
		if item[0] == "待機画面に戻る":
			_back = button


func _tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.custom_minimum_size.y = 400
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	scroll.add_child(box)
	return box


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


func _add_switch(box: Control, title: String, value: bool, changed: Callable) -> void:
	var button := CheckButton.new()
	button.text = title
	button.button_pressed = value
	button.toggled.connect(changed)
	box.add_child(button)


func _add_number(box: Control, title: String, low: float, high: float, step: float,
		value: float, changed: Callable) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var spin := SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.step = step
	spin.value = value
	spin.value_changed.connect(changed)
	row.add_child(spin)
	box.add_child(row)


func _in_lobby() -> bool:
	return get_parent().lobby.visible and get_parent().lobby.is_inside_tree()


func set_menu(open: bool) -> void:
	_menu.visible = open
	_capture = []
	_show_keys()
	if not open:
		Settings.save()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open or _in_lobby() else Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if _take_key(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("menu"):
		set_menu(not _menu.visible)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("hitboxes"):
		_show_hitboxes = not _show_hitboxes


func _on_fired(shot: Dictionary) -> void:
	if shot.has("target"):
		show_hit(shot)


## 当たったときの印と説明。グレネードもここへ来る
func show_hit(shot: Dictionary) -> void:
	_mark = 0.18
	_hit_time = 2.5
	_killed = shot.killed
	if shot.part == "shield":
		_mark = 0.0
		_hit.text = "盾に防がれた  脚か、横と後ろを狙う"
		return
	var instant: bool = shot.part == "head" and shot.damage >= Rules.max_health()
	var text := "%s  %s  %.1fm" % [Target.part_name(shot.part),
			"即死" if instant else "%.1f ダメージ" % shot.damage, shot.distance]
	if shot.walls > 0:
		text += "  壁抜き(威力%.0f%%)" % (shot.wall * 100.0)
	_hit.text = text + ("  撃破" if shot.killed else "  残り %.0f" % shot.target.health)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not _in_lobby():
		set_menu(true)


func _process(delta: float) -> void:
	_play.visible = not _in_lobby()
	_back.visible = _play.visible
	_back.text = "待機画面に戻る" if not get_parent().online() else "全員で待機画面に戻る" if Net.is_host else "試合をやめて部屋を出る"
	var pose: String = STATE_NAMES[player.state]
	if player.state == Player.State.GROUND:
		pose = "ダッシュ" if player.sprinting else ("しゃがみ" if player.crouched else "立ち")
	_status.text = "%.1f m/s   %s   %s   %d fps" % [player.horizontal_speed(), pose,
			"射撃可" if player.can_fire() else "射撃不可", Engine.get_frames_per_second()]
	if Net.paired():
		_status.text += "\nping %.0f ms   欠落 %.0f%%   %s" % [Net.ping_ms, Net.loss * 100.0, Net.route]
	elif Net.status != "":
		_status.text += "\n" + Net.status
	var main := get_parent()
	var game: Node = main.game
	var zone: Node3D = main.map.zone if main.map else null
	_zone.text = zone.describe() if zone and (not main.online() or game.phase == game.Phase.LIVE) else ""
	_score.text = game.score_text() if game.running() else ""
	_headline.text = game.headline()
	if game.phase == game.Phase.LIVE and player.dead and is_instance_valid(player.watching):
		_headline.text = "観戦中: %s\n%s で切り替え" % [Net.name_of(player.watching.id), Settings.key_name("fire")]
	_health.text = "体力 %d" % ceili(player.health) if game.running() else ""
	_health.modulate = Color(1, 0.35, 0.3) if player.health <= 0.35 * Rules.max_health() else Color.WHITE
	_pain = maxf(0.0, _pain - delta / 0.7)
	_map_choice.visible = main.can_choose_map() and _play.visible
	_rule_choice.visible = _map_choice.visible
	_rule_choice.selected = int(Settings.tough)
	_map_choice.set_item_disabled(Maps.LIST.keys().find("range"), main.online())
	_map_choice.set_item_disabled(Maps.LIST.size(), not main.online())
	_map_choice.selected = Maps.LIST.keys().find(main.map_name) if not main.online() else \
			Maps.LIST.size() if Settings.shuffle else Maps.LIST.keys().find(Settings.map)
	_map_note.visible = _map_choice.visible and main.online() and game.running()
	_gear[0].selected = Settings.primary
	_gear[1].selected = Loadout.sidearm_for(Settings.primary, Settings.sidearm)
	_gear[1].disabled = Loadout.PRIMARY[Settings.primary].shield
	var use: int = main.map.find_use(player.eye_position(), player.aim_basis() * Vector3.FORWARD) if main.map and not player.dead else -1
	_use_hint.text = "%s  %s" % [Settings.key_name("use"), main.map.use_name(use)] if use >= 0 else ""
	_mark = maxf(0.0, _mark - delta)
	_hit_time = maxf(0.0, _hit_time - delta)
	_hit.visible = _hit_time > 0.0
	var data: Resource = player.weapon.data
	_ammo.text = "しっぽ %d\n%s" % [player.grenades, data.display_name]
	if not data.shield:
		_ammo.text += "   " + ("リロード中" if player.weapon.reloading() else "%d / %d" % [player.weapon.ammo, data.magazine])
	_cross.queue_redraw()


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
	if player.dead:
		return
	if _mark > 0.0:
		var tint := Color(1, 0.2, 0.15) if _killed else Color.WHITE
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			_cross.draw_line(c + d * 7, c + d * 14, tint, 2.5)
	if (player.ads > 0.6 or player.weapon.data.shield) and not player.third_person:
		return  # 銃のサイトで狙う。盾は撃てない
	var gap := maxf(4.0, tan(deg_to_rad(player.weapon.spread(player) + player.weapon.data.pellet_spread)) * scale)
	var color := Color(0.2, 1, 0.4) if player.can_fire() else Color(1, 0.35, 0.3, 0.6)
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_cross.draw_line(c + d * gap, c + d * (gap + 8), Color(0, 0, 0, 0.7), 4)
		_cross.draw_line(c + d * gap, c + d * (gap + 8), color, 2)


## 狙撃銃のスコープ: 丸い視界の外を黒くし、細い十字と中心の点を出す
func _draw_scope(c: Vector2) -> void:
	var r := c.y * 0.94
	var wide := c.length() * 1.2
	_cross.draw_arc(c, r + wide / 2, 0, TAU, 128, Color.BLACK, wide)
	_cross.draw_arc(c, r, 0, TAU, 128, Color(0.35, 0.12, 0.2), 3.0, true)
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_cross.draw_line(c + d * 9, c + d * r, Color(0, 0, 0, 0.85), 1.5)
		_cross.draw_line(c + d * r * 0.45, c + d * r, Color(0, 0, 0, 0.9), 4.0)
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

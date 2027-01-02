extends "res://tests/test_movement.gd"
## ボタンが画面の外へ押し出されないことを、いちばん小さい画面と、いちばん中身の多い状態で調べる。
## 画面の中の大きさは、縦横とも 1600x900 より小さくならない(project.godot の stretch)。

const MapsList := preload("res://scripts/map/maps.gd")
const GameModes := preload("res://scripts/match/modes.gd")
const Rules := preload("res://scripts/match/rules.gd")
const SIZES := [Vector2i(1600, 900), Vector2i(1600, 1200), Vector2i(2150, 900)]  # 16:9、4:3、横長

var main: Node
var view := SubViewport.new()


func _run() -> void:
	Settings.read_only = true
	Settings.shuffle = false
	Settings.map = "small" if MapsList.LIST.has("small") else MapsList.playable()[0]
	Net.set_process(false)
	view.gui_embed_subwindows = true  # 本物の画面と同じく、選択肢の一覧を画面の中に出す
	add_child(view)
	main = load("res://scenes/main.tscn").instantiate()
	view.size = SIZES[0]
	view.add_child(main)
	await frames(5)
	for each: Vector2i in SIZES:
		view.size = each
		await frames(3)
		await _test_lobby()
		await _test_picker()
		await _test_menu()
	view.size = SIZES[0]
	await _test_many()
	Net.roster = {}
	Net.is_host = false
	Net.status = ""
	GameModes.use(GameModes.ROUNDS)
	view.queue_free()


func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


## 見えている押せる部品のうち、画面からはみ出した物の名前。スクロールの中の物は、スクロールの枠が入っていればよい
func outside(root: Node) -> Array:
	var out := []
	var screen := Rect2(Vector2.ZERO, view.size).grow(0.5)
	for each: Node in root.find_children("*", "Control", true, false):
		var part := each as Control
		if not part.is_visible_in_tree() or not (part is BaseButton or part is Range or part is LineEdit or part is PanelContainer or part is ScrollContainer):
			continue
		if part is ScrollBar or _in_scroll(part):
			continue
		if not screen.encloses(part.get_global_rect()):
			out.append("%s %s" % [part.text if part is Button else part.get_class(), part.get_global_rect()])
	return out


func _scroll_of(part: Control) -> ScrollContainer:
	var up := part.get_parent()
	while up is Control:
		if up is ScrollContainer:
			return up
		up = up.get_parent()
	return null


func _in_scroll(part: Control) -> bool:
	return _scroll_of(part) != null


func fits(title: String, root: Node) -> void:
	await frames(4)
	var bad := outside(root)
	check("%s %s: 全部画面に入る" % [view.size, title], bad.is_empty(), "%s" % [bad.slice(0, 4)])


func people(count: int, watchers: int) -> void:
	Net.roster = {}
	for id in range(1, count + 1):
		Net.roster[id] = {"name": "とても長い名前のひと%d" % id, "team": 2 if id > count - watchers else (id + 1) % 2, "ready": id % 2 == 0, "away": false}


func _test_lobby() -> void:
	var lobby: Node = main.lobby
	Net.is_host = true
	Rules.use(200)
	people(0, 0)
	Settings.tough = true
	lobby.refresh()
	await fits("待機画面(1人)", lobby)
	for button: Button in lobby._start.find_children("*", "Button", true, false):
		if button.text == "Steamでつながらないとき":
			button.pressed.emit()
	Net.status = "Steamにつながりません。Steamを起動してから、もう一度ためしてください。それでもだめなら、下のボタンから"
	lobby.refresh()
	await fits("待機画面(つながらないとき)", lobby)
	check("開いた欄は、すぐ見える所まで動く", _scroll_of(lobby._address).get_global_rect().grow(1).encloses(lobby._address.get_global_rect()))
	lobby._other.hide()
	Net.status = ""
	lobby._waiting.show()
	lobby._code.text = "ABCD-EFGH"
	for mode in GameModes.NAMES.size():
		GameModes.use(mode)
		for host: bool in [true, false]:
			Net.is_host = host
			people(8, 2)
			lobby._code.text = "ABCD-EFGH"
			lobby.refresh()
			lobby._share.show()
			await fits("待機画面(8人、%s、%s)" % [GameModes.NAMES[mode], "ホスト" if host else "参加者"], lobby)
			check("準備OKは、スクロールしなくても押せる", lobby._ready_button.is_visible_in_tree() and not _in_scroll(lobby._ready_button))
	Net.is_host = true


func _test_picker() -> void:
	people(0, 0)
	for mode in GameModes.NAMES.size():
		GameModes.use(mode)
		main.lobby.picker.open(GameModes.maps(mode).slice(0, 1))
		await fits("マップ選び(%s)" % GameModes.NAMES[mode], main.lobby.picker)
		var ok: Button = main.lobby.picker._ok
		check("決定は、スクロールの外にあって押せる", ok.is_visible_in_tree() and not ok.disabled and not _in_scroll(ok))
		main.lobby.picker.hide()
	GameModes.use(GameModes.ROUNDS)
	var scales: Control = main.lobby.scale_panel
	for free: bool in [true, false]:
		scales.open([200, 60, 100, 100, 50, 100], free)
		await fits("ダメージの倍率(%s)" % ("選ぶ人" if free else "見るだけの人"), scales)
		check("決定は、選べる人にだけ出る", scales._ok.visible == free and scales._spins.all(func(s: SpinBox) -> bool: return s.editable == free))
	check("開いた値が、そのまま返る", scales.values() == [200, 60, 100, 100, 50, 100], str(scales.values()))
	scales.hide()


func _test_menu() -> void:
	main.get_node("HUD").set_menu(true)
	for i in main.get_node("HUD")._tabs.get_tab_count():
		if not main.get_node("HUD")._tabs.is_tab_hidden(i):
			main.get_node("HUD")._tabs.current_tab = i
			await fits("Escの画面(%s)" % main.get_node("HUD")._tabs.get_tab_title(i), main.get_node("HUD")._menu)
	main.get_node("HUD")._tabs.set_tab_hidden(0, false)
	main.get_node("HUD")._tabs.current_tab = 0
	await fits("Escの画面(装備とルール)", main.get_node("HUD")._menu)
	main.get_node("HUD").set_menu(false)


## マップがいまの4倍になっても、決定が見えて、最後のマップまでスクロールで届く
func _test_many() -> void:
	var picker: Control = main.lobby.picker
	picker.open(["town"])
	for kind: String in picker._grids:
		var grid: GridContainer = picker._grids[kind]
		for item in grid.get_children():
			for i in 3:
				grid.add_child(item.duplicate())
	await fits("マップ選び(4倍)", picker)
	for kind: String in picker._grids:
		var last: Control = picker._grids[kind].get_child(-1)
		picker._scroll.scroll_vertical = 0
		await frames(3)
		picker._scroll.ensure_control_visible(last)
		await frames(3)
		check("最後のマップまでスクロールで届く(%s)" % kind, picker._scroll.get_global_rect().grow(1).encloses(last.get_global_rect()), "%s / %s" % [last.get_global_rect(), picker._scroll.get_global_rect()])
	var list: OptionButton = main.get_node("HUD")._map_choice
	for i in 60:
		list.add_item("増えたマップ%d" % i)
	main.get_node("HUD").set_menu(true)
	list.show_popup()
	await frames(3)
	var popup := list.get_popup()
	check("練習のマップ一覧は、80枚でも画面に入る", popup.position.y >= 0 and popup.position.y + popup.size.y <= view.size.y, "%s %s" % [popup.position, popup.size])
	popup.hide()
	main.get_node("HUD").set_menu(false)
	picker.chosen.connect(func(pool: Array) -> void: picker.set_meta("got", pool), CONNECT_ONE_SHOT)
	picker._ok.pressed.emit()
	check("決定を押すと選んだマップが伝わり、画面が閉じる", picker.get_meta("got", []) == ["town"] and not picker.visible)

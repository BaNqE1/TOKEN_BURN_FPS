extends Control
## コンクエストとチームデスマッチの表示。地点AとBの持ち主とゲージ、方向と距離、復活までの秒数、無敵、知らせの文。

const Look := preload("res://scripts/ui/look.gd")
const Modes := preload("res://scripts/match/modes.gd")
const FlagSite := preload("res://scripts/match/flag_site.gd")
const NOTE_TIME := 2.4
const LAST := 5          # 目標まで残りいくつから知らせるか
const CHIP := Vector2(62, 50)

var game: Node
var player: Node
var _notes: Array = []   # [文, kind, 残り秒数]。新しいものが後ろ
var _seen := [0, 0]      # 直前の得点


func setup(hud: Node, from: Node) -> void:
	game = from
	player = hud.player
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.conquest.told.connect(note)
	game.phase_changed.connect(func(phase: int) -> void:
		if phase == game.Phase.FREEZE:
			_notes.clear()
			_seen = game.score.duplicate())


func note(text: String, kind: int) -> void:
	_notes.append([text, kind, NOTE_TIME])
	if _notes.size() > 2:
		_notes.pop_front()


func _process(delta: float) -> void:
	for each: Array in _notes:
		each[2] -= delta
	_notes = _notes.filter(func(each: Array) -> bool: return each[2] > 0.0)
	if Modes.respawning() and game.running():
		_watch_score()
	queue_redraw()


## 目標まであと少しになったら知らせ、そこからは1点ごとに鳴らす
func _watch_score() -> void:
	var now: Array = game.score
	if now == _seen:
		return
	for team in 2:
		var left: int = Modes.goal() - now[team]
		if now[team] <= _seen[team] or left > LAST or left <= 0:
			continue
		Sfx.own("zone_tick", -3.0, 1.0 + (LAST - left) * 0.08)
		if Modes.goal() - _seen[team] > LAST:
			var mine: bool = team == game.me()
			var unit := "点" if Modes.current == Modes.CONQUEST else "キル"
			var who: String = game.side_name(team) + "が" if Net.spectating() else "" if mine else "敵が"
			note("%sあと%d%sで%s" % [who, left, unit, "勝利!" if mine or Net.spectating() else "勝利 止めよう"], 1 if mine else -1)
			Sfx.own("mech_alarm" if not mine else "zone_open", -6.0)
	_seen = now.duplicate()


func _text(at: Vector2, text: String, letter: int, color := Color.WHITE, align := 0.5) -> float:
	var font := get_theme_default_font()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letter).x
	at.x -= width * align
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letter, 5, Color(0, 0, 0, 0.75 * color.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letter, color)
	return width


func _bar(rect: Rect2, part: float, tint: Color) -> void:
	draw_style_box(Look.flat(Look.SHADE, 6, 0), rect)
	if part > 0.0:
		draw_style_box(Look.flat(tint, 6, 0), Rect2(rect.position, Vector2(maxf(rect.size.y, rect.size.x * part), rect.size.y)))


func _tint(team: int) -> Color:
	return Color(0.93, 0.95, 0.97) if team < 0 else Look.BLUE if team == Net.side() else Look.RED


func _draw() -> void:
	if not Modes.respawning():
		return
	var practice: bool = not game._main.online()
	var live: bool = game.phase == game.Phase.LIVE
	if practice or live:
		for site: FlagSite in game.conquest.sites:
			_draw_way(site)
		_draw_sites(practice)
		if Modes.current == Modes.DEATHMATCH and not practice:
			_text(Vector2(size.x / 2, 84), "先に%dキル" % Modes.goal(), 17)
	if live:
		_draw_waiting()
		if player.protect > 0.0 and not player.dead:
			_draw_protect()
	_draw_notes()


## 画面の上: A と B。箱の色が持ち主、箱の中を下から満たす色が、いま確保を進めているチーム
func _draw_sites(practice: bool) -> void:
	var sites: Array = game.conquest.sites
	var middle := size.x / 2
	if practice and not sites.is_empty():
		_text(Vector2(middle, 46), "%d / %d 点" % [game.conquest.practice[0], Modes.goal()], 28)
	for i in sites.size():
		var site: FlagSite = sites[i]
		var at := Vector2(middle + (i - (sites.size() - 1) / 2.0) * 150, 72)
		var box := Rect2(at - Vector2(CHIP.x / 2, 0), CHIP)
		draw_style_box(Look.flat(Color(_tint(site.owner_team), 0.9), 10, 0), box)
		if site.part > 0.0:
			var high := CHIP.y * site.part
			draw_style_box(Look.flat(Color(_tint(site.by).darkened(0.25), 1.0), 6, 0), Rect2(box.position + Vector2(0, CHIP.y - high), Vector2(CHIP.x, high)))
		var edge := Look.flat(Color.TRANSPARENT, 10, 0)
		edge.draw_center = false
		edge.set_border_width_all(3)
		edge.border_color = Look.YELLOW if site.stopped() else Color(1, 1, 1, 0.95)
		draw_style_box(edge, box)
		_text(at + Vector2(0, 38), site.letter, 36)
		_text(at + Vector2(0, 71), _state(site), 17, Look.YELLOW if site.stopped() else Color.WHITE)


func _state(site: FlagSite) -> String:
	if site.stopped():
		return "停止中"
	var n: int = absi(site.counts[0] - site.counts[1])
	if n > 0 and site.part > 0.0:
		var team := 0 if site.counts[0] > site.counts[1] else 1
		return "%s ×%.1f" % ["確保中" if team == site.by else "押し返し中", site.speed(n)]
	if Net.spectating():
		return "中立" if site.owner_team < 0 else game.side_name(site.owner_team)
	return "中立" if site.owner_team < 0 else "味方" if site.owner_team == Net.side() else "敵"


## 地点の方向と距離。画面の外なら、端に寄せて矢印を付ける。自分が中にいる地点は、大きいゲージにする
func _draw_way(site: FlagSite) -> void:
	if game.conquest.inside_me() == site:
		_draw_big(site)
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var goal := site.global_position + Vector3.UP * 2.0
	var local := camera.global_transform.affine_inverse() * goal
	var scale := size.y * 0.5 / tan(deg_to_rad(camera.fov) * 0.5)
	var middle := size / 2
	var off := Vector2(local.x, -local.y) * scale / maxf(0.01, absf(local.z))
	var reach := middle - Vector2(70, 185)
	var outside := local.z > 0.0 or absf(off.x) > reach.x or absf(off.y) > reach.y
	if outside:
		if local.z > 0.0:  # 後ろ。上下は意味がないので、左右の端へ
			off = Vector2(signf(local.x) * 9999.0, clampf(off.y, -60.0, 60.0))
		off *= minf(reach.x / maxf(1.0, absf(off.x)), reach.y / maxf(1.0, absf(off.y)))
	var at := middle + off
	if outside and absf(off.x) >= reach.x - 1.0:  # 同じ端に並んでも重ならないよう、Aを上、Bを下へ寄せる
		at.y += -36.0 if site.letter == "A" else 36.0
	var tint := _tint(site.owner_team)
	var points := PackedVector2Array([at + Vector2(0, -21), at + Vector2(21, 0), at + Vector2(0, 21), at + Vector2(-21, 0)])
	draw_colored_polygon(points, Color(tint.darkened(0.1), 0.72))
	points.append(points[0])
	draw_polyline(points, Look.YELLOW if site.stopped() else Color(1, 1, 1, 0.9), 2.0, true)
	_text(at + Vector2(0, 8), site.letter, 22)
	_text(at + Vector2(0, 40), "%dm" % roundi(player.global_position.distance_to(site.global_position) if not player.dead else local.length()), 15)
	if outside and absf(off.x) >= reach.x - 1.0:
		var side := signf(off.x)
		draw_colored_polygon(PackedVector2Array([at + Vector2(28 * side, -9), at + Vector2(40 * side, 0), at + Vector2(28 * side, 9)]), Color.WHITE)


func _draw_big(site: FlagSite) -> void:
	const WIDE := 340.0
	var y := size.y - 205
	var mine := site.owner_team == Net.side()
	var words := "%s は味方の地点" % site.letter
	if site.stopped():
		words = "%s   同じ人数なので停止中  %d対%d" % [site.letter, site.counts[Net.side()], site.counts[1 - Net.side()]]
	elif site.part > 0.0 or not mine:
		words = "%s を%s   %s" % [site.letter, "守っています" if mine else "確保中" if site.by == Net.side() else "取り返しています", _state(site).get_slice(" ", 1) if " " in _state(site) else ""]
	_text(Vector2(size.x / 2, y), words, 21, Look.YELLOW if site.stopped() else Color.WHITE)
	if site.part > 0.0 or not mine:
		_bar(Rect2(size.x / 2 - WIDE / 2, y + 12, WIDE, 16), site.part, _tint(site.by))
		_text(Vector2(size.x / 2 + WIDE / 2 + 12, y + 26), "%d%%" % floori(site.part * 100.0), 17, Color.WHITE, 0.0)


## 倒れてから復活するまで
func _draw_waiting() -> void:
	if not player.dead or Net.spectating():
		return
	const WIDE := 300.0
	var total: float = game.config.respawn_time
	var left: float = game.lives.left
	var y := size.y * 0.66
	draw_style_box(Look.flat(Look.SHADE, 12, 0), Rect2(size.x / 2 - 190, y - 44, 380, 84))
	_text(Vector2(size.x / 2, y - 6), "復活まで %d" % ceili(left) if left > 0.0 else "まもなく復活", 32)
	_bar(Rect2(size.x / 2 - WIDE / 2, y + 12, WIDE, 10), 1.0 - left / total, Look.BLUE.lightened(0.25))


## 復活した直後の無敵。画面の縁が光り、残りが減っていく
func _draw_protect() -> void:
	var part: float = player.protect / game.config.protect_time
	for i in 5:
		var edge := 6.0 + i * 12.0
		draw_rect(Rect2(Vector2.ONE * edge * 0.5, size - Vector2.ONE * edge), Color(0.6, 0.92, 1.0, 0.5 * (1.0 - i / 5.0)), false, 12.0)
	var y := size.y * 0.66
	_text(Vector2(size.x / 2, y), "無敵  撃つと切れる", 21, Color(0.75, 0.95, 1.0))
	_bar(Rect2(size.x / 2 - 90, y + 12, 180, 8), part, Color(0.6, 0.92, 1.0))


func _draw_notes() -> void:
	for i in _notes.size():
		var each: Array = _notes[i]
		var alpha := clampf(each[2] / 0.4, 0.0, 1.0)
		var tint: Color = [Look.RED, Look.SHADE, Look.BLUE][each[1] + 1]
		var y := 222.0 + 58.0 * i
		var width := get_theme_default_font().get_string_size(each[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 56
		draw_style_box(Look.flat(Color(tint, 0.85 * alpha), 10, 0), Rect2(size.x / 2 - width / 2, y, width, 50))
		_text(Vector2(size.x / 2, y + 35), each[0], 28, Color(1, 1, 1, alpha))

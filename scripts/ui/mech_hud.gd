extends Control
## メカの表示。続けて倒した数、呼べるときの案内、乗っている間のシールドと榴弾、狙いの目盛り、知らせの文。

const Look := preload("res://scripts/ui/look.gd")
const Shell := preload("res://scripts/weapons/shell.gd")
const Rules := preload("res://scripts/match/rules.gd")
const NOTE_TIME := 2.6
const WIDE := 260.0  # シールドの棒の長さ

var mechs: Node
var player: Node
var _note := ""
var _note_kind := 0
var _note_left := 0.0
var _hurt := 0.0      # シールドを撃たれた直後
var _hurt_from := Vector3.ZERO
var _seen: Node       # hurt をつないだメカ


func setup(hud: Node, from: Node) -> void:
	mechs = from
	player = hud.player
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mechs.told.connect(func(text: String, kind: int) -> void:
		_note = text
		_note_kind = kind
		_note_left = NOTE_TIME)


func _process(delta: float) -> void:
	_note_left = maxf(0.0, _note_left - delta)
	_hurt = maxf(0.0, _hurt - delta / 0.5)
	if player.mech != _seen:
		_seen = player.mech
		if _seen:
			_seen.hurt.connect(func(from: Vector3) -> void:
				_hurt = 1.0
				_hurt_from = from)
	queue_redraw()


func _text(at: Vector2, text: String, letter: int, color := Color.WHITE, align := 0.0) -> float:
	var font := get_theme_default_font()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letter).x
	at.x -= width * align
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letter, 5, Color(0, 0, 0, 0.75 * color.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letter, color)
	return width


func _draw() -> void:
	if _note_left > 0.0:
		_draw_note()
	if player.dead or Net.spectating():
		return
	if player.mech:
		_draw_hurt()
		_draw_shield()
		_draw_shells()
		_draw_sight()
	elif Rules.mechs_allowed():
		_draw_streak()


func _draw_note() -> void:
	var alpha := clampf(_note_left / 0.4, 0.0, 1.0)
	var big := _note_kind != 0
	var letter := 30 if big else 20
	var tint: Color = [Look.RED, Look.SHADE, Look.BLUE][_note_kind + 1]
	var y := 150.0 if big else size.y * 0.5 + 130.0
	var width := get_theme_default_font().get_string_size(_note, HORIZONTAL_ALIGNMENT_LEFT, -1, letter).x + 56
	draw_style_box(Look.flat(Color(tint, (0.82 if big else 0.75) * alpha), 10, 0), Rect2(size.x / 2 - width / 2, y, width, letter + 24))
	_text(Vector2(size.x / 2, y + letter + 6), _note, letter, Color(1, 1, 1, alpha), 0.5)


func _diamond(at: Vector2, r: float, color: Color, filled: bool) -> void:
	var points := PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.8, 0), at + Vector2(0, r), at + Vector2(-r * 0.8, 0), at + Vector2(0, -r)])
	draw_colored_polygon(points.slice(0, 4), color if filled else Color(0, 0, 0, 0.45))
	draw_polyline(points, Color(1, 1, 1, 0.9 if filled else 0.5), 1.5, true)


## 続けて倒した数。体力の上に出す
func _draw_streak() -> void:
	var practice: bool = not mechs._main.online()
	if not practice and not mechs._main.game.running():
		return
	var ready: bool = practice or mechs.ready_to_call()
	var at := Vector2(40, size.y - 122)
	var beat := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006) if ready else 1.0
	for i: int in mechs.data.kills_needed:
		_diamond(at, 10.0, Color(Look.YELLOW, beat) if ready else Look.BLUE.lightened(0.15), ready or i < mechs.count)
		at.x += 23
	if ready:
		_text(at + Vector2(0, 7), "%s  メカを呼ぶ%s" % [Settings.key_name("mech"), "(練習ではいつでも)" if practice else ""], 19, Look.YELLOW)


func _draw_shield() -> void:
	var mech: Node = player.mech
	var part: float = clampf(mech.shield / mech.data.shield, 0.0, 1.0)
	var low := part <= 0.3
	var y := size.y - 122
	var tint := Look.YELLOW if low else Look.BLUE.lightened(0.25)
	var wide := _text(Vector2(30, y - 12), str(ceili(mech.shield)), 42, tint)
	_text(Vector2(38 + wide, y - 12), "シールド", 17, Color(1, 1, 1, 0.8))
	draw_style_box(Look.flat(Look.SHADE, 6, 0), Rect2(30, y, WIDE, 14))
	if part > 0.0:
		draw_style_box(Look.flat(tint.lerp(Color.WHITE, _hurt * 0.6), 6, 0), Rect2(30, y, maxf(12.0, WIDE * part), 14))
	for i in range(1, 5):  # 100ごとの区切り
		draw_line(Vector2(30 + WIDE * i / 5.0, y), Vector2(30 + WIDE * i / 5.0, y + 14), Color(0, 0, 0, 0.45), 2.0)


func _draw_shells() -> void:
	var at := size - Vector2(30, 30)
	_text(at - Vector2(0, 52), "メカの榴弾", 19, Color(1, 1, 1, 0.9), 1.0)
	var clip: int = mechs.data.clip
	for i in clip:
		var x := at.x - 20 * (clip - i)
		draw_style_box(Look.flat(Color(1.0, 0.72, 0.3) if i < mechs.ammo else Color(0, 0, 0, 0.45), 5, 0), Rect2(x, at.y - 34, 14, 34))
	if mechs.reload_left > 0.0:
		_text(at - Vector2(20 * clip + 14, 4), "装填中", 24, Look.YELLOW, 1.0)
	elif mechs.ammo < clip:
		_text(at - Vector2(20 * clip + 14, 4), "%s  装填" % Settings.key_name("reload"), 17, Color(1, 1, 1, 0.8), 1.0)


## 中心の点と、10m、20m、30m先で榴弾が落ちる所
func _draw_sight() -> void:
	var c := size * 0.5
	var ready: bool = mechs.cooldown <= 0.0 and mechs.reload_left <= 0.0 and player.mech.boarding <= 0.0
	var color := Color(0.2, 1, 0.4) if ready else Color(1, 0.6, 0.3, 0.8)
	var wait: float = mechs.reload_left / mechs.data.reload_time if mechs.reload_left > 0.0 else mechs.cooldown / mechs.data.interval
	draw_arc(c, 22.0, 0, TAU, 48, Color(0, 0, 0, 0.5), 4.0, true)
	draw_arc(c, 22.0, -PI / 2, -PI / 2 + TAU * (1.0 - wait), 48, color, 2.0, true)
	draw_circle(c, 3.0, Color(0, 0, 0, 0.6))
	draw_circle(c, 2.0, color)
	var camera := get_viewport().get_camera_3d()
	if camera == null or player.third_person:
		return
	var eye: Vector3 = player.eye_position()
	var look: Basis = player.aim_basis()
	var shell: Resource = mechs.data.shell
	var from := eye + look * Vector3(0, -0.25, -0.55)
	for meters: int in [10, 20, 30]:
		var spot := Shell.path(from, mechs.aim(from, eye, look, meters) * shell.throw_speed, shell.gravity, meters / shell.throw_speed)
		if camera.is_position_behind(spot):
			continue
		var y := camera.unproject_position(spot).y * size.y / get_viewport_rect().size.y
		var half := 16.0 - meters * 0.3
		draw_line(Vector2(c.x - half, y), Vector2(c.x + half, y), Color(0, 0, 0, 0.6), 4.0)
		draw_line(Vector2(c.x - half, y), Vector2(c.x + half, y), color, 2.0)
		_text(Vector2(c.x + 21, y + 5), str(meters), 12, Color(1, 1, 1, 0.8))


## 撃たれたとき: 画面の縁に六角形が光り、撃ってきた方向に弧を出す
func _draw_hurt() -> void:
	if _hurt <= 0.0:
		return
	const R := 46.0
	var step := Vector2(R * 1.732, R * 1.5)
	for row in range(-1, int(size.y / step.y) + 2):
		for col in range(-1, int(size.x / step.x) + 2):
			var at := Vector2((col + 0.5 * (row & 1)) * step.x, row * step.y)
			var off := ((at - size / 2) / (size / 2)).abs()
			var edge := smoothstep(0.78, 1.05, maxf(off.x, off.y))
			if edge > 0.0:
				var ring := PackedVector2Array()
				for i in 7:
					ring.append(at + Vector2.from_angle(TAU * i / 6.0 + PI / 6) * (R - 3.0))
				draw_polyline(ring, Color(Look.BLUE.lightened(0.35), edge * _hurt * 0.7), 3.0, true)
	var to: Vector3 = _hurt_from - player.global_position
	var angle := atan2(to.x, -to.z) + float(player.yaw) - PI / 2
	draw_arc(size / 2, 90.0, angle - 0.35, angle + 0.35, 16, Color(0.5, 0.85, 1.0, _hurt), 6.0, true)

extends Node
## 個人設定(感度・視野角・装備)とキー割り当て。user://settings.cfg に保存する。

const Characters := preload("res://scripts/player/characters.gd")
const Rules := preload("res://scripts/match/rules.gd")
const PATH := "user://settings.cfg"
const DEG_PER_COUNT := 0.022  # CSと同じ換算。CSの感度をそのまま使える
const LEVEL := 70.0  # 種類ごとの音量の初期値。この値で、音は元の大きさのまま
## 種類ごとの音量 -> 画面に出す名前。どの音がどれに入るかは sfx.gd の group()
const LEVELS := {
	"gun": "自分の銃声", "gun_other": "ほかの人の銃声", "step": "自分の足音", "step_other": "ほかの人の足音",
	"hit": "命中と撃破の音", "reload": "リロードと持ち替え", "gear": "爆発、近接、着弾、ドア", "zone": "エリアと合図の音",
}
const SLOTS := 2              # 1つの操作に割り当てられる数

## 操作 -> [画面に出す名前, 初期の割り当て]。正の数はキー、負の数はマウスのボタン
const ACTIONS := {
	"forward": ["前へ", [KEY_W]], "back": ["後ろへ", [KEY_S]], "left": ["左へ", [KEY_A]], "right": ["右へ", [KEY_D]],
	"jump": ["ジャンプ・乗り越え", [KEY_SPACE]], "sprint": ["ダッシュ", [KEY_SHIFT]],
	"crouch": ["しゃがみ・スライディング", [KEY_CTRL, KEY_C]],
	"lean_left": ["左リーン", [KEY_Q]], "lean_right": ["右リーン", [KEY_E]],
	"fire": ["射撃", [-MOUSE_BUTTON_LEFT]], "ads": ["狙う", [-MOUSE_BUTTON_RIGHT]], "reload": ["リロード", [KEY_R]], "ammo": ["弾の種類を変える", [KEY_B]],
	"weapon_1": ["主武器", [KEY_1]], "weapon_2": ["サブ", [KEY_2]],
	"weapon_swap": ["持ち替え", [-MOUSE_BUTTON_WHEEL_UP, -MOUSE_BUTTON_WHEEL_DOWN]],
	"grenade": ["グレネード", [KEY_G, -MOUSE_BUTTON_XBUTTON1]], "melee": ["近接攻撃(ロールケーキ)", [KEY_V, -MOUSE_BUTTON_XBUTTON2]],
	"streak": ["キルストリークを選ぶ(押している間)", [KEY_X]], "use": ["ドア・落とし戸・スイッチ", [KEY_F]],
	"ping": ["味方に場所を教える(PING)", [-MOUSE_BUTTON_MIDDLE]],
	"music": ["背景音のオン・オフ", [KEY_M]], "scores": ["成績(押している間)", [KEY_TAB]],
	"respawn": ["やり直す・もう一度", [KEY_T]], "third_person": ["三人称(練習だけ)", [KEY_N]],
	"hitboxes": ["当たり判定の表示(練習だけ)", [KEY_H]],
}
const MOUSE_NAMES := {
	MOUSE_BUTTON_LEFT: "左クリック", MOUSE_BUTTON_RIGHT: "右クリック", MOUSE_BUTTON_MIDDLE: "ホイール押し",
	MOUSE_BUTTON_WHEEL_UP: "ホイール上", MOUSE_BUTTON_WHEEL_DOWN: "ホイール下",
	MOUSE_BUTTON_WHEEL_LEFT: "ホイール左", MOUSE_BUTTON_WHEEL_RIGHT: "ホイール右",
	MOUSE_BUTTON_XBUTTON1: "サイドボタン(戻る)", MOUSE_BUTTON_XBUTTON2: "サイドボタン(進む)",
}

var sensitivity := 1.0
var vault_along_movement := true  # false なら遮蔽に対してまっすぐ越える
var lean_toggle := false  # true なら1回押すと傾いたままになる
var sprint_toggle := false  # true なら1回押すと、止まるまで走り続ける
var volume := 70.0  # 0..100
var gun_sound := 0   # 銃声の種類。synth.gd の STYLES の番号
var kill_sound := 0  # 撃破音の種類。synth.gd の KILLS の番号。最後の次は「なし」
var bgm := true      # 背景音を流す
var music := 0       # 背景音の種類。sfx.gd の MUSIC の番号
var battle_music := true  # 試合中と撃ち合いの間は、激しい曲に変える
var music_volume := 35.0  # 0..100
var levels := {}     # LEVELS の名前 -> 0..100
var fov := 90.0  # 水平視野角(16:9基準)
var primary := 0     # loadout.gd の番号
var sidearm := 0
var map := "arena"   # 部屋を作ったときのマップ
var shuffle := false  # true なら、部屋を作ったときに pool の中からラウンドごとにマップを変える
var pool: Array = []  # ランダムで回すマップ。空なら全部
var mode := 0          # 部屋を作ったときの対戦モード。modes.gd の番号
var mode_pools := {}   # モードの名前 -> そのモードで前に選んだマップの一覧。「殲滅・制圧」は map と pool
var handicap := 0      # 部屋を作ったときの、人数が少ない側へのハンデ。rules.gd の HANDICAPS の番号
var character := "arona"  # 部屋を作ったときに、全員が使うキャラ。characters.gd の名前
var tough := false    # true なら、部屋を作ったときに体力と倍率を選ぶルールにする
var health := 200     # そのときの体力
var scales := Rules.standard()  # そのときのダメージの倍率(%)。rules.gd の SCALES の順
var details := false  # true なら、速さや姿勢も画面に出す
var binds := {}      # 操作 -> [番号, 番号]。0 は空き
var read_only := false:  # テスト用。true なら保存せず、保存してあったモードも使わない
	set(value):
		read_only = value
		if value:
			mode = 0
			mode_pools = {}
			scales = Rules.standard()


## 開発用: tools/test_window.sh から開いた画面。マウスを捕まえず、ほかのゲームの邪魔をしない
var quiet := OS.get_environment("CQB_QUIET") == "1"
var _held := false


## マウスを視点の操作に使うか
func hold_mouse(on: bool) -> void:
	_held = on
	if not quiet:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


func mouse_held() -> bool:
	return _held if quiet else Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _enter_tree() -> void:
	Input.use_accumulated_input = false
	InputMap.add_action("menu")  # Esc は固定。設定を開けなくなるのを防ぐ
	InputMap.action_add_event("menu", _event(KEY_ESCAPE))
	for action: String in ACTIONS:
		InputMap.add_action(action)
	reset_binds()
	reset_levels()

	var file := ConfigFile.new()
	if file.load(PATH) == OK:
		sensitivity = file.get_value("mouse", "sensitivity", sensitivity)
		vault_along_movement = file.get_value("play", "vault_along_movement", vault_along_movement)
		lean_toggle = file.get_value("play", "lean_toggle", lean_toggle)
		sprint_toggle = file.get_value("play", "sprint_toggle", sprint_toggle) == true
		if file.has_section_key("play", "main_gun"):
			primary = clampi(file.get_value("play", "main_gun"), 0, 11)
		else:
			primary = without_twin(clampi(file.get_value("play", "primary", primary), 0, 12))
		sidearm = clampi(file.get_value("play", "sidearm", sidearm), 0, 5)
		map = str(file.get_value("play", "map", map))
		character = str(file.get_value("play", "character", character))
		if not Characters.valid(character):
			character = "arona"
		shuffle = file.get_value("play", "shuffle", shuffle) == true
		pool = file.get_value("play", "pool", pool) if file.get_value("play", "pool", pool) is Array else []
		if file.has_section_key("play", "head2_health"):
			health = clampi(file.get_value("play", "head2_health"), 100, 1000)
		elif file.get_value("play", "health", 300) != 300:  # 300 は前の初期値。選んだ値だけ引き継ぐ
			health = clampi(file.get_value("play", "health"), 100, 1000)
		tough = file.get_value("play", "tough", tough) == true
		var chosen: Variant = file.get_value("play", "scales", scales)
		scales = chosen if Rules.valid_scales(chosen) else Rules.standard()
		mode = clampi(file.get_value("play", "mode", mode), 0, 2)
		var kept: Variant = file.get_value("play", "mode_pools", {})
		mode_pools = kept if kept is Dictionary else {}
		handicap = clampi(file.get_value("play", "handicap", handicap), 0, 3)
		gun_sound = clampi(file.get_value("audio", "gun_sound", gun_sound), 0, 4)
		for each: String in LEVELS:
			# 銃声の音量が1つだった頃の設定は、自分とほかの人の両方に引き継ぐ
			var old_level: Variant = file.get_value("audio", "gun_volume", LEVEL) if each.begins_with("gun") else LEVEL
			levels[each] = clampf(file.get_value("audio", "level_" + each, old_level), 0.0, 100.0)
		kill_sound = clampi(file.get_value("audio", "kill_sound", kill_sound), 0, 5)
		if file.has_section_key("audio", "bgm"):
			bgm = file.get_value("audio", "bgm") == true
			music = clampi(file.get_value("audio", "calm_music", music), 0, 2)
		else:  # 「なし」が 0 番だった頃の設定
			var old := clampi(file.get_value("audio", "music", 1), 0, 3)
			bgm = old > 0
			music = maxi(old - 1, 0)
		battle_music = file.get_value("audio", "battle_music", battle_music) == true
		music_volume = clampf(file.get_value("audio", "music_volume", music_volume), 0.0, 100.0)
		volume = file.get_value("audio", "volume", volume)
		details = file.get_value("video", "details", details) == true
		fov = file.get_value("video", "fov", fov)
		for action: String in ACTIONS:
			var saved: Variant = file.get_value("keys", action) if file.has_section_key("keys", action) else null
			if saved is Array and saved.size() == SLOTS and saved.all(func(v: Variant) -> bool: return v is int):
				binds[action] = saved
				_apply(action)
		if file.has_section("keys") and not file.has_section_key("keys", "melee"):
			_make_room()
		if file.has_section("keys") and not file.has_section_key("keys", "ammo"):
			_give_ammo_key()
		for added: String in ["ammo", "music", "scores", "ping"]:
			if file.has_section("keys") and not file.has_section_key("keys", added):
				_yield_key(added)
		if file.has_section("keys") and not file.has_section_key("keys", "streak"):
			_take_streak_key(file.get_value("keys", "mech", null))


## 2丁SMGを7番として選べた頃の番号を、いまの番号に直す。2丁SMGを選んでいた人は、同じく近距離向きのSMGになる
static func without_twin(old: int) -> int:
	return 5 if old == 7 else old - int(old > 7)


## キルストリークごとにキーがあった頃の設定を読んだとき。メカのキーを、選ぶサークルのキーとして引き継ぐ
func _take_streak_key(old: Variant) -> void:
	if old is Array and old.size() == SLOTS and old.all(func(v: Variant) -> bool: return v is int) and old != [0, 0]:
		binds.streak = old
		_apply("streak")
	_yield_key("streak")


## 後から増えた操作の初期キーを、すでに別の操作で使っていたら空ける
func _yield_key(action: String) -> void:
	for i in SLOTS:
		var code: int = binds[action][i]
		if code != 0 and binds.keys().any(func(other: String) -> bool: return other != action and code in binds[other]):
			bind_only(action, i, 0)


## 弾の種類を変える操作がなかった頃の設定を読んだとき。B は三人称から譲り受け、三人称は N へ移る。
## 自分で別の操作に B を割り当てていたら、そちらは奪わない(ammo は _yield_key が空ける)
func _give_ammo_key() -> void:
	var i: int = binds.third_person.find(KEY_B)
	if i < 0:
		return
	var taken := binds.values().any(func(codes: Array) -> bool: return KEY_N in codes)
	bind_only("third_person", i, 0 if taken else KEY_N)


## rules.gd の use() に渡す数
func rule() -> int:
	return health if tough else 0


func save() -> void:
	if read_only:
		return
	var file := ConfigFile.new()
	file.set_value("mouse", "sensitivity", sensitivity)
	file.set_value("video", "fov", fov)
	file.set_value("video", "details", details)
	file.set_value("play", "vault_along_movement", vault_along_movement)
	file.set_value("play", "lean_toggle", lean_toggle)
	file.set_value("play", "sprint_toggle", sprint_toggle)
	file.set_value("play", "main_gun", primary)
	file.set_value("play", "sidearm", sidearm)
	file.set_value("play", "map", map)
	file.set_value("play", "shuffle", shuffle)
	file.set_value("play", "character", character)
	file.set_value("play", "pool", pool)
	file.set_value("play", "tough", tough)
	file.set_value("play", "head2_health", health)
	file.set_value("play", "scales", scales)
	file.set_value("play", "handicap", handicap)
	file.set_value("play", "mode", mode)
	file.set_value("play", "mode_pools", mode_pools)
	file.set_value("audio", "volume", volume)
	file.set_value("audio", "gun_sound", gun_sound)
	for each: String in LEVELS:
		file.set_value("audio", "level_" + each, levels[each])
	file.set_value("audio", "kill_sound", kill_sound)
	file.set_value("audio", "bgm", bgm)
	file.set_value("audio", "calm_music", music)
	file.set_value("audio", "battle_music", battle_music)
	file.set_value("audio", "music_volume", music_volume)
	for action: String in binds:
		file.set_value("keys", action, binds[action])
	file.save(PATH)


func reset_levels() -> void:
	for each: String in LEVELS:
		levels[each] = LEVEL


# ---- キー割り当て ----

func reset_binds() -> void:
	for action: String in ACTIONS:
		var codes: Array = ACTIONS[action][1].duplicate()
		codes.resize(SLOTS)
		binds[action] = codes.map(func(v: Variant) -> int: return v if v else 0)
		_apply(action)


## 近接攻撃がなかった頃の設定を読んだとき。V は三人称から、サイドボタンはドアから譲り受ける。
## 自分で別の操作に割り当てていたら、そちらを優先する
func _make_room() -> void:
	for i in SLOTS:
		var code: int = ACTIONS.melee[1][i]
		var giver: String = ["third_person", "use"][i]
		var taken := binds.keys().filter(func(other: String) -> bool: return other != "melee" and code in binds[other])
		if taken.is_empty() or (taken == [giver] and (giver == "third_person" or KEY_F in binds.use)):
			bind("melee", i, code)
		else:
			bind_only("melee", i, 0)
	if binds.third_person == [0, 0] and not binds.values().any(func(codes: Array) -> bool: return KEY_N in codes):
		bind("third_person", 0, KEY_N)


func bind_only(action: String, index: int, code: int) -> void:
	binds[action][index] = code
	_apply(action)


## code を割り当てる。ほかの操作で使っていたら、そちらからは外す。0 なら空にする
func bind(action: String, index: int, code: int) -> void:
	if code != 0:
		for other: String in binds:
			for i in SLOTS:
				if binds[other][i] == code:
					binds[other][i] = 0
					_apply(other)
	bind_only(action, index, code)


## 押されたキーやボタンの番号。割り当てに使えないものは 0
static func code_of(event: InputEvent) -> int:
	if event is InputEventKey and event.pressed and not event.echo:
		return event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if event is InputEventMouseButton and event.pressed:
		return -event.button_index
	return 0


static func code_name(code: int) -> String:
	if code == 0:
		return "―"
	if code < 0:
		return MOUSE_NAMES.get(-code, "マウス%d" % -code)
	var key := code
	if DisplayServer.get_name() != "headless":
		key = DisplayServer.keyboard_get_keycode_from_physical(code)
	return OS.get_keycode_string(key if key != 0 else code)


## 画面の案内に出す、いちばん目の割り当て
func key_name(action: String) -> String:
	for code: int in binds[action]:
		if code != 0:
			return code_name(code)
	return "未設定"


static func _event(code: int) -> InputEvent:
	if code < 0:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = -code as MouseButton
		return mouse
	var key := InputEventKey.new()
	key.physical_keycode = code as Key
	return key


func _apply(action: String) -> void:
	InputMap.action_erase_events(action)
	for code: int in binds[action]:
		if code != 0:
			InputMap.action_add_event(action, _event(code))

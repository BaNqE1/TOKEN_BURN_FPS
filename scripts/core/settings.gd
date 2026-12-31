extends Node
## 個人設定(感度・視野角)とキー割り当て。user://settings.cfg に保存する。

const PATH := "user://settings.cfg"
const DEG_PER_COUNT := 0.022  # CSと同じ換算。CSの感度をそのまま使える

const KEYS := {
	"forward": [KEY_W], "back": [KEY_S], "left": [KEY_A], "right": [KEY_D],
	"jump": [KEY_SPACE], "sprint": [KEY_SHIFT], "crouch": [KEY_CTRL, KEY_C],
	"lean_left": [KEY_Q], "lean_right": [KEY_E],
	"third_person": [KEY_V], "reload": [KEY_R], "weapon_1": [KEY_1], "weapon_2": [KEY_2], "respawn": [KEY_T], "hitboxes": [KEY_H], "menu": [KEY_ESCAPE],
}

var sensitivity := 1.0
var vault_along_movement := true  # false なら遮蔽に対してまっすぐ越える
var lean_toggle := false  # true なら1回押すと傾いたままになる
var volume := 70.0  # 0..100
var gun_sound := 0   # 0=乾いた 1=重い 2=室内で響く
var fov := 90.0  # 水平視野角(16:9基準)


func _enter_tree() -> void:
	Input.use_accumulated_input = false
	for action in KEYS:
		InputMap.add_action(action)
		for key in KEYS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
	for item in [["ads", MOUSE_BUTTON_RIGHT], ["fire", MOUSE_BUTTON_LEFT],
			["weapon_swap", MOUSE_BUTTON_WHEEL_UP], ["weapon_swap", MOUSE_BUTTON_WHEEL_DOWN]]:
		if not InputMap.has_action(item[0]):
			InputMap.add_action(item[0])
		var mouse := InputEventMouseButton.new()
		mouse.button_index = item[1]
		InputMap.action_add_event(item[0], mouse)

	var file := ConfigFile.new()
	if file.load(PATH) == OK:
		sensitivity = file.get_value("mouse", "sensitivity", sensitivity)
		vault_along_movement = file.get_value("play", "vault_along_movement", vault_along_movement)
		lean_toggle = file.get_value("play", "lean_toggle", lean_toggle)
		gun_sound = clampi(file.get_value("audio", "gun_sound", gun_sound), 0, 2)
		volume = file.get_value("audio", "volume", volume)
		fov = file.get_value("video", "fov", fov)


func save() -> void:
	var file := ConfigFile.new()
	file.set_value("mouse", "sensitivity", sensitivity)
	file.set_value("video", "fov", fov)
	file.set_value("play", "vault_along_movement", vault_along_movement)
	file.set_value("play", "lean_toggle", lean_toggle)
	file.set_value("audio", "volume", volume)
	file.set_value("audio", "gun_sound", gun_sound)
	file.save(PATH)

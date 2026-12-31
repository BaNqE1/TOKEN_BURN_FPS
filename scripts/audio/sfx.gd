extends Node
## 音を鳴らす窓口。
## own: 自分の音・画面の音。 at: その場所から聞こえる音。reach(m)より遠いと聞こえない。

const Synth := preload("res://scripts/audio/synth.gd")
const VARIANTS := {"step": 5, "gun": 3, "pistol": 3, "magnum": 2, "shotgun": 2, "scar": 3, "smg": 3, "luger": 3, "revolver": 2, "dmr": 3, "cake": 3, "clang": 3, "pierce": 3, "bounce": 2, "impact": 3, "hit": 3, "head": 3,
	"mag_out": 3, "mag_in": 3, "bolt": 3}  # 同じ音の繰り返しに聞こえないように
const NAMES := ["gun", "pistol", "sniper", "silenced", "magnum", "shotgun", "scar", "smg", "luger", "revolver", "dmr", "swing", "cake", "clang", "pin", "throw", "bounce", "burst", "door", "locked", "draw", "hit", "head", "kill", "impact", "step", "land", "slide", "vault",
	"pierce", "mag_out", "mag_in", "bolt", "zone_open", "zone_tick", "zone_done"]

## 銃声の種類と音量の設定が効く音。消音拳銃は元から小さいので、種類は変えない
const GUNS := ["gun", "pistol", "sniper", "magnum", "shotgun", "scar", "smg", "luger", "revolver", "dmr", "silenced"]
const MUSIC := ["なし", "ゆったりした曲", "緊張感のある曲", "風と街の音"]
const MUSIC_FILES := ["", "res://audio/music/calm.res", "res://audio/music/tense.res", "res://audio/music/wind.res"]
const MUSIC_BUS := "Music"

var streams := {}
var tasks: Array[int] = []  # 裏で作り直している銃声
var log: Array = []  # テスト用: 直近に鳴らした音

var _flat: Array[AudioStreamPlayer] = []
var _placed: Array[AudioStreamPlayer3D] = []
var _music := AudioStreamPlayer.new()
var _flat_next := 0
var _placed_next := 0


func _ready() -> void:
	# 壁の向こうの音は、こもらせる
	AudioServer.add_bus()
	AudioServer.set_bus_name(1, "Muffled")
	var filter := AudioEffectLowPassFilter.new()
	filter.cutoff_hz = 1100.0
	AudioServer.add_bus_effect(1, filter)
	AudioServer.set_bus_volume_db(1, -3.0)
	AudioServer.add_bus()
	AudioServer.set_bus_name(2, MUSIC_BUS)
	_music.bus = MUSIC_BUS
	add_child(_music)
	# 全体の音割れ防止
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, limiter)

	for title: String in NAMES:
		var file := "res://audio/%s.wav" % title
		if FileAccess.file_exists(file):
			streams[title] = [AudioStreamWAV.load_from_file(file)]
			continue
		_build(title)
	for i in 16:
		var flat := AudioStreamPlayer.new()
		add_child(flat)
		_flat.append(flat)
		var placed := AudioStreamPlayer3D.new()
		placed.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED  # max_distance で一定に減る
		placed.attenuation_filter_cutoff_hz = 20500.0
		placed.panning_strength = 1.4
		add_child(placed)
		_placed.append(placed)
	apply_volume()
	play_music()


func _build(title: String) -> void:
	var made := []
	for i in VARIANTS.get(title, 1):
		var synth := Synth.new(hash(title) + i)
		if title == "kill":
			made.append(synth.kill_style(mini(Settings.kill_sound, Synth.KILLS.size() - 1)))
			continue
		if title in GUNS and title != "silenced":
			synth.style = Settings.gun_sound
		made.append(synth.call(title))
	streams[title] = made


func _replaced(title: String) -> bool:
	return FileAccess.file_exists("res://audio/%s.wav" % title)


## 設定で銃声を選び直したとき。ARをすぐ鳴らし、残りは画面を止めずに作る。置いてあるWAVが優先
func change_gun_sound() -> void:
	wait_tasks()
	for title: String in GUNS:
		if _replaced(title):
			continue
		if title == "gun":
			_build(title)
		else:
			tasks.append(WorkerThreadPool.add_task(_build.bind(title)))
	own("gun", -4.0)


func wait_tasks() -> void:
	for id in tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	tasks.clear()


func _exit_tree() -> void:
	wait_tasks()
	_music.stop()
	_music.stream = null


func change_kill_sound() -> void:
	if not _replaced("kill"):
		_build("kill")
	kill(false, 1)


## 撃破音。続けて倒すほど高くなる
func kill(head: bool, streak: int) -> void:
	if Settings.kill_sound < Synth.KILLS.size():
		own("kill", -4.0, (1.06 if head else 1.0) * pow(2.0, mini(streak - 1, 4) * 2.0 / 12.0))


func play_music() -> void:
	var file: String = MUSIC_FILES[Settings.music]
	_music.stop()
	if DisplayServer.get_name() == "headless":  # 聞く人がいない
		return
	if file == "" or not ResourceLoader.exists(file):
		return
	_music.stream = load(file)
	_music.play()


func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Settings.volume / 100.0, 0.0001)))
	AudioServer.set_bus_volume_db(2, linear_to_db(maxf(Settings.music_volume / 100.0, 0.0001)))


func _pick(title: String) -> AudioStream:
	return streams[title].pick_random()


func _note(title: String, reach: float) -> void:
	log.append([title, reach])
	if log.size() > 200:
		log.pop_front()


func _gun_db(title: String) -> float:
	return linear_to_db(maxf(Settings.gun_volume / 70.0, 0.0001)) if title in GUNS else 0.0


func own(title: String, db := 0.0, pitch := 0.0) -> void:
	var player := _flat[_flat_next]
	_flat_next = (_flat_next + 1) % _flat.size()
	player.stream = _pick(title)
	player.volume_db = db + _gun_db(title)
	player.pitch_scale = pitch if pitch > 0.0 else randf_range(0.97, 1.03)
	player.play()
	_note(title, 0.0)


func at(title: String, where: Vector3, reach: float, db := 0.0) -> AudioStreamPlayer3D:
	var player := _placed[_placed_next]
	_placed_next = (_placed_next + 1) % _placed.size()
	player.stream = _pick(title)
	player.global_position = where
	player.max_distance = reach
	player.volume_db = db + _gun_db(title)
	player.pitch_scale = randf_range(0.97, 1.03)
	player.bus = "Muffled" if behind_wall(where) else "Master"
	player.play()
	_note(title, reach)
	return player


func behind_wall(where: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, where, 1)
	return not camera.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

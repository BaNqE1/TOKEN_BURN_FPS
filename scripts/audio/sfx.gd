extends Node
## 音を鳴らす窓口。
## own: 自分の音・画面の音。 at: その場所から聞こえる音。reach(m)より遠いと聞こえない。

const Synth := preload("res://scripts/audio/synth.gd")
const VARIANTS := {"step": 5, "mech_step": 3, "shield": 3, "gun": 3, "pistol": 3, "magnum": 2, "shotgun": 2, "scar": 3, "smg": 3, "twin": 3, "blaster": 2, "slug": 2, "burn": 3, "lmg": 3, "carbine": 3, "burp": 3, "luger": 3, "revolver": 2, "dmr": 3, "cake": 3, "clang": 3, "pierce": 3, "bounce": 2, "impact": 3, "hit": 3, "head": 3,
	"mag_out": 3, "mag_in": 3, "bolt": 3, "cover": 2, "belt": 2, "uav_rotor": 2, "drone_beep": 2, "drone_gun": 3}  # 同じ音の繰り返しに聞こえないように
const NAMES := ["gun", "pistol", "sniper", "silenced", "magnum", "shotgun", "scar", "smg", "twin", "blaster", "slug", "burn", "lmg", "cannon", "carbine", "burp", "luger", "revolver", "dmr", "swing", "cake", "clang", "pin", "throw", "bounce", "burst", "door", "locked", "glass", "draw", "hit", "head", "kill", "impact", "step", "land", "slide", "vault",
	"pierce", "mag_out", "mag_in", "bolt", "cover", "belt", "zone_open", "zone_tick", "zone_done",
	"drone_up", "drone_alarm", "drone_beep", "drone_lock", "drone_gun", "drone_fall", "uav_rotor", "uav_alarm", "uav_sweep", "uav_fall", "ping", "mech_call", "mech_alarm", "mech_land", "mech_step", "shell", "shield", "shield_break"]

## 銃声の種類と音量の設定が効く音。消音拳銃は元から小さいので、種類は変えない
const GUNS := ["gun", "pistol", "sniper", "magnum", "shotgun", "scar", "smg", "twin", "blaster", "slug", "lmg", "cannon", "carbine", "burp", "luger", "revolver", "dmr", "silenced"]
const MUSIC := ["ゆったりした曲", "緊張感のある曲", "風と街の音"]
const MUSIC_FILES := ["res://audio/music/calm.res", "res://audio/music/tense.res", "res://audio/music/wind.res"]
## 戦闘の曲。1つめは試合中ずっと、2つめ(打楽器と旋律)は撃ち合いの間だけ重なる
const BATTLE_FILES := ["res://audio/music/drive.res", "res://audio/music/clash.res"]
const HOT_TIME := 7.0  # 最後の銃声から、これだけは撃ち合いが続いているとみなす(秒)
const MUSIC_BUS := "Music"

var streams := {}
var tasks: Array[int] = []  # 裏で作り直している銃声
var log: Array = []  # テスト用: 直近に鳴らした音

var _flat: Array[AudioStreamPlayer] = []
var _placed: Array[AudioStreamPlayer3D] = []
var in_match := false  # 試合のラウンド中と、その合間。match.gd が決める
var hot := 0.0         # 撃ち合いとみなす残り秒数
var battle := 0.0      # 戦闘の曲へ切り替わった度合い 0..1
var clash := 0.0       # 打楽器と旋律が重なった度合い 0..1

var _music := AudioStreamPlayer.new()
var _battle := AudioStreamPlayer.new()
var _bgm_on := false
var _layers := AudioStreamSynchronized.new()  # 2つの曲を、ずれずに進める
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
	_layers.stream_count = BATTLE_FILES.size()
	for player: AudioStreamPlayer in [_music, _battle]:
		player.bus = MUSIC_BUS
		add_child(player)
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
	sample("gun")


## 設定画面での試し聴き。撃ち合いとは数えない
func sample(title: String) -> void:
	var before := hot
	own(title, -4.0)
	hot = before


## 音量を変えたときの試し聴き。その種類の代表の音を鳴らす
func sample_level(kind: String) -> void:
	var before := hot
	var each: Array = {"gun": ["gun", -4.0], "gun_other": ["gun", -4.0], "step": ["step", -9.0], "step_other": ["step", -3.0],
		"hit": ["hit", -1.0], "reload": ["mag_in", -5.0], "gear": ["burst", -4.0], "zone": ["zone_open", -4.0]}[kind]
	own(each[0], each[1], 0.0, kind)
	hot = before


func wait_tasks() -> void:
	for id in tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	tasks.clear()


func _exit_tree() -> void:
	wait_tasks()
	for player: AudioStreamPlayer in [_music, _battle]:
		player.stop()
		player.stream = null
	for i in BATTLE_FILES.size():
		_layers.set_sync_stream(i, null)


func change_kill_sound() -> void:
	if not _replaced("kill"):
		_build("kill")
	kill(false, 1)


## 撃破音。続けて倒すほど高くなる
func kill(head: bool, streak: int) -> void:
	if Settings.kill_sound < Synth.KILLS.size():
		own("kill", -4.0, (1.06 if head else 1.0) * pow(2.0, mini(streak - 1, 4) * 2.0 / 12.0))


func play_music() -> void:
	_music.stop()
	_battle.stop()
	_bgm_on = Settings.bgm and DisplayServer.get_name() != "headless"  # headless では聞く人がいない
	if not _bgm_on:
		return
	_music.stream = load(MUSIC_FILES[Settings.music])
	_music.play()
	for i in BATTLE_FILES.size():
		_layers.set_sync_stream(i, load(BATTLE_FILES[i]))
	_battle.stream = _layers
	_battle.play()
	_mix(0.0)


func _process(delta: float) -> void:
	_mix(delta)


## 静かな曲と戦闘の曲を、場面に合わせて少しずつ入れ替える
func _mix(delta: float) -> void:
	hot = maxf(0.0, hot - delta)
	var fighting := Settings.battle_music and (in_match or hot > 0.0)
	battle = move_toward(battle, float(fighting), delta / (0.8 if fighting else 3.0))
	var heavy := fighting and hot > 0.0
	clash = move_toward(clash, float(heavy), delta / (0.35 if heavy else 2.5))
	if not _bgm_on:  # 一時停止中は playing が false になるので、別に覚えておく
		return
	_music.volume_db = _quiet(1.0 - battle)
	_music.stream_paused = battle >= 1.0
	_battle.volume_db = _quiet(battle)
	_battle.stream_paused = battle <= 0.0
	_layers.set_sync_stream_volume(1, _quiet(clash))


func _quiet(level: float) -> float:
	return linear_to_db(maxf(sin(level * PI / 2.0), 0.0001))


func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Settings.volume / 100.0, 0.0001)))
	AudioServer.set_bus_volume_db(2, linear_to_db(maxf(Settings.music_volume / 100.0, 0.0001)))


func _pick(title: String) -> AudioStream:
	return streams[title].pick_random()


func _note(title: String, reach: float) -> void:
	log.append([title, reach])
	if log.size() > 200:
		log.pop_front()


## どの音量の設定が効くか。placed は、場所のある音(ほかの人の銃と足音)
static func group(title: String, placed: bool) -> String:
	if title in GUNS:
		return "gun_other" if placed else "gun"
	if title in ["step", "land", "slide", "vault", "mech_step"]:
		return "step_other" if placed else "step"
	if title in ["hit", "head", "kill"]:
		return "hit"
	if title in ["mag_out", "mag_in", "bolt", "cover", "belt", "draw"]:
		return "reload"
	return "zone" if title.begins_with("zone_") else "gear"


func _level_db(kind: String) -> float:
	return linear_to_db(maxf(Settings.levels[kind] / Settings.LEVEL, 0.0001))


func own(title: String, db := 0.0, pitch := 0.0, kind := group(title, false)) -> void:
	var player := _flat[_flat_next]
	_flat_next = (_flat_next + 1) % _flat.size()
	player.stream = _pick(title)
	player.volume_db = db + _level_db(kind)
	player.pitch_scale = pitch if pitch > 0.0 else randf_range(0.97, 1.03)
	player.play()
	_note(title, 0.0)
	if title in GUNS:
		hot = HOT_TIME


func at(title: String, where: Vector3, reach: float, db := 0.0) -> AudioStreamPlayer3D:
	var player := _placed[_placed_next]
	_placed_next = (_placed_next + 1) % _placed.size()
	player.stream = _pick(title)
	player.global_position = where
	player.max_distance = reach
	player.volume_db = db + _level_db(group(title, true))
	player.pitch_scale = randf_range(0.97, 1.03)
	player.bus = "Muffled" if behind_wall(where) else "Master"
	player.play()
	_note(title, reach)
	# 聞こえない距離の銃声で曲が変わると、敵がいると分かってしまう
	var camera := get_viewport().get_camera_3d()
	if (title in GUNS or title in ["burst", "shell"]) and camera and camera.global_position.distance_to(where) < reach:
		hot = HOT_TIME
	return player


func behind_wall(where: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, where, 1 | 8)
	return not camera.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

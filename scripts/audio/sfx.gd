extends Node
## 音を鳴らす窓口。
## own: 自分の音・画面の音。 at: その場所から聞こえる音。reach(m)より遠いと聞こえない。

const Synth := preload("res://scripts/audio/synth.gd")
const VARIANTS := {"step": 5, "gun": 3, "pistol": 3, "magnum": 2, "shotgun": 2, "scar": 3, "smg": 3, "luger": 3, "revolver": 2, "dmr": 3, "cake": 3, "clang": 3, "bounce": 2, "impact": 3, "hit": 3, "head": 3,
	"mag_out": 3, "mag_in": 3, "bolt": 3}  # 同じ音の繰り返しに聞こえないように
const NAMES := ["gun", "pistol", "sniper", "silenced", "magnum", "shotgun", "scar", "smg", "luger", "revolver", "dmr", "swing", "cake", "clang", "pin", "throw", "bounce", "burst", "door", "locked", "draw", "hit", "head", "kill", "impact", "step", "land", "slide", "vault",
	"mag_out", "mag_in", "bolt", "zone_open", "zone_tick", "zone_done"]

var streams := {}
var log: Array = []  # テスト用: 直近に鳴らした音

var _flat: Array[AudioStreamPlayer] = []
var _placed: Array[AudioStreamPlayer3D] = []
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


func _build(title: String) -> void:
	streams[title] = []
	for i in VARIANTS.get(title, 1):
		var synth := Synth.new(hash(title) + i)
		streams[title].append(synth.gun(Settings.gun_sound) if title == "gun" else synth.call(title))


## 設定で銃声を選び直したとき。gun.wav を置いていればそちらが優先
func change_gun_sound() -> void:
	if not FileAccess.file_exists("res://audio/gun.wav"):
		_build("gun")
	own("gun", -4.0)


func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Settings.volume / 100.0, 0.0001)))


func _pick(title: String) -> AudioStream:
	return streams[title].pick_random()


func _note(title: String, reach: float) -> void:
	log.append([title, reach])
	if log.size() > 200:
		log.pop_front()


func own(title: String, db := 0.0) -> void:
	var player := _flat[_flat_next]
	_flat_next = (_flat_next + 1) % _flat.size()
	player.stream = _pick(title)
	player.volume_db = db
	player.pitch_scale = randf_range(0.97, 1.03)
	player.play()
	_note(title, 0.0)


func at(title: String, where: Vector3, reach: float, db := 0.0) -> AudioStreamPlayer3D:
	var player := _placed[_placed_next]
	_placed_next = (_placed_next + 1) % _placed.size()
	player.stream = _pick(title)
	player.global_position = where
	player.max_distance = reach
	player.volume_db = db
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

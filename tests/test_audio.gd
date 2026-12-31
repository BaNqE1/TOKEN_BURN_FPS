extends "res://tests/test_movement.gd"
## 音のテスト。中身があるか、動き方どおりに鳴るか、壁と距離が効くか。

const BodySounds := preload("res://scripts/audio/body_sounds.gd")


func _run() -> void:
	for title: String in Sfx.NAMES:
		var stream: AudioStreamWAV = Sfx.streams[title][0]
		var peak := 0
		var total := 0.0
		var n := stream.data.size() / 2
		for i in range(0, n):
			var v := absi(stream.data.decode_s16(i * 2))
			peak = maxi(peak, v)
			total += float(v) * v
		var loud := sqrt(total / n) / 32768.0
		check("音がある: " + title, peak > 10000 and peak < 32767 and loud > 0.01,
				"%.2f秒 最大%.2f 平均%.3f" % [stream.get_length(), peak / 32768.0, loud])

	# ---- 選べる銃声、撃破音、背景音
	var sizes := []
	for i in Sfx.Synth.STYLES.size():
		var synth := Sfx.Synth.new(5)
		synth.style = i
		sizes.append(_loud(synth.gun()))
	check("最初の銃声は、以前の音よりはっきり小さい", sizes[0] < sizes[4] * 0.75, str(sizes.map(func(v: float) -> String: return "%.3f" % v)))
	check("銃声の種類は、どれも鳴る", sizes.all(func(v: float) -> bool: return v > 0.02))
	for i in Sfx.Synth.KILLS.size():
		check("撃破音がある: " + Sfx.Synth.KILLS[i], _loud(Sfx.Synth.new(5).kill_style(i)) > 0.02)
	for file: String in Sfx.MUSIC_FILES + Sfx.BATTLE_FILES:
		var music: AudioStreamWAV = load(file)
		check("背景音は繰り返す: " + file.get_file(), music.loop_mode == AudioStreamWAV.LOOP_FORWARD and music.get_length() > 30.0
				and absf(music.loop_end - music.get_length() * music.mix_rate) < 2.0, "%.1f秒" % music.get_length())
	check("戦闘の2つの曲は同じ長さ", load(Sfx.BATTLE_FILES[0]).loop_end == load(Sfx.BATTLE_FILES[1]).loop_end)

	# ---- 場面に合わせた曲の切り替え
	Sfx.set_process(false)
	Sfx.hot = 0.0
	Sfx._mix(10.0)
	check("ふだんは静かな曲", Sfx.battle == 0.0 and Sfx.clash == 0.0)
	Sfx.sample("gun")
	check("設定の試し聴きでは変わらない", Sfx.hot == 0.0)
	var ear: Vector3 = get_viewport().get_camera_3d().global_position
	Sfx.at("silenced", ear + Vector3(40, 0, 0), 20.0)
	check("聞こえない銃声では変わらない", Sfx.hot == 0.0)
	Sfx.in_match = true
	Sfx._mix(1.0)
	check("試合中は戦闘の曲。打楽器はまだ", Sfx.battle == 1.0 and Sfx.clash == 0.0)
	Sfx.at("gun", ear + Vector3(5, 0, 0), 90.0)
	Sfx._mix(0.5)
	check("撃ち合うと打楽器と旋律が重なる", Sfx.clash == 1.0)
	Settings.battle_music = false
	Sfx._mix(3.0)
	check("戦闘の曲は切れる", Sfx.battle == 0.0 and Sfx.clash == 0.0)
	Settings.battle_music = true
	Sfx.in_match = false
	Sfx.hot = 0.0
	Sfx._mix(3.0)
	check("終わると静かな曲へ戻る", Sfx.battle == 0.0)
	Sfx.set_process(true)
	# ---- 種類ごとの音量
	check("どの音にも、音量の種類がある", Sfx.NAMES.all(func(t: String) -> bool: return Settings.LEVELS.has(Sfx.group(t, true)) and Settings.LEVELS.has(Sfx.group(t, false))))
	for row: Array in [["gun", "gun", "gun_other"], ["silenced", "gun", "gun_other"], ["step", "step", "step_other"], ["slide", "step", "step_other"],
			["kill", "hit", "hit"], ["mag_in", "reload", "reload"], ["burst", "gear", "gear"], ["door", "gear", "gear"], ["zone_tick", "zone", "zone"]]:
		var loud := func(placed: bool) -> float:
			if placed:
				return Sfx.at(row[0], ear + Vector3(1, 0, 0), 20.0).volume_db
			Sfx.own(row[0])
			return Sfx._flat[posmod(Sfx._flat_next - 1, Sfx._flat.size())].volume_db
		var fine: bool = loud.call(false) == 0.0 and loud.call(true) == 0.0
		for kind: String in Settings.LEVELS:  # 1つだけ半分にして、効くべき音だけが小さくなるか
			Settings.levels[kind] = 35.0
			fine = fine and is_equal_approx(loud.call(false), linear_to_db(0.5) if kind == row[1] else 0.0)
			fine = fine and is_equal_approx(loud.call(true), linear_to_db(0.5) if kind == row[2] else 0.0)
			Settings.reset_levels()
		check("音量は、その種類の音だけに効く: " + row[0], fine)
	Settings.levels.step = 0.0
	Sfx.own("step")
	check("0 にすると聞こえない", Sfx._flat[posmod(Sfx._flat_next - 1, Sfx._flat.size())].volume_db < -75.0)
	Settings.reset_levels()
	Sfx.hot = 0.0
	for kind: String in Settings.LEVELS:
		Sfx.sample_level(kind)
	check("音量の試し聴きでは曲が変わらない", Sfx.hot == 0.0)
	Settings.gun_sound = 3
	Sfx.change_gun_sound()
	Sfx.wait_tasks()
	check("選び直すと、全部の銃が新しい音になる", Sfx.GUNS.all(func(t: String) -> bool: return Sfx.streams[t].size() == Sfx.VARIANTS.get(t, 1))
			and is_equal_approx(Sfx.streams.sniper[0].get_length(), 1.0))
	Settings.gun_sound = 0
	Sfx.log.clear()
	Settings.kill_sound = Sfx.Synth.KILLS.size()
	Sfx.kill(false, 1)
	check("撃破音「なし」なら鳴らない", count("kill") == 0)
	Settings.kill_sound = 0
	Sfx.kill(true, 3)
	check("撃破音が鳴る", count("kill") == 1)

	var lane := Vector3(-11, 0, 6.5)
	var east := -PI / 2
	var reaches := {}
	for row in [["ダッシュ", true, false, false], ["歩き", false, false, false], ["ADS", false, true, false], ["しゃがみ", false, false, true]]:
		await reset(lane, east)
		player.cmd.move = Vector2(0, 1)
		player.cmd.sprint = row[1]
		player.cmd.ads = row[2]
		player.cmd.crouch = row[3]
		await seconds(0.4)
		var heard := await listen(2.0)
		reaches[row[0]] = heard[1]
		check("足音: " + row[0], heard[0] >= 4 and heard[0] <= 8, "2秒で%d歩、%.0fmまで届く" % heard)
	check("速く動くほど遠くまで届く", reaches["ダッシュ"] > reaches["歩き"] and reaches["歩き"] > reaches["ADS"]
			and reaches["ADS"] > reaches["しゃがみ"], str(reaches))
	await reset(lane, east)
	check("止まっていれば無音", (await listen(1.0))[0] == 0)

	Sfx.log.clear()
	sprint()
	await seconds(0.4)
	player.cmd.crouch = true
	await seconds(0.3)
	check("スライディングの音", count("slide") == 1)
	await reset(lane, east)
	await jump()
	await seconds(0.7)
	check("着地の音", count("land") == 1)
	await reset(Vector3(0, 0, 3.8))
	player.cmd.move = Vector2(0, 1)
	await jump()
	await seconds(0.1)
	check("乗り越えの音", count("vault") == 1)

	await reset(lane, east)
	Sfx.log.clear()
	player.weapon.ammo = 5
	player.cmd.reload = true
	await ticks(1)
	player.cmd.reload = false
	await seconds(2.4)
	check("リロードの音が順に鳴る", Sfx.log.map(func(e: Array) -> String: return e[0]) == ["mag_out", "mag_in", "bolt"], str(Sfx.log))

	var camera := Camera3D.new()
	add_child(camera)
	camera.global_position = Vector3(-6, 1.6, -4)
	camera.make_current()
	await ticks(2)
	var near_sound := Sfx.at("step", Vector3(-8, 0.5, -4), 20.0)
	check("見える所の音はこもらない", near_sound.bus == "Master" and near_sound.max_distance == 20.0)
	check("壁の向こうの音はこもる", Sfx.at("step", Vector3(-2, 0.5, -4), 20.0).bus == "Muffled")


func _loud(stream: AudioStreamWAV) -> float:
	var total := 0.0
	var n := mini(4410, stream.data.size() / 2)  # 出だしの0.1秒
	for i in n:
		total += pow(stream.data.decode_s16(i * 2) / 32768.0, 2.0)
	return sqrt(total / n)


func count(title: String) -> int:
	return Sfx.log.filter(func(e: Array) -> bool: return e[0] == title).size()


## 指定秒数の足音の数と、最後の1歩が届く距離
func listen(s: float) -> Array:
	var n := 0
	var reach := 0.0
	var sounds := BodySounds.new()
	for i in roundi(s / TICK):
		await ticks(1)
		for sound: Array in sounds.update(TICK, player.velocity, player.state, player.eye_height):
			if sound[0] == "step":
				n += 1
				reach = sound[1]
	return [n, reach]

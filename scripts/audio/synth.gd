extends RefCounted
## 効果音を計算で作る。起動時に1回だけ動く。

const RATE := 44100
const STYLES := ["やわらかい(控えめ)", "重い", "室内で響く", "短く軽い", "乾いた(以前の音)"]
const KILLS := ["ジャキン(刃)", "ガキン(重い金属)", "シャキーン(高く光る)", "ズバッ(斬撃)", "ピロン(以前の音)"]
const DRY := 4  # STYLES で、手を加えない番号

var style := DRY  # 銃声だけに使う
var _rng := RandomNumberGenerator.new()


func _init(seed_value := 1) -> void:
	_rng.seed = seed_value


func _blank(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	return out


## 雑音の減衰。low/high はおおよその通す範囲(Hz)
func _noise(out: PackedFloat32Array, at: float, level: float, decay: float, high: float,
		low := 0.0, attack := 0.0005) -> void:
	var a := 1.0 - exp(-TAU * high / RATE)
	var b := 1.0 - exp(-TAU * low / RATE)
	var smooth := 0.0
	var base := 0.0
	var gain := level * sqrt(RATE / (2.0 * high)) if high < RATE / 4.0 else level
	for i in range(int(at * RATE), out.size()):
		var t := float(i) / RATE - at
		var envelope := exp(-t * decay)
		if envelope < 0.0005:
			break
		smooth += (_rng.randf_range(-1, 1) - smooth) * a
		base += (smooth - base) * b
		out[i] += (smooth - base) * gain * envelope * minf(1.0, t / attack)


## 音程のない音の層。low..high(Hz)だけを通した雑音を、大きさをそろえてから減衰させる。
## 銃声や打撃は、正弦波を使うと太鼓や電子音に聞こえるので、これを重ねて作る
func _band(out: PackedFloat32Array, at: float, level: float, decay: float, low: float,
		high: float, attack := 0.0003) -> void:
	var first := int(at * RATE)
	var count := mini(out.size() - first, int(7.0 / decay * RATE))
	if count <= 0:
		return
	var a := 1.0 - exp(-TAU * high / RATE)
	var b := 1.0 - exp(-TAU * low / RATE)
	var l1 := 0.0
	var l2 := 0.0
	var h1 := 0.0
	var h2 := 0.0
	var raw := PackedFloat32Array()
	raw.resize(count)
	var power := 0.0
	for i in range(-300, count):  # フィルターが落ち着くまで空回しする
		l1 += (_rng.randf_range(-1, 1) - l1) * a
		l2 += (l1 - l2) * a
		h1 += (l2 - h1) * b
		var x := l2 - h1
		h2 += (x - h2) * b
		x -= h2
		if i >= 0:
			raw[i] = x
			power += x * x
	var gain := level / sqrt(power / count + 0.0000001)
	var fall := exp(-decay / RATE)
	var envelope := 1.0
	var rise := maxf(1.0, attack * RATE)
	for i in count:
		out[first + i] += raw[i] * gain * envelope * minf(1.0, i / rise)
		envelope *= fall


## 壁からの跳ね返り。遅れて、少しこもって返ってくる
func _reflect(out: PackedFloat32Array, taps: Array) -> void:
	var dry := out.duplicate()
	for tap: Array in taps:  # [遅れ(秒), 大きさ]
		var shift := int(tap[0] * RATE)
		var smooth := 0.0
		for i in range(shift, out.size()):
			smooth += (dry[i - shift] - smooth) * 0.35
			out[i] += smooth * tap[1]


## 高さが from から to(Hz)へ下がる音
func _tone(out: PackedFloat32Array, at: float, level: float, decay: float, from: float,
		to := 0.0, glide := 30.0) -> void:
	if to <= 0.0:
		to = from
	var phase := 0.0
	for i in range(int(at * RATE), out.size()):
		var t := float(i) / RATE - at
		var envelope := exp(-t * decay)
		if envelope < 0.0005:
			break
		phase += TAU * (to + (from - to) * exp(-t * glide)) / RATE
		out[i] += sin(phase) * level * envelope * minf(1.0, t / 0.001)


## 1次の低域通過。後の処理で何度も使う
func _low(from: PackedFloat32Array, high: float) -> PackedFloat32Array:
	var out := from.duplicate()
	var a := 1.0 - exp(-TAU * high / RATE)
	var smooth := 0.0
	for i in out.size():
		smooth += (out[i] - smooth) * a
		out[i] = smooth
	return out


## できあがった銃声の性格を変える。どの銃にも同じように効くので、銃どうしの違いは残る
func _restyle(dry: PackedFloat32Array) -> PackedFloat32Array:
	var out := dry
	match style:
		0:  # やわらかい: 耳に刺さる高い所と、鋭い立ち上がりを丸める
			out = _low(_low(dry, 2400.0), 5000.0)
			for i in 90:
				out[i] *= (i + 1) / 90.0
		1:  # 重い: 高い所を抑え、低い所を足す
			var body := _low(dry, 2200.0)
			var deep := _low(_low(dry, 170.0), 170.0)
			for i in dry.size():
				out[i] = body[i] + deep[i] * 2.6 + dry[i] * 0.2
		2:  # 室内で響く: 壁からの跳ね返りを重ね、尾を引かせる
			out = _low(dry, 7000.0)
			out.resize(dry.size() + int(0.35 * RATE))
			_reflect(out, [[0.009, 0.42], [0.016, 0.36], [0.027, 0.3], [0.041, 0.24], [0.063, 0.18], [0.092, 0.12], [0.14, 0.08]])
			_band(out, 0.012, 0.14, 7.5, 180.0, 2200.0, 0.01)
		3:  # 短く軽い: 響きをすぐ切る
			out = _low(dry, 5200.0)
			for i in out.size():
				out[i] *= exp(-maxf(0.0, i / float(RATE) - 0.018) * 26.0)
	return out


## 音量をそろえてWAVにする。drive が大きいほど歪んで太くなる
func _finish(out: PackedFloat32Array, peak: float, drive := 1.0) -> AudioStreamWAV:
	if style != DRY:
		out = _restyle(out)
		peak *= [0.6, 0.8, 0.75, 0.62][style]
	var top := 0.0001
	for i in out.size():
		out[i] = tanh(out[i] * drive)
		top = maxf(top, absf(out[i]))
	var data := PackedByteArray()
	data.resize(out.size() * 2)
	var fade := mini(200, out.size())
	for i in out.size():
		var value := out[i] / top * peak * minf(1.0, float(out.size() - i) / fade)
		data.encode_s16(i * 2, int(value * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream


## AR の銃声
func gun() -> AudioStreamWAV:
	var out := _blank(0.5)
	# 衝撃波: 1ミリ秒に満たない鋭い立ち上がり
	for i in 22:
		out[i] += 3.2 * (1.0 - i / 11.0)
	_band(out, 0.0, 1.5, 170.0, 2200.0, 15000.0)      # 破裂の「パッ」
	_band(out, 0.0003, 1.5, 62.0, 350.0, 3800.0)      # 発砲の本体
	_band(out, 0.001, 0.8, 44.0, 55.0, 330.0)         # 腹に来る低音
	_band(out, 0.004, 0.22, 16.0, 250.0, 2600.0)      # 銃口から広がるガス
	_band(out, 0.038, 0.1, 120.0, 1800.0, 7000.0)     # ボルトの往復
	for i in out.size():
		out[i] = tanh(out[i] * 0.9) * (1.0 + 1.0 * exp(-300.0 * i / RATE))  # 頭の破裂を反響より前に出す
	_reflect(out, [[0.011, 0.24], [0.023, 0.16], [0.043, 0.1]])
	_band(out, 0.015, 0.05, 11.0, 150.0, 1500.0, 0.01)
	return _finish(out, 0.92, 1.0)


func step() -> AudioStreamWAV:
	var out := _blank(0.16)
	var pitch := _rng.randf_range(0.88, 1.12)
	_tone(out, 0.0, 0.7, 48.0, 120.0 * pitch, 62.0 * pitch)
	_noise(out, 0.0, 0.35, 60.0, 1500.0 * pitch, 150.0)
	_noise(out, _rng.randf_range(0.035, 0.055), 0.2, 70.0, 2600.0 * pitch, 400.0)
	return _finish(out, 0.8)


func land() -> AudioStreamWAV:
	var out := _blank(0.28)
	_tone(out, 0.0, 1.0, 26.0, 130.0, 46.0)
	_noise(out, 0.0, 0.5, 36.0, 1300.0, 100.0)
	_noise(out, 0.05, 0.25, 40.0, 2400.0, 300.0)
	return _finish(out, 0.9, 1.3)


func slide() -> AudioStreamWAV:
	var out := _blank(0.75)
	_noise(out, 0.0, 0.7, 4.2, 2300.0, 350.0, 0.04)
	_tone(out, 0.0, 0.35, 30.0, 110.0, 55.0)
	return _finish(out, 0.75)


func vault() -> AudioStreamWAV:
	var out := _blank(0.4)
	_noise(out, 0.0, 0.5, 22.0, 1800.0, 200.0, 0.01)
	_tone(out, 0.03, 0.6, 38.0, 150.0, 80.0)
	_noise(out, 0.14, 0.35, 16.0, 2600.0, 500.0, 0.03)
	return _finish(out, 0.75)


## 拳銃: ARより軽く短い。破裂が鋭く、低音は少ない
func pistol() -> AudioStreamWAV:
	var out := _blank(0.36)
	for i in 16:
		out[i] += 2.6 * (1.0 - i / 8.0)
	_band(out, 0.0, 1.3, 230.0, 2600.0, 15000.0)
	_band(out, 0.0003, 1.4, 90.0, 550.0, 3600.0)
	_band(out, 0.001, 0.55, 65.0, 110.0, 480.0)
	_band(out, 0.03, 0.14, 150.0, 2300.0, 8000.0)  # スライドの往復
	for i in out.size():
		out[i] = tanh(out[i] * 0.9) * (1.0 + 1.0 * exp(-320.0 * i / RATE))
	_reflect(out, [[0.011, 0.2], [0.023, 0.13], [0.043, 0.08]])
	return _finish(out, 0.85, 1.0)


## 持ち替え: 布のこすれと、握り直す音
func draw() -> AudioStreamWAV:
	var out := _blank(0.3)
	_band(out, 0.0, 0.3, 24.0, 300.0, 1800.0, 0.01)
	_clunk(out, 0.1, 0.8)
	return _finish(out, 0.65, 1.2)


## 部品どうしの重い「ガチャ」。低い胴鳴りを主役にし、少しずれて何度か当たる
func _clunk(out: PackedFloat32Array, at: float, level: float, size := 1.0) -> void:
	_band(out, at, 1.1 * level, 55.0, 130.0 * size, 480.0 * size, 0.001)
	_band(out, at, 1.0 * level, 70.0, 420.0 * size, 1500.0 * size, 0.0008)
	_band(out, at, 0.25 * level, 130.0, 1400.0 * size, 3000.0 * size, 0.0008)
	var late := at
	for i in 3:
		late += _rng.randf_range(0.011, 0.024)
		var center := _rng.randf_range(420.0, 1100.0) * size
		_band(out, late, level * _rng.randf_range(0.4, 0.7) * (1.0 - i * 0.22), 85.0, center * 0.6, center * 1.7, 0.001)


## 中の弾や部品が揺れる、細かい「チャカチャカ」
func _rattle(out: PackedFloat32Array, from: float, to: float, count: int, level: float) -> void:
	for i in count:
		var at := lerpf(from, to, (i + _rng.randf_range(0.1, 0.9)) / count)
		var center := _rng.randf_range(550.0, 1500.0)
		_band(out, at, level * _rng.randf_range(0.5, 1.0), 100.0, center * 0.6, center * 1.6, 0.001)


## 弾倉を外す: 留め具が「ガチャ」、弾を鳴らしながら抜ける
func mag_out() -> AudioStreamWAV:
	var out := _blank(0.36)
	_clunk(out, 0.0, 0.8, 1.15)
	_band(out, 0.04, 0.22, 16.0, 250.0, 1500.0, 0.015)
	_rattle(out, 0.06, 0.26, 7, 0.5)
	return _finish(out, 0.7, 1.3)


## 差し込む: 口に当たって「ガチャ」、奥で「ガコッ」と止まる
func mag_in() -> AudioStreamWAV:
	var out := _blank(0.36)
	_rattle(out, 0.0, 0.05, 3, 0.5)
	_clunk(out, 0.055, 1.3, 0.85)
	_rattle(out, 0.1, 0.24, 5, 0.38)
	return _finish(out, 0.75, 1.4)


## ボルト: 引いて「ガチャ」、戻って「ガシャッ」
func bolt() -> AudioStreamWAV:
	var out := _blank(0.4)
	_clunk(out, 0.0, 0.8, 1.1)
	_band(out, 0.015, 0.28, 24.0, 300.0, 1900.0, 0.01)
	_clunk(out, 0.095, 1.3, 0.95)
	_rattle(out, 0.13, 0.28, 6, 0.42)
	return _finish(out, 0.75, 1.4)


## 機関部のふた: 厚い鉄板が「ガコン」
func cover() -> AudioStreamWAV:
	var out := _blank(0.34)
	_clunk(out, 0.0, 0.5, 1.0)
	_clunk(out, 0.06, 1.4, 0.7)
	_band(out, 0.06, 0.5, 30.0, 110.0, 620.0)
	return _finish(out, 0.75, 1.4)


## 弾帯: つながった弾が「ジャラジャラ」と引き出され、受け口に収まる
func belt() -> AudioStreamWAV:
	var out := _blank(0.62)
	_band(out, 0.0, 0.16, 5.0, 220.0, 1300.0, 0.05)
	_rattle(out, 0.02, 0.46, 20, 0.6)
	_clunk(out, 0.47, 0.9, 0.9)
	return _finish(out, 0.7, 1.3)


## 胴体や手足: 鈍く重い当たり。銃声の頭に隠れないよう、わずかに遅らせる
func hit() -> AudioStreamWAV:
	var out := _blank(0.24)
	var at := 0.03
	_band(out, at, 1.3, 42.0, 90.0, 420.0)
	_band(out, at, 1.0, 75.0, 450.0, 1700.0)
	_band(out, at, 0.7, 210.0, 2200.0, 7000.0)
	_band(out, at + 0.018, 0.35, 45.0, 300.0, 1400.0, 0.006)
	return _finish(out, 0.85, 1.3)


## 頭: 砕ける細かい音と、湿ったつぶれる音
func head() -> AudioStreamWAV:
	var out := _blank(0.5)
	var at := 0.025
	_band(out, at, 1.5, 34.0, 70.0, 380.0)
	_band(out, at, 1.2, 130.0, 1200.0, 6000.0)
	for i in 14:  # 砕ける粒
		var late := pow(_rng.randf(), 1.6) * 0.11
		var center := _rng.randf_range(700.0, 3200.0)
		_band(out, at + 0.006 + late, _rng.randf_range(0.5, 1.1) * (1.0 - late * 5.0), 260.0, center * 0.7, center * 1.5)
	for i in 6:  # 湿った粘り
		var late := 0.035 + i * _rng.randf_range(0.02, 0.032)
		_band(out, at + late, 0.75 - i * 0.1, 48.0, 220.0, 1000.0 - i * 90.0, 0.008)
	return _finish(out, 0.95, 1.4)


# ---- 撃破音の候補 ----

## 金属の「キン」。整数倍にならない高さを重ねると、鈴や笛ではなく刃物に聞こえる
func _ring(out: PackedFloat32Array, at: float, level: float, base: float, decay: float) -> void:
	var ratios := [1.0, 1.47, 2.09, 2.56, 3.39, 4.08]
	for i in ratios.size():
		var f: float = base * ratios[i]
		if f < 15000.0:
			_tone(out, at, level * [1.0, 0.7, 0.8, 0.45, 0.4, 0.25][i], decay * (1.0 + i * 0.35), f * 1.004, f, 60.0)
			_tone(out, at, level * 0.35, decay * (1.2 + i * 0.35), f * 1.006)  # わずかにずらして、うなりを出す


func kill() -> AudioStreamWAV:
	return kill_style(0)


## 番号は KILLS の順
func kill_style(style: int) -> AudioStreamWAV:
	var out := _blank(0.9)
	match style:
		0:  # ジャキン: 刃がこすれて「ジャッ」、すぐ「キン!」
			_band(out, 0.0, 0.75, 38.0, 2600.0, 9500.0, 0.012)
			_band(out, 0.022, 0.6, 60.0, 1500.0, 6000.0, 0.004)
			_band(out, 0.06, 1.5, 230.0, 2500.0, 14000.0)
			_ring(out, 0.06, 0.34, 2350.0, 9.0)
			_tone(out, 0.06, 0.95, 22.0, 190.0, 62.0, 40.0)
		1:  # ガキン: 重い金属がかみ合う
			_band(out, 0.0, 0.9, 60.0, 500.0, 3500.0)
			_band(out, 0.05, 1.7, 90.0, 700.0, 7000.0)
			_ring(out, 0.05, 0.36, 1120.0, 11.0)
			_tone(out, 0.05, 1.4, 14.0, 150.0, 48.0, 30.0)
		2:  # シャキーン: 高く長く光る
			_band(out, 0.0, 0.5, 22.0, 4000.0, 13000.0, 0.03)
			_ring(out, 0.055, 0.32, 3150.0, 4.6)
			for i in 4:
				_tone(out, 0.075 + i * 0.045, 0.2, 9.0, [2093.0, 2637.0, 3136.0, 4186.0][i])
			_tone(out, 0.055, 0.5, 26.0, 200.0, 80.0, 40.0)
		3:  # ズバッ: 空気を裂いて、重く落ちる
			_band(out, 0.0, 1.1, 26.0, 900.0, 6500.0, 0.03)
			_band(out, 0.045, 1.6, 34.0, 250.0, 2600.0, 0.002)
			_tone(out, 0.045, 1.7, 9.0, 130.0, 38.0, 18.0)
			_ring(out, 0.05, 0.12, 2700.0, 12.0)
		_:  # ピロン: これまでの音
			_tone(out, 0.0, 0.6, 22.0, 880.0)
			_tone(out, 0.07, 0.7, 15.0, 1320.0)
			return _finish(out, 0.6)
	return _finish(out, 0.9, 1.25)


## 木の板を撃ち抜いた「バキッ」
func pierce() -> AudioStreamWAV:
	var out := _blank(0.25)
	_band(out, 0.0, 1.3, 75.0, 500.0, 3200.0)
	_band(out, 0.0, 0.9, 45.0, 180.0, 800.0)
	for i in 5:
		_band(out, 0.012 + _rng.randf() * 0.07, _rng.randf_range(0.3, 0.7), 200.0, 900.0, 4500.0)
	return _finish(out, 0.75, 1.2)


func impact() -> AudioStreamWAV:
	var out := _blank(0.12)
	_noise(out, 0.0, 0.7, 70.0, 5000.0, 500.0)
	_tone(out, 0.0, 0.3, 70.0, 420.0, 200.0)
	return _finish(out, 0.6)


func _chime(notes: Array, gap: float, decay: float) -> AudioStreamWAV:
	var out := _blank(gap * notes.size() + 0.5)
	for i in notes.size():
		_tone(out, i * gap, 0.6, decay, notes[i])
		_tone(out, i * gap, 0.15, decay * 1.5, notes[i] * 2.0)
	return _finish(out, 0.6)


func zone_open() -> AudioStreamWAV:
	return _chime([523.0, 784.0], 0.14, 7.0)


func zone_tick() -> AudioStreamWAV:
	return _chime([660.0], 0.0, 22.0)


func zone_done() -> AudioStreamWAV:
	return _chime([523.0, 659.0, 1047.0], 0.1, 6.0)


## 狙撃銃: 鋭い破裂の後に、低く長い響き
func sniper() -> AudioStreamWAV:
	var out := _blank(1.0)
	for i in 30:
		out[i] += 3.4 * (1.0 - i / 15.0)
	_band(out, 0.0, 1.5, 120.0, 1800.0, 14000.0)
	_band(out, 0.0003, 1.8, 34.0, 200.0, 2600.0)
	_band(out, 0.001, 2.0, 17.0, 45.0, 260.0)
	for i in out.size():
		out[i] = tanh(out[i] * 0.9) * (1.0 + 0.9 * exp(-250.0 * i / RATE))
	_reflect(out, [[0.014, 0.35], [0.031, 0.28], [0.058, 0.2], [0.097, 0.14], [0.15, 0.09]])
	_band(out, 0.02, 0.14, 5.5, 120.0, 1300.0, 0.02)
	return _finish(out, 0.95, 1.0)


## SCAR: ARより重く、腹に響く破裂。連射で重なるので、響きは短め
func scar() -> AudioStreamWAV:
	var out := _blank(0.5)
	for i in 26:
		out[i] += 3.0 * (1.0 - i / 13.0)
	_band(out, 0.0, 1.2, 150.0, 1700.0, 11000.0)
	_band(out, 0.0003, 1.8, 48.0, 240.0, 2300.0)
	_band(out, 0.001, 1.8, 27.0, 50.0, 270.0)
	_band(out, 0.035, 0.12, 110.0, 1500.0, 6000.0)  # ボルトの往復
	for i in out.size():
		out[i] = tanh(out[i] * 0.95) * (1.0 + 0.8 * exp(-260.0 * i / RATE))
	_reflect(out, [[0.012, 0.26], [0.027, 0.18], [0.049, 0.1]])
	return _finish(out, 0.9, 1.0)


## ユキノのAR: ARとSCARの間の重さ。こもった、締まりのある破裂
func carbine() -> AudioStreamWAV:
	var out := _blank(0.45)
	for i in 22:
		out[i] += 2.5 * (1.0 - i / 11.0)
	_band(out, 0.0, 1.0, 165.0, 1400.0, 8500.0)
	_band(out, 0.0003, 1.8, 56.0, 270.0, 2400.0)
	_band(out, 0.001, 1.4, 33.0, 52.0, 290.0)
	_band(out, 0.036, 0.14, 120.0, 1100.0, 4800.0)  # ボルトの往復
	for i in out.size():
		out[i] = tanh(out[i] * 0.95) * (1.0 + 0.8 * exp(-280.0 * i / RATE))
	_reflect(out, [[0.011, 0.22], [0.025, 0.14], [0.045, 0.08]])
	return _finish(out, 0.9, 1.0)


## ミカのSMG: 古い短機関銃らしい、丸く低い「ドゥルル」。重いボルトの往復がよく聞こえる
func burp() -> AudioStreamWAV:
	var out := _blank(0.3)
	for i in 18:
		out[i] += 1.7 * (1.0 - i / 9.0)
	_band(out, 0.0, 0.5, 220.0, 1000.0, 5000.0)
	_band(out, 0.0003, 1.6, 72.0, 240.0, 1600.0)
	_band(out, 0.001, 1.6, 44.0, 70.0, 300.0)
	_band(out, 0.028, 0.34, 95.0, 450.0, 2400.0)  # ボルトの往復
	for i in out.size():
		out[i] = tanh(out[i] * 0.95) * (1.0 + 0.6 * exp(-300.0 * i / RATE))
	_reflect(out, [[0.012, 0.2], [0.026, 0.11]])
	return _finish(out, 0.84, 1.0)


## 短機関銃: 軽く短い「タタタ」。連射が速いので、響きはすぐ消える
func smg() -> AudioStreamWAV:
	var out := _blank(0.3)
	for i in 18:
		out[i] += 2.2 * (1.0 - i / 9.0)
	_band(out, 0.0, 0.8, 210.0, 1500.0, 8000.0)
	_band(out, 0.0003, 1.7, 80.0, 330.0, 2400.0)
	_band(out, 0.001, 1.3, 48.0, 75.0, 340.0)
	_band(out, 0.024, 0.22, 140.0, 900.0, 4200.0)  # ボルトの往復
	for i in out.size():
		out[i] = tanh(out[i] * 0.95) * (1.0 + 0.7 * exp(-320.0 * i / RATE))
	_reflect(out, [[0.01, 0.2], [0.023, 0.11]])
	return _finish(out, 0.85, 1.0)


## 2丁の短機関銃: キサキのSMGより丸く、少し低い「トトト」。いちばん連射が速いので、とても短い
func twin() -> AudioStreamWAV:
	var out := _blank(0.26)
	for i in 18:
		out[i] += 1.9 * (1.0 - i / 9.0)
	_band(out, 0.0, 0.6, 230.0, 1200.0, 6000.0)
	_band(out, 0.0003, 1.7, 88.0, 280.0, 1900.0)
	_band(out, 0.001, 1.5, 54.0, 80.0, 320.0)
	_band(out, 0.02, 0.18, 150.0, 800.0, 3600.0)  # ボルトの往復
	for i in out.size():
		out[i] = tanh(out[i] * 0.95) * (1.0 + 0.7 * exp(-320.0 * i / RATE))
	_reflect(out, [[0.01, 0.18], [0.021, 0.1]])
	return _finish(out, 0.82, 1.0)


## ミチルの散弾: ツルギの銃より短く軽い「ドッ」。響きは少なく、粒の散る低いざらつきが後ろに付く
func blaster() -> AudioStreamWAV:
	var out := _blank(0.55)
	for i in 28:
		out[i] += 2.2 * (1.0 - i / 14.0)
	_band(out, 0.0, 0.7, 150.0, 900.0, 5200.0)
	_band(out, 0.0004, 1.9, 58.0, 220.0, 1500.0)
	_band(out, 0.001, 2.0, 30.0, 55.0, 260.0)
	_band(out, 0.012, 0.35, 42.0, 500.0, 2200.0, 0.006)
	for i in out.size():
		out[i] = tanh(out[i] * 1.0) * (1.0 + 0.7 * exp(-240.0 * i / RATE))
	_reflect(out, [[0.015, 0.24], [0.033, 0.15]])
	return _finish(out, 0.9, 1.0)


## 炎上スラグ: 芯の低い「ボンッ」のあとに、火の玉が「ゴォッ」と尾を引く
func slug() -> AudioStreamWAV:
	var out := _blank(0.85)
	for i in 40:
		out[i] += 2.4 * (1.0 - i / 20.0)
	_band(out, 0.0, 0.5, 130.0, 700.0, 3600.0)
	_band(out, 0.0005, 2.1, 34.0, 110.0, 800.0)
	_band(out, 0.001, 2.3, 17.0, 38.0, 170.0)
	_band(out, 0.05, 0.75, 7.5, 180.0, 1100.0, 0.07)
	for i in out.size():
		out[i] = tanh(out[i] * 1.0) * (1.0 + 0.7 * exp(-200.0 * i / RATE))
	_reflect(out, [[0.016, 0.3], [0.037, 0.2], [0.07, 0.12]])
	return _finish(out, 0.93, 1.0)


## 体が燃える音: こもった「ボッ」と、小さなはぜる音
func burn() -> AudioStreamWAV:
	var out := _blank(0.5)
	_band(out, 0.0, 1.0, 11.0, 120.0, 900.0, 0.03)
	for i in 5:
		_band(out, _rng.randf_range(0.03, 0.36), _rng.randf_range(0.3, 0.7), 260.0, 500.0, 2400.0)
	return _finish(out, 0.5, 1.0)


## ヒナの機関銃: SCARより低く太い「ドドド」。連射が速いので、低い芯だけを残して短く切る
func lmg() -> AudioStreamWAV:
	var out := _blank(0.36)
	for i in 24:
		out[i] += 2.3 * (1.0 - i / 12.0)
	_band(out, 0.0, 0.6, 190.0, 1000.0, 4800.0)
	_band(out, 0.0003, 1.7, 62.0, 190.0, 1500.0)
	_band(out, 0.001, 2.3, 36.0, 42.0, 210.0)
	_band(out, 0.026, 0.3, 105.0, 320.0, 1700.0)  # 重い遊底の往復と、弾帯が送られる音
	for i in out.size():
		out[i] = tanh(out[i] * 0.95) * (1.0 + 0.7 * exp(-260.0 * i / RATE))
	_reflect(out, [[0.012, 0.2], [0.026, 0.12]])
	return _finish(out, 0.9, 1.0)


## カリンの対戦車ライフル: 狙撃銃よりずっと低い「ドォン」。太い胴鳴りと、遠くへ転がっていく長い響き
func cannon() -> AudioStreamWAV:
	var out := _blank(1.9)
	for i in 44:
		out[i] += 2.6 * (1.0 - i / 22.0)
	_band(out, 0.0, 0.8, 110.0, 900.0, 5500.0)
	_band(out, 0.0003, 1.7, 26.0, 130.0, 1300.0)
	_band(out, 0.001, 2.6, 11.0, 30.0, 170.0)
	for i in out.size():
		out[i] = tanh(out[i] * 0.95) * (1.0 + 0.6 * exp(-180.0 * i / RATE))
	_reflect(out, [[0.021, 0.36], [0.047, 0.3], [0.089, 0.24], [0.15, 0.18], [0.24, 0.13], [0.37, 0.08]])
	_band(out, 0.04, 0.2, 2.9, 60.0, 620.0, 0.05)
	return _finish(out, 0.95, 1.0)


## ルガー: 拳銃より芯のある、短く締まった破裂
func luger() -> AudioStreamWAV:
	var out := _blank(0.45)
	for i in 20:
		out[i] += 2.7 * (1.0 - i / 10.0)
	_band(out, 0.0, 1.1, 190.0, 1700.0, 10000.0)
	_band(out, 0.0003, 1.8, 66.0, 380.0, 2600.0)
	_band(out, 0.001, 1.2, 38.0, 75.0, 380.0)
	_band(out, 0.032, 0.16, 130.0, 1200.0, 5000.0)  # 上の部品の往復
	for i in out.size():
		out[i] = tanh(out[i] * 0.92) * (1.0 + 0.8 * exp(-300.0 * i / RATE))
	_reflect(out, [[0.011, 0.24], [0.025, 0.16], [0.046, 0.08]])
	return _finish(out, 0.88, 1.0)


## 大口径の拳銃: 拳銃より低く、胸に響く破裂
func magnum() -> AudioStreamWAV:
	var out := _blank(0.55)
	for i in 22:
		out[i] += 3.0 * (1.0 - i / 11.0)
	_band(out, 0.0, 1.3, 170.0, 2000.0, 14000.0)
	_band(out, 0.0003, 1.7, 55.0, 320.0, 2900.0)
	_band(out, 0.001, 1.4, 30.0, 60.0, 330.0)
	_band(out, 0.04, 0.14, 130.0, 1800.0, 7000.0)  # スライドの往復
	for i in out.size():
		out[i] = tanh(out[i] * 0.9) * (1.0 + 0.9 * exp(-280.0 * i / RATE))
	_reflect(out, [[0.012, 0.28], [0.026, 0.2], [0.05, 0.13]])
	return _finish(out, 0.9, 1.0)


## ショットガン: 太く重い「ドンッ」。高い音は少なく、低い響きが残る
func shotgun() -> AudioStreamWAV:
	var out := _blank(0.8)
	for i in 36:
		out[i] += 2.6 * (1.0 - i / 18.0)
	_band(out, 0.0, 1.0, 110.0, 1500.0, 9000.0)
	_band(out, 0.0004, 1.9, 38.0, 180.0, 1900.0)
	_band(out, 0.001, 2.4, 20.0, 40.0, 220.0)
	for i in out.size():
		out[i] = tanh(out[i] * 1.0) * (1.0 + 0.8 * exp(-220.0 * i / RATE))
	_reflect(out, [[0.013, 0.34], [0.029, 0.25], [0.054, 0.17], [0.09, 0.1]])
	return _finish(out, 0.95, 1.0)


## 消音拳銃: こもった「プシュ」と、スライドの音
func silenced() -> AudioStreamWAV:
	var out := _blank(0.24)
	_band(out, 0.0, 1.0, 75.0, 250.0, 1500.0, 0.0015)
	_band(out, 0.001, 0.45, 48.0, 1500.0, 4500.0, 0.003)
	_clunk(out, 0.03, 0.4, 1.4)
	return _finish(out, 0.5, 1.0)


## 盾に当たった音: 厚い金属の「ガン」。音程が一つに聞こえないように、ずれた高さを重ねる
func clang() -> AudioStreamWAV:
	var out := _blank(0.45)
	_band(out, 0.0, 1.4, 90.0, 900.0, 6000.0)
	_band(out, 0.0, 1.2, 30.0, 140.0, 600.0)
	for freq: float in [412.0, 687.0, 1093.0, 1571.0]:
		var f := freq * _rng.randf_range(0.95, 1.05)
		_tone(out, 0.0, 0.16, 13.0 + f / 110.0, f, f * 0.995)
	return _finish(out, 0.8, 1.4)


## ピンを抜く
func pin() -> AudioStreamWAV:
	var out := _blank(0.3)
	_band(out, 0.0, 0.7, 70.0, 1300.0, 5000.0, 0.001)
	_band(out, 0.09, 0.9, 60.0, 900.0, 4200.0, 0.001)
	_tone(out, 0.09, 0.12, 26.0, 2100.0, 2050.0)
	return _finish(out, 0.5)


func throw() -> AudioStreamWAV:
	var out := _blank(0.3)
	_noise(out, 0.0, 0.7, 14.0, 1700.0, 300.0, 0.05)
	return _finish(out, 0.5)


## 毛玉が跳ねる「ぽふっ」に、金具の音が少し混じる
func bounce() -> AudioStreamWAV:
	var out := _blank(0.2)
	_band(out, 0.0, 1.2, 45.0, 90.0, 420.0, 0.002)
	_band(out, 0.006, 0.25, 90.0, 1200.0, 3600.0, 0.001)
	return _finish(out, 0.6)


func burst() -> AudioStreamWAV:
	var out := _blank(1.3)
	_band(out, 0.0, 1.7, 55.0, 700.0, 9000.0)
	_band(out, 0.001, 2.0, 15.0, 90.0, 900.0)
	_band(out, 0.002, 2.4, 9.0, 32.0, 170.0)
	for i in out.size():
		out[i] = tanh(out[i])
	_reflect(out, [[0.019, 0.35], [0.043, 0.26], [0.081, 0.18], [0.13, 0.11]])
	_band(out, 0.03, 0.16, 4.0, 90.0, 1100.0, 0.03)
	return _finish(out, 0.95, 1.1)


## ドアやせり上がる壁: レールを滑って止まる
func door() -> AudioStreamWAV:
	var out := _blank(0.5)
	_clunk(out, 0.0, 0.5, 0.9)
	_noise(out, 0.03, 0.4, 5.0, 900.0, 150.0, 0.04)
	_clunk(out, 0.29, 1.0, 0.7)
	return _finish(out, 0.7, 1.2)


## 窓が割れる音: 割れる瞬間の「パン」と、ばらばらに落ちる高い破片
func glass() -> AudioStreamWAV:
	var out := _blank(0.9)
	_band(out, 0.0, 1.5, 45.0, 1800.0, 9000.0)
	_band(out, 0.0, 0.7, 30.0, 300.0, 1200.0)
	_band(out, 0.02, 0.6, 9.0, 3500.0, 11000.0)
	for i in 22:
		var at := 0.03 + 0.5 * pow(_rng.randf(), 1.4)
		var f := _rng.randf_range(2300.0, 6800.0)
		_tone(out, at, 0.16 * (1.0 - at), _rng.randf_range(28.0, 60.0), f, f * 0.99)
		_band(out, at, 0.25 * (1.0 - at), 110.0, 3000.0, 9000.0)
	return _finish(out, 0.75, 1.2)


func locked() -> AudioStreamWAV:
	var out := _blank(0.25)
	_clunk(out, 0.0, 0.7, 1.2)
	_clunk(out, 0.09, 0.5, 1.2)
	return _finish(out, 0.5)


## リボルバー: 太く短い破裂。スライドがないので、機械の音は混ざらない
func revolver() -> AudioStreamWAV:
	var out := _blank(0.6)
	for i in 28:
		out[i] += 3.2 * (1.0 - i / 14.0)
	_band(out, 0.0, 1.5, 150.0, 1500.0, 12000.0)
	_band(out, 0.0003, 1.7, 52.0, 260.0, 2800.0)
	_band(out, 0.001, 1.6, 26.0, 60.0, 300.0)
	for i in out.size():
		out[i] = tanh(out[i] * 0.9) * (1.0 + 1.0 * exp(-280.0 * i / RATE))
	_reflect(out, [[0.012, 0.3], [0.026, 0.22], [0.05, 0.14], [0.08, 0.08]])
	return _finish(out, 0.92, 1.0)


## DMR: SCARより鋭く、狙撃銃より短い
func dmr() -> AudioStreamWAV:
	var out := _blank(0.6)
	for i in 26:
		out[i] += 3.3 * (1.0 - i / 13.0)
	_band(out, 0.0, 1.5, 140.0, 2000.0, 14000.0)
	_band(out, 0.0003, 1.7, 44.0, 260.0, 3000.0)
	_band(out, 0.001, 1.5, 24.0, 55.0, 290.0)
	_band(out, 0.04, 0.13, 110.0, 1700.0, 6500.0)
	for i in out.size():
		out[i] = tanh(out[i] * 0.9) * (1.0 + 0.9 * exp(-270.0 * i / RATE))
	_reflect(out, [[0.013, 0.28], [0.028, 0.2], [0.053, 0.13], [0.088, 0.08]])
	return _finish(out, 0.93, 1.0)


## 振り回す風切り音
func swing() -> AudioStreamWAV:
	var out := _blank(0.28)
	_band(out, 0.0, 0.9, 16.0, 250.0, 1500.0, 0.06)
	_band(out, 0.03, 0.4, 24.0, 900.0, 3200.0, 0.05)
	return _finish(out, 0.6)


## ロールケーキが当たった: やわらかいのに重い「ボフッ」
func cake() -> AudioStreamWAV:
	var out := _blank(0.35)
	_band(out, 0.0, 1.6, 24.0, 60.0, 260.0, 0.002)
	_band(out, 0.0, 0.9, 40.0, 250.0, 900.0, 0.002)
	_band(out, 0.02, 0.35, 30.0, 500.0, 2200.0, 0.01)
	return _finish(out, 0.9, 1.4)


## ドローンの「ポコポコ」。丸くて低めの音を、高さを変えて4つ
func drone_beep() -> AudioStreamWAV:
	var out := _blank(0.34)
	var notes := [440.0, 554.0, 440.0, 659.0] if _rng.randf() < 0.5 else [554.0, 440.0, 659.0, 494.0]
	for i in notes.size():
		_soft(out, i * 0.075, 0.07, notes[i])
	return _finish(out, 0.34)


## 角のない、やわらかい電子音。ふくらむように始まり、すっと消える
func _soft(out: PackedFloat32Array, at: float, time: float, pitch: float, level := 0.6) -> void:
	for i in int(time * RATE):
		var t := i / float(RATE)
		var edge := minf(1.0, t / 0.012) * pow(1.0 - t / time, 0.8)
		var x := TAU * pitch * t
		var n := int(at * RATE) + i
		if n < out.size():
			out[n] += (sin(x) + sin(x * 2.0) * 0.12) * level * edge


## 始まりと終わりがはっきりした電子音。角ばった波に近づけて、機械らしくする
func _blip(out: PackedFloat32Array, at: float, time: float, pitch: float, level := 0.6) -> void:
	for i in int(time * RATE):
		var t := i / float(RATE)
		var edge := minf(1.0, minf(t, time - t) / 0.004)
		var x := TAU * pitch * t
		var n := int(at * RATE) + i
		if n < out.size():
			out[n] += (sin(x) + sin(x * 3.0) * 0.22 + sin(x * 5.0) * 0.08) * level * edge


## ドローンに狙いを付けられた合図。だんだん詰まって高くなる
func drone_lock() -> AudioStreamWAV:
	var out := _blank(0.62)
	for row: Array in [[0.0, 587.0], [0.15, 659.0], [0.28, 740.0], [0.38, 831.0], [0.46, 932.0], [0.53, 932.0]]:
		_soft(out, row[0], 0.07, row[1])
	return _finish(out, 0.5)


func drone_gun() -> AudioStreamWAV:
	var out := _blank(0.2)
	_tone(out, 0.0, 0.7, 30.0, 760.0 * _rng.randf_range(0.95, 1.05), 210.0, 45.0)
	_band(out, 0.0, 0.7, 55.0, 250.0, 1800.0)
	return _finish(out, 0.48)


## プロペラが回り出し、電子音が上がる
func drone_up() -> AudioStreamWAV:
	var out := _blank(0.9)
	_band(out, 0.0, 0.5, 3.5, 180.0, 900.0, 0.25)
	for i in 4:
		_soft(out, 0.1 + i * 0.11, 0.11, [392.0, 494.0, 587.0, 784.0][i], 0.5)
	return _finish(out, 0.6)


## 敵のドローンが動き出した知らせ。メカの警報より軽く、やわらかい
func drone_alarm() -> AudioStreamWAV:
	var out := _blank(1.0)
	for i in 3:
		_soft(out, i * 0.3, 0.13, 659.0)
		_soft(out, i * 0.3 + 0.13, 0.13, 494.0)
	return _finish(out, 0.6, 1.3)


## 壊れて落ちる。電子音が下がり、部品が散る
func drone_fall() -> AudioStreamWAV:
	var out := _blank(0.9)
	_band(out, 0.0, 1.4, 12.0, 100.0, 1600.0)
	_tone(out, 0.03, 0.6, 5.0, 880.0, 150.0, 5.0)
	_clunk(out, 0.3, 0.8, 1.2)
	_clunk(out, 0.44, 0.5, 0.9)
	return _finish(out, 0.8, 1.3)


# ---- UAVとPING ----

## ヘリの羽根の音。続けて鳴らすと、途切れずにつながる
func uav_rotor() -> AudioStreamWAV:
	var out := _blank(1.0)
	for i in 9:
		_band(out, i * 0.1, 0.9, 26.0, 45.0, 260.0, 0.012)
		_band(out, i * 0.1 + 0.01, 0.22, 40.0, 500.0, 1800.0, 0.006)
	return _finish(out, 0.6)


## 敵のUAVが来た知らせ。低くうなってから、電子音が2つ
func uav_alarm() -> AudioStreamWAV:
	var out := _blank(1.1)
	_tone(out, 0.0, 0.7, 2.6, 196.0, 392.0, 4.0)
	_blip(out, 0.5, 0.12, 880.0)
	_blip(out, 0.72, 0.2, 660.0)
	return _finish(out, 0.6, 1.3)


## 敵の位置を探った合図。自分の画面だけで、小さく鳴る
func uav_sweep() -> AudioStreamWAV:
	var out := _blank(0.35)
	_tone(out, 0.0, 0.6, 14.0, 1400.0, 1150.0, 6.0)
	return _finish(out, 0.5)


## 撃ち落とされた爆発
func uav_fall() -> AudioStreamWAV:
	var out := _blank(1.4)
	_band(out, 0.0, 1.5, 5.0, 40.0, 900.0)
	_noise(out, 0.0, 0.8, 9.0, 3200.0, 300.0)
	_clunk(out, 0.35, 0.6, 0.7)
	_clunk(out, 0.55, 0.4, 0.9)
	return _finish(out, 0.9, 1.6)


## 味方のPING。澄んだ音を2つ、続けて上げる
func ping() -> AudioStreamWAV:
	var out := _blank(0.5)
	_tone(out, 0.0, 0.7, 12.0, 1318.5)
	_tone(out, 0.085, 0.8, 9.0, 1975.5)
	_tone(out, 0.085, 0.2, 14.0, 3951.0)
	return _finish(out, 0.55)


# ---- メカ ----

## 上から降ってくる風切り音
func mech_call() -> AudioStreamWAV:
	var out := _blank(0.9)
	_tone(out, 0.0, 0.5, 2.2, 1500.0, 220.0, 3.2)
	_noise(out, 0.0, 0.5, 2.0, 2600.0, 500.0, 0.3)
	return _finish(out, 0.55)


## 敵が呼んだときの警報。低い音と高い音を3回
func mech_alarm() -> AudioStreamWAV:
	var out := _blank(1.1)
	for i in 3:
		_tone(out, i * 0.32, 0.6, 9.0, 620.0)
		_tone(out, i * 0.32, 0.3, 9.0, 1240.0)
		_tone(out, i * 0.32 + 0.14, 0.6, 9.0, 465.0)
		_tone(out, i * 0.32 + 0.14, 0.3, 9.0, 930.0)
	return _finish(out, 0.6, 1.6)


func mech_land() -> AudioStreamWAV:
	var out := _blank(0.8)
	_tone(out, 0.0, 1.4, 9.0, 120.0, 38.0, 18.0)
	_band(out, 0.0, 1.2, 16.0, 80.0, 900.0)
	_clunk(out, 0.02, 1.2, 1.6)
	_clunk(out, 0.18, 0.7, 1.2)
	return _finish(out, 0.9, 1.3)


func mech_step() -> AudioStreamWAV:
	var out := _blank(0.25)
	_tone(out, 0.0, 1.0, 26.0, 95.0, 50.0)
	_clunk(out, 0.012, 0.5, 1.3)
	return _finish(out, 0.6)


## 榴弾を撃つ「ボンッ」
func shell() -> AudioStreamWAV:
	var out := _blank(0.5)
	_tone(out, 0.0, 1.5, 16.0, 190.0, 55.0, 26.0)
	_band(out, 0.0, 1.3, 30.0, 150.0, 1500.0)
	_clunk(out, 0.12, 0.5, 1.0)
	return _finish(out, 0.85, 1.4)


## シールドが弾を受けた音
func shield() -> AudioStreamWAV:
	var out := _blank(0.22)
	_ring(out, 0.0, 0.8, _rng.randf_range(760.0, 860.0), 26.0)
	_band(out, 0.0, 0.5, 60.0, 900.0, 4200.0)
	return _finish(out, 0.5)


func shield_break() -> AudioStreamWAV:
	var out := _blank(1.0)
	_band(out, 0.0, 1.5, 12.0, 120.0, 1600.0)
	_tone(out, 0.0, 0.7, 5.0, 900.0, 110.0, 7.0)
	_rattle(out, 0.06, 0.5, 9, 0.5)
	return _finish(out, 0.85, 1.2)

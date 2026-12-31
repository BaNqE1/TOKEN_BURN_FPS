extends Node
## 対戦の進行。ラウンド、得点、時計、制圧の勝敗はホストが決め、参加側は届いた結果に従う。
## 命中は撃った側の画面で決まる。撃った側が相手の残り体力を数え、倒したらホストへ知らせる。
## 番号は 0=ホスト 1=参加側。

const Rules := preload("res://scripts/match/rules.gd")
const Maps := preload("res://scripts/map/maps.gd")
const MatchConfig := preload("res://scripts/match/match_config.gd")

enum Phase { IDLE, FREEZE, LIVE, OVER, DONE }

signal phase_changed(phase: Phase)
signal round_ended(winner: int, reason: String)  # winner: 0 / 1、引き分けは -1

const REASONS := {"kill": "撃破", "zone": "エリアを制圧", "time": "時間切れ", "both": "相打ち"}
const ZONE_EVERY := 6  # 制圧の状態は毎秒20回送る

var config: MatchConfig = preload("res://data/match.tres")
var phase := Phase.IDLE
var round_id := 0
var score := [0, 0]
var time_left := 0.0
var last_winner := -1
var last_reason := ""

var _main: Node
var _wait := 0.0
var _kills := [false, false]  # このラウンドで、その人が相手を倒したか
var _decide := 0.0            # 0より大きい間は、相打ちの知らせを待っている
var _tick := 0


func setup(main: Node) -> void:
	_main = main
	Net.event_received.connect(_on_event)


func me() -> int:
	return 0 if Net.is_host else 1


func running() -> bool:
	return phase != Phase.IDLE


## 弾が当たるのは、撃ち合いの間だけ
func hittable() -> bool:
	return phase == Phase.LIVE


func begin() -> void:
	round_id = 0
	score = [0, 0]
	_set_phase(Phase.FREEZE)
	_main.player.frozen = true
	time_left = config.round_time
	# 参加側はホストの合図を待つ。ホストは、同時に動き出せるよう ping を測ってから始める
	_wait = 1.2 if Net.is_host else INF


func stop() -> void:
	phase = Phase.IDLE
	_main.player.frozen = false


## 試合が終わった後の「もう一度」。どちらが押してもよい
func rematch() -> void:
	if phase != Phase.DONE:
		return
	if Net.is_host:
		begin()
	else:
		Net.send_event("again", [round_id])


# ---- ホストが決めること ----

func _start_round(freeze: float) -> void:
	var which: String = _main.next_map()
	if round_id > 0 and which != _main.map_name:
		freeze = config.map_freeze_time
	var data := [round_id + 1, freeze, score[0], score[1], which, Settings.tough]
	Net.send_event("start", data)
	_apply_start(data[0], freeze, which, Settings.tough)


func _end_round(winner: int, reason: String) -> void:
	if winner >= 0:
		score[winner] += 1
	Net.send_event("end", [round_id, winner, reason, score[0], score[1]])
	_apply_end(winner, reason)


## 倒した知らせ。相手も同時に倒していないか、通信の往復ぶんだけ待って決める
func _record_kill(who: int) -> void:
	if phase not in [Phase.FREEZE, Phase.LIVE] or _kills[who]:
		return
	_kills[who] = true
	if _kills[0] and _kills[1]:
		_end_round(-1, "both")
	elif _decide <= 0.0:
		_decide = clampf(Net.ping_ms / 1000.0 + 0.08, 0.1, 0.4)


func _host_tick(delta: float) -> void:
	if phase == Phase.OVER:
		_wait -= delta
		if _wait <= 0.0:
			_start_round(config.freeze_time)
	if phase != Phase.LIVE:
		return
	if _decide > 0.0:
		_decide -= delta
		if _decide <= 0.0:
			_end_round(0 if _kills[0] else 1, "kill")
		return
	var zone: Node3D = _main.map.zone
	if zone:
		zone.tick(delta, [_main.player.global_position, _main.remote.global_position])
		_tick += 1
		if zone.winner >= 0:
			_end_round(zone.winner, "zone")
			return
		if zone.open() and _tick % ZONE_EVERY == 0:
			Net.send_event("zone", [round_id, zone.time, zone.progress[0], zone.progress[1],
					zone.where[0], zone.where[1]], false)
	if time_left <= 0.0:
		_end_round(-1, "time")


# ---- 両方で起きること ----

func _physics_process(delta: float) -> void:
	if phase == Phase.IDLE:
		return
	if phase == Phase.FREEZE:
		_wait -= delta
		if _wait <= 0.0 and round_id == 0:
			_start_round(config.first_freeze_time)
		elif _wait <= 0.0:
			_main.player.frozen = false
			_set_phase(Phase.LIVE)
	elif phase == Phase.LIVE:
		time_left = maxf(0.0, time_left - delta)
	if Net.is_host:
		_host_tick(delta)


func _set_phase(next: Phase) -> void:
	phase = next
	phase_changed.emit(phase)


func _apply_start(id: int, freeze: float, which: String, tough: bool) -> void:
	round_id = id
	Rules.tough = tough
	if which != _main.map_name:
		_main.show_map(which)
	_wait = freeze
	_kills = [false, false]
	_decide = 0.0
	time_left = config.round_time
	# 1ラウンドごとに陣地を入れ替える
	var side := (me() + round_id + 1) % 2
	_main.player.spawn_at(_main.map.spawns[side])
	_main.player.frozen = true
	_main.remote.revive()
	_main.grenades.clear()
	_main.map.reset_doors()
	if _main.map.zone:
		_main.map.zone.restart()
	_set_phase(Phase.FREEZE)
	Sfx.own("zone_tick", -8.0)


func _apply_end(winner: int, reason: String) -> void:
	last_winner = winner
	last_reason = REASONS.get(reason, "")
	_main.player.frozen = _main.player.dead
	_wait = config.round_end_time
	var finished: bool = maxi(score[0], score[1]) >= config.win_score
	_set_phase(Phase.DONE if finished else Phase.OVER)
	round_ended.emit(winner, reason)
	if reason != "zone" and winner == me():
		Sfx.own("zone_done", -8.0)


## 自分の弾が相手に当たった
func report_hit(part: String, damage: float, killed: bool) -> void:
	Net.send_event("hit", [round_id, part, damage, killed])
	if killed and Net.is_host:
		_record_kill(0)


## 自分のグレネードを自分で受けた。倒れたら、相手が倒したのと同じ扱いになる
func report_self(damage: float, killed: bool, from: Vector3) -> void:
	_main.player.hurt(damage, killed, from)
	if not running():
		if killed:  # 練習中
			_main.get_tree().create_timer(1.5).timeout.connect(_main.restart_practice)
		return
	Net.send_event("self", [round_id, damage, killed])
	if killed and Net.is_host:
		_record_kill(1)


func _on_event(title: String, d: Array) -> void:
	if phase == Phase.IDLE:
		return
	match title:
		"hit":  # 相手の弾が自分に当たった。[ラウンド, 部位, ダメージ, 倒したか]
			if not _fits(d, [TYPE_INT, TYPE_STRING, TYPE_FLOAT, TYPE_BOOL]) or d[0] != round_id \
					or not phase in [Phase.FREEZE, Phase.LIVE] or not is_finite(d[2]):
				return
			_main.player.hurt(clampf(d[2], 0.0, Rules.max_health()), d[3], _main.remote.global_position)
			if d[3] and Net.is_host:
				_record_kill(1)
		"self":  # 相手が自分のグレネードでダメージを受けた
			if not _fits(d, [TYPE_INT, TYPE_FLOAT, TYPE_BOOL]) or d[0] != round_id or not is_finite(d[1]) \
					or not phase in [Phase.FREEZE, Phase.LIVE]:
				return
			_main.remote.health = maxf(0.0, _main.remote.health - clampf(d[1], 0.0, Rules.max_health()))
			if d[2]:
				_main.remote.dead = true
				if Net.is_host:
					_record_kill(0)
		"start":  # [ラウンド, 動けるまでの秒, 得点, 得点, マップ, 体力300か]
			if Net.is_host or not _fits(d, [TYPE_INT, TYPE_FLOAT, TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_BOOL]) or not is_finite(d[1]) \
					or not d[4] in Maps.playable():
				return
			score = [d[2], d[3]]
			# 届くまでにかかった時間を引き、両者が同時に動き出すようにする
			_apply_start(d[0], maxf(0.0, d[1] - Net.one_way()), d[4], d[5])
		"end":  # [ラウンド, 勝者, 理由, 得点, 得点]
			if Net.is_host or not _fits(d, [TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_INT]) or d[0] != round_id:
				return
			score = [d[3], d[4]]
			_apply_end(d[1], d[2])
		"zone":  # [ラウンド, 時計, 進み0, 進み1, 踏んでいるエリア0, 踏んでいるエリア1]
			if Net.is_host or not _fits(d, [TYPE_INT, TYPE_FLOAT, TYPE_FLOAT, TYPE_FLOAT, TYPE_INT, TYPE_INT]) \
					or d[0] != round_id or phase != Phase.LIVE or not _main.map.zone:
				return
			_main.map.zone.follow(d[1], [d[3], d[2]], [d[5], d[4]])  # 自分、相手の順に入れ替える
		"again":
			if Net.is_host and phase == Phase.DONE:
				begin()


static func _fits(data: Array, types: Array) -> bool:
	if data.size() != types.size():
		return false
	for i in types.size():
		if typeof(data[i]) != types[i]:
			return false
	return true


# ---- 画面に出す文 ----

func score_text() -> String:
	return "自分 %d  -  %d 相手      %d:%02d" % [score[me()], score[1 - me()], ceili(time_left) / 60, ceili(time_left) % 60]


func headline() -> String:
	match phase:
		Phase.FREEZE:
			if round_id == 0:
				return "相手を待っています"
			var need: int = config.win_score - 1
			var point: String = "\nマッチポイント" if maxi(score[0], score[1]) == need else ""
			return "ラウンド %d   %s%s" % [round_id, Maps.LIST[_main.map_name][0], point]
		Phase.OVER:
			var result: String = "引き分け" if last_winner < 0 else ("ラウンド獲得" if last_winner == me() else "ラウンド失点")
			return "%s\n%s" % [result, last_reason]
		Phase.DONE:
			return "%s\n%d - %d\n%s でもう一度   Esc から待機画面へ" % ["勝利!" if last_winner == me() else "敗北", score[me()], score[1 - me()], Settings.key_name("respawn")]
	return ""

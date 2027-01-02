extends Node
## 対戦の進行。ラウンド、得点、時計、制圧、全滅の判定はホストが決め、参加側は届いた結果に従う。
## 命中は撃った側の画面で決まり、全員に知らせる。全員が同じ知らせで体力を引くので、何人で撃っても合う。
## 得点や勝者の番号は、チームの番号(0 / 1)。

const Rules := preload("res://scripts/match/rules.gd")
const Maps := preload("res://scripts/map/maps.gd")
const Melee := preload("res://scripts/weapons/melee.gd")
const Stats := preload("res://scripts/match/stats.gd")
const KillInfo := preload("res://scripts/match/kill_info.gd")
const MatchConfig := preload("res://scripts/match/match_config.gd")
const Modes := preload("res://scripts/match/modes.gd")
const Conquest := preload("res://scripts/match/conquest.gd")
const Lives := preload("res://scripts/match/lives.gd")

enum Phase { IDLE, FREEZE, LIVE, OVER, DONE }

signal phase_changed(phase: Phase)
signal felled(who: int, victim: int, part: String, info: int)  # who == victim なら自爆。info は kill_info.gd
signal round_ended(winner: int, reason: String)  # winner: 0 / 1、引き分けは -1

const REASONS := {"kill": "撃破", "zone": "エリアを制圧", "time": "時間切れ", "both": "相打ち", "goal": "目標に到達"}
const ZONE_EVERY := 6  # 制圧の状態は毎秒20回送る

var config: MatchConfig = preload("res://data/match.tres")
var phase := Phase.IDLE
var round_id := 0
var score := [0, 0]
var time_left := 0.0
var last_winner := -1
var last_reason := ""
var stats := Stats.new()      # 成績表
var conquest := Conquest.new()  # 地点と点。コンクエストのときだけ動く
var lives := Lives.new()      # 途中で復活するモードの、復活と途中参加

var _main: Node
var _wait := 0.0
var _decide := 0.0            # 0より大きい間は、片方が全滅し、相打ちの知らせを待っている
var _tick := 0


func setup(main: Node) -> void:
	_main = main
	add_child(stats)
	stats.setup(self)
	add_child(conquest)
	conquest.setup(self)
	add_child(lives)
	lives.setup(self, main)
	stats.downed.connect(_on_downed)
	Net.event_received.connect(_on_event)


func me() -> int:
	return Net.side()


func running() -> bool:
	return phase != Phase.IDLE


## 弾が当たるのは、撃ち合いの間だけ
func hittable() -> bool:
	return phase == Phase.LIVE


## 味方と、観戦している人には当たらない
func hittable_enemy(id: int) -> bool:
	return hittable() and not Net.spectating() and Net.team_of(id) == 1 - Net.my_team()


func begin() -> void:
	round_id = 0
	score = [0, 0]
	stats.clear()
	_set_phase(Phase.FREEZE)
	_main.player.frozen = true
	if Net.spectating():
		_main.player.sit_out()
	time_left = round_time()
	# 参加側はホストの合図を待つ。ホストは、同時に動き出せるよう ping を測ってから始める
	_wait = 1.2 if Net.is_host else INF


func stop() -> void:
	phase = Phase.IDLE
	Sfx.in_match = false
	Sfx.hot = 0.0
	Rules.balance(0, 1, 1)
	_main.player.frozen = false


func round_time() -> float:
	return config.long_time if Modes.respawning() else config.round_time


## 試合が終わった後の「もう一度」。どちらが押してもよい
func rematch() -> void:
	if phase != Phase.DONE or Net.spectating():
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
	var counts := [Net.active_members(0).size(), Net.active_members(1).size()]
	var data := [round_id + 1, freeze, score[0], score[1], which, Settings.rule(), Settings.handicap,
			counts[0], counts[1], Settings.character, _main.mode(), Modes.kills_for(counts[0], counts[1]), Settings.scales]
	Net.send_event("start", data)
	apply_start_data(data)
	stats.start_round()  # "start" の後に送る。途中から入った人も、ここで今の表を受け取る


## いまの試合を、途中から入る人に伝えるための "start" と同じ並び
func start_data(freeze: float) -> Array:
	return [round_id, freeze, score[0], score[1], _main.map_name, Rules.health if Rules.tough else 0, Rules.handicap,
			Net.active_members(0).size(), Net.active_members(1).size(), _main.Characters.current, Modes.current, Modes.kills, Rules.scales]


func _end_round(winner: int, reason: String) -> void:
	if Modes.current == Modes.CONQUEST:
		conquest.send()
	if winner >= 0 and not Modes.respawning():
		score[winner] += 1
	Net.send_event("end", [round_id, winner, reason, score[0], score[1]])
	_apply_end(winner, reason)


## 途中で復活するモード。1つの戦いが、目標の点か時間まで続く。同時に届いて同じ点なら、差がつくまで続ける
func _long_tick(delta: float) -> void:
	lives.host_tick(delta)
	if Modes.current == Modes.CONQUEST:
		conquest.host_tick(delta)
	var winner := -1 if score[0] == score[1] else 0 if score[0] > score[1] else 1
	if winner >= 0 and score[winner] >= Modes.goal():
		_end_round(winner, "goal")
	elif time_left <= 0.0:
		_end_round(winner, "time")


## ホスト: 誰かが倒れたのを数えた。自爆は、デスが増えるだけで点は動かない
func _on_downed(who: int, victim: int) -> void:
	if Modes.current == Modes.DEATHMATCH and phase == Phase.LIVE and who != victim and Net.team_of(who) in [0, 1]:
		var next := score.duplicate()
		next[Net.team_of(who)] += 1
		Net.send_event("score", [round_id, next[0], next[1]])
		set_score(next[0], next[1])


## 途中で復活するモードの得点
func set_score(a: int, b: int) -> void:
	score = [maxi(0, a), maxi(0, b)]


func balance(a: int, b: int) -> void:
	Rules.balance(Rules.handicap & 1 if Modes.current == Modes.DEATHMATCH else Rules.handicap, a, b)


func _host_tick(delta: float) -> void:
	if Modes.respawning():
		if phase == Phase.LIVE:
			_long_tick(delta)
		return
	if phase == Phase.OVER:
		_wait -= delta
		if _wait <= 0.0:
			_start_round(config.freeze_time)
	if phase != Phase.LIVE:
		return
	var left := [_main.living(0), _main.living(1)]
	if left[0] == 0 and left[1] == 0:
		_end_round(-1, "both")
		return
	if left[0] == 0 or left[1] == 0:  # 相手も同時に倒していないか、通信の往復ぶんだけ待って決める
		if _decide <= 0.0:
			_decide = clampf(Net.ping_ms / 1000.0 + 0.08, 0.1, 0.4)
		_decide -= delta
		if _decide <= 0.0:
			_end_round(0 if left[1] == 0 else 1, "kill")
		return
	var zone: Node3D = _main.map.zone
	if zone:
		zone.tick(delta, [_main.places(0), _main.places(1)])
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
			go_live()
	elif phase == Phase.LIVE:
		time_left = maxf(0.0, time_left - delta)
		_main.map.time = round_time() - time_left
	if Net.is_host:
		_host_tick(delta)


func go_live() -> void:
	_main.player.frozen = _main.player.dead
	_set_phase(Phase.LIVE)


func _set_phase(next: Phase) -> void:
	phase = next
	Sfx.in_match = next in [Phase.FREEZE, Phase.LIVE, Phase.OVER]
	phase_changed.emit(phase)


## "start" の中身が正しいか。[ラウンド, 動けるまでの秒, 得点, 得点, マップ, 体力を選ぶルールなら体力(頭が一撃なら0), ハンデ, 人数, 人数, キャラ, モード, 勝ちになるキル数, ダメージの倍率]
func start_fits(d: Array) -> bool:
	return _fits(d, [TYPE_INT, TYPE_FLOAT, TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_ARRAY]) and Rules.valid_scales(d[12]) \
			and is_finite(d[1]) and Modes.valid(d[10]) and d[11] >= 1 and d[11] <= 1000 and d[4] in Modes.maps(d[10]) and Rules.valid(d[5]) and d[6] >= 0 and d[6] < Rules.HANDICAPS.size() \
			and _main.Characters.valid(d[9])


func apply_start_data(d: Array) -> void:
	set_score(d[2], d[3])
	var change: bool = Modes.current != d[10]
	Modes.use(d[10])
	Modes.kills = d[11]
	Rules.scales = d[12].duplicate()
	_apply_start(d[0], d[1], d[4], d[5], d[6], d[7], d[8], d[9], change)


func _apply_start(id: int, freeze: float, which: String, rule: int, handicap := 0, count_a := 1, count_b := 1, character := "arona", rebuild := false) -> void:
	round_id = id
	_main.dress(character)
	Rules.use(rule)
	Rules.handicap = handicap
	balance(count_a, count_b)  # 体力を入れ直す前に決める
	if rebuild or which != _main.map_name:
		_main.show_map(which)
	_wait = freeze
	_decide = 0.0
	time_left = round_time()
	# 1ラウンドごとに陣地を入れ替える
	var side := (me() + round_id + 1) % 2
	var order: int = maxi(0, Net.members(me()).find(Net.my_id()))
	_main.player.spawn_at(_main.map.spawn_spot(side, order))
	_main.map.paint_sides(side)
	_main.player.frozen = true
	if Net.spectating():
		_main.player.sit_out()
	for each: Node in _main.remotes.values():
		if not Net.roster[each.id].away and Net.team_of(each.id) != Net.WATCH:
			each.revive()
	lives.start()
	conquest.restart()
	_main.grenades.clear()
	_main.player.clear_marks()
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
	var finished: bool = Modes.respawning() or maxi(score[0], score[1]) >= config.win_score
	_set_phase(Phase.DONE if finished else Phase.OVER)
	round_ended.emit(winner, reason)
	if reason != "zone" and (winner == me() or Net.spectating()):
		Sfx.own("zone_done", -8.0)


## 自分の弾かグレネードが敵に当たった
func report_hit(victim: int, part: String, damage: float, killed: bool, info := 0) -> void:
	var data := [round_id, victim, part, damage, killed, info]
	if Modes.respawning():
		data.append(lives.life_of(victim))  # どの命に当たったか
	Net.send_event("hit", data)
	if _main.mechs.Mech.is_part(part):
		stats.add(Net.my_id(), victim, 0.0, false, _main.mechs.soaked(victim))
	else:
		stats.add(Net.my_id(), victim, (_main.player if victim == Net.my_id() else _main.remotes[victim]).lost, killed)
	if killed:
		felled.emit(Net.my_id(), victim, part, info)


## 自分のグレネードを自分で受けた
func report_self(damage: float, killed: bool, from: Vector3, part := "grenade") -> void:
	if _main.player.protect > 0.0:
		return
	if _main.mechs.soak(Net.my_id(), damage, from):  # 乗っているメカのシールドが受けた
		if running():
			report_hit(Net.my_id(), _main.mechs.Mech.BODY, damage, false)
		return
	_main.player.hurt(damage, killed, from)
	if running():
		report_hit(Net.my_id(), part, damage, killed)
	elif killed:  # 練習中
		_main.get_tree().create_timer(1.5).timeout.connect(_main.restart_practice)


func _on_event(title: String, d: Array, who: int) -> void:
	if phase == Phase.IDLE and not title in ["start", "enter"]:
		return
	match title:
		"hit":  # who の弾が当たった。自分のグレネードなら victim は who。[ラウンド, 当たった人, 部位, ダメージ, 倒したか, 武器と倒し方]。復活するモードでは、最後に命の番号
			if Modes.respawning():
				if d.size() != 7 or not d[1] is int or not d[6] is int or d[6] != lives.life_of(d[1]):
					return  # 倒れる前の命に当たった弾。復活した後には効かない
				d = d.slice(0, 6)
			if not _fits(d, [TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_FLOAT, TYPE_BOOL, TYPE_INT]) or not KillInfo.valid(d[5]) or d[0] != round_id \
					or not phase in [Phase.FREEZE, Phase.LIVE] or not is_finite(d[3]):
				return
			var victim: int = d[1]
			if victim != who and Net.team_of(victim) == Net.team_of(who) or Net.WATCH in [Net.team_of(victim), Net.team_of(who)]:
				return
			if _main.mechs.Mech.is_part(d[2]):  # メカのシールドだけが減る。倒した扱いにはならない
				_main.mechs.soak(victim, d[3], _main.remotes[who].global_position)
				stats.add(who, victim, 0.0, false, _main.mechs.soaked(victim))
				return
			var body: Node = _main.player if victim == Net.my_id() else _main.remotes.get(victim)
			if body == null:
				return
			var damage := clampf(d[3], 0.0, maxf(body.health, Rules.max_health(Net.team_of(victim))))
			if victim == Net.my_id():
				var player: Node = _main.player
				var down: bool = d[4] or player.health - damage <= 0.001
				var fell: bool = down and not player.dead
				if fell:
					felled.emit(who, victim, d[2], d[5])
				player.hurt(damage, down, _main.drones.place_of(who) if d[2] == "drone" else _main.remotes[who].global_position, d[2] == "burn")
				stats.add(who, victim, player.lost, fell)
				if d[2] == Melee.BLOCKED:
					player.knock_shield()
				elif d[2] == "shield" and KillInfo.gun(d[5]):  # 重い弾は、止めても盾をのけぞらせる
					player.knock_shield(KillInfo.gun(d[5]).shield_stagger)
			elif _main.remotes.has(victim) and not _main.remotes[victim].dead:
				_main.remotes[victim].hurt(damage, d[4])
				stats.add(who, victim, _main.remotes[victim].lost, _main.remotes[victim].dead)
				if _main.remotes[victim].dead:
					felled.emit(who, victim, d[2], d[5])
			if KillInfo.ignites(d[5], d[2]) and victim != who:
				_main.fires.ignite(who, body)
		"start":  # 中身は start_fits を見る
			if Net.is_host or not start_fits(d):
				return
			if _main.lobby.away or Net.roster[Net.my_id()].away:  # 待機画面にいる
				return
			if phase == Phase.IDLE:  # 試合の途中から入った
				_main.enter_match()
			# 届くまでにかかった時間を引き、両者が同時に動き出すようにする
			d = d.duplicate()
			d[1] = maxf(0.0, d[1] - Net.one_way())
			apply_start_data(d)
		"end":  # [ラウンド, 勝者, 理由, 得点, 得点]
			if Net.is_host or not _fits(d, [TYPE_INT, TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_INT]) or d[0] != round_id:
				return
			score = [d[3], d[4]]
			_apply_end(d[1], d[2])
		"zone":  # [ラウンド, 時計, 進み0, 進み1, 踏んでいるエリア0, 踏んでいるエリア1]
			if Net.is_host or not _fits(d, [TYPE_INT, TYPE_FLOAT, TYPE_FLOAT, TYPE_FLOAT, TYPE_INT, TYPE_INT]) \
					or d[0] != round_id or phase != Phase.LIVE or not _main.map.zone:
				return
			_main.map.zone.follow(d[1], [d[2], d[3]], [d[4], d[5]])
		"flags":
			if not Net.is_host and phase == Phase.LIVE and Modes.current == Modes.CONQUEST:
				conquest.receive(d)
		"score":  # チームデスマッチの得点
			if not Net.is_host and Modes.current == Modes.DEATHMATCH and _fits(d, [TYPE_INT, TYPE_INT, TYPE_INT]) and d[0] == round_id:
				set_score(d[1], d[2])
		"enter", "revive", "exposed", "restore", "balance":
			lives.receive(title, d, who)
		"again":
			if Net.is_host and phase == Phase.DONE and Net.team_of(who) != Net.WATCH:
				begin()


static func _fits(data: Array, types: Array) -> bool:
	if data.size() != types.size():
		return false
	for i in types.size():
		if typeof(data[i]) != types[i]:
			return false
	return true


# ---- 画面に出す文 ----

## 観戦する人に出す、チームの呼び名。1対1なら人の名前
func side_name(team: int) -> String:
	var who: Array = Net.members(team)
	return Net.name_of(who[0]) if _main.duel() and not who.is_empty() else ["青チーム", "赤チーム"][team]


func headline() -> String:
	match phase:
		Phase.FREEZE:
			if round_id == 0:
				return "まもなく始まります"
			if Modes.respawning():
				var words: String = Rules.describe(me(), config.flag_time)
				return "%s   %s\n%s%s" % [Modes.NAMES[Modes.current], Maps.LIST[_main.map_name][0], "地点AとBを確保して、先に%d点" % Modes.goal() if Modes.current == Modes.CONQUEST
						else "先に%dキル" % Modes.goal(), "   " + words if words != "" else ""]
			var need: int = config.win_score - 1
			var point: String = "\nマッチポイント" if maxi(score[0], score[1]) == need else ""
			var help: String = Rules.describe(me(), config.zone_hold_time)
			if Net.spectating():
				help = help.replace("味方は", side_name(0) + "は").replace("敵は", side_name(1) + "は")
			return "ラウンド %d   %s%s%s" % [round_id, Maps.LIST[_main.map_name][0], point, "\n" + help if help != "" else ""]
		Phase.OVER:
			var result: String = "引き分け" if last_winner < 0 else ("ラウンド獲得" if last_winner == me() else "ラウンド失点")
			if Net.spectating() and last_winner >= 0:
				result = side_name(last_winner) + " がラウンド獲得"
			var why := "全滅" if last_reason == REASONS.kill and not _main.duel() else last_reason
			return "%s\n%s" % [result, why]
		Phase.DONE:
			if Modes.respawning():
				return _long_result()
			if Net.spectating():
				return "%s の勝利   %d - %d\n待機画面に戻ると交代できます(部屋はそのまま)" % [side_name(last_winner), score[0], score[1]]
			return "%s   %d - %d\n%s でもう一度   Esc からメニューを開くと待機画面へ戻れます(部屋はそのまま)" % ["勝利!" if last_winner == me() else "敗北", score[me()], score[1 - me()], Settings.key_name("respawn")]
	return ""


func _long_result() -> String:
	var result := "引き分け" if last_winner < 0 else side_name(last_winner) + " の勝利" if Net.spectating() else "勝利!" if last_winner == me() else "敗北"
	var help := "待機画面に戻ると交代できます(部屋はそのまま)" if Net.spectating() else "%s でもう一度   Esc からメニューを開くと待機画面へ戻れます" % Settings.key_name("respawn")
	return "%s   %d - %d\n%s%s" % [result, score[me()], score[1 - me()], "時間切れ   " if last_reason == REASONS.time else "", help]

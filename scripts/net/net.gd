extends Node
## 接続の窓口。Steam と IP直結(Tailscale・同じLAN・開発用)で、つないだ後の処理は共通。
## 全員がホスト(番号1)につなぎ、参加者どうしの通信はホストが配り直す。名簿もホストが決める。

signal status_changed(text: String)
signal room_ready(code: String)
signal roster_changed
signal opponent_joined       # 自分だけの状態から、2人以上になった
signal opponent_left         # 自分だけになった
signal joined(id: int)       # 誰かが増えた。人数に関係なく毎回
signal state_received(who: int, data: PackedByteArray, at: float)
signal event_received(title: String, data: Array, who: int)
signal shot_received(who: int, ends: PackedVector3Array, kind: int)

const APP_ID := 480          # Valve のテスト用ID
const PROTOCOL := 41         # 通信の形を変えたら増やす。違う版同士はつながない
const PORT := 24567
const MAX_PLAYERS := 8
const Snapshot := preload("res://scripts/net/snapshot.gd")
const WATCH := 2             # team がこれなら観戦。試合には出ず、両チームを見る
const TEAM_SIZE := 5         # 片方のチームの上限。5対3なども可
const RELAYED := ["hit", "grenade", "burst", "mech", "shell", "shell_burst", "smash", "exposed", "drone", "drone_at", "drone_shot", "drone_hit", "drone_end", "twin", "uav", "uav_at", "uav_hit", "uav_end", "seen", "ping_at"]  # 参加者が送ったとき、ホストがほかの全員へも配る出来事
const JOIN_TIMEOUT := 20.0
const DIGITS := "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"

var status := ""
var is_host := false
var roster := {}             # 番号 -> {name, team(0か1。2は観戦), ready, away}。自分も入る。away: 試合を抜けて待機画面にいる
var ping_ms := 0.0           # ホストでは、いちばん遅い人
var loss := 0.0              # 届かなかった割合
var route := ""              # Steam のときだけ: 直接 / 中継

# 開発用: 受信を遅らせ、捨てる
var sim_delay := 0.0
var sim_jitter := 0.0
var sim_loss := 0.0

var _steam: Object
var _lobby := 0
var _connection := 0
var _waiting := 0.0
var _ping_wait := 0.0
var _last_seq := {}          # 番号 -> 最後に届いた状態の通し番号
var _window_lost := 0
var _window_total := 0
var _queue: Array = []
var _last_reliable := 0.0
var _pings := {}             # 番号 -> 直近10回


static func now() -> float:
	return Time.get_ticks_usec() / 1000000.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.server_relay = false  # 配り直しは自前で行う。Steam でも IP直結でも同じ動きになる
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connection_failed.connect(func() -> void: leave("接続できませんでした"))
	multiplayer.server_disconnected.connect(func() -> void: leave("ホストが退出しました"))


func active() -> bool:
	return _lobby != 0 or _waiting > 0.0 or not multiplayer.multiplayer_peer is OfflineMultiplayerPeer


func _say(text: String) -> void:
	status = text
	status_changed.emit(text)


func my_id() -> int:
	return multiplayer.get_unique_id()


## 部屋に自分以外もいるか
func paired() -> bool:
	return roster.size() > 1


func team_of(id: int) -> int:
	return roster[id].team if roster.has(id) else 0


func my_team() -> int:
	return team_of(my_id())


## 観戦に回っているか
func spectating() -> bool:
	return my_team() == WATCH


## 画面で「味方」の側(青)に出すチーム。観戦では、いつもチーム0を青にする
func side() -> int:
	return 0 if spectating() else my_team()


func members(team: int) -> Array:
	return roster.keys().filter(func(id: int) -> bool: return roster[id].team == team)


## 試合に出ている(待機画面へ抜けていない)人
func active_members(team: int) -> Array:
	return members(team).filter(func(id: int) -> bool: return not roster[id].away)


func name_of(id: int) -> String:
	return roster[id].name if roster.has(id) else "?"


## Steam の表示名。使えないときは空
func my_name() -> String:
	return _short(_steam.getPersonaName(), "") if _steam else ""


static func _short(text: String, otherwise: String) -> String:
	text = text.strip_edges().replace("\n", " ")
	return otherwise if text == "" else text.left(16)


# ---- Steam ----

func _start_steam() -> bool:
	if _steam:
		return true
	if not Engine.has_singleton("Steam"):
		_say("Steam連携の部品が見つかりません")
		return false
	var steam := Engine.get_singleton("Steam")
	var result: Dictionary = steam.steamInitEx(APP_ID, false)
	if result.status != 0:
		_say("Steamを起動してログインしてから、もう一度試してください")
		return false
	_steam = steam
	_steam.initRelayNetworkAccess()
	_steam.lobby_created.connect(_on_lobby_created)
	_steam.lobby_joined.connect(_on_lobby_joined)
	_steam.network_connection_status_changed.connect(
			func(handle: int, _info: Variant, _old: Variant) -> void: _connection = handle)
	return true


func host_steam() -> void:
	leave()
	if _start_steam():
		is_host = true
		_waiting = JOIN_TIMEOUT
		_say("部屋を作っています…")
		_steam.createLobby(1, MAX_PLAYERS)  # ホストのフレンドのみ


func join_steam(code: String) -> void:
	leave()
	var id := decode_code(code)
	if id <= 0:
		_say("コードが正しくありません")
		return
	if _start_steam():
		_waiting = JOIN_TIMEOUT
		_say("部屋を探しています…")
		_steam.joinLobby(id)


func _on_lobby_created(result: int, lobby: int) -> void:
	if not is_host or _waiting <= 0.0:
		if result == 1:
			_steam.leaveLobby(lobby)  # 作成中に取り消した
		return
	_waiting = 0.0
	if result != 1:
		leave("部屋を作れませんでした(Steamの応答 %d)" % result)
		return
	_lobby = lobby
	_steam.setLobbyData(lobby, "game", "cqb1v1")
	_steam.setLobbyData(lobby, "version", str(PROTOCOL))
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	var error: int = peer.create_host(0)
	if error != OK:
		leave("待ち受けを始められませんでした(%s)" % error_string(error))
		return
	_use(peer)
	_say("相手を待っています")
	room_ready.emit(encode_code(lobby))


func _on_lobby_joined(lobby: int, _permissions: int, _locked: bool, response: int) -> void:
	if is_host:
		return
	if _waiting <= 0.0:
		_steam.leaveLobby(lobby)
		return
	if response != 1:
		var reasons := {2: "部屋がもうありません", 3: "入れません。Steamでフレンドになっているか確認してください", 4: "部屋が満員です"}
		leave(reasons.get(response, "部屋に入れませんでした(Steamの応答 %d)" % response))
		return
	_lobby = lobby
	if _steam.getLobbyData(lobby, "game") != "cqb1v1":
		leave("このゲームの部屋ではありません")
		return
	if _steam.getLobbyData(lobby, "version") != str(PROTOCOL):
		leave("ホストとゲームの版が違います。全員 play.bat を開き直してください")
		return
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	var error: int = peer.create_client(_steam.getLobbyOwner(lobby), 0)
	if error != OK:
		leave("接続を始められませんでした(%s)" % error_string(error))
		return
	_use(peer)
	_say("相手につないでいます…")


static func encode_code(id: int) -> String:
	var out := ""
	while id > 0:
		out = DIGITS[id % 36] + out
		id /= 36
	var parts: PackedStringArray = []
	while out.length() > 4:
		parts.append(out.left(4))
		out = out.substr(4)
	parts.append(out)
	return "-".join(parts)


static func decode_code(code: String) -> int:
	var out := 0
	var count := 0
	for letter in code.to_upper():
		var digit := DIGITS.find(letter)
		if digit >= 0:
			count += 1
			if count > 12:
				return 0
			out = out * 36 + digit
	return out


# ---- IP直結 ----

func host_ip(port := PORT) -> void:
	leave()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(port, MAX_PLAYERS - 1) != OK:
		_say("待ち受けを始められませんでした。別のゲームが起動していませんか")
		return
	is_host = true
	_use(peer)
	_say("相手を待っています")


func join_ip(address: String, port := PORT) -> void:
	leave()
	var peer := ENetMultiplayerPeer.new()
	if address.strip_edges() == "" or peer.create_client(address.strip_edges(), port) != OK:
		_say("アドレスが正しくありません")
		return
	_waiting = JOIN_TIMEOUT
	_use(peer)
	_say("相手につないでいます…")


# ---- 共通 ----

func _use(peer: MultiplayerPeer) -> void:
	if peer.has_method("set_no_nagle"):
		peer.set_no_nagle(true)  # 小さな通信をまとめて遅らせない
	multiplayer.multiplayer_peer = peer
	if is_host:
		roster = {1: {"name": _short(my_name(), "ホスト"), "team": 0, "ready": false, "away": false}}


func leave(reason := "") -> void:
	var had := paired()
	roster = {}
	is_host = false
	_waiting = 0.0
	_queue.clear()
	_pings.clear()
	_last_seq.clear()
	_window_lost = 0
	_window_total = 0
	ping_ms = 0.0
	loss = 0.0
	route = ""
	_connection = 0
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if _lobby != 0:
		_steam.leaveLobby(_lobby)
		_lobby = 0
	_say(reason)
	if had:
		roster_changed.emit()
		opponent_left.emit()


func _on_peer_connected(id: int) -> void:
	if not is_host:
		if id == 1:
			_hello.rpc_id(1, PROTOCOL, my_name())
	elif _lobby != 0 and not _in_lobby(multiplayer.multiplayer_peer.get_steam_id_for_peer_id(id)):
		multiplayer.multiplayer_peer.disconnect_peer(id)  # コードを知らない人は入れない


func _in_lobby(steam_id: int) -> bool:
	for i in _steam.getNumLobbyMembers(_lobby):
		if _steam.getLobbyMemberByIndex(_lobby, i) == steam_id:
			return true
	return false


func _on_peer_disconnected(id: int) -> void:
	if not is_host:
		if id == 1:
			leave("ホストが退出しました")
		return
	if not roster.has(id):
		return
	var who := name_of(id)
	_pings.erase(id)
	_last_seq.erase(id)
	var next := roster.duplicate(true)
	next.erase(id)
	if next.size() == 1:
		_queue.clear()
		ping_ms = 0.0
	_say("%sが退出しました。同じコードで入り直せます" % who)
	_publish(next)


# ---- 名簿。ホストが決めて、変わるたびに全員へ送る ----

@rpc("any_peer", "call_remote", "reliable")
func _hello(version: int, title: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not is_host or roster.has(id):
		return
	var problem := ""
	if version != PROTOCOL:
		problem = "ホストとゲームの版が違います。全員を同じ版にしてください"
	elif roster.size() >= MAX_PLAYERS:
		problem = "部屋が満員です"
	if problem != "":
		_refuse.rpc_id(id, problem)
		return
	var next := roster.duplicate(true)
	var team := smaller_team()
	if not members(WATCH).is_empty() and not members(team).is_empty():
		team = WATCH  # 観戦を使っている部屋では、途中から来ても人数を崩さない
	next[id] = {"name": _short(title, "プレイヤー%d" % (roster.size() + 1)), "team": team, "ready": false, "away": false}
	_say("接続しました")
	_publish(next)


@rpc("authority", "call_remote", "reliable")
func _refuse(reason: String) -> void:
	leave(reason.left(60))


## ホスト: 1人の情報を変える
func set_member(id: int, key: String, value: Variant) -> void:
	if is_host and roster.has(id) and roster[id][key] != value:
		var next := roster.duplicate(true)
		next[id][key] = value
		_publish(next)


## 人数の少ないチーム
func smaller_team() -> int:
	return 1 if members(1).size() < members(0).size() else 0


## ホスト: 何人かのチームをまとめて替える。{番号: チーム}。替わった人は、準備をやり直す。
## 観戦へ移る人は名簿の最後へ回し、待っている順に交代できるようにする
func move_members(changes: Dictionary) -> void:
	if not is_host:
		return
	var next := roster.duplicate(true)
	for id: int in changes:
		if not next.has(id):
			return
		var each: Dictionary = next[id]
		each.team = changes[id]
		each.ready = false
		if each.team == WATCH:
			next.erase(id)
			next[id] = each
	_publish(next)


## ホスト: 全員の準備と、待機画面にいる印を取り消す
func clear_ready() -> void:
	var next := roster.duplicate(true)
	for id: int in next:
		next[id].ready = false
		next[id].away = false
	_publish(next)


func _publish(next: Dictionary) -> void:
	var rows := []
	for id: int in next:
		rows.append([id, next[id].name, next[id].team, next[id].ready, next[id].away])
	for id: int in next:
		if id != 1:
			_roster.rpc_id(id, rows)
	_apply_roster(next)


@rpc("authority", "call_remote", "reliable")
func _roster(rows: Array) -> void:
	_receive(func() -> void:
		var next := {}
		for row: Array in rows:
			next[row[0]] = {"name": _short(row[1], "?"), "team": clampi(row[2], 0, WATCH), "ready": row[3] == true, "away": row[4] == true}
		if next.has(my_id()) and next.has(1):
			if _waiting > 0.0:
				_waiting = 0.0
				_say("接続しました")
			_apply_roster(next), true)


func _apply_roster(next: Dictionary) -> void:
	var old := roster
	roster = next
	roster_changed.emit()
	if old.size() < 2 and paired():
		opponent_joined.emit()
	elif old.size() > 1 and not paired():
		opponent_left.emit()
	for id: int in next:
		if id != my_id() and not old.has(id):
			joined.emit(id)


# ---- 送り合うもの ----

func _others(except := 0) -> Array:
	return roster.keys().filter(func(id: int) -> bool: return id != 1 and id != except)


## 届いた通信の、本当の送り主。受け取れないものなら 0。名簿にいるかは、遅れて届く名簿と順番が合うよう、処理する時に調べる
func _source(who: int) -> int:
	var sender := multiplayer.get_remote_sender_id()
	if is_host:
		who = sender  # 名乗りは信用しない
	elif sender != 1:
		return 0
	return who if who > 0 and who != my_id() else 0


func send_state(data: PackedByteArray) -> void:
	if paired():
		for id: int in (_others() if is_host else [1]):
			_state.rpc_id(id, my_id(), data)


@rpc("any_peer", "call_remote", "unreliable")
func _state(who: int, data: PackedByteArray) -> void:
	var from := _source(who)
	if from != 0:
		_receive(func() -> void:
			if not roster.has(from):
				return
			if is_host:
				for id: int in _others(from):
					_state.rpc_id(id, from, data)
			_deliver_state(from, data))


## ends: 弾の届いた所。散弾では粒の数だけある
func send_shot(ends: PackedVector3Array, kind: int) -> void:
	if paired():
		for id: int in (_others() if is_host else [1]):
			_shot.rpc_id(id, my_id(), ends, kind)


@rpc("any_peer", "call_remote", "reliable")
func _shot(who: int, ends: PackedVector3Array, kind: int) -> void:
	var from := _source(who)
	if from != 0 and ends.size() in range(1, 17) and Array(ends).all(func(p: Vector3) -> bool: return p.is_finite()):
		_receive(func() -> void:
			if not roster.has(from):
				return
			if is_host:
				for id: int in _others(from):
					_shot.rpc_id(id, from, ends, kind)
			shot_received.emit(from, ends, clampi(kind, 0, Snapshot.LAST_KIND)), true)


## ホストまでの片道の時間(秒)。処理の引っかかりを除くため、いちばん速かった往復の半分とみなす
func one_way() -> float:
	return _pings[1].min() / 2000.0 if _pings.has(1) else 0.0


## 試合の出来事(命中、ラウンドの開始など)。sure=false は、欠けても次が来るもの。
## ホストが送ると全員へ、参加者が送るとホストへ届く。RELAYED のものは、ホストがほかの全員へも配る
func send_event(title: String, data: Array, sure := true) -> void:
	if paired():
		for id: int in (_others() if is_host else [1]):
			send_event_to(id, title, data, sure)


func send_event_to(id: int, title: String, data: Array, sure := true) -> void:
	if sure:
		_event.rpc_id(id, my_id(), title, data)
	else:
		_event_light.rpc_id(id, my_id(), title, data)


@rpc("any_peer", "call_remote", "reliable")
func _event(who: int, title: String, data: Array) -> void:
	var from := _source(who)
	if from != 0:
		_receive(func() -> void:
			if not roster.has(from):
				return
			if is_host and title in RELAYED:
				for id: int in _others(from):
					_event.rpc_id(id, from, title, data)
			event_received.emit(title, data, from), true)


@rpc("any_peer", "call_remote", "unreliable")
func _event_light(who: int, title: String, data: Array) -> void:
	var from := _source(who)
	if from != 0:
		_receive(func() -> void:
			if not roster.has(from):
				return
			if is_host and title in RELAYED:
				for id: int in _others(from):
					_event_light.rpc_id(id, from, title, data)
			event_received.emit(title, data, from))


@rpc("any_peer", "call_remote", "unreliable")
func _ping(sent: float) -> void:
	var from := _source(1)
	if from != 0:
		_receive(func() -> void:
			if roster.has(from):
				_pong.rpc_id(from, sent))


@rpc("any_peer", "call_remote", "unreliable")
func _pong(sent: float) -> void:
	var from := _source(1)
	if from != 0:
		_receive(func() -> void:
			if not roster.has(from):
				return
			if not _pings.has(from):
				_pings[from] = []
			_pings[from].append((now() - sent) * 1000.0)
			if _pings[from].size() > 10:
				_pings[from].pop_front()
			ping_ms = _pings.values().map(func(list: Array) -> float:
				return list.reduce(func(a: float, b: float) -> float: return a + b) / list.size()).max())


## reliable: 捨てずに必ず届ける(実際の通信では再送される)
func _receive(action: Callable, reliable := false) -> void:
	if sim_delay <= 0.0 and sim_loss <= 0.0:
		action.call()
	elif reliable or randf() >= sim_loss:
		var at := now() + sim_delay + randf() * sim_jitter
		if reliable:  # 必ず届く通信は、順番も入れ替わらない
			at = maxf(at, _last_reliable)
			_last_reliable = at
		_queue.append([at, action])


func _deliver_state(who: int, data: PackedByteArray) -> void:
	if data.size() < 2:
		return
	var seq := data.decode_u16(0)
	if _last_seq.has(who):
		var step: int = (seq - _last_seq[who]) & 0xffff
		if step == 0 or step > 0x8000:
			return  # 遅れて届いた古い状態は使わない
		_window_total += step
		_window_lost += step - 1
		if _window_total >= 120:
			loss = float(_window_lost) / _window_total
			_window_total = 0
			_window_lost = 0
	_last_seq[who] = seq
	state_received.emit(who, data, now())


func _process(delta: float) -> void:
	if _steam:
		_steam.run_callbacks()
	if _waiting > 0.0:
		_waiting -= delta
		if _waiting <= 0.0:
			leave("時間内につながりませんでした。全員が同じ版か確認してください")
	var i := 0
	while i < _queue.size():
		if _queue[i][0] <= now():
			var action: Callable = _queue[i][1]
			_queue.remove_at(i)
			action.call()  # 退出すると _queue は空になる
		else:
			i += 1
	if paired():
		_ping_wait -= delta
		if _ping_wait <= 0.0:
			var early := _pings.is_empty() or _pings.values().any(func(list: Array) -> bool: return list.size() < 8)
			_ping_wait = 0.1 if early else 0.5  # つないだ直後は細かく測る
			for id: int in (_others() if is_host else [1]):
				_ping.rpc_id(id, now())
			_update_route()


func _update_route() -> void:
	if _lobby == 0 or _connection == 0:
		return
	var info: Dictionary = _steam.getConnectionInfo(_connection)
	if info.has("flags"):
		route = "中継" if int(info.flags) & 16 else "直接"


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		if _lobby != 0:
			_steam.leaveLobby(_lobby)
			_lobby = 0

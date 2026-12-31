extends Node
## 接続の窓口。Steam と IP直結(Tailscale・同じLAN・開発用)で、つないだ後の処理は共通。

signal status_changed(text: String)
signal room_ready(code: String)
signal opponent_joined
signal opponent_left
signal state_received(data: PackedByteArray, at: float)
signal event_received(title: String, data: Array)
signal shot_received(ends: PackedVector3Array, kind: int)

const APP_ID := 480          # Valve のテスト用ID
const PROTOCOL := 13         # 通信の形を変えたら増やす。違う版同士はつながない
const PORT := 24567
const JOIN_TIMEOUT := 20.0
const DIGITS := "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"

var status := ""
var is_host := false
var opponent := 0            # 相手の番号。0 ならいない
var ping_ms := 0.0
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
var _last_seq := -1
var _window_lost := 0
var _window_total := 0
var _queue: Array = []
var _last_reliable := 0.0
var _pings: Array[float] = []  # 直近10回


static func now() -> float:
	return Time.get_ticks_usec() / 1000000.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connection_failed.connect(func() -> void: leave("接続できませんでした"))
	multiplayer.server_disconnected.connect(func() -> void: leave("相手が退出しました"))


func active() -> bool:
	return _lobby != 0 or _waiting > 0.0 or not multiplayer.multiplayer_peer is OfflineMultiplayerPeer


func _say(text: String) -> void:
	status = text
	status_changed.emit(text)


## 画面に出す名前。Steam の表示名が使えないときは「自分」「相手」
func my_name() -> String:
	return _short(_steam.getPersonaName(), "自分") if _steam else "自分"


func opponent_name() -> String:
	if _lobby == 0 or opponent == 0:
		return "相手"
	return _short(_steam.getFriendPersonaName(multiplayer.multiplayer_peer.get_steam_id_for_peer_id(opponent)), "相手")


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
		_steam.createLobby(1, 2)  # フレンドのみ、2人まで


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
	if peer.create_server(port, 1) != OK:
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


func leave(reason := "") -> void:
	var had := opponent != 0
	opponent = 0
	is_host = false
	_waiting = 0.0
	_queue.clear()
	_pings.clear()
	_last_seq = -1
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
		opponent_left.emit()


func _on_peer_connected(id: int) -> void:
	if is_host and _lobby != 0 and not _in_lobby(multiplayer.multiplayer_peer.get_steam_id_for_peer_id(id)):
		multiplayer.multiplayer_peer.disconnect_peer(id)  # コードを知らない人は入れない
		return
	_hello.rpc_id(id, PROTOCOL)


func _in_lobby(steam_id: int) -> bool:
	for i in _steam.getNumLobbyMembers(_lobby):
		if _steam.getLobbyMemberByIndex(_lobby, i) == steam_id:
			return true
	return false


func _on_peer_disconnected(id: int) -> void:
	if id != opponent:
		return
	if not is_host:
		leave("相手が退出しました")
		return
	opponent = 0
	_queue.clear()
	_pings.clear()
	ping_ms = 0.0
	_last_seq = -1
	_say("相手が退出しました。同じコードで入り直せます")
	opponent_left.emit()


@rpc("any_peer", "call_remote", "reliable")
func _hello(version: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if version != PROTOCOL:
		leave("相手とゲームの版が違います。両方を同じ版にしてください")
		return
	if opponent != 0:
		return
	_waiting = 0.0
	opponent = id
	_say("接続しました")
	opponent_joined.emit()


func send_state(data: PackedByteArray) -> void:
	if opponent != 0:
		_state.rpc_id(opponent, data)


@rpc("any_peer", "call_remote", "unreliable")
func _state(data: PackedByteArray) -> void:
	if multiplayer.get_remote_sender_id() == opponent:
		_receive(_deliver_state.bind(data))


## ends: 弾の届いた所。散弾では粒の数だけある
func send_shot(ends: PackedVector3Array, kind: int) -> void:
	if opponent != 0:
		_shot.rpc_id(opponent, ends, kind)


@rpc("any_peer", "call_remote", "reliable")
func _shot(ends: PackedVector3Array, kind: int) -> void:
	if multiplayer.get_remote_sender_id() == opponent and ends.size() in range(1, 17) \
			and Array(ends).all(func(p: Vector3) -> bool: return p.is_finite()):
		_receive(func() -> void: shot_received.emit(ends, clampi(kind, 0, 7)), true)


## 片道の時間(秒)。処理の引っかかりを除くため、いちばん速かった往復の半分とみなす
func one_way() -> float:
	return _pings.min() / 2000.0 if not _pings.is_empty() else 0.0


## 試合の出来事(命中、ラウンドの開始など)。sure=false は、欠けても次が来るもの
func send_event(title: String, data: Array, sure := true) -> void:
	if opponent == 0:
		return
	if sure:
		_event.rpc_id(opponent, title, data)
	else:
		_event_light.rpc_id(opponent, title, data)


@rpc("any_peer", "call_remote", "reliable")
func _event(title: String, data: Array) -> void:
	if multiplayer.get_remote_sender_id() == opponent:
		_receive(func() -> void: event_received.emit(title, data), true)


@rpc("any_peer", "call_remote", "unreliable")
func _event_light(title: String, data: Array) -> void:
	if multiplayer.get_remote_sender_id() == opponent:
		_receive(func() -> void: event_received.emit(title, data))


@rpc("any_peer", "call_remote", "unreliable")
func _ping(sent: float) -> void:
	if multiplayer.get_remote_sender_id() == opponent:
		_receive(func() -> void: _pong.rpc_id(opponent, sent))


@rpc("any_peer", "call_remote", "unreliable")
func _pong(sent: float) -> void:
	if multiplayer.get_remote_sender_id() == opponent:
		_receive(func() -> void:
			var sample := (now() - sent) * 1000.0
			_pings.append(sample)
			if _pings.size() > 10:
				_pings.pop_front()
			ping_ms = sample if ping_ms == 0.0 else lerpf(ping_ms, sample, 0.25))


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


func _deliver_state(data: PackedByteArray) -> void:
	if data.size() < 2:
		return
	var seq := data.decode_u16(0)
	if _last_seq >= 0:
		var step := (seq - _last_seq) & 0xffff
		if step == 0 or step > 0x8000:
			return  # 遅れて届いた古い状態は使わない
		_window_total += step
		_window_lost += step - 1
		if _window_total >= 120:
			loss = float(_window_lost) / _window_total
			_window_total = 0
			_window_lost = 0
	_last_seq = seq
	state_received.emit(data, now())


func _process(delta: float) -> void:
	if _steam:
		_steam.run_callbacks()
	if _waiting > 0.0:
		_waiting -= delta
		if _waiting <= 0.0:
			leave("時間内につながりませんでした")
	var i := 0
	while i < _queue.size():
		if _queue[i][0] <= now():
			var action: Callable = _queue[i][1]
			_queue.remove_at(i)
			if opponent != 0:
				action.call()
		else:
			i += 1
	if opponent != 0:
		_ping_wait -= delta
		if _ping_wait <= 0.0:
			_ping_wait = 0.5 if _pings.size() >= 8 else 0.1  # つないだ直後は細かく測る
			_ping.rpc_id(opponent, now())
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

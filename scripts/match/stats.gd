extends Node
## 試合ごとの成績。数えるのはホストだけで、変わるたびに表をまるごと全員へ配る。
## 命中がホストに届いた順に数えるので、同時に倒し合っても、全員の画面で同じ表になる。

signal downed(who: int, victim: int)  # ホストだけ: 倒れたことを数えた。1つの命につき1回

const ASSIST := 0.2       # 倒れた人に、最大体力のこの割合以上を与えていればアシスト
const SEND_EVERY := 0.2   # 秒。連射の間も、これより細かくは送らない
const MOST := 10_000_000  # 届いた数の上限
const Rules := preload("res://scripts/match/rules.gd")

enum { KILLS, DEATHS, ASSISTS, DAMAGE }

var _game: Node
var _table := {}   # Net.roster の番号 -> [キル, デス, アシスト, ダメージ]
var _dealt := {}   # このラウンド(復活するモードでは、この命)で 当たった人 -> {当てた人: 減らした体力}
var _down := {}    # このラウンドで倒れた人
var _changed := false
var _wait := 0.0


func setup(game: Node) -> void:
	_game = game
	Net.event_received.connect(_on_event)


## 試合の初め
func clear() -> void:
	_table.clear()
	_dealt.clear()
	_down.clear()
	_changed = false


## ラウンドの初め。途中から入った人や、待機画面から戻った人にも今の表が届く
func start_round() -> void:
	_dealt.clear()
	_down.clear()
	send()


## 復活した。次の命を、また一から数える
func reborn(id: int) -> void:
	_dealt.erase(id)
	_down.erase(id)


## 当たった結果を数える、ただ1つの入口。ホストでなければ何もしない。
## lost: 実際に減った体力。fell: これで倒れたか。shield: 乗り物などの盾を実際に減らした量(ダメージだけに足し、アシストには数えない)
func add(who: int, victim: int, lost: float, fell: bool, shield := 0.0) -> void:
	if not Net.is_host or not _game.running() or _down.has(victim):
		return
	if who != victim and lost + shield > 0.0:
		_row(who)[DAMAGE] += lost + shield
		var dealt: Dictionary = _dealt.get_or_add(victim, {})
		dealt[who] = dealt.get(who, 0.0) + lost
		_changed = true
	if not fell:
		return
	_down[victim] = true
	_changed = true
	_row(victim)[DEATHS] += 1
	if who != victim:
		_row(who)[KILLS] += 1
	var need: float = Rules.max_health(Net.team_of(victim)) * ASSIST - 0.01
	var helpers: Dictionary = _dealt.get(victim, {})
	for id: int in helpers:
		if id != who and helpers[id] >= need:  # 自爆でも、そこまで削った人には付く
			_row(id)[ASSISTS] += 1
	downed.emit(who, victim)


func _row(id: int) -> Array:
	return _table.get_or_add(id, [0, 0, 0, 0.0])


## 1人分の [キル, デス, アシスト, ダメージ]。ダメージは四捨五入
func of(id: int) -> Array:
	var row: Array = _table.get(id, [0, 0, 0, 0.0])
	return [row[KILLS], row[DEATHS], row[ASSISTS], roundi(row[DAMAGE])]


## チームの人を、与えたダメージの多い順に。抜けた人は名簿にいないので出ない
func ranking(team: int) -> Array:
	var out := Net.members(team)
	out.sort_custom(func(a: int, b: int) -> bool:
		var x := of(a)
		var y := of(b)
		for key: int in [DAMAGE, KILLS, ASSISTS]:
			if x[key] != y[key]:
				return x[key] > y[key]
		return a < b)  # 全員の画面で同じ並びにする
	return out


func send() -> void:
	if not Net.is_host:
		return
	_changed = false
	_wait = SEND_EVERY
	Net.send_event("stats", [Net.roster.keys().filter(func(id: int) -> bool: return _table.has(id)).map(func(id: int) -> Array: return [id] + of(id))])


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _changed and _wait <= 0.0:
		send()


func _on_event(title: String, d: Array, _who: int) -> void:
	if title != "stats" or Net.is_host or not _game.running() or d.size() != 1 or not d[0] is Array or d[0].size() > Net.MAX_PLAYERS:
		return
	var next := {}
	for row: Variant in d[0]:
		if not row is Array or row.size() != 5 or not row.all(func(v: Variant) -> bool: return v is int) \
				or row.slice(1).any(func(v: int) -> bool: return v < 0 or v > MOST):
			return
		if Net.roster.has(row[0]):
			next[row[0]] = [row[1], row[2], row[3], float(row[4])]
	_table = next

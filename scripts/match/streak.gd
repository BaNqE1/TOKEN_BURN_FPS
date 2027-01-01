extends Node
## キルストリーク1つの土台。呼べるかの判断、使ったこと、ほかの人への知らせまでを共通にする。
## 新しく作るときは、これを継いで _begin(自分が使う)と _arrive(ほかの人が使った)を書き、streaks.gd の list に足す。

const StreakData := preload("res://scripts/match/streak_data.gd")
const Player := preload("res://scripts/player/player.gd")
const Rules := preload("res://scripts/match/rules.gd")

signal told(text: String, kind: int)  # 画面に出す文。kind: 0=案内 1=味方のこと -1=敵のこと

var info: StreakData  # 共通の数値
var held := false     # 呼べるようになり、まだ使っていない
var left := 0         # 呼べるまでの残り人数。streaks.gd が入れる
var _main: Node


func setup(main: Node) -> void:
	_main = main
	Net.event_received.connect(_on_event)


# ---- 種類ごとに書く所 ----

## いま使っている途中か
func active() -> bool:
	return false


## その場の事情で使えない理由。使えるなら空
func _blocked() -> String:
	return ""


## ほかの人へ送る中身。_begin の直前に呼ばれる
func _words() -> Array:
	return []


func _begin() -> void:
	pass


## 練習中に、もう一度押した
func _cancel() -> void:
	pass


## ほかの人が使った。中身がおかしければ false
func _arrive(_d: Array, _who: int) -> bool:
	return false


## ラウンドやマップが変わった
func clear() -> void:
	pass


## 使っている間、画面に出す残りなど
func status() -> String:
	return ""


# ---- 共通 ----

## いま呼べない理由。呼べるなら空
func why_not() -> String:
	if not Rules.streaks_allowed():
		return "このルールでは%sは使えません(体力%d以上のルールで使えます)" % [info.title, Rules.TOUGH_HEALTH]
	if _main.online():
		if not held:
			return "%sを%sには、倒れずにあと%d人" % [info.title, info.verb, left]
		if _main.game.phase != _main.game.Phase.LIVE:
			return "%sは撃ち合いの間だけ使えます" % info.title
	return _blocked()


func press() -> void:
	if _main.player.dead or Net.spectating():
		return
	if active():
		if not _main.online():
			_cancel()
		return
	var reason := why_not()
	if reason != "":
		told.emit(reason, 0)
		Sfx.own("locked", -6.0)
		return
	var words := _words()
	if _main.online():
		held = false
		Net.send_event(info.action, [_main.game.round_id] + words)
		_main.game.lives.expose()
	_begin()


func _on_event(title: String, d: Array, who: int) -> void:
	if title != info.action or d.is_empty() or not d[0] is int or d[0] != _main.game.round_id or not _main.game.running() \
			or not Rules.streaks_allowed() or not Net.roster.has(who) or Net.team_of(who) == Net.WATCH:
		return
	if _arrive(d.slice(1), who):
		var enemy := Net.team_of(who) != Net.side()
		Sfx.own(info.alert_sound if enemy else "zone_open", -5.0)
		told.emit(info.alert % [Net.name_of(who) if Net.spectating() else info.enemy_word if enemy else "味方"], -1 if enemy else 1)

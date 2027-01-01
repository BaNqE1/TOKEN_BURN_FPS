extends "res://scripts/match/streak.gd"
## キルストリークの2丁SMG。主武器と入れ替わり、倒れるか、ラウンドが変わるまで使える。
## 相手の画面に出る銃は、いつもの体の状態の知らせ(snapshot.gd)で伝わる。

const TwinData := preload("res://scripts/match/twin_data.gd")

var data: TwinData = preload("res://data/twin_streak.tres")


func _init() -> void:
	info = data


func active() -> bool:
	return _main.player.lent != null and not _main.player.dead


func _blocked() -> String:
	var player: Player = _main.player
	if player.mech:
		return "メカを降りてから使ってください"
	if player.throw_progress() >= 0.0 or player.swing_progress() >= 0.0 or player.staggered():
		return "いまは手がふさがっています"
	return ""


func _begin() -> void:
	_main.player.lend(data.gun)


func _cancel() -> void:
	_main.player.lend(null)


func _arrive(d: Array, who: int) -> bool:
	var body: Node = _main.remotes.get(who)
	return d.is_empty() and body != null and not body.dead and body.playing


func clear() -> void:
	_main.player.lend(null)

extends Node
## 炎上スラグで燃えている人。燃えて減る分も、弾と同じ "hit" で全員に伝わる(部位は burn)。
## 誰が誰を燃やしているかは、スラグの命中の知らせから全員が同じように数える。ダメージを決めるのは、燃やした人の画面だけ。
## 2人が同じ人を燃やしたら、番号の小さい人だけが与え、その火が消えたらもう1人が続ける。重ねても倍にならず、時間が延びる。

const KillInfo := preload("res://scripts/match/kill_info.gd")
const Rules := preload("res://scripts/match/rules.gd")
const Flames := preload("res://scripts/weapons/flames.gd")
const EVERY := 0.5    # この秒数ごとに
const DAMAGE := 5.0   # これだけ減る
const TIMES := 6      # 1発で燃える回数。合計30、3秒

signal hit(shot: Dictionary)  # 自分の火が誰かを焼いた

var _main: Node
var _fires := {}  # 体(自分、ほかの人、練習の的) -> {life: 命の番号, by: {燃やした人: 残り回数}, wait: 次までの秒数, flames: 見た目}


func setup(main: Node) -> void:
	_main = main
	Flames.prepare()
	main.grenades.cleared.connect(clear)  # ラウンドやマップが変わった
	main.game.round_ended.connect(func(_winner: int, _reason: String) -> void: clear())
	main.player.weapon.fired.connect(_on_fired)


func clear() -> void:
	for body: Variant in _fires.keys():
		_put_out(body)


func burning(body: Node) -> bool:
	return _fires.has(body)


func _on_fired(shot: Dictionary) -> void:
	for each: Dictionary in shot.hits:
		if KillInfo.ignites(KillInfo.of(each), each.part) and not each.killed:
			ignite(Net.my_id(), each.target)


## 火が付く。もう燃えていれば、時間が延びるだけ
func ignite(who: int, body: Node) -> void:
	if _gone(body):
		return
	if _fires.has(body) and _fires[body].life != _life(body):
		_put_out(body)
	if not _fires.has(body):
		_fires[body] = {"life": _life(body), "by": {}, "wait": EVERY, "flames": null}
		if body != _main.player:  # 自分が燃えているのは、画面の縁の色で分かる(hud.gd)
			var flames := Flames.new()
			add_child(flames)
			_fires[body].flames = flames
			Sfx.at("burn", body.global_position + Vector3.UP, 20.0)
	_fires[body].by[who] = TIMES


func _life(body: Node) -> int:
	return body.life if "life" in body else 0


## もう燃やせない体か。倒れた、復活した直後、抜けた
func _gone(body: Variant) -> bool:
	if not is_instance_valid(body) or not body.is_inside_tree():
		return true
	if body == _main.player:
		return body.dead or body.protect > 0.0
	return body.dead or body.protect > 0.0 or not body.playing if "playing" in body else not body.visible


func _put_out(body: Variant) -> void:
	if is_instance_valid(_fires[body].flames):
		_fires[body].flames.stop()
	_fires.erase(body)


func _physics_process(delta: float) -> void:
	for body: Variant in _fires.keys():
		if not _fires.has(body):  # この回で誰かが倒れてラウンドが終わり、全部消えた
			continue
		var fire: Dictionary = _fires[body]
		for who: int in fire.by.keys():
			if who != Net.my_id() and (not Net.roster.has(who) or Net.roster[who].away):
				fire.by.erase(who)  # 燃やした人が抜けた
		if _gone(body) or fire.life != _life(body) or fire.by.is_empty():
			_put_out(body)
			continue
		if fire.flames:
			fire.flames.global_position = body.global_position + Vector3.UP * 0.8
			fire.flames.visible = body.visible
		fire.wait -= delta
		if fire.wait > 0.0:
			continue
		fire.wait += EVERY
		var owner_id: int = fire.by.keys().min()
		for who: int in fire.by.keys():
			fire.by[who] -= 1
			if fire.by[who] <= 0:
				fire.by.erase(who)
		if owner_id == Net.my_id():
			_scorch(body)


## 自分の火が焼く。メカに乗っていれば、シールドが受ける
func _scorch(body: Node) -> void:
	if not body.reachable():
		return
	var at: Vector3 = body.global_position + Vector3.UP
	var shot := {"target": body, "part": "burn", "damage": DAMAGE * Rules.scale(Rules.SHOTGUN), "kind": KillInfo.GunModels.MICHIRU, "fire": true, "walls": 0, "wall": 1.0,
			"end": at, "distance": at.distance_to(_main.player.eye_position())}
	shot.killed = body.take_hit(shot)
	hit.emit(shot)

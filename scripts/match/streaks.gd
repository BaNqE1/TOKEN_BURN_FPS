extends Node
## キルストリークの管理。倒れずに続けて倒した数を1つだけ数え、届いたものを呼べるようにする。
## 数はそれぞれの人が自分の分だけ数える。呼べるようになった分は、使うか試合が始まるまで、倒れても残る。
## 増やすとき: streak.gd を継いだものを list に足し、data に数値、net.gd の RELAYED に知らせの名前、tools/icons/make.gd に絵を足す。
## どれを使うかは、1つのキーで開くサークル(streak_wheel.gd)で選ぶ。

const Streak := preload("res://scripts/match/streak.gd")
const Mechs := preload("res://scripts/match/mechs.gd")
const Drones := preload("res://scripts/match/drones.gd")
const Twins := preload("res://scripts/match/twins.gd")
const Uavs := preload("res://scripts/match/uavs.gd")
const StreakWheel := preload("res://scripts/ui/streak_wheel.gd")
const StreakHud := preload("res://scripts/ui/streak_hud.gd")

var mechs := Mechs.new()
var drones := Drones.new()
var twins := Twins.new()
var uavs := Uavs.new()
var wheel := StreakWheel.new()
var list: Array[Streak] = [drones, uavs, mechs, twins]  # 画面に出す順。要る人数の少ないものから
var count := 0  # 倒れずに続けて倒した数。いちばん多く要るものに届いたら、0から数え直す


func setup(main: Node) -> void:
	for each in list:
		add_child(each)
		each.setup(main)
		main.grenades.cleared.connect(each.clear)
	main.get_node("HUD").add_view(StreakHud.new(), self)
	main.get_node("HUD").add_view(wheel, self)
	main.game.felled.connect(_on_felled)
	main.game.phase_changed.connect(func(phase: int) -> void:
		if phase == main.game.Phase.FREEZE and main.game.round_id == 0:
			reset())
	_tell_left()


## 試合の初め
func reset() -> void:
	count = 0
	for each in list:
		each.held = false
	_tell_left()


func _on_felled(who: int, victim: int, part: String, _info: int) -> void:
	if victim == Net.my_id():
		count = 0
	elif who == Net.my_id() and not list.any(func(each: Streak) -> bool: return each.info.kill_part == part and not each.info.chains):
		count += 1
		for each in list:
			if each.info.kills_needed == count:
				each.held = true
		if count >= _top():
			count = 0
	_tell_left()


func _top() -> int:
	return list.map(func(each: Streak) -> int: return each.info.kills_needed).max()


func _tell_left() -> void:
	for each in list:
		each.left = each.info.kills_needed - count
		if each.left <= 0:  # もう使った。次の周で、また数える
			each.left += _top()

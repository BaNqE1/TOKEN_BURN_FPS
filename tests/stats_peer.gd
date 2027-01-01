extends "res://tests/team_peer.gd"
## 5つのプロセスで成績表を比べるテストの1つ。stats_check.py が起動する。引数は team_peer.gd と同じ。0と2がA、1と3がB
## 1: 0が1を削り、2が1を倒し、0と2が同時に3を倒す。4が途中で来る  2: 0と1が相打ち、3に削られた2が自爆し、3が4を倒す。1が待機画面へ抜ける
## 3: 1なしで、2が3を倒す。1が戻る  4: 0が1と3を倒して決着。4が退出し、もう一度始めると0に戻る

var bout := 1


func _ready() -> void:
	super()
	game.config.win_score = 3
	game.config.round_end_time = 1.0
	game.config.zone_appear_time = 10.0
	game.round_ended.connect(_on_end)


## 当たったことにする。弾の計算は、ほかのテストで見ている
func hit(at: int, damage: float) -> void:
	if game.hittable():
		body(at).take_hit({"part": "chest", "damage": damage})


func table(title: String) -> void:
	var out := []
	for i in 5:
		for id: int in Net.roster:
			if Net.name_of(id) == NAMES[i]:
				out.append("%d:%s" % [i, "/".join(game.stats.of(id).map(func(v: int) -> String: return str(v)))])
	line(["table", title, " ".join(out)])


func _on_end(_winner: int, _reason: String) -> void:
	var title := str(bout * 10 + game.round_id)
	await wait(0.5)
	table(title)
	if title == "14":
		var board: Control = main.get_node("HUD")._scores
		line(["done", board.visible])
		if me == 4:
			get_tree().quit()
			Net.leave()
			return
		await wait(1.2)
		bout = 2
		if me == 2:
			game.rematch()


func _on_phase(phase: int) -> void:
	if phase != game.Phase.LIVE:
		return
	main.player.global_position = [Vector3(-4.5, 0.01, 2.6), Vector3(4.5, 0.01, 2.6), Vector3(-5.2, 0.01, 2.6),
			Vector3(5.2, 0.01, 2.6), Vector3(-17.0, 0.01, 0)][me]
	match bout * 10 + game.round_id:
		11:
			for i in 100:  # PCが重いと、始まってから相手が現れるまで少しかかる
				if [1, 3].all(func(other: int) -> bool: return other == me or body(other) != null):
					break
				await wait(0.05)
			await wait(0.5)
			if me == 0:
				hit(1, 30.0)
			await wait(0.4)
			if me == 2:
				hit(1, 200.0)
			await wait(0.3)
			var board: Control = main.get_node("HUD")._scores
			var before := board.visible
			Input.action_press("scores")
			await wait(0.1)
			line(["key", before, board.visible])
			Input.action_release("scores")
			table("途中")
			while main.remotes.size() < 4:  # 遅れて来る人を待つ
				await wait(0.05)
			await wait(1.5)
			if me in [0, 2]:
				hit(3, 200.0)
		12:
			await wait(0.5)
			if me == 3:
				hit(2, 25.0)
			await wait(0.4)
			if me == 2:
				game.report_self(200.0, true, Vector3.ZERO)
			await wait(0.4)
			if me == 3:
				hit(4, 200.0)
			await wait(0.4)
			if me == 0:
				hit(1, 200.0)
			elif me == 1:
				hit(0, 200.0)
				await wait(0.3)
				main.back_to_lobby()
				await wait(2.0)  # 3ラウンド目の間に戻り、4ラウンド目から入る
				main.rejoin()
		13:
			await wait(0.6)
			if me == 2:
				hit(3, 40.0)
				hit(3, 200.0)
		14:
			await wait(0.5)
			table("戻った")
			if me == 0:
				hit(1, 200.0)
				hit(3, 200.0)
		21:
			await wait(0.5)
			table("21")
			await wait(0.5)
			get_tree().quit()

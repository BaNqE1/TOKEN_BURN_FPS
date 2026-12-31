extends RefCounted
## マップの一覧。番号ではなく名前で送るので、途中に足しても対戦相手とずれない。

const LIST := {
	"arena": ["本番マップ", "res://scenes/maps/arena_02.tscn", "40×28m  いろいろな距離で撃ち合う"],
	"open": ["広場", "res://scripts/map/arena_open.gd", "32×20m  遮蔽が少ない、撃ち合い勝負"],
	"lab": ["研究所", "res://scripts/map/arena_lab.gd", "32×22m  開け閉めできるドアと、せり上がる壁"],
	"tower": ["二階と窓", "res://scripts/map/arena_tower.gd", "36×24m  2階建ての家が2軒。窓と橋で撃ち合う"],
	"twin": ["二つの庭", "res://scripts/map/arena_twin.gd", "34×24m  近くの2か所が同時に開く"],
	"point": ["ハードポイント", "res://scripts/map/arena_point.gd", "36×28m  エリアが8秒ごとに移動"],
	"small": ["小さいマップ", "res://scenes/maps/arena_01.tscn", "24×16m  すぐに接敵"],
	"range": ["射撃場", "res://scenes/maps/test_room.tscn", "練習用"],
}


const SHUFFLE := "ラウンドごとに変わる"


## 対戦で選べる名前
static func playable() -> Array:
	return LIST.keys().filter(func(k: String) -> bool: return k != "range")


static func make(which: String) -> Node3D:
	var from: Resource = load(LIST[which][1])
	return from.instantiate() if from is PackedScene else from.new()

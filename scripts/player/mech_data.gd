extends "res://scripts/match/streak_data.gd"
## キルストリークで呼ぶメカの数値。呼べる人数などは streak_data.gd。data/mech.tres をGodotで開くと、画面から変更できる。
## 榴弾の爆風と飛び方は data/weapons/mech_shell.tres。

const GrenadeData := preload("res://scripts/weapons/grenade_data.gd")
const Rules := preload("res://scripts/match/rules.gd")

@export var shield := 500.0        ## 乗っている間、ダメージを先に受ける量
@export var call_time := 0.8       ## 呼んでから動けるまで(秒)

@export_group("乗っている間の体")
@export var eye := 1.88            ## 目の高さ(m)
@export var height := 2.05         ## 壁や天井に当たる高さ(m)。入口は低い所で 2.3m
@export var room := 0.55           ## 呼ぶときに、周りに空いていてほしい半径(m)
@export_range(0.3, 1.2) var move_scale := 0.8  ## 歩きの速さの倍率
@export_range(0, 1) var jump_scale := 0.7      ## ジャンプの高さの倍率

@export_group("榴弾 (体力100)")
@export var shell: GrenadeData
@export var direct_damage := 90.0  ## 直撃した相手が受ける量
@export var interval := 1.1        ## 次を撃てるまで(秒)
@export var clip := 4              ## 続けて撃てる数
@export var reload_time := 2.5
## 体力を多くしたルールで、威力をどれだけ増やすか。0=増やさない 0.5=体力4倍で威力2倍 1=体力と同じ倍率
@export_range(0, 1) var health_power := 0.5


## いまの決まりでの、榴弾の威力の倍率
func power() -> float:
	return pow(Rules.max_health() / 100.0, health_power)

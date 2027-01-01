extends Resource
## グレネードの数値。data/weapons/grenade.tres をGodotで開くと、画面から変更できる。

@export var per_round := 1          ## 1ラウンドに持てる数
@export var fuse := 2.0             ## 投げてから爆発まで(秒)
@export var throw_speed := 19.0     ## m/s
@export var throw_lift_deg := 10.0  ## 視線より上へ投げる角度
@export var gravity := 14.0
@export var bounce := 0.42          ## 跳ね返りで残る速さ

@export_group("爆発 (体力100)")
@export var damage := 120.0         ## 近くで全身に受けたとき
@export var full_radius := 1.3      ## m。ここまでは減らない
@export var radius := 5.0           ## m。ここで0になる
@export_range(0.5, 4) var curve := 1.0  ## 減り方。1=まっすぐ減る。大きいほど、中心を外れると早く弱まる
@export_range(0, 1) var self_scale := 0.6  ## 自分の爆発で受ける割合

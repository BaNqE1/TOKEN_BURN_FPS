extends "res://scripts/match/streak_data.gd"
## UAVの数値。data/uav.tres をGodotで開くと、画面から変更できる。

@export var health := 500.0         ## 撃ち落とすのに要るダメージ。体力のルールでは変わらない
@export var life_time := 30.0       ## 飛んでいられる時間(秒)
@export var sweep := 3.0            ## 敵の位置にピンを立てる間隔(秒)
@export var altitude := 16.0        ## 飛ぶ高さ(m)
@export var speed := 7.0            ## 飛ぶ速さ(m/秒)
@export_range(0, 1) var circle := 0.62  ## 回る輪の半径。マップの短いほうの辺の半分に対する割合

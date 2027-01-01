extends "res://scripts/match/streak_data.gd"
## キルストリークで出すドローンの数値。data/drone.tres をGodotで開くと、画面から変更できる。

@export var health := 150.0         ## 撃ち落とすのに要るダメージ。体力のルールでは変わらない
@export var life_time := 40.0       ## 飛んでいられる時間(秒)

@export_group("動き")
@export var patrol_speed := 3.0     ## 見回るときの速さ(m/秒)
@export var chase_speed := 4.4      ## 追うときの速さ。ダッシュ(6.2)なら振り切れる
@export var turn_speed := 170.0     ## 向きを変える速さ(度/秒)
@export var keep := 7.0             ## 見えている相手には、これより近づかない(m)

@export_group("見つける")
@export var sight := 30.0           ## 見える距離(m)
@export var sight_angle := 65.0     ## 正面から何度までが見えるか。追っている間は全方向
@export_range(0, 1) var hearing := 0.6       ## 足音の届く距離の、この割合より近ければ気づく
@export_range(0, 1) var hearing_wall := 0.6  ## 壁の向こうの足音では、さらにこの倍率
@export var give_up := 4.0          ## 見失ってから、見回りに戻るまで(秒)

@export_group("射撃 (続けて当たると、毎秒 damage × burst ÷ every)")
@export var damage := 5.0           ## 1発。どこに当たっても同じ
@export var burst := 3              ## 1回に続けて撃つ数
@export var every := 1.5            ## 次の1回まで(秒)
@export var gap := 0.12             ## 続けて撃つ間隔(秒)
@export var lock_time := 0.7        ## 見つけてから撃ち始めるまで(秒)
@export var reach := 24.0           ## 撃つ距離(m)
@export var spread := 0.9           ## 弾の散り(度)

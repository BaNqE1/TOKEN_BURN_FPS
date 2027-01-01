extends Resource
## 近接攻撃(ロールケーキ)の数値。data/weapons/melee.tres をGodotで開くと、画面から変更できる。

@export var damage := 100.0          ## どこに当たっても同じ
@export var reach := 2.1             ## 目から届く距離(m)
@export var angle_deg := 38.0        ## 画面の中心から、これだけ外れていても当たる
@export var hit_time := 0.12         ## 押してから当たるまで(秒)
@export var swing_time := 0.6        ## 押してから、次に撃てるか振れるまで(秒)

@export_group("盾")
@export var shield_stagger := 1.25    ## 盾をのけぞらせる時間(秒)。この間は盾で守れず、撃てない
@export_range(0, 1) var stagger_move_scale := 0.6  ## のけぞっている間の移動の速さ

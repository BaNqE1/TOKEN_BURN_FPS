extends Resource
## ラウンドの決まり。data/match.tres をGodotで開くと、画面から変更できる。

@export_group("ラウンド")
@export var win_score := 5            ## 先に何ラウンド取れば勝ちか
@export var round_time := 60.0        ## 1ラウンドの長さ(秒)。過ぎたら引き分け
@export var first_freeze_time := 3.0  ## 最初のラウンドで動けるまで
@export var freeze_time := 1.0        ## 2ラウンド目以降で動けるまで
@export var map_freeze_time := 2.0    ## マップが変わったラウンドで動けるまで。周りを見る時間
@export var round_end_time := 2.0     ## 決着から次のラウンドまで

@export_group("中央の制圧")
@export var zone_appear_time := 15.0  ## 開始から何秒で出るか
@export var zone_hold_time := 7.0     ## 合計何秒踏めば勝ちか
@export var zone_half_size := 1.6     ## 中心から端まで(m)。本番マップは arena_02.gd の ZONE を使う

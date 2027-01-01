extends Resource
## ラウンドの決まり。data/match.tres をGodotで開くと、画面から変更できる。

@export_group("ラウンド")
@export var win_score := 5            ## 先に何ラウンド取れば勝ちか
@export var round_time := 60.0        ## 1ラウンドの長さ(秒)。過ぎたら引き分け
@export var first_freeze_time := 3.0  ## 最初のラウンドで動けるまで
@export var freeze_time := 1.0        ## 2ラウンド目以降で動けるまで
@export var map_freeze_time := 2.0    ## マップが変わったラウンドで動けるまで。周りを見る時間
@export var round_end_time := 2.0     ## 決着から次のラウンドまで

@export_group("途中で復活するモード")
@export var long_time := 600.0        ## 試合の長さ(秒)。過ぎたら多いほうの勝ち
@export var respawn_time := 3.0       ## 倒れてから復活するまで(秒)
@export var protect_time := 1.5       ## 復活した直後に、弾が当たらない時間(秒)。撃つ、殴る、投げると切れる
@export var restore_time := 60.0      ## 割れた窓や開いた戸を、この秒数ごとに元へ戻す

@export_group("コンクエスト")
@export var flag_time := 7.0          ## 1人で地点を確保するまで(秒)
@export var flag_extra := 0.3         ## 相手より1人多くなるごとに、確保の速さへ足す倍率
@export var flag_fade := 2.0          ## 誰もいなくなったゲージが戻りきるまで。flag_time の何倍か
@export var flag_point_time := 1.0    ## 確保した地点1つで、1点が入る間隔(秒)
@export var flag_goal := 50           ## 先に何点で勝ちか

@export_group("チームデスマッチ")
@export var kills_duel := 10   ## 1対1で、勝ちになるキル数
@export var kills_team := 30   ## 2対1と2対2のとき
@export var kills_more := 10   ## 多いほうのチームが3人以上なら、1人増えるごとに足す数

@export_group("中央の制圧")
@export var zone_appear_time := 15.0  ## 開始から何秒で出るか
@export var zone_hold_time := 7.0     ## 合計何秒踏めば勝ちか
@export var zone_half_size := 1.6     ## 中心から端まで(m)。本番マップは arena_02.gd の ZONE を使う

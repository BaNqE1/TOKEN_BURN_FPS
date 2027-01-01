extends Resource
## キルストリーク1つに共通の数値と言葉。data/*.tres をGodotで開くと、画面から変更できる。

@export var title := ""             ## 画面に出す名前
@export var action := ""            ## ほかの人への知らせの名前(net.gd の RELAYED)
@export var icon := ""              ## 選ぶサークルに出す絵(models/icons)
@export var kills_needed := 3       ## 倒れずに何人倒すと呼べるか
@export var kill_part := ""         ## これで倒したときの部位の名前
@export var chains := true          ## これで倒した分も、次のキルストリークの数に入れるか
@export var verb := "呼ぶ"           ## 画面の案内に出す動作
@export var alert := "%sが呼んだ"    ## 呼ばれたときに、ほかの人の画面へ出す文。%s は人
@export var enemy_word := "敵"       ## alert に入れる、敵の呼び方
@export var alert_sound := "mech_alarm"

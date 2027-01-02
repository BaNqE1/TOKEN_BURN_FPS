extends Resource
## 武器の数値。data/weapons/ の .tres をGodotで開くと、画面から変更できる。
## 新しい銃は .tres を複製して数値を変えれば作れる。

@export var display_name := "AR"
const Rules := preload("res://scripts/match/rules.gd")

@export var model := 0                   ## 見た目と音の番号(gun_models.gd)
@export var shield := false              ## 盾。撃てない代わりに、持っている間は前からの弾を止める
@export var scope := false               ## 狙うとスコープの画面になる
@export var bolt_action := false         ## 1発ごとにボルトを引く
@export_range(0.3, 1.2) var move_scale := 1.0  ## 持っている間の移動の速さ
@export var still_ads := false           ## 立っているときは、止まっていないと狙えない。狙っている途中で動くと、すぐ解ける
@export_range(0, 1) var crouch_ads_move := 1.0  ## しゃがんで狙いながら動く速さの倍率(still_ads の銃だけ)
@export var bolt_time := 0.75            ## ボルトを引く動きの長さ(秒)

@export_group("弾の種類")
@export var ammo_name := ""              ## 選べる銃だけ: いまの弾の名前
@export var other_ammo: Resource         ## もう1種類の弾を込めたときの数値。弾数は同じにする
@export var burns := false               ## 当たった人が燃える(fires.gd)

@export_group("ダメージ (体力100)")
@export var chest_damage := 32.0
@export var belly_damage := 32.0
@export_range(0, 1) var limb_scale := 0.6  ## 腕と脚は、胸のダメージのこの倍率。体力を選ぶルールでは、ルールの倍率を使う

@export var head_kills := true           ## 頭に当たれば1発で倒す。体力を選ぶルールでは効かない
@export var shotgun := false             ## ショットガン。ルールの「ショットガンの威力」が効く
@export var mech_scale := 1.0            ## メカのシールドに与えるダメージの倍率。1より大きい銃では、乗り手の頭も同じダメージになる
@export var shield_stagger := 0.0        ## 弾が盾に当たったとき、盾をのけぞらせる時間(秒)

@export_group("散弾")
@export var pellets := 1                 ## 1発で飛ぶ粒の数。ダメージは1粒ごと
@export var pellet_spread := 0.0         ## 粒の広がり(度・中心から外側の粒まで)。形は毎回同じ

@export_group("距離減衰")
@export var falloff_start := 12.0       ## m。ここまでは減らない
@export var falloff_end := 25.0         ## m。ここで最低になる
@export_range(0, 1) var falloff_min := 0.75

@export_group("壁抜き")
@export var max_walls := 1              ## 1発で抜ける枚数
@export var max_thickness_cm := 25.0    ## これより長く壁の中を通ると止まる
@export_range(0, 1) var wall_entry_loss := 0.2  ## 当たっただけで失う割合
@export var wall_loss_per_cm := 0.02    ## 1cm進むごとに失う割合

@export_group("射撃")
@export var automatic := true            ## false なら1回押すごとに1発
@export var rounds_per_minute := 700.0
@export var magazine := 30
@export var reload_time := 1.8
@export var reload_extra := {}            ## リロード中に足す音。{進み具合(0..1): 音の名前}
@export var draw_time := 0.45            ## 持ち替えて撃てるまで
@export var sprint_delay := 0.0          ## 走った直後に撃てるまでの時間に足す秒数
@export var max_range := 200.0

@export var run_gun := false             ## 走りながら撃てる。前だけでなく、横や斜め前へも走れる

@export_group("ADS")
@export var ads_time := 0.22
@export var ads_zoom := 1.25
@export_range(0, 1) var ads_spread := 0.0  ## 狙ったときに残る拡散の割合。0 なら照準どおりに飛ぶ。0 より大きい銃は、のぞき込まず十字で狙う

@export_group("腰だめの拡散 (度・中心からの最大角)")
@export var hip_spread := 2.2
@export var hip_spread_moving := 1.4    ## 移動中に足す量
@export var hip_spread_running := 0.0   ## ダッシュ中に、さらに足す量。走りながら撃てる銃(run_gun)だけに効く
@export var hip_spread_per_shot := 0.25
@export var hip_spread_shot_max := 1.8
@export var hip_crouch_scale := 0.8
@export var air_spread := 4.0           ## 空中では ADS でも散る

@export_group("反動 (度)")
## 1発ごとの跳ね。x=右, y=上。毎回同じ順で出る
@export var recoil_pattern := PackedVector2Array([
	Vector2(0.00, 0.42), Vector2(0.04, 0.46), Vector2(-0.05, 0.50), Vector2(0.06, 0.50), Vector2(0.10, 0.48),
	Vector2(0.14, 0.44), Vector2(0.16, 0.40), Vector2(0.12, 0.36), Vector2(0.04, 0.34), Vector2(-0.08, 0.32),
	Vector2(-0.18, 0.30), Vector2(-0.24, 0.28), Vector2(-0.26, 0.26), Vector2(-0.22, 0.26), Vector2(-0.14, 0.26),
	Vector2(-0.04, 0.26), Vector2(0.08, 0.26), Vector2(0.18, 0.26), Vector2(0.24, 0.26), Vector2(0.26, 0.26),
	Vector2(0.22, 0.26), Vector2(0.14, 0.26), Vector2(0.02, 0.26), Vector2(-0.10, 0.26), Vector2(-0.18, 0.26),
	Vector2(-0.22, 0.26), Vector2(-0.18, 0.26), Vector2(-0.08, 0.26), Vector2(0.06, 0.26), Vector2(0.12, 0.26)])
@export var recoil_random := 0.0        ## 連射が続くと加わる、読めない揺れ(度)。最初の2発には付かない
@export var recoil_scale := 1.0         ## 全体の強さ。まずここを動かす
@export_range(0, 1) var tough_recoil := 1.0  ## 体力を選ぶルールで、 Rules.TOUGH_HEALTH 以上のときの反動の倍率
@export_range(0, 1) var crouch_recoil := 1.0  ## しゃがんで撃つときの反動の倍率
@export var kick_time := 0.04
@export var recover_delay := 0.1
@export var recover_rate := 9.0         ## 大きいほど早く元へ戻る
@export var pattern_reset_time := 0.3


## ルールで選んだ威力の倍率
func power() -> float:
	return Rules.scale(Rules.SHOTGUN if shotgun else Rules.AUTO if automatic else Rules.SINGLE)


## 距離と壁で減る前のダメージ
func part_damage(part: String) -> float:
	return _base(part) * power()


func _base(part: String) -> float:
	if part == "head":
		return INF if instant_head() else chest_damage * Rules.scale(Rules.HEAD)
	if part == "shield":
		return 0.0
	if part == "mech_head":  # メカに乗っている人。シールドが受けるので、頭でも1発にはならない
		return chest_damage * (Rules.scale(Rules.HEAD) if mech_scale == 1.0 else mech_scale)
	if part == "mech":
		return chest_damage * mech_scale
	if part in ["chest", "neck", "drone_body", "uav_body"]:
		return chest_damage
	if part == "belly" or part == "skirt":  # キャラの腰まわりは腹と同じ
		return belly_damage
	return chest_damage * (Rules.scale(Rules.LIMB) if Rules.tough else limb_scale)


## 頭に当たったら、残り体力に関係なく倒すか
func instant_head() -> bool:
	return head_kills and not Rules.tough


## いまの決まりでの、反動全体の強さ
func recoil() -> float:
	return recoil_scale * (tough_recoil if Rules.tough and Rules.health >= Rules.TOUGH_HEALTH else 1.0)


## 粒の飛ぶ向き。狙いの中心からのずれ(1m先でのm)。中心に1つ、内側に4つ、残りは外側の輪
func pattern() -> PackedVector2Array:
	var out := PackedVector2Array([Vector2.ZERO])
	var edge := tan(deg_to_rad(pellet_spread))
	for i in range(1, pellets):
		if i <= 4:
			out.append(Vector2.from_angle(TAU * (i - 0.5) / 4.0) * edge * 0.45)
		else:
			out.append(Vector2.from_angle(TAU * (i - 5) / (pellets - 5) + PI / 2) * edge)
	return out


func falloff(distance: float) -> float:
	return lerpf(1.0, falloff_min, clampf(inverse_lerp(falloff_start, falloff_end, distance), 0.0, 1.0))


## 壁の中を通った長さから、残る威力の割合を出す。0なら抜けない
func wall_factor(path_cm: float, density: float) -> float:
	var effective := path_cm * density
	if effective > max_thickness_cm:
		return 0.0
	return maxf(0.0, 1.0 - wall_entry_loss - wall_loss_per_cm * effective)


## 即死の頭は、距離や壁に関係しない
func final_damage(part: String, distance: float, wall: float) -> float:
	return Rules.INSTANT if part == "head" and instant_head() else part_damage(part) * falloff(distance) * wall

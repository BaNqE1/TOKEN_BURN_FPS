extends RefCounted
## 選べる装備の一覧。名前と説明は待機画面に出る。

const WeaponData := preload("res://scripts/weapons/weapon_data.gd")
const PRIMARY := [preload("res://data/weapons/ar.tres"), preload("res://data/weapons/sniper.tres"),
	preload("res://data/weapons/shield.tres"), preload("res://data/weapons/shotgun.tres"),
	preload("res://data/weapons/scar.tres"), preload("res://data/weapons/smg.tres"),
	preload("res://data/weapons/dmr.tres"),
	preload("res://data/weapons/michiru.tres"), preload("res://data/weapons/hina.tres"),
	preload("res://data/weapons/karin.tres"), preload("res://data/weapons/yukino.tres"),
	preload("res://data/weapons/mika.tres")]
const TWIN := preload("res://data/weapons/twin.tres")  # 選べない。キルストリークで手にする(twins.gd)
const SIDEARM := [preload("res://data/weapons/pistol.tres"), preload("res://data/weapons/silenced.tres"),
	preload("res://data/weapons/hoshino.tres"), preload("res://data/weapons/rio.tres"),
	preload("res://data/weapons/luger.tres"), preload("res://data/weapons/revolver.tres")]
const PRIMARY_NAMES := ["AR(シロコ)", "スナイパー(アル)", "盾(ホシノ)", "ショットガン(ツルギ)", "SCAR(ヨシミ)", "SMG(キサキ)", "DMR(ミドリ)", "炎のショットガン(ミチル)", "LMG(ヒナ)", "対戦車ライフル(カリン)", "AR(ユキノ)", "SMG(ミカ)"]
const SIDEARM_NAMES := ["拳銃(操祈)", "消音拳銃(HK-P30)", "拳銃(ホシノ)", "大口径拳銃(リオ)", "ルガー(アコ)", "リボルバー(ヒマリ)"]
const SHIELD_SIDEARM := 2  # 盾と組になる、ホシノの拳銃


## 実際に持つサブの番号。盾を選んでいる間は、いつもホシノの拳銃になる
static func sidearm_for(primary: int, sidearm: int) -> int:
	return SHIELD_SIDEARM if PRIMARY[primary].shield else sidearm

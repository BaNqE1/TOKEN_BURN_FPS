extends RefCounted
## 武器の番号(WeaponData.model)と、見た目・音の対応。通信でもこの番号を送る。

const GunModel := preload("res://scripts/weapons/gun_model.gd")
enum { AR, PISTOL, SNIPER, SILENCED, SHIELD, HOSHINO, RIO, TSURUGI, SCAR, AKO, KISAKI, HIMARI, MIDORI, TOKI, MICHIRU, HINA, KARIN, YUKINO, MIKA }
const MODELS := [preload("res://scripts/weapons/ar_model.gd"), preload("res://scripts/weapons/pistol_model.gd"),
	preload("res://scripts/weapons/sniper_model.gd"), preload("res://scripts/weapons/silenced_model.gd"),
	GunModel, preload("res://scripts/weapons/hoshino_model.gd"),
	preload("res://scripts/weapons/rio_model.gd"), preload("res://scripts/weapons/tsurugi_model.gd"),
	preload("res://scripts/weapons/scar_model.gd"), preload("res://scripts/weapons/ako_model.gd"),
	preload("res://scripts/weapons/kisaki_model.gd"),
	preload("res://scripts/weapons/himari_model.gd"), preload("res://scripts/weapons/midori_model.gd"),
	preload("res://scripts/weapons/toki_model.gd"),
	preload("res://scripts/weapons/michiru_model.gd"), preload("res://scripts/weapons/hina_model.gd"), preload("res://scripts/weapons/karin_model.gd"),
	preload("res://scripts/weapons/yukino_model.gd"), preload("res://scripts/weapons/mika_model.gd")]  # 盾は体の側(dummy.gd / player.gd)で出す
const SOUNDS := ["gun", "pistol", "sniper", "silenced", "draw", "pistol", "magnum", "shotgun", "scar", "luger", "smg", "revolver", "dmr", "twin", "blaster", "lmg", "cannon", "carbine", "burp"]
const REACH := [80.0, 60.0, 100.0, 11.0, 5.0, 60.0, 75.0, 90.0, 90.0, 60.0, 60.0, 75.0, 95.0, 60.0, 90.0, 95.0, 150.0, 85.0, 60.0]  # 発砲音が届く距離(m)
const LONG := [AR, SNIPER, TSURUGI, SCAR, KISAKI, MIDORI, MICHIRU, HINA, KARIN, YUKINO, MIKA]  # 両手を前後に離して構える銃
const TWIN := [TOKI]  # 両手に1丁ずつ持ち、左右交互に撃つ銃


## 散弾と炎上スラグを選べる銃で、スラグを撃ったか。番号は同じなので、飛んだ粒の数で見分ける
static func fiery(kind: int, count: int) -> bool:
	return kind == MICHIRU and count == 1


static func sound(kind: int, count: int) -> String:
	return "slug" if fiery(kind, count) else SOUNDS[kind]


static func create(kind: int) -> GunModel:
	return MODELS[kind].new()

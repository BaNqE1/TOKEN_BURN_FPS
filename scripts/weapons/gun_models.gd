extends RefCounted
## 武器の番号(WeaponData.model)と、見た目・音の対応。通信でもこの番号を送る。

const GunModel := preload("res://scripts/weapons/gun_model.gd")
enum { AR, PISTOL, SNIPER, SILENCED, SHIELD, HOSHINO }
const MODELS := [preload("res://scripts/weapons/ar_model.gd"), preload("res://scripts/weapons/pistol_model.gd"),
	preload("res://scripts/weapons/sniper_model.gd"), preload("res://scripts/weapons/silenced_model.gd"),
	GunModel, preload("res://scripts/weapons/hoshino_model.gd")]  # 盾は体の側(dummy.gd / player.gd)で出す
const SOUNDS := ["gun", "pistol", "sniper", "silenced", "draw", "pistol"]
const REACH := [80.0, 60.0, 100.0, 11.0, 5.0, 60.0]  # 発砲音が届く距離(m)
const LONG := [AR, SNIPER]  # 両手を前後に離して構える銃


static func create(kind: int) -> GunModel:
	return MODELS[kind].new()

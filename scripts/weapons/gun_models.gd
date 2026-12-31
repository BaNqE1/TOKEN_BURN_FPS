extends RefCounted
## 銃の名前(WeaponData.model)と見た目の対応。番号は持ち替えの順(0=主武器 1=サイドアーム)。

const GunModel := preload("res://scripts/weapons/gun_model.gd")
const MODELS := [preload("res://scripts/weapons/ar_model.gd"), preload("res://scripts/weapons/pistol_model.gd")]
const SOUNDS := ["gun", "pistol"]
const REACH := [80.0, 60.0]  # 発砲音が届く距離(m)


static func create(slot: int) -> GunModel:
	return MODELS[slot].new()

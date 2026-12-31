extends RefCounted
## 選べる装備の一覧。名前と説明は待機画面に出る。

const WeaponData := preload("res://scripts/weapons/weapon_data.gd")
const PRIMARY := [preload("res://data/weapons/ar.tres"), preload("res://data/weapons/sniper.tres"),
	preload("res://data/weapons/shield.tres"), preload("res://data/weapons/shotgun.tres")]
const SIDEARM := [preload("res://data/weapons/pistol.tres"), preload("res://data/weapons/silenced.tres"),
	preload("res://data/weapons/hoshino.tres"), preload("res://data/weapons/rio.tres")]
const PRIMARY_NAMES := ["AR(シロコ)", "スナイパー(アル)", "盾(ホシノ)", "ショットガン(ツルギ)"]
const SIDEARM_NAMES := ["拳銃(操祈)", "消音拳銃(HK-P30)", "拳銃(ホシノ)", "大口径拳銃(リオ)"]

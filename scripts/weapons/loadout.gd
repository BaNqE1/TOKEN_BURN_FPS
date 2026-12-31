extends RefCounted
## 選べる装備の一覧。名前と説明は待機画面に出る。

const WeaponData := preload("res://scripts/weapons/weapon_data.gd")
const PRIMARY := [preload("res://data/weapons/ar.tres"), preload("res://data/weapons/sniper.tres"),
	preload("res://data/weapons/shield.tres")]
const SIDEARM := [preload("res://data/weapons/pistol.tres"), preload("res://data/weapons/silenced.tres"),
	preload("res://data/weapons/hoshino.tres")]
const PRIMARY_NAMES := ["AR(シロコ)", "スナイパー(アル)", "盾(ホシノ)"]
const SIDEARM_NAMES := ["拳銃(操祈)", "消音拳銃(HK-P30)", "拳銃(ホシノ)"]

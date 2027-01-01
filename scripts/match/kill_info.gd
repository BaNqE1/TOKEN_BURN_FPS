extends RefCounted
## 何で、どう倒したか。1つの数にまとめて、命中の知らせと一緒に全員へ送る。

const GunModels := preload("res://scripts/weapons/gun_models.gd")
const Loadout := preload("res://scripts/weapons/loadout.gd")
const NOSCOPE := 1 << 8  # スコープ付きの銃を、のぞかずに撃った
const WALL := 1 << 9     # 壁を撃ち抜いて当てた
const FIRE := 1 << 10    # 炎上スラグ。直撃も、燃えて減った分(部位は burn)も
const ALL := 0xFF | NOSCOPE | WALL | FIRE


static func of(shot: Dictionary) -> int:
	return int(shot.get("kind", 0)) | (NOSCOPE if shot.get("noscope", false) else 0) | (WALL if shot.get("walls", 0) > 0 else 0) | (FIRE if shot.get("fire", false) else 0)


## 届いた数が、知っている武器と印だけでできているか
static func valid(info: int) -> bool:
	return info >= 0 and info & ~ALL == 0 and (info & 0xFF) < GunModels.MODELS.size() \
			and (info & FIRE == 0 or info & 0xFF == GunModels.MICHIRU)


## 当たった人が燃え始めるか。盾とメカのシールドとドローンに当たった弾では燃えない
static func ignites(info: int, part: String) -> bool:
	return info & FIRE != 0 and part not in ["burn", "shield", "shield_break", "grenade", "melee", "shell", "drone", "drone_body", "uav_body"] and not part.begins_with("mech")


## 武器の名前。グレネード、近接攻撃、メカの榴弾は、当たった部位の名前で分かる
static func weapon_name(info: int, part: String) -> String:
	if part == "grenade":
		return "グレネード"
	if part == "melee":
		return "ロールケーキ"
	if part == "shell":
		return "メカの榴弾"
	if part == "drone":
		return "シロコのドローン"
	var data := gun(info)
	return data.display_name if data else ""


## 使った銃の数値。なければ null
static func gun(info: int) -> Resource:
	for data: Resource in Loadout.PRIMARY + Loadout.SIDEARM + [Loadout.TWIN]:
		if data.model == info & 0xFF:
			return data
	return null


static func icon(info: int, part: String) -> Texture2D:
	return load("res://models/icons/%s.res" % (part if part in ["grenade", "melee", "shell", "drone"] else str(info & 0xFF)))


## 印の一覧。画面に出す順
static func marks(info: int, part: String) -> Array[String]:
	var out: Array[String] = []
	if part in ["grenade", "melee", "shell", "drone"]:
		return out
	if info & NOSCOPE:
		out.append("noscope")
	if info & WALL:
		out.append("wall")
	if info & FIRE:
		out.append("fire")
	if part == "head":
		out.append("head")
	return out


## 言葉にしたもの。例: ノースコープ 壁抜き ヘッドショット
static func words(info: int, part: String) -> String:
	return " ".join(marks(info, part).map(func(m: String) -> String:
		return {"noscope": "ノースコープ", "wall": "壁抜き", "fire": "炎上", "head": "ヘッドショット"}[m]))

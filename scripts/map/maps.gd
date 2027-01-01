extends RefCounted
## マップの一覧。番号ではなく名前で送るので、途中に足しても対戦相手とずれない。

const CONQUEST := ["brazil", "town", "office", "burner", "sand", "orbit"]  # コンクエストで使えるマップ(map_base.gd の flags がある)
const DEATHMATCH := ["park", "town", "burner", "sand", "orbit"]   # チームデスマッチで使えるマップ(respawns がある)
const LARGE := "large"  # 4番目がこれなら広いマップ。なければCQB

const LIST := {
	"arena": ["本番マップ", "res://scenes/maps/arena_02.tscn", "40×28m  いろいろな距離で撃ち合う"],
	"open": ["広場", "res://scripts/map/arena_open.gd", "32×20m  遮蔽が少ない、撃ち合い勝負"],
	"lab": ["研究所", "res://scripts/map/arena_lab.gd", "32×22m  開け閉めできるドアと、せり上がる壁"],
	"tower": ["二階と窓", "res://scripts/map/arena_tower.gd", "36×24m  2階建ての家が2軒。窓と橋で撃ち合う"],
	"twin": ["二つの庭", "res://scripts/map/arena_twin.gd", "34×24m  近くの2か所が同時に開く"],
	"point": ["ハードポイント", "res://scripts/map/arena_point.gd", "36×28m  エリアが8秒ごとに移動"],
	"small": ["小さいマップ", "res://scenes/maps/arena_01.tscn", "24×16m  すぐに接敵"],
	"burner": ["トークン焼却場", "res://scripts/map/arena_burner.gd", "40×28m  15秒で炉が開く。乗れるベルト、回る換気扇、撃つと崩れるコインの壁"],
	"town": ["ニュータウン", "res://scripts/map/arena_town.gd", "48×30m  2階建ての家が向かい合う通りに、戦車が2台", LARGE],
	"sand": ["砂塵", "res://scripts/map/arena_sand.gd", "44×30m  仕掛けなし。長い通り、半開きの扉、撃ち抜ける木箱だけの真っ向勝負", LARGE],
	"orbit": ["軌道エレベーター", "res://scripts/map/arena_orbit.gd", "44×30m  近未来の駅。自動ドア、透明にできる窓、ときどき消えるホログラムの壁", LARGE],
	"heli": ["ヘリポート", "res://scripts/map/arena_heli.gd", "54×34m  一段高い発着台と、ヘリが2機", LARGE],
	"depot": ["補給基地", "res://scripts/map/arena_depot.gd", "50×34m  屋根に上がれる倉庫と、広場の戦車", LARGE],
	"planks": ["長屋", "res://scripts/map/arena_planks.gd", "48×32m  薄い板の家が並ぶ。壁抜きが主役", LARGE],
	"station": ["駅", "res://scripts/map/arena_station.gd", "56×34m  一段高いホームと、通り抜けられる木造の電車", LARGE],
	"site": ["工事現場", "res://scripts/map/arena_site.gd", "52×34m  上から撃てる足場と、ベニヤの仕切り", LARGE],
	"office": ["オフィス", "res://scripts/map/arena_office.gd", "46×30m  吹き抜けの2階建て。割れる窓と、撃つと開く落とし戸", LARGE],
	"academy": ["キヴォトス学園", "res://scripts/map/arena_academy.gd", "48×32m  2階建ての校舎。通りを走る路面電車、光の盾、黒板の抜け道", LARGE],
	"china": ["龍門楼", "res://scripts/map/arena_china.gd", "46×30m  橋でつながる2つの楼閣。銅鑼で沈む影壁、爆竹の煙、空を回る龍", LARGE],
	"park": ["ゆうやけランド", "res://scripts/map/arena_park.gd", "50×32m  夕方の遊園地。乗れるコースター、回る木馬、割れる鏡の館、風船の垂れ幕", LARGE],
	"brazil": ["リオの丘", "res://scripts/map/arena_brazil.gd", "58×38m  2つの地点を結ぶゴンドラと、太鼓で動く山車、跳ね橋", LARGE],
	"range": ["射撃場", "res://scenes/maps/test_room.tscn", "練習用"],
}


## 対戦で選べる名前
static func playable() -> Array:
	return LIST.keys().filter(func(k: String) -> bool: return k != "range")


## 送られてきた、または保存してあった一覧から、使える名前だけを重なりなく取り出す
static func clean(pool: Variant) -> Array:
	return playable().filter(func(k: String) -> bool: return k in pool) if pool is Array else []


## "cqb" か "large" の名前だけ
static func of_kind(kind: String) -> Array:
	return playable().filter(func(k: String) -> bool: return is_large(k) == (kind == LARGE))


static func is_large(which: String) -> bool:
	return LIST[which].size() > 3


static func make(which: String) -> Node3D:
	var from: Resource = load(LIST[which][1])
	return from.instantiate() if from is PackedScene else from.new()

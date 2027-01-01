extends RefCounted
## 対戦モード。部屋を作った側が選び、マップやルールと一緒に全員へ伝わる。

const Maps := preload("res://scripts/map/maps.gd")
const MatchConfig := preload("res://scripts/match/match_config.gd")

enum { ROUNDS, CONQUEST, DEATHMATCH }

const NAMES := ["殲滅・制圧", "コンクエスト", "チームデスマッチ"]
const KEYS := ["rounds", "conquest", "deathmatch"]  # 設定に保存するときの名前

static var config: MatchConfig = preload("res://data/match.tres")
static var current := ROUNDS
static var kills := 30      # チームデスマッチの、勝ちになるキル数。試合の始めにホストが人数から決める


static func use(mode: int) -> void:
	current = mode


static func valid(mode: int) -> bool:
	return mode >= 0 and mode < NAMES.size() and usable(mode)


## 両チームの人数に合った、チームデスマッチのキル数。多いほうのチームで決める
static func kills_for(a: int, b: int) -> int:
	var most := maxi(a, b)
	return config.kills_duel if most <= 1 else config.kills_team + config.kills_more * (most - 2)


## 途中で復活する、1つの長い戦いか
static func respawning() -> bool:
	return current != ROUNDS


## そのモードで使えるマップ。まだ作っていない名前は入らない
static func maps(mode: int) -> Array:
	return Maps.playable() if mode == ROUNDS else Maps.clean(Maps.CONQUEST if mode == CONQUEST else Maps.DEATHMATCH)


static func usable(mode: int) -> bool:
	return not maps(mode).is_empty()


## 勝ちになる点
static func goal() -> int:
	return config.flag_goal if current == CONQUEST else kills if current == DEATHMATCH else config.win_score


## 待機画面に出す説明
static func describe(mode: int) -> String:
	match mode:
		CONQUEST:
			return "地点AとBを奪い合う。1人で%d秒、人数が多いほど速く確保\n確保した地点1つにつき%d秒ごとに1点。先に%d点で勝ち" % [
					config.flag_time, config.flag_point_time, config.flag_goal]
		DEATHMATCH:
			return "1対1は%dキル、2人チームは%dキルで勝ち。3人からは1人ごとに+%d\n倒れても%d秒で復活。%d分を過ぎたら、多いほうの勝ち" % [
					config.kills_duel, config.kills_team, config.kills_more, config.respawn_time, config.long_time / 60]
	return "%d本先取。相手を全滅させるか、%d秒後に開くエリアを\n累計%d秒踏むとラウンド獲得(両チームが中にいる間は停止)" % [
			config.win_score, config.zone_appear_time, config.zone_hold_time]

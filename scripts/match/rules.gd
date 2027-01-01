extends RefCounted
## 体力と頭のダメージ、人数差のハンデの決まり。部屋を作った側が選び、ラウンドの開始ごとに相手と合わせる。

const NAMES := ["頭は一撃(体力100)", "頭は2倍(体力を選ぶ)"]
const HEALTH_MIN := 100  # 頭が2倍のルールで選べる体力
const HEALTH_MAX := 1000
const HEALTH_STEP := 50
const TOUGH_HEALTH := 200  # これ以上の体力では、反動が変わる武器があり、キルストリークも使える
const HEAD_SCALE := 2.0  # 頭が1発にならないとき、胸のダメージの何倍か
const HANDICAPS := ["なし", "少ない側の体力を増やす", "少ない側のエリアを短くする", "体力とエリアの両方"]
const HANDICAP_MAX := 2.0  # 3対1より差が開いても、体力は2倍、エリアは半分まで
const INSTANT := 100.0 * HANDICAP_MAX  # 頭が一撃のルールで、頭に当たったときのダメージ。体力が増えた相手も倒れる

static var tough := false  # true なら、頭は1発にならず2倍
static var health := 200   # tough のときの体力
static var handicap := 0   # HANDICAPS の番号。1の桁が体力、2の桁がエリア
static var _health := [1.0, 1.0]  # チームごとの体力の倍率
static var _hold := [1.0, 1.0]    # チームごとの、エリアを取る秒数の倍率


## 決まりを1つの数で受け渡す。0 なら頭は一撃、それ以外は頭が2倍で、その体力
static func use(rule: int) -> void:
	tough = rule > 0
	if tough:
		health = rule


## キルストリークを使えるルールか
static func streaks_allowed() -> bool:
	return tough and health >= TOUGH_HEALTH


static func valid(rule: int) -> bool:
	return rule == 0 or rule >= HEALTH_MIN and rule <= HEALTH_MAX


## チームの人の体力の上限。省くと、ハンデなしの体力
static func max_health(team := -1) -> float:
	return roundf((float(health) if tough else 100.0) * (_health[team] if team >= 0 else 1.0))


static func hold_scale(team: int) -> float:
	return _hold[team]


## ラウンドの初めに、そのときの人数から倍率を決める。2対1なら2倍、3対2なら1.5倍
static func balance(kind: int, count_a: int, count_b: int) -> void:
	_health = [1.0, 1.0]
	_hold = [1.0, 1.0]
	if count_a == count_b or mini(count_a, count_b) < 1:
		return
	var few := 0 if count_a < count_b else 1
	var ratio := minf(HANDICAP_MAX, float(maxi(count_a, count_b)) / mini(count_a, count_b))
	if kind & 1:
		_health[few] = ratio
	if kind & 2:
		_hold[few] = 1.0 / ratio


## いま効いているハンデの説明。なければ空
static func describe(mine: int, hold_time: float) -> String:
	for team in 2:
		var parts := []
		if _health[team] != 1.0:
			parts.append("体力%.0f" % max_health(team))
		if _hold[team] != 1.0:
			parts.append("エリア%.1f秒" % (hold_time * _hold[team]))
		if not parts.is_empty():
			return "ハンデ: %sは%s" % ["味方" if team == mine else "敵", "、".join(parts)]
	return ""

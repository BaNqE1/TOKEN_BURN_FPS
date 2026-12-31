extends RefCounted
## 体力と頭のダメージの決まり。部屋を作った側が選び、ラウンドの開始ごとに相手と合わせる。

const NAMES := ["頭は一撃(体力100)", "頭は2倍(体力300)"]
const HEAD_SCALE := 2.0  # 頭が1発にならないとき、胸のダメージの何倍か

static var tough := false  # true なら体力300


static func max_health() -> float:
	return 300.0 if tough else 100.0

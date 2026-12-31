extends RefCounted
## 体の動きから、鳴らす音と「何mまで聞こえるか」を決める。
## 自分にも相手にも同じ決まりを使うので、自分の音の大きさから相手への聞こえ方が分かる。

const REACH_CROUCH := 3.0   # しゃがみ歩き: ほぼ無音
const REACH_SLOW := 7.0     # ADS歩き(約2.4m/s)
const REACH_SPRINT := 20.0  # ダッシュ。歩き(4m/s)は約12m
const REACH_LAND := 16.0
const REACH_SLIDE := 18.0
const REACH_VAULT := 12.0
const CROUCH_EYE := 1.35

enum { GROUND, AIR, SLIDE, VAULT }

var _walked := 0.0
var _state := GROUND
var _air := 0.0


## 戻り値: [[音の名前, 届く距離], ...]
func update(delta: float, velocity: Vector3, state: int, eye_height: float) -> Array:
	var out := []
	if state != _state:
		if state == SLIDE:
			out.append(["slide", REACH_SLIDE])
		elif state == VAULT:
			out.append(["vault", REACH_VAULT])
		elif _state == AIR and _air > 0.15:
			out.append(["land", REACH_LAND])
		_state = state
	_air = _air + delta if state == AIR else 0.0

	var speed := Vector2(velocity.x, velocity.z).length()
	if state != GROUND or speed < 0.6:
		_walked = 0.5  # 歩き始めの1歩目は早めに鳴る
		return out
	_walked += speed * delta
	var length := clampf(remap(speed, 2.0, 6.2, 0.95, 1.75), 0.95, 1.75)
	if _walked >= length:
		_walked = fmod(_walked, length)
		var reach := REACH_CROUCH
		if eye_height > CROUCH_EYE:
			reach = clampf(remap(speed, 2.4, 6.2, REACH_SLOW, REACH_SPRINT), REACH_SLOW, REACH_SPRINT)
		out.append(["step", reach])
	return out


## 自分に聞こえる大きさ。遠くまで届く音ほど大きい
static func own_db(reach: float) -> float:
	return linear_to_db(clampf(reach / REACH_SPRINT, 0.1, 1.0)) - 9.0

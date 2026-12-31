extends "res://scripts/weapons/gun_model.gd"
## 2丁の短機関銃: 飛鳥馬トキの銃。両腕を前へ突き出し、左右交互に撃つ。
## 原点は右手の握り(人形)、または2丁の真ん中(自分の画面)。

const APART := 0.2    # 人形の左右の手の間隔。dummy.gd の左手の位置もこれに合わせる
const BARREL := Vector3(0, 0.062, -0.34)  # 握りから見た銃口
const SUIT := Color(0.12, 0.15, 0.23)
const Weapon := preload("res://scripts/weapons/weapon.gd")

var guns: Array[Node3D] = []   # 右、左
var mags: Array[Node3D] = []
var _rest: Array[Transform3D] = []  # 構えたときの、それぞれの位置と向き
var _back := [0.0, 0.0]
var _side := 1


func _init() -> void:
	hip = Vector3(0, -0.15, -0.53)
	aim = Vector3(0, -0.135, -0.6)  # のぞき込まない。さらに前へ突き出すだけ
	held = Vector3(0, -0.13, 0.07)
	_rest = [_stance(0.0, 1.0, 0.0, 0.3), _stance(-APART, -1.0, 0.0, 0.3)]


## 上側を内へ傾けて(roll)持ち、銃口を真ん中へ寄せる(toe)
static func _stance(x: float, side: float, toe: float, roll: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, toe * side) * Basis(Vector3.BACK, roll * side), Vector3(x, 0, 0))


func _build() -> void:
	if first_person:
		_rest = [_stance(0.17, 1.0, 0.1, 0.32), _stance(-0.17, -1.0, 0.1, 0.32)]
	muzzle = _rest[0] * BARREL
	for i in 2:
		var body := Node3D.new()
		var clip := Node3D.new()
		body.transform = _rest[i]
		add_child(body)
		body.add_child(clip)
		guns.append(body)
		mags.append(clip)
		_use(preload("res://models/toki.scn"), body, clip)
		if first_person:
			_hand(body, 1.0 if i == 0 else -1.0)


## 握った手と、袖口のある細い腕
func _hand(body: Node3D, side: float) -> void:
	var palm := CapsuleMesh.new()
	palm.radius = 0.021
	palm.height = 0.082
	_add(palm, Vector3(0, -0.012, 0.012), _material(GLOVE), body).rotation = Vector3(0.6, 0, 0)
	var wrist := Vector3(0.0, -0.022, 0.018)
	# 銃を傾けても、ひじは下へ落とす
	var elbow := body.basis.inverse() * Vector3(0.05 * side, -0.33, 0.36)
	for each: Array in [[0.0, 0.14, 0.018, 0.022, GLOVE], [0.12, 0.15, 0.028, 0.028, Color.WHITE], [0.15, 0.21, 0.0275, 0.029, SLEEVE], [0.21, 1.0, 0.027, 0.045, SUIT]]:
		var tube := CylinderMesh.new()  # 手首、白い縁、青い袖口、袖
		tube.top_radius = each[2]
		tube.bottom_radius = each[3]
		var from := wrist.lerp(elbow, each[0])
		var to := wrist.lerp(elbow, each[1])
		tube.height = from.distance_to(to)
		_add(tube, (from + to) * 0.5, _material(each[4]), body).basis = Basis(Quaternion(Vector3.UP, (from - to).normalized()))


## 次の銃で撃つ。光と弾の線は、撃ったほうの銃口から出る
func shoot() -> void:
	_side = 1 - _side
	_back[_side] = 1.0
	muzzle = _rest[_side] * BARREL
	flash.position = _rest[_side] * (BARREL + Vector3(0, 0, -0.03))


## 撃った側だけ、下がりながら銃口が跳ねる。リロードは、弾倉を落とし、腰の弾倉に銃を差し込んで戻す
func animate(delta: float, reload: float) -> void:
	var out: float = Weapon.RELOAD_SOUNDS.mag_out
	var seat: float = Weapon.RELOAD_SOUNDS.mag_in
	var tilt := 0.0
	var sink := 0.0
	var fall := 0.0
	if reload >= 0.0:
		tilt = smoothstep(0.0, out, reload) * (1.0 - smoothstep(0.7, 0.92, reload))
		sink = smoothstep(out + 0.1, seat - 0.08, reload) * (1.0 - smoothstep(seat + 0.06, 0.82, reload))
		fall = clampf((reload - out) / 0.2, 0.0, 1.0)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		_back[i] = maxf(0.0, _back[i] - delta / 0.09)
		var turn := Basis(Vector3.RIGHT, 0.09 * _back[i] + 0.45 * tilt) * Basis(Vector3.BACK, -0.7 * side * tilt)
		guns[i].transform = Transform3D(turn * _rest[i].basis, _rest[i].origin + Vector3(0.03 * side * sink, -0.5 * sink, 0.045 * _back[i]))
		mags[i].position = Vector3(0, -0.55 * fall * fall, 0)
		mags[i].visible = reload < 0.0 or fall < 1.0 or reload >= seat
		if reload >= seat:
			mags[i].position = Vector3.ZERO

extends "res://scripts/weapons/gun_model.gd"
## 2丁の短機関銃: 飛鳥馬トキの銃。左右交互に撃つ。原点は右手の握り(人形)、または2丁の真ん中(自分の画面)。

const APART := 0.26   # 人形の左右の手の間隔。dummy.gd の左手の位置もこれに合わせる
const BARREL := Vector3(0, 0.062, -0.34)  # 握りから見た銃口
const Weapon := preload("res://scripts/weapons/weapon.gd")

var guns: Array[Node3D] = []   # 右、左
var mags: Array[Node3D] = []
var _rest: Array[Vector3] = []
var _back := [0.0, 0.0]
var _side := 1


func _init() -> void:
	hip = Vector3(0, -0.17, -0.4)
	aim = Vector3(0, -0.16, -0.42)  # のぞき込まない。少し前へ出すだけ
	held = Vector3(0, -0.13, 0.07)
	_rest = [Vector3.ZERO, Vector3(-APART, 0, 0)]
	muzzle = _rest[0] + BARREL


func _build() -> void:
	if first_person:
		_rest = [Vector3(0.17, 0, 0), Vector3(-0.17, 0, 0)]
		muzzle = _rest[0] + BARREL
	for i in 2:
		var body := Node3D.new()
		var clip := Node3D.new()
		body.position = _rest[i]
		add_child(body)
		body.add_child(clip)
		guns.append(body)
		mags.append(clip)
		_use(preload("res://models/toki.scn"), body, clip)
		if first_person:
			var out := 1.0 if i == 0 else -1.0
			_arm(body, Vector3(0, -0.005, 0.012), Vector3(0.07 * out, -0.2, 0.3))


## 次の銃で撃つ。光と弾の線は、撃ったほうの銃口から出る
func shoot() -> void:
	_side = 1 - _side
	_back[_side] = 1.0
	muzzle = _rest[_side] + BARREL
	flash.position = muzzle + Vector3(0, 0, -0.03)


## 撃った側だけ跳ねる。リロードは、弾倉を落とし、腰の弾倉に銃を差し込んで戻す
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
		guns[i].position = _rest[i] + Vector3(0.03 * side * sink, -0.34 * sink, 0.03 * _back[i])
		guns[i].rotation = Vector3(0.05 * _back[i] + 0.45 * tilt, 0, -0.35 * side * tilt)
		mags[i].position = Vector3(0, -0.55 * fall * fall, 0)
		mags[i].visible = reload < 0.0 or fall < 1.0 or reload >= seat
		if reload >= seat:
			mags[i].position = Vector3.ZERO

extends RefCounted
## 姿勢から関節の位置を計算する。視点とダミーの両方がこれを使うので、
## 「見えている頭」と「自分の視点」は常に同じ場所になる。
## 座標は足元が原点、前が -Z、右が +X。

const TORSO := 0.77      # 腰から頭の中心まで
const THIGH := 0.43
const SHIN := 0.43
const UPPER_ARM := 0.28
const FOREARM := 0.28
const GUN := Vector3(0.05, -0.13, -0.26)  # 頭から見た銃の位置。顔を隠さない高さ

var eye_height := 1.65
var crouch := 0.0        # 0=立ち 1=しゃがみ
var slide := 0.0         # 0..1
var lean := 0.0          # -1=左 1=右
var pitch := 0.0
var stride := 0.0        # 歩幅 (m)
var phase := 0.0
var reach := Vector3.ZERO                     # 銃を前へ突き出す量。武器で変わる
var left_grip := Vector3(0, -0.14, -0.19)     # 銃から見た左手の位置。武器で変わる
var left_at := Vector3.INF                    # 手の位置を直接決めるとき(盾を持つ手)。体の座標
var right_at := Vector3.INF
var knock := 0.0                              # 盾が弾かれて、横へ開いている度合い 0..1
var boots := 0.0                              # 0より大きければ、メカの足に立つ。その高さ
var move_dir := Vector2(0, -1)  # 体から見た進行方向 (x, z)
var lean_angle := deg_to_rad(35.0)
var hip_shift := 0.1


## 目の高さから、立ち・しゃがみ・スライディングの度合いを決める
func set_stance(eye: float, config: Resource) -> void:
	eye_height = eye
	crouch = clampf(inverse_lerp(config.stand_eye, config.crouch_eye, eye), 0.0, 1.0)
	slide = clampf(inverse_lerp(config.crouch_eye, config.slide_eye, eye), 0.0, 1.0)
	lean_angle = deg_to_rad(config.lean_angle_deg)
	hip_shift = config.lean_hip_shift


func set_walk(velocity: Vector3, yaw: float, grounded: bool) -> void:
	var local := Basis(Vector3.UP, -yaw) * Vector3(velocity.x, 0, velocity.z)
	stride = clampf(local.length() * 0.07, 0.0, 0.4) if grounded else 0.0
	if local.length() > 0.1:
		move_dir = Vector2(local.x, local.z).normalized()


func torso_basis() -> Basis:
	var tilt := lerpf(deg_to_rad(20.0) * crouch, deg_to_rad(-25.0), slide)
	return Basis(Vector3.BACK, -lean * lean_angle) * Basis(Vector3.RIGHT, -tilt)


func hip() -> Vector3:
	var upright := Basis(Vector3.RIGHT, -lerpf(deg_to_rad(20.0) * crouch, deg_to_rad(-25.0), slide))
	return Vector3(0, eye_height, 0) - upright.y * TORSO + Vector3(hip_shift * lean, 0, 0)


func head() -> Vector3:
	return hip() + torso_basis().y * TORSO


func look_basis() -> Basis:
	return Basis(Vector3.BACK, -lean * lean_angle * 0.4) * Basis(Vector3.RIGHT, pitch)


## 盾の板の大きさ。見た目(models/shield.scn)の板と同じ
const SHIELD := Vector3(0.6765, 0.953, 0.0825)


## 盾の位置。guard: 1=構える(頭から腰まで隠れ、脚は出る) 0=下げる(頭が出て、拳銃で撃てる)
func shield(guard: float) -> Transform3D:
	var at := head()
	var top := at.y + lerpf(-0.2, 0.2, guard)
	var out := Transform3D(Basis(Vector3.BACK, -lean * lean_angle * 0.4), Vector3(at.x, top - SHIELD.y / 2.0, at.z - 0.47))
	if knock > 0.0:
		out.basis = out.basis * Basis(Vector3.UP, 1.25 * knock)
		out.origin += Vector3(-0.52, 0.08, 0.2) * knock
	return out


## 部位名 -> [始点, 終点]
func segments() -> Dictionary:
	var basis := torso_basis()
	var root := hip()
	var top := root + basis.y * TORSO
	var out := {
		"head": [top, top],
		"chest": [root + basis.y * 0.36, root + basis.y * 0.48],
		"belly": [root + basis.y * 0.09, root + basis.y * 0.15],
	}
	var look := look_basis()
	for side: int in [-1, 1]:
		var suffix := "l" if side < 0 else "r"
		# 腕: 銃を構えた位置へ手を伸ばす。リーン中は肘を締め、角からはみ出さない
		var shoulder := root + basis * Vector3(0.23 * side, 0.54, 0)
		var grip := GUN + reach + (Vector3(0, -0.13, 0.07) if side > 0 else left_grip)
		var hand := top + look * grip
		if side < 0 and left_at != Vector3.INF:
			hand = left_at
		elif side > 0 and right_at != Vector3.INF:
			hand = right_at
		var arm := _two_bone(shoulder, hand, UPPER_ARM, FOREARM, Vector3(lerpf(0.5, -0.1, absf(lean)) * side, -1, 0.2))
		out["upper_arm_" + suffix] = [shoulder, arm[0]]
		out["forearm_" + suffix] = [arm[0], arm[1]]
		# 脚
		var joint := root + Vector3(0.1 * side, 0, 0)
		var swing := sin(phase + (PI if side < 0 else 0.0))
		var lift := maxf(0.0, cos(phase + (PI if side < 0 else 0.0)))
		var stand_foot := Vector3(0.12 * side, 0.06, -0.12 * side * (1.0 - crouch) - 0.05)
		if boots > 0.0:
			stand_foot = Vector3(0.135 * side, boots, 0.07)
		stand_foot += Vector3(move_dir.x, 0, move_dir.y) * swing * stride
		stand_foot.y += lift * stride * 0.4
		var slide_foot := Vector3(0.12 * side, 0.08, root.z - 0.8 + (0.18 if side < 0 else 0.0))
		var foot := stand_foot.lerp(slide_foot, slide)
		var leg := _two_bone(joint, foot, THIGH, SHIN, Vector3(0.15 * side, 0.4, -1))
		out["thigh_" + suffix] = [joint, leg[0]]
		out["shin_" + suffix] = [leg[0], leg[1]]
	return out


static func _two_bone(from: Vector3, target: Vector3, a: float, b: float, pole: Vector3) -> Array:
	var delta := target - from
	var dist := clampf(delta.length(), absf(a - b) + 0.01, a + b - 0.001)
	var dir := delta.normalized() if delta.length() > 0.001 else Vector3.DOWN
	var along := (a * a - b * b + dist * dist) / (2.0 * dist)
	var side := pole - dir * pole.dot(dir)
	var mid := from + dir * along + side.normalized() * sqrt(maxf(0.0, a * a - along * along))
	return [mid, from + dir * dist]

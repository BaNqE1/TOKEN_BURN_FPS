extends RefCounted
## ある瞬間の体の状態。通信ではこの形だけを送る(46バイト)。

const SIZE := 46
const LAST_KIND := 16  # 武器の番号の最後。gun_models.gd に足したら増やす

var time := 0.0
var position := Vector3.ZERO
var velocity := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var eye_height := 1.65
var lean := 0.0
var phase := 0.0
var state := 0  # player.gd の State と同じ番号
var kind := 0   # 持っている武器。gun_models.gd の番号
var guard := -1.0  # 盾の構え。負なら盾なし
var swing := -1.0  # 近接攻撃の進み具合 0..1。負なら振っていない
var life := 0      # 何回目の命か。途中で復活するモードで、倒れる前の位置の知らせと見分ける
var knock := 0.0   # 盾がのけぞっている度合い 0..1


func pack(seq: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(SIZE)
	out.encode_u16(0, seq & 0xffff)
	out.encode_double(2, time)
	for i in 3:
		out.encode_float(10 + i * 4, position[i])
		out.encode_half(22 + i * 2, velocity[i])
	out.encode_float(28, yaw)
	out.encode_half(32, pitch)
	out.encode_half(34, eye_height)
	out.encode_half(36, lean)
	out.encode_half(38, phase)
	out.encode_u8(40, state)
	out.encode_u8(41, kind)
	out.encode_u8(42, 255 if guard < 0.0 else roundi(guard * 200.0))
	out.encode_u8(43, 255 if swing < 0.0 else roundi(swing * 200.0))
	out.encode_u8(44, roundi(knock * 200.0))
	out.encode_u8(45, life & 0xff)
	return out


## 壊れたデータなら null
static func unpack(data: PackedByteArray) -> RefCounted:
	if data.size() != SIZE:
		return null
	var out := new()
	out.time = data.decode_double(2)
	for i in 3:
		out.position[i] = data.decode_float(10 + i * 4)
		out.velocity[i] = data.decode_half(22 + i * 2)
	out.yaw = data.decode_float(28)
	out.pitch = clampf(data.decode_half(32), -1.6, 1.6)
	out.eye_height = clampf(data.decode_half(34), 0.5, 2.0)
	out.lean = clampf(data.decode_half(36), -1.0, 1.0)
	out.phase = data.decode_half(38)
	out.state = clampi(data.decode_u8(40), 0, 3)
	out.kind = clampi(data.decode_u8(41), 0, LAST_KIND)
	out.guard = -1.0 if data.decode_u8(42) > 200 else data.decode_u8(42) / 200.0
	out.swing = -1.0 if data.decode_u8(43) > 200 else data.decode_u8(43) / 200.0
	out.knock = minf(data.decode_u8(44) / 200.0, 1.0)
	out.life = data.decode_u8(45)
	if not (is_finite(out.time) and out.position.is_finite() and out.velocity.is_finite()
			and is_finite(out.yaw) and is_finite(out.phase)):
		return null
	return out


func mixed(to: RefCounted, f: float) -> RefCounted:
	var out: RefCounted = get_script().new()
	out.time = lerpf(time, to.time, f)
	out.position = position.lerp(to.position, f)
	out.velocity = velocity.lerp(to.velocity, f)
	out.yaw = lerp_angle(yaw, to.yaw, f)
	out.pitch = lerpf(pitch, to.pitch, f)
	out.eye_height = lerpf(eye_height, to.eye_height, f)
	out.lean = lerpf(lean, to.lean, f)
	out.phase = lerp_angle(phase, to.phase, f)
	out.state = to.state
	out.kind = to.kind
	out.guard = lerpf(guard, to.guard, f) if guard >= 0.0 and to.guard >= 0.0 else to.guard
	out.swing = lerpf(swing, to.swing, f) if swing >= 0.0 and to.swing >= swing else to.swing
	out.knock = lerpf(knock, to.knock, f)
	return out

extends RefCounted
## ロールケーキで殴る。当たり判定と、振る動きの形。
## 銃と同じく、命中は殴った側の画面で決める。

const MeleeData := preload("res://scripts/weapons/melee_data.gd")
const Rules := preload("res://scripts/match/rules.gd")
const WORLD_MASK := 1 | 8  # 壁と、map_base.gd の EXACT
const BLOCKED := "shield_break"  # 盾に当たったときの部位の名前。盾がのけぞる

## 振る動き: [進み具合, 手の位置, ケーキの向き]。目が原点、前が -Z
const OWN_PATH := [
	[0.0, Vector3(0.34, -0.02, -0.34), Vector3(0.25, 1.0, 0.1)],
	[0.2, Vector3(0.1, -0.12, -0.44), Vector3(-0.25, 0.45, -1.0)],
	[0.45, Vector3(-0.26, -0.3, -0.4), Vector3(-1.0, -0.25, -0.5)],
	[1.0, Vector3(-0.35, -0.75, -0.2), Vector3(-0.8, -0.8, -0.2)]]
const BODY_PATH := [
	[0.0, Vector3(0.36, 0.05, 0.0), Vector3(0.2, 1.0, 0.35)],
	[0.2, Vector3(0.12, -0.12, -0.5), Vector3(-0.2, 0.3, -1.0)],
	[0.45, Vector3(-0.2, -0.38, -0.42), Vector3(-1.0, -0.3, -0.5)],
	[1.0, Vector3(0.12, -0.45, -0.3), Vector3(-0.4, -0.5, -0.6)]]


static func make_cake(first_person := false) -> Node3D:
	var cake: Node3D = preload("res://models/cake.scn").instantiate()
	for part: MeshInstance3D in cake.get_children():
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if first_person:  # 壁に近づいても、めり込んで見えない
			var material: StandardMaterial3D = part.mesh.surface_get_material(0).duplicate()
			material.use_z_clip_scale = true
			material.z_clip_scale = 0.2
			part.material_override = material
	return cake


## 振り始めを0、終わりを1としたときの、手の位置とケーキの向き
static func pose(p: float, path: Array) -> Transform3D:
	for i in range(1, path.size()):
		if p <= path[i][0] or i == path.size() - 1:
			var f := clampf(inverse_lerp(path[i - 1][0], path[i][0], p), 0.0, 1.0)
			var way: Vector3 = path[i - 1][2].normalized().slerp(path[i][2].normalized(), f)
			return Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.normalized().y) < 0.98 else Vector3.BACK),
					path[i - 1][1].lerp(path[i][1], f))
	return Transform3D.IDENTITY


## 盾がのけぞっている度合い。一気に弾かれ、終わりぎわに構え直す
static func knock(left: float, total: float) -> float:
	return smoothstep(0.0, 0.08, total - left) * smoothstep(0.0, minf(0.25, total * 0.5), left) if left > 0.0 else 0.0


## 目の前で、いちばん画面の中心に近い相手を1人だけ殴る。外れたら空。
## 相手の体のどこかが届いていて、間に壁がなければ当たる。正面に盾があれば、盾に当たる
static func strike(space: PhysicsDirectSpaceState3D, targets: Array, eye: Vector3, look: Vector3, data: MeleeData) -> Dictionary:
	var out := {}
	var best := deg_to_rad(data.angle_deg)
	for target in targets:
		if not target.reachable():
			continue
		var middle := Vector3.ZERO
		var parts: Array = target.parts_in_world()
		for spot: Vector3 in parts:
			middle += spot / parts.size()
			var off := look.angle_to(spot - eye)
			if off >= best or eye.distance_to(spot) > data.reach:
				continue
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, spot, WORLD_MASK)).is_empty():
				continue
			best = off
			out = {"target": target, "part": "melee", "damage": data.damage * Rules.scale(Rules.OTHER), "distance": eye.distance_to(spot), "walls": 0, "wall": 1.0}
		if out.get("target") == target and _blocked(target, eye, middle):
			out.part = BLOCKED
			out.damage = 0.0
	return out


## 相手の体の真ん中との間に、構えた盾があるか。のけぞっている最中の盾は数えない
static func _blocked(target: Node, eye: Vector3, middle: Vector3) -> bool:
	var plate: Array = target.shield_plate()
	if plate.is_empty() or target.pose.knock > 0.5:
		return false
	var hit: float = target.ray_plate(plate[0], plate[1], eye, (middle - eye).normalized())
	return hit >= 0.0 and hit < eye.distance_to(middle)

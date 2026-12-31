extends RefCounted
## 弾1発の計算。壁は物理エンジン、人は人形の形そのもの(dummy.gd の raycast)で調べる。

const WeaponData := preload("res://scripts/weapons/weapon_data.gd")
const WORLD_MASK := 1


## 戻り値: from, dir, end, marks(壁の弾痕), wall(壁で残った割合), walls(抜いた枚数)
## 人に当たれば target, part, distance, damage も入る
static func trace(space: PhysicsDirectSpaceState3D, targets: Array, from: Vector3,
		dir: Vector3, data: WeaponData) -> Dictionary:
	var out := {"from": from, "dir": dir, "marks": [], "wall": 1.0, "walls": 0}
	var start := 0.0
	var skip: Array[RID] = []
	while true:
		var query := PhysicsRayQueryParameters3D.create(
				from + dir * start, from + dir * data.max_range, WORLD_MASK, skip)
		var hit := space.intersect_ray(query)
		var limit := data.max_range if hit.is_empty() else from.distance_to(hit.position)

		var best := {}
		for target in targets:
			var body: Dictionary = target.raycast(from, dir)
			if not body.is_empty() and body.distance >= start and body.distance < limit \
					and (best.is_empty() or body.distance < best.distance):
				best = body
				best.target = target
		if not best.is_empty():
			out.merge(best)
			out.end = from + dir * best.distance
			out.damage = data.final_damage(best.part, best.distance, out.wall)
			return out

		out.end = from + dir * limit
		if hit.is_empty():
			return out
		out.marks.append([hit.position, hit.normal])
		var wall: Object = hit.collider
		if out.walls >= data.max_walls or not wall.has_meta("density"):
			return out
		var path := _path_through_box(wall, hit.position, dir)
		var factor := data.wall_factor(path * 100.0, wall.get_meta("density"))
		if factor <= 0.0:
			return out
		out.walls += 1
		out.wall *= factor
		out.marks.append([hit.position + dir * path, dir])
		skip.append(hit.rid)
		start = limit
	return out


## 箱の壁に入った点から、反対側へ出るまでの長さ
static func _path_through_box(wall: Node3D, enter: Vector3, dir: Vector3) -> float:
	var inverse := wall.global_transform.affine_inverse()
	var p := inverse * enter
	var d := inverse.basis * dir
	var half: Vector3 = wall.get_meta("size") * 0.5
	var out := INF
	for axis in 3:
		if absf(d[axis]) > 0.00001:
			out = minf(out, (signf(d[axis]) * half[axis] - p[axis]) / d[axis])
	return maxf(0.0, out)

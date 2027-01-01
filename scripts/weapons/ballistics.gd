extends RefCounted
## 弾1発の計算。壁は物理エンジン、人は人形の形そのもの(dummy.gd の raycast)で調べる。

const WeaponData := preload("res://scripts/weapons/weapon_data.gd")
const WORLD_MASK := 1 | 8  # 壁と、乗り物の見た目どおりの形(map_base.gd の EXACT)


## 戻り値: from, dir, end, marks(壁の弾痕), wall(壁で残った割合), walls(抜いた枚数), struck(当たった壁)
## 人に当たれば target, part, distance, damage も入る
static func trace(space: PhysicsDirectSpaceState3D, targets: Array, from: Vector3,
		dir: Vector3, data: WeaponData) -> Dictionary:
	var out := {"from": from, "dir": dir, "marks": [], "wall": 1.0, "walls": 0, "struck": []}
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
		out.struck.append(wall)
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


## 散弾の粒を1発にまとめる。中心の粒を土台にし、hits に相手ごとの合計を、ダメージの多い順に入れる。
## 部位は、いちばんダメージの多かった所にする
static func gather(traces: Array[Dictionary]) -> Dictionary:
	var by := {}
	for each in traces:
		if not each.has("target"):
			continue
		if not by.has(each.target):
			by[each.target] = {"target": each.target, "damage": 0.0, "parts": {}, "most": -1.0}
		var sum: Dictionary = by[each.target]
		sum.damage += each.damage
		sum.parts[each.part] = sum.parts.get(each.part, 0.0) + each.damage
		if sum.parts[each.part] > sum.most:
			sum.most = sum.parts[each.part]
			for key: String in ["part", "distance", "wall", "walls", "end"]:
				sum[key] = each[key]
	var out := traces[0].duplicate()
	out.traces = traces
	out.hits = by.values()
	out.hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.damage > b.damage)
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

extends Node3D
## 飛んでいるグレネード1個。壁と床で跳ねる。爆発の瞬間を決めるのは投げた側だけ。

signal burst(at: Vector3)
signal flew(from: Vector3, to: Vector3)  # 途中の窓を割る

const WORLD_MASK := 1 | 8  # 壁と、map_base.gd の EXACT
const GrenadeData := preload("res://scripts/weapons/grenade_data.gd")
const Model := preload("res://scripts/weapons/grenade_model.gd")
const SIZE := 0.07

var data: GrenadeData
var velocity := Vector3.ZERO
var mine := true
var fuse := 2.0
var _model := Model.new()


func _ready() -> void:
	_model.pinned = false
	add_child(_model)


func _physics_process(delta: float) -> void:
	fuse -= delta
	if fuse <= 0.0 and mine:
		burst.emit(global_position)
		return
	if fuse < -1.5:  # 相手の爆発の知らせが来なかった
		queue_free()
		return
	velocity.y -= data.gravity * delta
	var space := get_world_3d().direct_space_state
	var left := delta
	var before := global_position
	for i in 4:
		var step := velocity * left
		if step.length() < 0.00001:
			break
		var way := step.normalized()
		var query := PhysicsRayQueryParameters3D.create(global_position, global_position + step + way * SIZE, WORLD_MASK)
		var hit := space.intersect_ray(query)
		if hit.is_empty() or hit.normal == Vector3.ZERO:
			global_position += step
			break
		var gone := maxf(0.0, global_position.distance_to(hit.position) - SIZE)
		global_position += way * gone
		left *= 1.0 - clampf(gone / step.length(), 0.0, 1.0)
		var speed := absf(velocity.dot(hit.normal))
		velocity = velocity.bounce(hit.normal)
		velocity -= hit.normal * velocity.dot(hit.normal) * (1.0 - data.bounce)
		velocity -= velocity.slide(hit.normal) * (0.25 if speed > 1.0 else minf(1.0, 5.0 * delta))
		if speed > 1.2:
			Sfx.at("bounce", global_position, 14.0, -6.0)
		elif hit.normal.y > 0.7:
			velocity.y = 0.0
			break
	if mine and global_position.distance_to(before) > 0.005:
		flew.emit(before, global_position)
	# 転がっているときに、床へ沈まない
	# 薄い屋根のすぐ下にあるときは、上から調べると屋根の上へ抜けてしまうので、今の高さから調べる
	var above := global_position + Vector3.UP * SIZE
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, above, WORLD_MASK)).is_empty():
		above = global_position
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			above, global_position + Vector3.DOWN * SIZE, WORLD_MASK))
	if not floor_hit.is_empty() and floor_hit.normal.y > 0.5:
		global_position.y = floor_hit.position.y + SIZE
		velocity.y = maxf(velocity.y, 0.0)
	_model.rotate_object_local(Vector3.RIGHT, delta * velocity.length() * 1.6)

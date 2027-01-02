extends "res://scripts/weapons/grenades.gd"
## メカの榴弾の管理。通信、爆風の計算、ガラスを割る所は、グレネード(grenades.gd)と同じ。

const Shell := preload("res://scripts/weapons/shell.gd")
const MechData := preload("res://scripts/player/mech_data.gd")

var mech: MechData = preload("res://data/mech.tres")


func _init() -> void:
	data = mech.shell
	titles = ["shell", "shell_burst"]
	part = "shell"


func setup(main: Node) -> void:
	_main = main
	Net.event_received.connect(_on_event)


## muzzle は、弾の出る所から見た砲口の位置(見た目だけ)
func fire(from: Vector3, velocity: Vector3, muzzle: Vector3) -> void:
	_on_threw(from, velocity)
	get_child(-1).muzzle = muzzle


func _launch(from: Vector3, velocity: Vector3, mine: bool) -> Node3D:
	var each := Shell.new()
	each.data = data
	each.velocity = velocity
	each.mine = mine
	each.fuse = data.fuse
	add_child(each)
	each.global_position = from
	return each


func _heard(who: int, from: Vector3) -> void:
	Sfx.at("shell", from, 80.0, 1.0)
	var body: Node = _main.remotes.get(who)
	if body and body.mech:
		get_child(-1).muzzle = body.mech.muzzle() - from
		body.mech.shoot()


func _power() -> float:
	return mech.power() * super()


func _direct(target: Node, shell: Node) -> float:
	return mech.direct_damage if shell and target == shell.struck else 0.0


## 火の玉と、飛び散る火花と煙
func show_burst(at: Vector3) -> void:
	Sfx.at("burst", at, 90.0, 4.0)
	var root := Node3D.new()
	add_child(root)
	root.global_position = at
	for layer: Array in [[0.9, Color(1, 0.95, 0.75, 0.95), 0.16], [1.7, Color(1, 0.55, 0.15, 0.6), 0.28], [2.4, Color(0.35, 0.3, 0.3, 0.2), 0.45]]:
		_puff(root, 1.0, layer[1], Vector3.ZERO, Vector3.ONE * layer[0], layer[2], _ball(at, layer[0]))
	for i in 18:
		var away := Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1)).normalized()
		away *= _room(at, away, randf_range(1.2, 2.8))
		_puff(root, randf_range(0.03, 0.07), Color(1, randf_range(0.45, 0.85), 0.2), away, Vector3.ONE * 0.3, 0.5)
	var life := root.create_tween()
	life.tween_interval(0.7)
	life.tween_callback(root.queue_free)


func _puff(root: Node3D, radius: float, color: Color, to: Vector3, size: Vector3, time: float, shape: Mesh = null) -> void:
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.radial_segments = 32 if to == Vector3.ZERO else 8
	ball.rings = 16 if to == Vector3.ZERO else 4
	var material := _glow(color)
	var node := _part(root, shape if shape else ball, material)
	node.scale = Vector3.ONE * (0.2 if to == Vector3.ZERO else 1.0)
	var fly := root.create_tween().set_parallel()
	fly.tween_property(node, "position", to, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	fly.tween_property(node, "scale", size, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	fly.tween_property(material, "albedo_color:a", 0.0, time).set_ease(Tween.EASE_IN)

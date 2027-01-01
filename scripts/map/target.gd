extends "res://scripts/player/dummy.gd"
## 射撃場の的。倒すと1.5秒で復活し、2秒当てなければ体力が戻る。

const PART_NAMES := {"head": "頭", "neck": "首", "chest": "胸", "belly": "腹", "skirt": "腰",
	"shield": "盾", "grenade": "グレネード", "melee": "ロールケーキ", "shield_break": "盾",
	"shell": "榴弾", "burn": "炎", "mech": "メカ", "mech_head": "メカの乗り手の頭",
	"drone": "ドローンの弾", "drone_body": "ドローン", "uav_body": "UAV"}

const Rules := preload("res://scripts/match/rules.gd")

var health := Rules.max_health()
var strafe := 0.0  # 左右に動く幅(m)
var _origin: Vector3
var _time := 0.0
var _timer := 0.0
var _label := Label3D.new()
var _knock_left := 0.0  # 盾がのけぞっている残り秒数
var _knock_time := 0.0  # そののけぞりの長さ
var _melee: Melee.MeleeData = preload("res://data/weapons/melee.tres")


func _ready() -> void:
	super()
	add_to_group("targets")
	_origin = position
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 40
	_label.pixel_size = 0.004
	_label.outline_size = 12
	_label.position.y = pose.eye_height + 0.35
	add_child(_label)


static func part_name(part: String) -> String:
	return PART_NAMES.get(part, "腕" if part.contains("arm") else "脚")


## 倒したら true
func take_hit(shot: Dictionary) -> bool:
	if soak(shot):
		return false
	health -= shot.damage
	var stagger: float = _melee.shield_stagger if shot.part == Melee.BLOCKED else shot.get("stagger", 0.0) if shot.part == "shield" else 0.0
	if stagger > _knock_left:
		_knock_time = stagger
		_knock_left = stagger
	_timer = 2.0
	_label.text = "%s %s" % [part_name(shot.part), "即死" if shot.part == "head" and shot.damage >= Rules.max_health() else "のけぞった" if stagger > 0.0 else "防がれた" if shot.part == "shield" else "-%.0f" % shot.damage]
	if health > 0.001:
		return false
	visible = false
	_timer = 1.5
	return true


func raycast(from: Vector3, dir: Vector3) -> Dictionary:
	return super(from, dir) if visible else {}


func _process(delta: float) -> void:
	if _timer > 0.0:
		_timer -= delta
		if _timer <= 0.0:
			health = Rules.max_health()
			visible = true
			_label.text = ""
	if _knock_left > 0.0:
		_knock_left = maxf(0.0, _knock_left - delta)
		pose.knock = Melee.knock(_knock_left, _knock_time)
		apply_pose()
	if strafe > 0.0:
		_time += delta
		position.x = _origin.x + pingpong(_time * 3.0, strafe) - strafe * 0.5

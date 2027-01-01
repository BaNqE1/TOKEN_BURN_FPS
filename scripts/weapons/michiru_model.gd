extends "res://scripts/weapons/gun_model.gd"
## 散弾と炎上スラグを撃ち分ける銃の見た目: 千鳥ミチルの銃。原点は狙いの線。先端の黄緑の点を相手に合わせる。

const BEAD := Vector3(0, 0.001, -0.355)
const PUMP := 0.05       # 持ち手を引く長さ
const PUMP_TIME := 0.5   # 撃ってから、持ち手を引いて戻すまで

var _pump: Node3D
var _hand := Node3D.new()  # 持ち手と一緒に動く左手
var _since := 9.0
var _shell := StandardMaterial3D.new()


func _init() -> void:
	muzzle = Vector3(0, -0.018, -0.445)
	hip = Vector3(0.12, -0.12, -0.38)
	aim = Vector3(0, -0.001, -0.5)
	held = Vector3(0, -0.05, -0.075)
	at_mag = Vector3(0.0, -0.01, 0.215)
	at_bolt = Vector3.ZERO


func _build() -> void:
	_use(preload("res://models/michiru.scn"))
	_pump = get_node("pump")
	left_hand.add_child(_hand)
	var bead := SphereMesh.new()
	bead.radius = 0.0036
	bead.height = 0.0072
	var glow := _material(Color(0.6, 1.0, 0.2))
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add(bead, BEAD, glow)
	# 左手が持ってくる弾。ふだんは銃の中に隠れている
	var shell := CylinderMesh.new()
	shell.top_radius = 0.011
	shell.bottom_radius = 0.011
	shell.height = 0.06
	_shell = _material(Color.WHITE)
	show_shell(false)
	_add(shell, Vector3(0, -0.055, 0.045), _shell, mag).rotation_degrees.x = 90
	if first_person:
		_arm(_hand, Vector3(-0.004, -0.08, -0.178), Vector3(-0.19, -0.35, 0.12))
		_arm(self, Vector3(0.004, -0.1, 0.18), Vector3(0.13, -0.34, 0.42))


func shoot() -> void:
	_since = 0.0


## 込める弾の色。散弾は赤、炎上スラグは光るだいだい
func show_shell(fiery: bool) -> void:
	_shell.albedo_color = Color(1.0, 0.5, 0.05) if fiery else Color(0.7, 0.07, 0.07)
	_shell.emission_enabled = fiery
	_shell.emission = Color(1.0, 0.4, 0.0)


func animate(delta: float, reload: float) -> void:
	_since += delta
	var fired := maxf(0.0, 1.0 - absf(_since / PUMP_TIME - 0.6) / 0.35)
	_hand.position.z = PUMP * fired
	# リロードの終わりにも1回引く。このときの左手は view_model.gd が動かす
	_pump.position.z = PUMP * maxf(fired, maxf(0.0, 1.0 - absf(reload - 0.78) / 0.09))

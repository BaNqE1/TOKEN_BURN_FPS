extends "res://scripts/weapons/gun_model.gd"
## 対戦車ライフル: 角楯カリンの銃。原点は、銃の左に張り出したスコープの軸。弾倉は上に差さっている。
## のぞいた後は hud.gd の照準に切り替わる。

const SMOKE_TIME := 0.55
const PUFFS := [Vector3(0, 0, -0.5), Vector3(-0.35, 0.05, -0.1), Vector3(0.35, 0.05, -0.1)]  # 前と、左右の制退器の穴から

var _smoke: Array[MeshInstance3D] = []
var _age := SMOKE_TIME


func _init() -> void:
	muzzle = Vector3(0.095, 0.013, -0.81)
	hip = Vector3(0.09, -0.2, -0.5)
	aim = Vector3(0, -0.006, -0.42)
	held = Vector3(-0.095, 0.0, -0.06)
	reach = Vector3(0, 0, -0.07)
	support = Vector3(0, 0.05, 0.06)
	barrel = 0.93
	tilt_move = Vector3(-0.02, -0.02, -0.06)
	tilt_turn = Vector3(0.12, 0.25, 0.3)
	at_mag = Vector3(-0.03, 0.2, 0.06)
	mag_drop = Vector3(-0.4, -0.12, 0.25)
	at_bolt = Vector3(0.05, 0.08, 0.2)


func _build() -> void:
	_use(preload("res://models/karin.scn"))
	if first_person:
		_arm(left_hand, Vector3(0.095, -0.09, -0.05), Vector3(-0.24, -0.62, 0.3))
		_arm(self, Vector3(0.098, -0.155, 0.13), Vector3(0.24, -0.4, 0.4))


func _ready() -> void:
	super()
	flash.scale = Vector3(2.4, 2.4, 3.6)
	var soft := Gradient.new()
	soft.colors = [Color.WHITE, Color(1, 1, 1, 0)]
	var round_ := GradientTexture2D.new()
	round_.gradient = soft
	round_.fill = GradientTexture2D.FILL_RADIAL
	round_.fill_from = Vector2(0.5, 0.5)
	round_.fill_to = Vector2(1.0, 0.5)
	for way: Vector3 in PUFFS:
		var ball := QuadMesh.new()
		ball.size = Vector2(0.22, 0.22)
		var fog := _material(Color(0.85, 0.83, 0.8, 0.0))
		fog.albedo_texture = round_
		fog.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		fog.billboard_keep_scale = true
		fog.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fog.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var puff := _add(ball, muzzle, fog)
		puff.visible = false
		_smoke.append(puff)


func shoot() -> void:
	_age = 0.0


## 銃口の煙。広がりながら薄れる
func _process(delta: float) -> void:
	if _age >= SMOKE_TIME:
		return
	_age += delta
	var t := minf(1.0, _age / SMOKE_TIME)
	for i in _smoke.size():
		var puff := _smoke[i]
		puff.visible = t < 1.0
		puff.position = muzzle + PUFFS[i] * (1.0 - pow(1.0 - t, 3.0))
		puff.scale = Vector3.ONE * lerpf(0.8, 3.2, sqrt(t))
		puff.material_override.albedo_color.a = 0.75 * (1.0 - t) * (1.0 - t)

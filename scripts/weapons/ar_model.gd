extends "res://scripts/weapons/gun_model.gd"
## 主武器の見た目: シロコのライフル。原点はスコープの中心。
## スコープのレンズは外してあり、代わりに光る照準の板を筒の中に置く。


func _init() -> void:
	muzzle = Vector3(0, -0.097, -0.55)
	hip = Vector3(0.105, -0.07, -0.3)
	aim = Vector3(0, 0, -0.25)
	held = Vector3(0, 0.03, -0.045)
	at_mag = Vector3(0.0, -0.075, 0.125)
	at_bolt = Vector3(0.028, 0.115, 0.09)  # 本体右のレバー


func _build() -> void:
	_use(preload("res://models/shiroko.scn"))
	if first_person:
		_arm(left_hand, Vector3(-0.004, -0.185, -0.14), Vector3(-0.17, -0.4, 0.12))
		_arm(self, Vector3(0.004, -0.205, 0.145), Vector3(0.12, -0.4, 0.36))
		var glass := QuadMesh.new()
		glass.size = Vector2(0.036, 0.036)
		var lens := ShaderMaterial.new()
		lens.shader = preload("res://shaders/holo.gdshader")
		_add(glass, Vector3.ZERO, lens)
		_line_tube()


## スコープの筒の黒い内壁。斜めから見たとき、筒の向こうの部品が透けないようにする
func _line_tube() -> void:
	const LENGTH := 0.09
	var sides := SurfaceTool.new()
	sides.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 24:
		var a := Vector3(cos(TAU * i / 24), sin(TAU * i / 24), 0) * 0.0205
		var b := Vector3(cos(TAU * (i + 1) / 24), sin(TAU * (i + 1) / 24), 0) * 0.0205
		var front := Vector3(0, 0, 0.082 - LENGTH)
		var back := Vector3(0, 0, 0.082)
		for corner: Vector3 in [a + back, b + back, b + front, a + back, b + front, a + front]:
			sides.set_normal(Vector3(-corner.x, -corner.y, 0).normalized())
			sides.add_vertex(corner)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.06, 0.06, 0.07)
	_add(sides.commit(), Vector3.ZERO, _own_view(black))


func _own_view(source: StandardMaterial3D) -> Material:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/scoped_gun.gdshader")
	material.set_shader_parameter("paint", source.albedo_texture)
	material.set_shader_parameter("tint", source.albedo_color)
	return material

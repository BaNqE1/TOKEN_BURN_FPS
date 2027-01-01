extends "res://scripts/map/breakable.gd"
## 木の格子窓。ガラスと同じように、撃つか飛び込むと割れて、格子ごとなくなる。弾は素通し。

const China := preload("res://scripts/map/china_props.gd")
static var _grids := {}  # 大きさ -> 格子の形
static var _clear: StandardMaterial3D  # 格子があるので、ガラスはほとんど透明にして、向こうの人を見やすくする

var _grid := MeshInstance3D.new()


func _ready() -> void:
	super()
	if not _grids.has(size):
		_grids[size] = _weave()
	if _clear == null:
		_clear = _glassy(Color(0.8, 0.9, 0.95, 0.03))
		_clear.metallic_specular = 0.2
	_whole.material_override = _clear
	_grid.mesh = _grids[size]
	_grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_grid)


func smash() -> bool:
	_grid.visible = broken and _grid.visible
	return super()


func reset() -> void:
	super()
	_grid.visible = true


## 外の枠と、真ん中を大きく空けた格子。向こうの人が見えるよう、細く、まばらにする
func _weave() -> Mesh:
	var build := China.new()
	var w := _wide() / 2
	var h := size.y / 2
	var bars := [[-w, -h, -w, h, 0.07], [w, -h, w, h, 0.07], [-w, -h, w, -h, 0.07], [-w, h, w, h, 0.07]]  # x0 y0 x1 y1 太さ
	var a := w * 0.55
	var b := h * 0.5
	for side: int in [-1, 1]:
		bars.append_array([[a * side, -h, a * side, h, 0.03], [-w, b * side, w, b * side, 0.03]])
		bars.append_array([[(a + w) / 2 * side, -h, (a + w) / 2 * side, h, 0.018], [-w, (b + h) / 2 * side, w, (b + h) / 2 * side, 0.018]])
	for bar: Array in bars:
		var long := _on_face(bar[2] - bar[0], bar[3] - bar[1]).abs()
		build.box(_on_face((bar[0] + bar[2]) / 2, (bar[1] + bar[3]) / 2), long + Vector3.ONE * bar[4], China.TIMBER, Vector3.ZERO, false)
	return build._finish()[0]

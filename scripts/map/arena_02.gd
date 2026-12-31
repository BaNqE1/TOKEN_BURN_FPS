extends "res://scripts/map/map_base.gd"
## 本番マップ(大)。40m x 28m。撃ち合いの距離が場所ごとに変わるように作る。
## 西側(x<0)の持ち主から見た半分だけを書き、もう半分は180度回して作る。
##
##   中央広場  |z|<4.5     : 中距離。コンテナと柱の間で撃ち合う。真ん中に制圧エリア
##   北西 / 南東           : 高さ1.1mの高台と、その下の路地。上から撃ち下ろすか、下から乗り込む
##   南西 / 北東           : 倉庫。小部屋、木の壁、角の多い近距離

const WALL := 4.0      # 高台からジャンプしても向こうが見えない高さ
const T := 0.3
const DECK := 1.1      # 高台。スロープで歩いて上がるか、どこからでも乗り越えで登れる
const COVER := 1.1     # 高台の上の低い壁。立てば撃てて、しゃがめば隠れる
const ZONE := 3.2      # 制圧エリアの中心から端まで。6.4m四方
const PEEK := 1.3     # エリア内の壁。立つと頭と肩が出て、しゃがむと隠れる
const METAL := Color(0.36, 0.44, 0.55)   # コンテナ。撃ち抜けない
const DECK_COLOR := Color(0.44, 0.45, 0.47)


func _ready() -> void:
	title = "本番マップ"
	_box(Vector3(0, -0.25, 0), Vector3(40, 0.5, 28), FLOOR)
	for side: int in [-1, 1]:
		_box(Vector3(20.25 * side, WALL / 2, 0), Vector3(0.5, WALL, 29), HARD)
		_box(Vector3(0, WALL / 2, 14.25 * side), Vector3(40, WALL, 0.5), HARD)
	_half()
	spawns = [Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-18.5, 0.01, 0)),
			Transform3D(Basis(Vector3.UP, PI / 2), Vector3(18.5, 0.01, 0))]
	# 自陣が分かるように床の色を変える(青=西、赤=東)
	_box(Vector3(-18.15, 0.003, 0), Vector3(3.7, 0.006, 28), Color(0.24, 0.31, 0.42), false)
	_box(Vector3(18.15, 0.003, 0), Vector3(3.7, 0.006, 28), Color(0.42, 0.28, 0.26), false)
	zone = ControlZone.new()
	zone.half_size = ZONE
	add_child(zone)
	_light()


func _half() -> void:
	# ---- 陣地: 出口は3つ。高台へのスロープ、中央、倉庫
	_pair(-16.3, -16.0, -14.0, -12.8, WALL, HARD)
	_pair(-16.3, -16.0, -10.2, -3.4, WALL, HARD)
	_pair(-16.3, -16.0, -1.6, 8.0, WALL, HARD)
	_pair(-16.3, -16.0, 9.8, 14.0, WALL, HARD)

	# ---- 中央広場
	_pair(-12.4, -9.6, -2.6, -0.2, 2.6, METAL)         # コンテナ。左右どちらから出るかの読み合い
	_pair(-9.0, -7.9, 2.0, 3.1, WALL, HARD)            # 柱
	_pair(-6.6, -6.2, -3.4, -1.4, LOW_HEIGHT, LOW)     # 中央を狙う低い遮蔽
	# 制圧エリアの中の壁。互いに半分ずらし、エリア内で頭の出し合いと回り込みができる
	_pair(-1.75, -1.45, -1.9, 0.5, PEEK, LOW)

	# ---- 北西: 高台と路地 (x -16..0, z -14..-4.5)
	_ramp(-15.0, -12.2, -12.6, -10.4, DECK)
	_pair(-12.2, -3.0, -14.0, -9.4, DECK, DECK_COLOR)
	_pair(-10.8, -8.6, -9.8, -9.5, COVER, LOW, 0.0, DECK)      # 路地と広場を見下ろす壁
	_pair(-6.4, -4.4, -9.8, -9.5, COVER, LOW, 0.0, DECK)
	# 路地。広場とは低い壁で分けるだけ
	_pair(-13.0, -11.4, -9.0, -6.6, WALL, METAL)        # 陣地どうしの斜めの射線も切る
	_pair(-9.0, -5.8, -4.5, -4.15, LOW_HEIGHT, LOW)

	# ---- 南西: 倉庫 (x -16..0, z 4.5..14)。仕切りのない一部屋
	# 広場側の壁: 出入口2つ、木の壁、撃ち合い用の大きな窓
	_pair(-16.0, -13.6, 4.5, 4.8, WALL, HARD)
	_pair(-11.0, -9.6, 4.5, 4.8, WALL, HARD)
	_pair(-9.6, -7.4, 4.6, 4.7, WALL, WOOD, 1.0)
	_pair(-7.4, -4.2, 4.5, 4.8, LOW_HEIGHT, LOW)
	_pair(-2.0, 0.0, 4.5, 4.8, WALL, HARD)
	# 相手側の高台との境。開口部は2つ
	_pair(-0.3, 0.0, 4.8, 6.2, WALL, HARD)
	_pair(-0.3, 0.0, 9.0, 11.2, WALL, HARD)            # 陣地どうしの斜めの射線を切る
	# 部屋の中
	_pair(-13.8, -12.2, 9.4, 11.0, WALL, METAL)
	_pair(-9.4, -7.8, 7.6, 8.0, LOW_HEIGHT, LOW)
	_pair(-5.0, -4.0, 8.4, 9.4, WALL, HARD)
	_pair(-7.6, -6.0, 11.6, 12.0, LOW_HEIGHT, LOW)


## 西側では x0 から x1 へ上る坂。反対側にも同じものを置く
func _ramp(x0: float, x1: float, z0: float, z1: float, height: float) -> void:
	for side: int in [1, -1]:
		var size := Vector3(x1 - x0, height, z1 - z0)
		var at := Vector3((x0 + x1) / 2 * side, height / 2, (z0 + z1) / 2 * side)
		var material := StandardMaterial3D.new()
		material.albedo_color = STEP
		material.roughness = 1.0
		var mesh := PrismMesh.new()
		mesh.size = size
		mesh.left_to_right = 1.0 if side > 0 else 0.0
		mesh.material = material
		var visual := MeshInstance3D.new()
		visual.mesh = mesh
		visual.position = at
		add_child(visual)
		var points := PackedVector3Array()
		for z: float in [-size.z / 2, size.z / 2]:
			points.append(Vector3(-size.x / 2, -height / 2, z))
			points.append(Vector3(size.x / 2, -height / 2, z))
			points.append(Vector3(size.x / 2 * side, height / 2, z))
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		var collider := CollisionShape3D.new()
		collider.shape = shape
		var body := StaticBody3D.new()
		body.position = at
		body.add_child(collider)
		add_child(body)


func add_practice_targets() -> void:
	target_body = Target.Body.ARONA  # 対戦相手と同じ体で練習する
	_dummy_at(Vector3(8.4, 0, 0.2), 1.65, 0.0, PI / 2)       # コンテナの脇
	_dummy_at(Vector3(5.4, DECK, 10.4), 1.65, 0.0, PI / 2)   # 相手側の高台
	_dummy_at(Vector3(-9.7, DECK, -10.4), 1.65, 0.0, PI)     # 自分側の高台
	_dummy_at(Vector3(7.6, 0, 6.0), 1.05, 0.0, PI / 2)       # 相手側の路地
	_dummy_at(Vector3(-7.2, 0, 10.0), 1.65, 0.0, PI / 2)     # 自分側の倉庫
	_dummy_at(Vector3(5.0, 0, -7.4), 1.65, 0.0, PI / 2)      # 相手側の倉庫
	_dummy_at(Vector3(14.6, 0, 3.2), 1.65, 0.0, PI / 2)      # 相手の出口

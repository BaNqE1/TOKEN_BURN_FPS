extends RefCounted
## 選べるキャラと、体の寸法。誰を使うかは、対戦する全員で共通(ホストが選ぶ)。
## 長さの単位はモデルの中のもの。scale を掛けるとmになる。太さ(半径)だけは最初からm。
##
## 当たり判定は [始点, 終点, 半径] のカプセルで、初期姿勢のモデルに重ねた位置。骨と一緒に動く。
##   head   頭の球。髪や帽子は含めず、頭蓋骨の大きさ。頭は1発で倒れるので、見た目より大きくしない
##   spine  胴。体を貫く向きは自由
##   limbs  手足(左。右は左右を返す)。tools/models/limbs.gd で肉付きから測った値をもとにする

const LIST := {
	"arona": {
		"name": "アロナ", "scene": "res://models/arona.scn",
		"scale": 1.27, "skull": Vector3(0, 1.30, -0.04), "ankle": 0.095, "hand": 0.05,
		"shorts": [0.095, 0.088],  # スカートの下にはかせる、不透明なショートパンツの太さ(m) [腰, 脚]
		"skirt": ["SkirtF00", "SkirtF_L_00", "SkirtF_R_00", "SkirtL00", "SkirtR00", "SkirtB00", "SkirtB_L_00", "SkirtB_R_00"],
		# リボンの両端を寝かせる角度 [左右(rad), 前後(rad)]。髪の輪郭からはみ出さず、遮蔽から頭より先に見えない
		"ribbon": {"Bone079": [1.2, 0.4], "Bone083": [-1.7, -0.5]},
		"enemy": {"cloth": [1.6, 0.0], "hair": [3.2, 0.0], "halo": [1.0, 0.0]},  # 青い所を赤くする強さ、全体を染める強さ
		"spine": {
			"chest": [Vector3(0, 1.10, 0), Vector3(0, 1.04, 0), 0.13],
			"belly": [Vector3(0, 0.97, 0), Vector3(0, 0.92, 0), 0.115],
			"skirt": [Vector3(-0.03, 0.8, 0), Vector3(0.03, 0.8, 0), 0.155]},
		"limbs": {
			"upper_arm": [Vector3(0.096, 1.099, -0.029), Vector3(0.201, 1.023, -0.035), 0.055],
			"forearm": [Vector3(0.2, 1.018, -0.044), Vector3(0.441, 0.854, 0.008), 0.068],
			"thigh": [Vector3(0.074, 0.807, -0.002), Vector3(0.078, 0.455, 0.024), 0.075],
			"shin": [Vector3(0.084, 0.456, -0.008), Vector3(0.094, 0.124, -0.034), 0.052],
			"foot": [Vector3(0.091, 0.028, -0.046), Vector3(0.091, 0.028, 0.12), 0.055],
		},
		"head": 0.165,
	},
	"miyu": {
		"name": "ミユ", "scene": "res://models/miyu.scn",
		"scale": 1.155, "skull": Vector3(0, 1.43, 0.03), "ankle": 0.055, "hand": 0.05,
		"enemy": {"cloth": [2.0, 0.75], "hair": [2.0, 0.6], "halo": [2.0, 1.0]},
		"spine": {
			"neck": [Vector3(0, 1.36, 0.02), Vector3(0, 1.29, 0.02), 0.05],
			"chest": [Vector3(-0.05, 1.2, 0.03), Vector3(0.05, 1.2, 0.03), 0.13],
			"belly": [Vector3(-0.04, 1.05, 0.05), Vector3(0.04, 1.05, 0.05), 0.12],
			"skirt": [Vector3(-0.05, 0.88, 0.05), Vector3(0.05, 0.88, 0.05), 0.14]},
		"limbs": {
			"upper_arm": [Vector3(0.091, 1.26, 0.005), Vector3(0.268, 1.1, -0.018), 0.054],
			"forearm": [Vector3(0.264, 1.097, -0.006), Vector3(0.436, 0.949, 0.01), 0.052],
			"thigh": [Vector3(0.076, 0.873, 0.051), Vector3(0.075, 0.501, 0.044), 0.077],
			"shin": [Vector3(0.069, 0.503, 0.025), Vector3(0.068, 0.101, -0.005), 0.054],
			"foot": [Vector3(0.062, 0.038, 0.003), Vector3(0.062, 0.038, 0.147), 0.045],
		},
		"head": 0.125,
	},
	"aru": {
		"name": "アル", "scene": "res://models/aru_body.scn",
		"scale": 0.086, "skull": Vector3(0, 19.2, -0.1), "ankle": 0.07, "hand": 0.75,
		"enemy": {"cloth": [2.0, 0.75], "hair": [2.0, 0.6], "halo": [2.0, 1.0]},
		"ally": {"cloth": [0.0, 0.55], "halo": [0.0, 1.0]},  # もとが赤いので、味方のときは青く染める
		"spine": {
			"neck": [Vector3(0, 18.2, 0.1), Vector3(0, 17.4, 0.1), 0.05],
			"chest": [Vector3(-0.6, 16.0, 0.4), Vector3(0.6, 16.0, 0.4), 0.118],
			"belly": [Vector3(-0.4, 14.2, 0.4), Vector3(0.4, 14.2, 0.4), 0.1],
			"skirt": [Vector3(-0.7, 12.2, 0.2), Vector3(0.7, 12.2, 0.2), 0.13]},
		"limbs": {
			"upper_arm": [Vector3(1.08, 16.88, 0.09), Vector3(3.155, 15.05, 0.056), 0.045],
			"forearm": [Vector3(3.126, 15.02, 0.167), Vector3(5.52, 12.91, 0.225), 0.042],
			"thigh": [Vector3(1.033, 12.2, 0.4), Vector3(1.113, 7.1, 0.312), 0.080],
			"shin": [Vector3(1.132, 7.115, 0.079), Vector3(1.174, 1.52, -0.74), 0.050],
			"foot": [Vector3(1.02, 0.544, -0.77), Vector3(1.02, 0.544, 0.954), 0.045],
		},
		"head": 0.120,
	},
	"saori": {
		"name": "サオリ", "scene": "res://models/saori.scn",
		"scale": 0.086, "skull": Vector3(0, 19.2, -0.1), "ankle": 0.11, "hand": 0.75,
		"enemy": {"cloth": [2.0, 0.75], "hair": [2.0, 0.6], "halo": [2.0, 1.0]},
		"spine": {
			"neck": [Vector3(0, 18.2, 0.1), Vector3(0, 17.4, 0.1), 0.05],
			"chest": [Vector3(-0.6, 16.0, 0.4), Vector3(0.6, 16.0, 0.4), 0.118],
			"belly": [Vector3(-0.4, 14.2, 0.4), Vector3(0.4, 14.2, 0.4), 0.1],
			"skirt": [Vector3(-0.7, 12.2, 0.2), Vector3(0.7, 12.2, 0.2), 0.13]},
		"limbs": {
			"upper_arm": [Vector3(1.118, 17.1, 0), Vector3(3.45, 15.43, -0.14), 0.068],
			"forearm": [Vector3(3.3, 15.3, 0), Vector3(6.25, 12.75, 0), 0.060],
			"thigh": [Vector3(1.05, 12.81, 0.2), Vector3(1.05, 7.584, 0.53), 0.085],
			"shin": [Vector3(0.953, 7.515, 0.9), Vector3(1.059, 1.94, 0.052), 0.063],
			"foot": [Vector3(0.998, 0.481, -0.235), Vector3(0.998, 0.481, 1.673), 0.045],
		},
		"head": 0.120,
	},
	"aris": {
		"name": "アリス", "scene": "res://models/aris.scn",
		"scale": 1.204, "skull": Vector3(0.014, 1.37, -0.002), "ankle": 0.12, "hand": 0.05,
		"shorts": [0.095, 0.05],
		"enemy": {"cloth": [2.0, 0.75], "hair": [2.0, 0.6], "halo": [2.0, 1.0]},
		"spine": {
			"neck": [Vector3(0.01, 1.28, 0), Vector3(0.005, 1.22, 0), 0.05],
			"chest": [Vector3(-0.045, 1.1, 0.005), Vector3(0.045, 1.1, 0.005), 0.13],
			"belly": [Vector3(-0.04, 0.96, 0), Vector3(0.04, 0.96, 0), 0.115],
			"skirt": [Vector3(-0.05, 0.8, 0), Vector3(0.05, 0.8, 0), 0.14]},
		"limbs": {
			"upper_arm": [Vector3(0.116, 1.149, -0.005), Vector3(0.17, 0.967, 0.005), 0.058],
			"forearm": [Vector3(0.177, 0.971, 0.01), Vector3(0.302, 0.764, 0.065), 0.06],
			"thigh": [Vector3(0.064, 0.8, -0.003), Vector3(0.072, 0.45, 0.009), 0.055],
			"shin": [Vector3(0.086, 0.45, 0.007), Vector3(0.102, 0.1, 0.001), 0.045],
			"foot": [Vector3(0.093, 0.039, 0.004), Vector3(0.093, 0.039, 0.079), 0.045],
		},
		"head": 0.120,
	},
}

static var current := "arona"


static func valid(title: Variant) -> bool:
	return title is String and LIST.has(title)


## 部位名 -> 半径(m)
static func radii(title: String) -> Dictionary:
	var who: Dictionary = LIST[title]
	var out := {"head": who.head}
	for part: String in who.spine:
		out[part] = who.spine[part][2]
	for part: String in who.limbs:
		for side: String in ["_l", "_r"]:
			out[part + side] = who.limbs[part][2]
	return out

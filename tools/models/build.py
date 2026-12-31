"""textures/ の素材から models/*.scn を作り直す。 使い方: python tools/models/build.py"""
import glob, io, json, os, shutil, subprocess, sys, tempfile, zipfile
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import read_guns as R
import read_glb as B

work = tempfile.mkdtemp()


def picture(outer, name, out):
    data = zipfile.ZipFile(os.path.join(R.ROOT, "textures", outer + ".zip")).read(name)
    image = Image.open(io.BytesIO(data)).convert("RGB")
    image.thumbnail((512, 512))
    image.save(os.path.join(work, out + ".png"))
    return out


def part(name, material, pos, nor, uv):
    # GodotはUVの上下と、面の表の向きが逆
    uv = np.stack([uv[..., 0], 1 - uv[..., 1]], -1)
    flat = lambda a: a[:, ::-1].reshape(-1).round(6).tolist()
    return {"part": name, "material": material, "pos": flat(pos), "nor": flat(nor), "uv": np.flip(uv, 1).reshape(-1).round(6).tolist()}


def to_axis(tri):
    """正面から見て、三角形がスコープの中心にどれだけ近いか"""
    p = tri[..., :2] - [0, 1.653]
    near, side = np.full(len(p), 9.0), []
    for k in range(3):
        a, b = p[:, k], p[:, (k + 1) % 3]
        d = b - a
        t = np.clip(-(a * d).sum(1) / ((d * d).sum(1) + 1e-12), 0, 1)
        near = np.minimum(near, np.linalg.norm(a + d * t[:, None], axis=1))
        side.append(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0])
    side = np.array(side)
    inside = (side > 1e-9).all(0) | (side < -1e-9).all(0)
    return np.where(inside, 0, near)


# ---- シロコのライフル。原点はスコープの中心
SCALE, ORIGIN = 0.08, np.array([0, 1.653, 1.0])
SHIROKO = {"pCube14": "mag", "pCube2": "stock"}
rifle, colors = [], {}
for name, material, pos, nor, uv in R.shiroko():
    if material == "idScopeGlass":
        continue  # レンズは外し、ゲーム側の光る照準を入れる
    # スコープの筒の中をふさぐ面を取り除き、向こうが見えるようにする
    keep = ~((to_axis(pos) < 0.2) & (pos[..., 2].max(1) > -0.1) & (pos[..., 2].min(1) < 2.1))
    if name == "pCube21":  # 筒を留める輪のうち、筒の内側に入り込んでいる面
        keep &= np.linalg.norm(pos.mean(1)[:, :2] - [0, 1.653], axis=1) > 0.25
    pos, nor, uv = pos[keep], nor[keep], uv[keep]
    if len(pos) == 0:
        continue
    rifle.append(part(SHIROKO.get(name, "body"), material, (pos - ORIGIN) * SCALE, nor, uv))
for m in {r["material"] for r in rifle}:
    if m != "lambert1":
        colors[m] = picture("blue-archive-shirokos-rifle", f"textures/{m}_albedo.jpeg", m)

# ---- 食蜂操祈の武器。原点は照星と照門を結ぶ線の上。前が -X なので -Z へ回す
SLIDE = {0, 10, 11, 12, 13, 20, 27, 28, 29, 30, 37, 40, 41, 42, 43}
MAG = {5, 9}
SIGHT_Y, PISTOL_SCALE = 0.0755, 1.15
turn = np.array([[0, 0, -1], [0, 1, 0], [1, 0, 0]], float)
pistol = []
for i, pos, nor, uv in R.misaki():
    if i == 38:
        continue  # 照門の中央の板。狙うときに照星を隠す
    if i == 37:   # 照星を、狙いの線まで伸ばす
        pos = pos.copy()
        top = pos[..., 1].max()
        pos[..., 1] = np.where(pos[..., 1] > top - 0.003, SIGHT_Y - 0.0005, pos[..., 1])
    name = "slide" if i in SLIDE else "mag" if i in MAG else "body"
    pistol.append(part(name, "weapon", ((pos @ turn.T) - [0, SIGHT_Y, 0]) * PISTOL_SCALE, nor @ turn.T, uv))

# ---- ここから GLB の素材
def glb(pattern):
    return B.read(sorted(glob.glob(os.path.join(R.ROOT, "textures", pattern)))[0])


def glb_picture(data, out):
    Image.open(io.BytesIO(data)).convert("RGB").save(os.path.join(work, out + ".png"))
    return out


def glb_part(name, material, pos, nor, uv, at, scale, rotate):
    """at を原点にし、rotate で前を -Z に向ける。glTF の UV は上が0なので、part() の反転を打ち消す"""
    return part(name, material, ((pos - at) @ rotate.T) * scale, nor @ rotate.T, np.stack([uv[..., 0], 1 - uv[..., 1]], -1))


def coarse(pos, nor, uv, cell):
    """細かすぎる形を、cell(m)の升目ごとに1点へまとめて軽くする"""
    p, n = pos.reshape(-1, 3), nor.reshape(-1, 3)
    _, key = np.unique(np.floor(p / cell).astype(int), axis=0, return_inverse=True)
    key = key.reshape(-1)
    count = np.bincount(key)[:, None]
    mid = np.stack([np.bincount(key, p[:, i]) for i in range(3)], 1) / count
    way = np.stack([np.bincount(key, n[:, i]) for i in range(3)], 1)
    tri = key.reshape(-1, 3)
    keep = (tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])
    tri = tri[keep]
    _, once = np.unique(np.sort(tri, 1), axis=0, return_index=True)
    tri = tri[once]
    way = way[tri]
    face = np.cross(mid[tri][:, 1] - mid[tri][:, 0], mid[tri][:, 2] - mid[tri][:, 0])
    face /= np.linalg.norm(face, axis=1)[:, None] + 1e-12
    way = way / (np.linalg.norm(way, axis=2)[..., None] + 1e-12)
    # 平均した向きが面と食い違う角は、面の向きを使う
    way = np.where((way * face[:, None]).sum(2)[..., None] > 0.5, way, face[:, None])
    return mid[tri], way, np.zeros((len(tri), 3, 2))


# ---- 陸八魔アルの狙撃銃。前が -X。原点はスコープの軸
parts, mats, images = glb("*rikuhachima_aru.glb")
sniper = [glb_part("mag" if i == 7 else "body", "weapon", *q[2:], np.array([0.05, 0.0555, 0]), 1.3, turn)
          for i, q in enumerate(B.split(parts[0]))]
sniper_images = {"weapon": glb_picture(images[0], "aru")}

# ---- 小鳥遊ホシノの盾と拳銃。1つの面のかたまりに両方入っているので、置き場所で分ける
parts, mats, images = glb("*takanashi_hoshino.glb")
shield, small = [], []
stand = np.array([[0, 0, 1], [-1, 0, 0], [0, -1, 0]], float)  # 銃口が上を向いて置いてある
for name, m, pos, nor, uv in B.split(parts[0]):
    lo, hi = pos.reshape(-1, 3).min(0), pos.reshape(-1, 3).max(0)
    if hi[0] > -0.3:
        if hi[1] > -0.16:  # 下の1枚は折りたたんだことにして外す。脚が見える高さになる
            shield.append(glb_part("body", "weapon", pos, nor, uv, np.array([0, 0.1755, 0]), 1.375, np.diag([-1.0, 1, -1])))
    elif lo[1] > 0.0:  # 下にある4枚の色見本は使わない
        piece = "slide" if hi[0] < -0.41 else "mag" if lo[0] > -0.352 else "body"
        small.append(glb_part(piece, "weapon", pos, nor, uv, np.array([-0.4535, 0.075, -0.0075]), 1.15, stand))
hoshino_images = {"weapon": glb_picture(images[0], "hoshino")}

# ---- 消音器付きの HK-P30。前が +Z。画像はなく、材質の色だけ
parts, mats, images = glb("*hk-p30*.glb")
HK_SLIDE = {8, 9, 10, 12, 13, 14, 16, 17, 19}
quiet = []
for i, (name, m, pos, nor, uv) in enumerate(parts):
    if len(pos) > 700:
        pos, nor, uv = coarse(pos, nor, uv, 0.0016)
    quiet.append(glb_part("slide" if i in HK_SLIDE else "mag" if i == 22 else "body", f"hk{m}", pos, nor, uv,
                          np.array([0, 0.0685, 0]), 1.1, np.diag([-1.0, 1, -1])))
quiet_tints = {f"hk{i}": m[2][:3] for i, m in enumerate(mats)}
print("消音拳銃", sum(len(q["pos"]) // 9 for q in quiet), "面", quiet_tints)

# ---- 調月リオの拳銃。前が -X。原点は照星のてっぺんの高さ
parts, mats, images = glb("*tsukatsuki_rio.glb")
RIO_SLIDE = {0, 12, 13, 21, 36, *range(45, 57)}
rio = [glb_part("slide" if i in RIO_SLIDE else "mag" if i == 6 else "body", "weapon", *q[2:], np.array([-0.05, 0.218, 0]), 0.42, turn)
       for i, q in enumerate(B.split(parts[0])) if i != 24]  # 24 は照門。切れ込みがなく照星を隠すので外す
rio_images = {"weapon": glb_picture(images[0], "rio")}

# ---- 剣先ツルギのショットガン。前が -X。原点は銃のいちばん高い所のすぐ上
parts, mats, images = glb("*kenzaki_tsurugi.glb")
tsurugi = [glb_part("body", "weapon", *parts[0][2:], np.array([0, 0.04, 0]), 1.5, turn)]
tsurugi_images = {"weapon": glb_picture(images[0], "tsurugi")}

# ---- 茨城ヨシミの SCAR。前が -X。原点は前の照準器の輪の中心
parts, mats, images = glb("*ibaragi_yoshimi.glb")
scar = [glb_part("mag" if i in {1, 23, 36} else "body", "weapon", *q[2:], np.array([0, 0.052, 0]), 1.5, turn)
        for i, q in enumerate(B.split(parts[0])) if i not in {8, 28, 32}]  # 後ろの照準器。穴がなく、狙うと相手を隠すので外す
scar_images = {"weapon": glb_picture(images[0], "scar")}

# ---- 天雨アコの拳銃。前が -X。原点は照星のてっぺんの高さ。撃つと、銃身から上がまとめて下がる
parts, mats, images = glb("*amau_ako*.glb")
AKO_SLIDE = {2, 3, 4, 5, 6, 7, 9, 15, 17, 22, 23, 24, 26, 29}
ako = [glb_part("slide" if i in AKO_SLIDE else "mag" if i in {14, 25} else "body", "weapon", *q[2:], np.array([0, 0.088, -0.001]), 1.05, turn)
       for i, q in enumerate(B.split(parts[0]))]
ako_images = {"weapon": glb_picture(images[0], "ako")}

# ---- 竜華キサキの短機関銃。前が -X。原点は前の照準器の輪の中心。上に載っている筒を弾倉として動かす
parts, mats, images = glb("*ryuuge_kisaki*.glb")
kisaki = [glb_part("mag" if i == 11 else "body", "weapon", *q[2:], np.array([0, 0.0865, 0]), 1.15, turn)
          for i, q in enumerate(B.split(parts[0]))]
kisaki_images = {"weapon": glb_picture(images[0], "kisaki")}

json.dump({"ako": {"parts": ako, "images": ako_images}, "kisaki": {"parts": kisaki, "images": kisaki_images}, "scar": {"parts": scar, "images": scar_images}, "rio": {"parts": rio, "images": rio_images}, "tsurugi": {"parts": tsurugi, "images": tsurugi_images},
           "aru": {"parts": sniper, "images": sniper_images}, "shield": {"parts": shield, "images": hoshino_images},
           "hoshino": {"parts": small, "images": hoshino_images}, "hk": {"parts": quiet, "images": {}, "tints": quiet_tints},
           "shiroko": {"parts": rifle, "images": colors},
           "misaki": {"parts": pistol, "images": {"weapon": picture("blue-archive-weapon-shokuhou-misaki", "textures/CH9997_Weapon.png", "weapon")}}},
          open(os.path.join(work, "guns.json"), "w"))
shutil.copy(sorted(glob.glob(os.path.join(R.ROOT, "textures", "*arona*.glb")))[0], os.path.join(work, "arona.glb"))
os.makedirs(os.path.join(R.ROOT, "models"), exist_ok=True)
subprocess.run([os.path.join(R.ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe"), "--headless", "--path", R.ROOT,
                "--script", os.path.join(R.ROOT, "tools", "models", "build.gd"), "--", work], timeout=50, stdin=subprocess.DEVNULL)
shutil.rmtree(work)

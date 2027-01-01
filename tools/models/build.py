"""textures/ の素材から models/*.scn を作り直す。 使い方: python tools/models/build.py"""
import glob, io, json, os, shutil, subprocess, sys, tempfile, zipfile
import numpy as np
from PIL import Image
from scipy.spatial import ConvexHull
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

# ---- 明星ヒマリの回転式拳銃。前が -X。原点は照星のてっぺんの高さ。弾倉(回る筒)を左へ振り出して込める
parts, mats, images = glb("*akeboshi_himari*.glb")
himari = [glb_part("mag" if i in {0, 17, 18, 19, 20, 21} else "body", "weapon", *q[2:], np.array([0, 0.0365, 0]), 1.25, turn)
          for i, q in enumerate(B.split(parts[0]))]
himari_images = {"weapon": glb_picture(images[0], "himari")}

# ---- 才羽ミドリの銃。前が -X。原点はスコープの軸
parts, mats, images = glb("*saiba_midori*.glb")
midori = [glb_part("mag" if i == 3 else "body", "weapon", *q[2:], np.array([0, 0.0465, 0]), 1.5, turn)
          for i, q in enumerate(B.split(parts[0]))]
midori_images = {"weapon": glb_picture(images[0], "midori")}

# ---- 飛鳥馬トキの短機関銃。前が -X。原点は握り。2丁に並べるのは toki_model.gd。引き金の前の箱を弾倉として動かす
parts, mats, images = glb("*asuma_toki*.glb")
toki = [glb_part("mag" if i in {2, 28, 29, 40, 51, 52, 61, 62} else "body", "weapon", *q[2:], np.array([0.052, -0.012, 0]), 1.15, turn)
        for i, q in enumerate(B.split(parts[0]))]
toki_images = {"weapon": glb_picture(images[0], "toki")}

# ---- 空崎ヒナの機関銃。前が -X。原点は照星のてっぺんの高さ。弾の箱と弾帯は素材にないので hina_model.gd で足す
# 機関部のふた(cover)は開け、上の取っ手(handle)は倒せるように分ける
parts, mats, images = glb("*sorasaki_hina*.glb")
HINA = {6: "cover", **dict.fromkeys((10, 11, 37, 38, 42, 43), "handle")}
hina = []
for i, (_, _, pos, nor, uv) in enumerate(B.split(parts[0])):
    pos = pos.copy()
    pos[..., 0] -= np.maximum(0, pos[..., 0] - 0.248) * 0.3  # 長い銃床は、肩を突き抜けないように詰める
    hina.append(glb_part(HINA.get(i, "body"), "weapon", pos, nor, uv, np.array([-0.05, 0.068, 0]), 1.12, turn))
hina_images = {"weapon": glb_picture(images[0], "hina")}

# ---- 角楯カリンの対戦車ライフル。前が -X。原点は、左に張り出したスコープの軸。弾倉は上に差さっている
parts, mats, images = glb("*kakudate_karin*.glb")
karin = [glb_part("mag" if i == 8 else "body", "weapon", *q[2:], np.array([0, 0.015, 0.073]), 1.3, turn)
         for i, q in enumerate(B.split(parts[0]))]
karin_images = {"weapon": glb_picture(images[0], "karin")}

# ---- 千鳥ミチルの散弾銃。前が -X。原点は照星のてっぺんの高さ。前の持ち手(pump)は、撃つたびに手で引く
parts, mats, images = glb("*chidori_michiru*.glb")
michiru = [glb_part("pump" if i == 9 else "body", "weapon", *q[2:], np.array([-0.147, 0.0505, 0]), 1.15, turn)
           for i, q in enumerate(B.split(parts[0])) if i != 17]  # 17 は後ろの小さな輪。狙うと照星を隠すので外す
michiru_images = {"weapon": glb_picture(images[0], "michiru")}

# ---- 七度ユキノの自動小銃。前が -X。原点はホロサイトの窓の中心。63 は窓をふさぐ板なので外す
parts, mats, images = glb("*shichido_yukino*.glb")
yukino = [glb_part("mag" if i == 2 else "body", "weapon", *q[2:], np.array([-0.006, 0.054, 0]), 1.5, turn)
          for i, q in enumerate(B.split(parts[0])) if i != 63]
yukino_images = {"weapon": glb_picture(images[0], "yukino")}

# ---- 聖園ミカの短機関銃。前が -X。原点は照星のてっぺんの高さ。弾倉は左の真横に出ている。8, 28, 29 は後ろの照準器。相手を隠すので外す
parts, mats, images = glb("*misono_mika*.glb")
mika = [glb_part("mag" if i in {6, 23} else "body", "weapon", *q[2:], np.array([-0.02, 0.1028, -0.06]), 1.0, turn)
        for i, q in enumerate(B.split(parts[0])) if i not in {8, 28, 29}]
mika_images = {"weapon": glb_picture(images[0], "mika")}

# ---- ロールケーキ。輪郭線用の外側の面は使わない。原点は持つ側の端で、-Z へ伸びる
parts, mats, images = glb("roll_cake.glb")
cake = [glb_part("body", "weapon", *parts[0][2:], np.array([1.97, 0.055, 0]), 0.115, turn)]
cake_images = {"weapon": glb_picture(images[0], "cake")}


# ---- 遮蔽に使う乗り物。当たり判定は、見た目を輪切りにした凸形を並べて作る
def inside(tri, *limits):
    """三角形を (軸, 下限, 上限) の範囲で切り取り、残った角の点を返す"""
    out = []
    for poly in tri:
        poly = list(poly)
        for axis, low, high in limits:
            for sign, edge in ((1, low), (-1, -high)):
                cut = []
                for a, b in zip(poly, poly[1:] + poly[:1]):
                    da, db = a[axis] * sign - edge, b[axis] * sign - edge
                    if da >= 0:
                        cut.append(a)
                    if (da >= 0) != (db >= 0):
                        cut.append(a + (b - a) * da / (da - db))
                poly = cut
                if not poly:
                    break
            if not poly:
                break
        out += poly
    return np.array(out)


def hulls(groups, at, scale, rotate):
    out = []
    for points in groups:
        points = np.unique(((points - at) @ rotate.T * scale).round(2), axis=0)
        out.append(points[ConvexHull(points).vertices].round(3).reshape(-1).tolist())
    return out


def steps(edges):
    return list(zip(edges, edges[1:]))


ALL = (-99, 99)
flip = np.array([[0, 0, -1], [0, 1, 0], [1, 0, 0]], float)  # +X 向きを -Z 向きにする逆。長さの向きを z にそろえる

# シャーレのヘリコプター。長さは約11m。前が +X
parts, mats, images = glb("*schale_helicopter.glb")
pieces = B.split(parts[0])
hull = np.concatenate([pieces[0][2], parts[1][2]])
shape = [inside(hull, (0, *x), (1, *y)) for x, y in
         [((-21.2, -17), (-99, 1.5)), ((-21.2, -18.5), (1.5, 5)), ((-21.2, -17), (5, 99)), ((-18.5, -16.5), (1.5, 5)),
          *[(x, ALL) for x in steps([-17, -13, -9, -4.5])],
          *[(x, y) for x in steps([-4.5, 1, 6, 11, 13.5]) for y in ((-99, 1.0), (1.0, 6.5))],
          *[(x, ALL) for x in steps([13.5, 15.5, 17.5, 19.7])]]]
shape += [pieces[i][2].reshape(-1, 3) for i in (15, 16, 28, 29, 27)]
shape += [inside(pieces[i][2], (2, *z)) for i in (10, 11) for z in steps([-5.1, -3, 0, 3, 5.1])]
spot = np.array([0, -8.3, 0])
heli = {"parts": [glb_part("body", "heli", *p[2:], spot, 0.25, flip) for p in parts], "hulls": hulls([s for s in shape if len(s) > 3], spot, 0.25, flip),
        "images": {"heli": glb_picture(images[0], "heli")}}

# 吉野ニコのバイク。横に置いてある配達かばんを、座席の後ろに載せる
parts, mats, images = glb("*yoshino_niko.glb")
name, m, pos, nor, uv = parts[0]
bag = pos.mean(1)[:, 2] > 0.25
pos = pos.copy()
pos[bag, :, 2] -= 0.6
small_bits = B.split((name, m, pos[~bag], nor[~bag], uv[~bag]))
bars = [q[2] for q in small_bits if abs(q[2][..., 2]).max() > 0.17]  # ハンドルの両端
frame = np.concatenate([q[2] for q in small_bits if abs(q[2][..., 2]).max() <= 0.17])
shape = [inside(frame, (0, *x), (1, *y)) for x in steps([-0.4, -0.2, -0.02, 0.1, 0.2, 0.32, 0.46, 0.62]) for y in steps([0, 0.2, 0.36, 0.7])]
shape += [b.reshape(-1, 3) for b in bars] + [inside(pos[bag], (1, 0, 0.68))]
spot = np.array([0.1, 0, 0])
bike = {"parts": [glb_part("body", "bike", pos, nor, uv, spot, 1.8, flip)], "hulls": hulls([s for s in shape if len(s) > 5], spot, 1.8, flip),
        "images": {"bike": glb_picture(images[0], "bike")}}

# 虎丸(戦車)。前が +Z
parts, mats, images = glb("*toramaru*.glb")
every = np.concatenate([p[2] for p in parts])
shape = [inside(parts[1][2], (0, *x), (1, *y)) for x in ((-1, 0), (0, 1)) for y in steps([0, 0.25, 0.7])]
shape += [inside(every, (1, *y), (2, -1.4, 1.85)) for y in steps([0.25, 0.62, 0.8, 1.03])]
shape += [inside(every, (1, *y), (2, -1.0, 1.12)) for y in steps([1.03, 1.3, 1.52, 1.66])]
shape += [inside(every, (1, 1.12, 1.4), (2, *z)) for z in steps([1.12, 1.4, 2.4, 2.7])]
shape += [inside(every, (1, 0.8, 1.12), (2, 1.86, 2.7))]
spot = np.array([0, 0.002, 0.2])
tank = {"parts": [glb_part("body", f"tank{i}", *p[2:], spot, 1.6, np.diag([-1.0, 1, -1])) for i, p in enumerate(parts)],
        "hulls": hulls([s for s in shape if len(s) > 3], spot, 1.6, np.diag([-1.0, 1, -1])),
        "images": {"tank0": glb_picture(images[0], "tank0"), "tank1": glb_picture(images[2], "tank1")}}
for title, each in (("ヘリ", heli), ("バイク", bike), ("戦車", tank)):
    p = np.concatenate([np.array(q["pos"]).reshape(-1, 3) for q in each["parts"]])
    print(title, p.min(0).round(2), p.max(0).round(2), "判定", len(each["hulls"]), "個")

json.dump({"yukino": {"parts": yukino, "images": yukino_images}, "mika": {"parts": mika, "images": mika_images},
           "hina": {"parts": hina, "images": hina_images},
           "karin": {"parts": karin, "images": karin_images},
           "michiru": {"parts": michiru, "images": michiru_images},
           "himari": {"parts": himari, "images": himari_images}, "midori": {"parts": midori, "images": midori_images},
           "toki": {"parts": toki, "images": toki_images}, "cake": {"parts": cake, "images": cake_images}, "helicopter": heli, "bike": bike, "tank": tank,
           "ako": {"parts": ako, "images": ako_images}, "kisaki": {"parts": kisaki, "images": kisaki_images}, "scar": {"parts": scar, "images": scar_images}, "rio": {"parts": rio, "images": rio_images}, "tsurugi": {"parts": tsurugi, "images": tsurugi_images},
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

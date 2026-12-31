"""textures/ の素材から models/*.scn を作り直す。 使い方: python tools/models/build.py"""
import glob, io, json, os, shutil, subprocess, sys, tempfile, zipfile
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import read_guns as R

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

json.dump({"shiroko": {"parts": rifle, "images": colors},
           "misaki": {"parts": pistol, "images": {"weapon": picture("blue-archive-weapon-shokuhou-misaki", "textures/CH9997_Weapon.png", "weapon")}}},
          open(os.path.join(work, "guns.json"), "w"))
shutil.copy(sorted(glob.glob(os.path.join(R.ROOT, "textures", "*arona*.glb")))[0], os.path.join(work, "arona.glb"))
os.makedirs(os.path.join(R.ROOT, "models"), exist_ok=True)
subprocess.run([os.path.join(R.ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe"), "--headless", "--path", R.ROOT,
                "--script", os.path.join(R.ROOT, "tools", "models", "build.gd"), "--", work], timeout=50, stdin=subprocess.DEVNULL)
shutil.rmtree(work)

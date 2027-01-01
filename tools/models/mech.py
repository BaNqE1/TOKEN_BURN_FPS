"""textures/ のメカ(Abi-Eshuh、A-Time 作)から models/mech.scn だけを作る。 使い方: python tools/models/mech.py
つながった面ごとに、脚、腕のガトリング、回る砲身、胴に分ける。座標は足の裏が原点、前が -Z。"""
import glob, io, json, os, shutil, subprocess, sys, tempfile
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import read_glb as B

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SCALE = 1.4
SHIFT = np.array([0, 0, 0.05])  # 背中の箱が、乗り手の後ろへ来るように下げる


def piece(lo, hi):
    """素材の座標(前が +Z、左が +X)で見た、部品の名前"""
    c = (lo + hi) / 2
    side, off = "l" if c[0] > 0 else "r", abs(c[0])
    if off > 0.3 and hi[1] < 0.836 and lo[2] > -0.05:
        spin = lo[2] > 0.3 and np.hypot(off - 0.53, c[1] - 0.7) < 0.075 and hi[0] - lo[0] < 0.15
        return ("spin_" if spin else "gun_") + side
    if off < 0.2 and hi[1] < 0.59 and c[2] > -0.19:
        return "shin_" + side
    if 0.02 < off < 0.15 and hi[1] < 0.74 and lo[1] > 0.4:
        return "thigh_" + side
    return "body"


parts, mats, images = B.read(sorted(glob.glob(os.path.join(ROOT, "textures", "*asuma_toki.glb")))[0])
out, count = [], {}
for name, m, pos, nor, uv in B.split(parts[0]):
    points = pos.reshape(-1, 3)
    title = piece(points.min(0), points.max(0))
    count[title] = count.get(title, 0) + len(pos)
    turn = np.array([-1.0, 1, -1])
    flat = lambda a: a[:, ::-1].reshape(-1).round(5).tolist()  # Godotは面の表の向きが逆
    out.append({"part": title, "material": "mech", "pos": flat(pos * turn * SCALE + SHIFT), "nor": flat(nor * turn), "uv": flat(uv)})
print(count)

work = tempfile.mkdtemp()
Image.open(io.BytesIO(images[0])).convert("RGB").save(os.path.join(work, "mech.png"))
json.dump({"mech": {"parts": out, "images": {"mech": "mech"}}}, open(os.path.join(work, "guns.json"), "w"))
subprocess.run([os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe"), "--headless", "--path", ROOT,
                "--script", os.path.join(ROOT, "tools", "models", "build.gd"), "--", work], timeout=50, stdin=subprocess.DEVNULL)
shutil.rmtree(work)

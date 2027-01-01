"""textures/ のドローン(シロコ、A-Time 作)から models/drone.scn だけを作る。 使い方: python tools/models/drone.py
本体と、回るプロペラ2つに分ける。座標は機体の真ん中が原点、前(ミサイルの先)が -Z。"""
import glob, io, json, os, shutil, subprocess, sys, tempfile
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import read_glb as B

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SCALE = 2.0
CENTER = np.array([0, 0.17, 0])

parts, mats, images = B.read(sorted(glob.glob(os.path.join(ROOT, "textures", "*drone*shiroko.glb")))[0])
out = []
for name, m, pos, nor, uv in parts:
    points = pos.reshape(-1, 3)
    if points[:, 1].max() < 0.05:  # 機体の下に1本だけ転がっている、余りのミサイル
        continue
    title = "body" if points[:, 1].min() < 0.25 else "rotor_l" if points[:, 2].mean() < 0 else "rotor_r"
    turn = lambda a: np.stack([a[..., 2], a[..., 1], -a[..., 0]], -1)  # 素材は +X が前
    flat = lambda a: a[:, ::-1].reshape(-1).round(5).tolist()  # Godotは面の表の向きが逆
    out.append({"part": title, "material": "drone", "pos": flat(turn(pos - CENTER) * SCALE), "nor": flat(turn(nor)), "uv": flat(uv)})
    print(name, title, len(pos))

work = tempfile.mkdtemp()
Image.open(io.BytesIO(images[0])).convert("RGB").save(os.path.join(work, "drone.png"))
json.dump({"drone": {"parts": out, "images": {"drone": "drone"}}}, open(os.path.join(work, "guns.json"), "w"))
subprocess.run([os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe"), "--headless", "--path", ROOT,
                "--script", os.path.join(ROOT, "tools", "models", "build.gd"), "--", work], timeout=50, stdin=subprocess.DEVNULL)
shutil.rmtree(work)

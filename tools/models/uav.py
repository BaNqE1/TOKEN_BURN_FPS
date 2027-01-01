"""UAVのヘリコプター(アヤネ、A-Time 作)から models/uav.scn だけを作る。
使い方: python tools/models/uav.py [GLBの場所]   省くと textures/ から探す。
本体と、回るローター2つ(上と後ろ)に分ける。座標は機体の真ん中が原点、前が -Z。"""
import glob, io, json, os, shutil, subprocess, sys, tempfile
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import read_glb as B

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SCALE = 0.15
MAST = np.array([5.5, 0.0, 0.0])      # 上のローターの軸(素材の座標。前が +X)

path = sys.argv[1] if len(sys.argv) > 1 else sorted(glob.glob(os.path.join(ROOT, "textures", "*okusora_ayane*.glb")))[0]
parts, mats, images = B.read(path)
pieces = [q for p in parts for q in B.split(p)]


def kind(p):
    if p[:, 1].min() > 6.7 and p[:, 0].max() > -20:
        return "rotor"
    return "tail" if p[:, 2].min() > 1.1 and p[:, 0].max() < -18 else "body"


turn = lambda a: np.stack([a[..., 2], a[..., 1], -a[..., 0]], -1)
flat = lambda a: a[:, ::-1].reshape(-1).round(5).tolist()  # Godotは面の表の向きが逆
kinds = [kind(q[2].reshape(-1, 3)) for q in pieces]
axis = {"body": np.zeros(3), "rotor": MAST}
tail = np.concatenate([q[2].reshape(-1, 3) for q, k in zip(pieces, kinds) if k == "tail"])
axis["tail"] = (tail.min(0) + tail.max(0)) / 2
out = []
for q, k in zip(pieces, kinds):
    out.append({"part": k, "material": "uav", "pos": flat(turn((q[2] - axis[k]) * SCALE)), "nor": flat(turn(q[3])), "uv": flat(q[4])})
print({k: kinds.count(k) for k in axis}, "回る軸(ゲームの座標)", {k: (turn(a) * SCALE).round(3).tolist() for k, a in axis.items()}, "後ろ", tail.min(0), tail.max(0))

work = tempfile.mkdtemp()
Image.open(io.BytesIO(images[0])).convert("RGB").save(os.path.join(work, "uav.png"))
json.dump({"uav": {"parts": out, "images": {"uav": "uav"}}}, open(os.path.join(work, "guns.json"), "w"))
subprocess.run([os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe"), "--headless", "--path", ROOT,
                "--script", os.path.join(ROOT, "tools", "models", "build.gd"), "--", work], timeout=50, stdin=subprocess.DEVNULL)
shutil.rmtree(work)

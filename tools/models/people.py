"""キャラの GLB を、ゲーム用の共通の骨組みに載せ替える。使い方: python tools/models/people.py

もとの骨は、モデルごとに名前も数も違う(指だけで30本、文字化けした名前など)。
体を動かすのに要る骨だけを残し、ほかの骨の重みは、いちばん近い親へまとめる。
指は軽く握った形に曲げてから、手首と一体にする。
"""
import glob, io, json, os, shutil, struct, subprocess, tempfile
import numpy as np
from PIL import Image
import read_glb as R

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

LIMBS = ["arm", "elbow", "wrist", "leg", "knee", "ankle", "toe"]


def sides(left, right):
    return {b: "%s %s" % (side, part) for side, list_ in (("Left", left), ("Right", right)) for part, b in zip(LIMBS, list_)}


# bones: もとの骨の番号か名前 -> 共通の名前。 hang: 垂れるもの(裾、長い髪)。根元の骨 -> 名前
# parts: 材質の番号 -> (役, 画像の番号 か 色)。ここに無い材質は使わない
CLOTH, SKIN, HAIR, HALO = "cloth", "skin", "hair", "halo"
SHORTS = (0.13, 0.2, 0.36)
PEOPLE = {
    "miyu": {
        "file": "*miyu*.glb", "by_name": True, "size": {0: 1024, 1: 512, 2: 1024, 3: 512, 4: 512},
        "bones": {"Hips": "Hips", "Head": "Head", **sides(
            ["UpperArm_L", "LowerArm_L", "Hand_L", "UpperLeg_L", "LowerLeg_L", "Foot_L", "Toes_L"],
            ["UpperArm_R", "LowerArm_R", "Hand_R", "UpperLeg_R", "LowerLeg_R", "Foot_R", "Toes_R"])},
        "hang": {**{"Skirt_%s.01_%s" % (a, s): "Skirt%s%s" % (a, s) for a, s in
                    ["AL", "AR", "BL", "BR", "CL", "CR", "DL", "DR", "AF", "AB"]},
                 "Hair_C.01_L": "HairL", "Hair_C.01_M": "HairM", "Hair_C.01_R": "HairR"},
        "parts": {1: (SKIN, 0), 2: (SKIN, 1), 3: (CLOTH, 2), 4: (HAIR, 3), 6: (CLOTH, 4)},
        "drop_bones": ["Bottle_Root", "Weapon_Root"], "halo_bone": "Halo",
        "shorts": (["Object_9", "Object_36"], 0.77, 0.98),  # 体とタイツのこの高さを、不透明なショートパンツの色にする
    },
    "aru_body": {
        "file": "rikuhachima_aru.glb", "size": {0: 512, 1: 1024, 5: 256, 7: 256},
        "bones": {52: "Hips", 56: "Head", 55: "Hips", **sides([134, 136, 138, 223, 224, 225, 226], [96, 98, 100, 214, 215, 216, 217])},
        "hang": {90: "HairM"},  # 肩に掛けた大きなコート(材質16と17)は、判定との差が大きすぎるので使わない
        "parts": {**{m: (CLOTH, 1) for m in (12, 13, 14, 15, 18, 19, 20)}, 3: (SKIN, (0.09, 0.09, 0.14)), 11: (SKIN, 1), 0: (SKIN, 0), 2: (SKIN, 0),
                  **{m: (HAIR, 2) for m in range(4, 10)}, 10: (HALO, 3), **{m: (SKIN, 4) for m in (21, 23, 24, 25, 28)},
                  22: (SKIN, 5), 27: (SKIN, 6), 33: (SKIN, 7), 35: (SKIN, 6), 38: (SKIN, 6), 39: (SKIN, 6)},
    },
    "saori": {
        "file": "joumae_saori.glb", "size": {},
        "bones": {45: "Hips", 103: "Hips", 44: "Hips", 106: "Head", **sides([141, 143, 145, 52, 53, 54, 55], [234, 236, 238, 65, 66, 67, 68])},
        "place": {"Left toe": [1.0, 0.5, 1.1], "Right toe": [-1.0, 0.5, 1.1]},  # もとの骨に位置が入っていない
        "hang": {**{75 + 4 * k: "Coat%d" % k for k in range(7)}, 117: "HairM", 120: "HairL", 123: "HairR"},
        "parts": {0: (SKIN, 0), 5: (SKIN, 0), 8: (CLOTH, 1), 9: (CLOTH, 1), 10: (HAIR, 2), **{m: (SKIN, 3) for m in (11, 14, 18, 19, 26)},
                  12: (SKIN, (0.95, 0.95, 0.97)), 16: (SKIN, 4), 25: (SKIN, (1, 1, 1)), 21: (SKIN, (0.62, 0.3, 0.3)),
                  20: (SKIN, (0.78, 0.58, 0.55)), 27: (SKIN, (0.72, 0.5, 0.48)), 28: (HALO, 5), **{m: (CLOTH, 1) for m in range(29, 36)}},
    },
}


def load(path):
    raw = open(path, "rb").read()
    size = struct.unpack("<I", raw[12:16])[0]
    j, data = json.loads(raw[20:20 + size]), raw[28 + size:]

    def array(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        kind, wide = np.dtype(R.KIND[a["componentType"]]), R.WIDE[a["type"]]
        step = v.get("byteStride", kind.itemsize * wide)
        rows = np.lib.stride_tricks.as_strided(np.frombuffer(data, "u1")[at:], (a["count"], kind.itemsize * wide), (step, 1))
        return np.ascontiguousarray(rows).view(kind).reshape(a["count"], wide)

    nodes, world, parent = j["nodes"], {}, {}

    def walk(i, m):
        world[i] = m @ R.matrix(nodes[i])
        for c in nodes[i].get("children", []):
            parent[c] = i
            walk(c, world[i])

    for i in j["scenes"][0]["nodes"]:
        walk(i, np.eye(4))
    bind = {}
    for s in j["skins"]:
        for b, k in zip(s["joints"], array(s["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)):
            bind[b] = np.linalg.inv(k)
    meshes = []
    for n in nodes:
        if "skin" not in n:
            continue
        joints = np.array(j["skins"][n["skin"]]["joints"])
        for p in j["meshes"][n["mesh"]]["primitives"]:
            a = p["attributes"]
            w = array(a["WEIGHTS_0"]).astype(float)
            meshes.append({"name": n.get("name"), "material": p["material"], "pos": array(a["POSITION"]).astype(float), "nor": array(a["NORMAL"]).astype(float),
                           "uv": array(a["TEXCOORD_0"]).astype(float), "tri": array(p["indices"]).astype(int).reshape(-1, 3),
                           "joint": joints[array(a["JOINTS_0"]).astype(int)], "weight": w / np.maximum(w.sum(1, keepdims=True), 1e-9)})
    images = []
    for im in j["images"]:
        v = j["bufferViews"][im["bufferView"]]
        at = v.get("byteOffset", 0)
        images.append(Image.open(io.BytesIO(data[at:at + v["byteLength"]])).convert("RGB"))
    return nodes, world, parent, bind, meshes, images


def turn(axis, angle, at):
    x, y, z = axis / np.linalg.norm(axis)
    c, s, d = np.cos(angle), np.sin(angle), 1 - np.cos(angle)
    m = np.eye(4)
    m[:3, :3] = [[c + x * x * d, x * y * d - z * s, x * z * d + y * s], [y * x * d + z * s, c + y * y * d, y * z * d - x * s],
                 [z * x * d - y * s, z * y * d + x * s, c + z * z * d]]
    m[:3, 3] = at - m[:3, :3] @ at
    return m


def curl(wrist, children, at, known):
    """指を曲げる。戻り値は 骨 -> 動かす行列。親指はほとんど曲げない"""
    chains = []
    for c in children.get(wrist, []):
        chain, rest = [], [c]
        while rest:
            b = rest.pop()
            rest += children.get(b, [])
            if b in known:
                chain.append(b)
        if len(chain) >= 3:
            chains.append(sorted(chain, key=lambda b: np.linalg.norm(at(b) - at(wrist))))
    chains.sort(key=lambda c: np.linalg.norm(at(c[0]) - at(wrist)))
    thumb, fingers = chains[0], chains[1:]
    fingers.sort(key=lambda c: at(c[0])[2])
    ahead = np.mean([at(c[0]) for c in fingers], axis=0) - at(wrist)
    palm = np.cross(at(fingers[-1][0]) - at(fingers[0][0]), ahead)
    palm *= -np.sign(palm[1])  # 手のひらは下(内)向き
    axis = np.cross(ahead, palm)
    out = {}
    for chain, angles in [(thumb, [0.0, 0.25, 0.3])] + [(f, [0.8, 1.1, 0.7]) for f in fingers]:
        m = np.eye(4)
        for i, b in enumerate(chain):
            m = m @ turn(axis, angles[i] if i < 3 else 0.0, at(b))
            out[b] = m
    return out, [np.linalg.norm(ahead)]


def convert(title, work):
    """work に画像を書き出し、build.gd が読む辞書を返す。大きさはもとのまま、足元が原点、前が +Z"""
    want = PEOPLE[title]
    nodes, world, parent, bind, meshes, images = load(glob.glob(os.path.join(ROOT, "textures", want["file"]))[0])
    names = {nodes[b].get("name", "").rsplit("_", 1)[0]: b for b in bind}
    find = (lambda b: names[b]) if want.get("by_name") else (lambda b: b)
    bones = {find(b): name for b, name in want["bones"].items()}
    hang = {find(b): name for b, name in want["hang"].items()}
    halo = names[want["halo_bone"]] if "halo_bone" in want else None
    drop = {names[b] for b in want.get("drop_bones", [])}
    children = {}
    for c, p in parent.items():
        children.setdefault(p, []).append(c)
    # 重みのない骨は、置き場所が0のまま。いまの姿勢での位置から割り出す
    known = {b for b in bind if np.abs(bind[b][:3, 3]).max() > 1e-4}
    guess = np.linalg.lstsq(np.array([[*world[b][:3, 3], 1] for b in known]), np.array([bind[b][:3, 3] for b in known]), rcond=None)[0]
    at = lambda b: bind[b][:3, 3] if b in known else np.array([*world[b][:3, 3], 1]) @ guess

    def owner(b):  # 残す骨のうち、いちばん近い親
        while b is not None:
            if b in drop:
                return None
            if b in bones or b in hang:
                return b
            b = parent.get(b)
        return "body"

    moved, reach = {}, 0.0
    for b, name in bones.items():
        if name.endswith("wrist"):
            more, far = curl(b, children, at, known)
            moved.update(more)
            reach = float(far[0])

    # 残す骨の一覧。親は体のつくりどおり
    chain = {"arm": "Hips", "elbow": "arm", "wrist": "elbow", "leg": "Hips", "knee": "leg", "ankle": "knee", "toe": "ankle"}
    order, place = ["Root", "Hips", "Head"], {"Root": (None, np.zeros(3))}
    place["Hips"] = ("Root", at(next(b for b, n in bones.items() if n == "Hips")))
    place["Head"] = ("Hips", at(next(b for b, n in bones.items() if n == "Head")))
    for b, name in bones.items():
        if name not in place:
            side, part = name.split(" ")
            place[name] = (chain[part] if chain[part] == "Hips" else side + " " + chain[part], at(b))
    for name, spot in want.get("place", {}).items():
        place[name] = (place[name][0], np.array(spot))
    order += [s + " " + p for s in ("Left", "Right") for p in LIMBS]
    for b, name in hang.items():
        place[name] = ("Head" if name.startswith("Hair") else "Hips", at(b))
        order.append(name)
    number = {n: i for i, n in enumerate(order)}

    groups, far = {}, {}
    for m in meshes:
        if m["material"] not in want["parts"]:
            continue
        role, paint = want["parts"][m["material"]]
        pos, nor = m["pos"].copy(), m["nor"].copy()
        used = np.unique(m["joint"][m["weight"] > 0])
        if halo is not None and halo in used:  # 輪だけは、骨の位置へ自分で置く
            role = HALO
            head = next(b for b, n in bones.items() if n == "Head")
            put = bind[head] @ np.linalg.inv(world[head]) @ world[halo] @ np.linalg.inv(bind[halo])
            pos, nor = pos @ put[:3, :3].T + put[:3, 3], nor @ put[:3, :3].T
            table = {b: number["Head"] for b in used}
        else:
            table = {b: owner(b) for b in used}
            if any(o is None for o in table.values()) or all(o == "body" for o in table.values()):
                continue  # 銃や、体につながっていない物
            table = {b: number["Hips" if o == "body" else bones.get(o) or hang[o]] for b, o in table.items()}
            if any(b in moved for b in used):
                each = np.array([moved.get(b, np.eye(4)) for b in m["joint"].ravel()]).reshape(*m["joint"].shape, 4, 4)
                mix = (each * m["weight"][..., None, None]).sum(1)
                pos = np.einsum("nij,nj->ni", mix[:, :3, :3], pos) + mix[:, :3, 3]
                nor = np.einsum("nij,nj->ni", mix[:, :3, :3], nor)
        joint = np.vectorize(lambda b: table.get(b, 0))(m["joint"])
        # 同じ骨へまとまった重みを足し合わせる
        total = np.zeros((len(pos), len(order)))
        np.add.at(total, (np.arange(len(pos))[:, None].repeat(4, 1), joint), m["weight"])
        top = np.argsort(-total, axis=1)[:, :4]
        weight = np.take_along_axis(total, top, 1)
        for b, name in hang.items():  # 垂れるものの長さと向き
            mine = pos[total[:, number[name]] > 0.6]
            if len(mine):
                low = mine[np.argsort(np.linalg.norm(mine - place[name][1], axis=1))[-max(1, len(mine) // 50):]].mean(0) - place[name][1]
                if np.linalg.norm(low) > np.linalg.norm(far.get(name, np.zeros(3))):
                    far[name] = low
        piles = [(role, paint, m["tri"])]
        if m["name"] in want.get("shorts", [[]])[0]:
            legs = total[:, [number["Hips"], number["Left leg"], number["Right leg"]]].sum(1) > 0.5
            low, high = want["shorts"][1:]
            inside = (legs & (pos[:, 1] > low) & (pos[:, 1] < high))[m["tri"]].all(1)
            piles = [(role, paint, m["tri"][~inside]), (SKIN, SHORTS, m["tri"][inside])]
        for role, paint, tri in piles:
            use, tri = np.unique(tri, return_inverse=True)
            g = groups.setdefault((role, json.dumps(paint)), {"pos": [], "nor": [], "uv": [], "bone": [], "weight": [], "index": [], "count": 0})
            g["index"].append(tri.reshape(-1, 3)[:, ::-1].ravel() + g["count"])
            g["count"] += len(use)
            for k, v in (("pos", pos), ("nor", nor), ("uv", m["uv"]), ("bone", top), ("weight", weight)):
                g[k].append(v[use])
    out = []
    for (role, paint), g in groups.items():
        paint = json.loads(paint)
        surface = {"role": role, "index": np.concatenate(g["index"]).tolist()}
        for k in ("pos", "nor", "uv", "bone", "weight"):
            surface[k] = np.round(np.concatenate(g[k]).ravel(), 5).tolist()
        if isinstance(paint, int):
            image = images[paint]
            size = want["size"].get(paint, image.width)
            surface["image"] = "%s_%d.png" % (title, paint)
            image.resize((size, size), Image.LANCZOS).save(os.path.join(work, surface["image"]))
        else:
            surface["color"] = paint
        out.append(surface)
    return {"bones": [[n, number.get(place[n][0], -1), place[n][1].tolist()] for n in order], "surfaces": out, "reach": reach,
            "hang": {n: v.tolist() for n, v in far.items()}}


if __name__ == "__main__":
    work = tempfile.mkdtemp()
    json.dump({title: convert(title, work) for title in PEOPLE}, open(os.path.join(work, "people.json"), "w"))
    subprocess.run([os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe"), "--headless", "--path", ROOT,
                    "--script", os.path.join(ROOT, "tools", "models", "people.gd"), "--", work], timeout=50, stdin=subprocess.DEVNULL)
    shutil.rmtree(work)

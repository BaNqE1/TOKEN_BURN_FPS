"""骨も画像もない Aris-Contour.glb を、ゲーム用のキャラにする。使い方: python tools/models/aris.py

1. 左右の脚を対称にそろえ、上げている左腕は、下げた右腕を左右反転したものに替える
2. 130万面を約6万面に減らし(aris.gd)、頂点に塗られた色を画像へ焼く
3. 位置から骨の重みを決め、people.gd で models/aris.scn に保存する
"""
import json, os, shutil, subprocess, tempfile
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
from scipy.spatial import cKDTree
import people

ROOT = people.ROOT
GODOT = os.path.join(ROOT, "tools", "godot", "Godot_v4.8-stable_win64_console.exe")
# 組 -> (役, 画像の大きさ, {部品: 残す面の数})。輪郭線(ink)は使わない
GROUPS = {
    "face": ("skin", 1024, {"01 Face": 7000}),
    "legs": ("skin", 512, {"14 Legs": 3000}),
    "hand": ("skin", 256, {"13 Hands": 1600}),
    "sleeve": ("cloth", 1024, {"12 Jacket sleeves": 4500}),
    "jacket": ("cloth", 2048, {"09 Jacket": 9000, "11 Stitching": 452}),
    "dress": ("cloth", 1024, {"07 Shirt": 3000, "08 Pleated skirt": 3500, "15 High tops": 5000}),
    "hair": ("hair", 2048, {"02 Hair base": 1500, "03 Long hair": 10000, "03b Crown and mantle": 9000, "04 Fringe": 5000,
                            "04b Temple": 1500, "04c Gather": 1800, "05 Side ponytail": 2500}),
    "halo": ("halo", 128, {"06 Halo": 416}),
}
MIRROR = ("hand", "sleeve")  # 右だけを作り、左へ写す
LEFT = {"arm": (0.118, 1.15, 0), "elbow": (0.172, 0.968, 0.01), "wrist": (0.272, 0.803, 0.054),
        "leg": (0.07, 0.80, 0.0), "knee": (0.078, 0.45, 0.012), "ankle": (0.094, 0.10, 0.006), "toe": (0.093, 0.03, 0.06)}
PARENT = {"arm": "Hips", "elbow": "arm", "wrist": "elbow", "leg": "Hips", "knee": "leg", "ankle": "knee", "toe": "ankle"}
SKIRT = {"SkirtCL": 0, "SkirtAL": 55, "SkirtAR": 125, "SkirtCR": 180, "SkirtDR": 235, "SkirtDL": 305}  # 裾の骨の向き(度)。A が前


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def read():
    import glob, struct
    raw = open(glob.glob(os.path.join(ROOT, "textures", "Aris-Contour.glb"))[0], "rb").read()
    size = struct.unpack("<I", raw[12:16])[0]
    j, data = json.loads(raw[20:20 + size]), raw[28 + size:]

    def array(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        wide = people.R.WIDE[a["type"]]
        return np.frombuffer(data, people.R.KIND[a["componentType"]], a["count"] * wide, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, wide)

    out = {}
    for m in j["meshes"]:
        p = m["primitives"][0]
        out[m["name"]] = (array(p["attributes"]["POSITION"]).astype(float), array(p["attributes"]["COLOR_0"])[:, :3] / 65535.0, array(p["indices"]).reshape(-1, 3).astype(int))
    return out


def straighten(parts):
    """左右の脚の中心線を測り、左右対称の線の上へずらす"""
    legs = parts["14 Legs"][0]
    ys = np.arange(0.14, 0.77, 0.03)
    line = {}
    for s in (1, -1):
        mine = legs[legs[:, 0] * s > 0]
        cut = [mine[abs(mine[:, 1] - y) < 0.012] for y in ys]
        line[s] = np.array([[(c[:, k].min() + c[:, k].max()) / 2 for k in (0, 2)] for c in cut])
    middle = (line[1] * [1, 1] + line[-1] * [-1, 1]) / 2
    for name in ("14 Legs", "15 High tops"):
        p = parts[name][0]
        for s in (1, -1):
            on = p[:, 0] * s > 0
            for k, axis in enumerate((0, 2)):
                p[on, axis] += np.interp(p[on, 1], ys, middle[:, k] * (s if axis == 0 else 1) - line[s][:, k])


def tidy_hair(p):
    """床まで広がる髪を、裾へ行くほど体の後ろへまとめる。遮蔽から髪だけが見えないように"""
    t = 1 - smooth(p[:, 1], 0.3, 1.1)
    p[:, 0] *= 1 - 0.55 * t
    p[:, 2] = -0.11 + (p[:, 2] + 0.11) * (1 - 0.55 * t)


def normals(pos, tri):
    return np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def bake(size, pos, uv, tri, part, sources, rng):
    """画像の各点が載る場所を求め、もとの細かい面のいちばん近い色を写す"""
    where, face = np.zeros((size, size, 3)), np.full((size, size), -1)
    flat = unit(normals(pos, tri))
    for t, c in enumerate(uv[tri] * size - 0.5):
        low, high = np.maximum(np.floor(c.min(0)).astype(int), 0), np.minimum(np.ceil(c.max(0)).astype(int), size - 1)
        x, y = np.meshgrid(np.arange(low[0], high[0] + 1), np.arange(low[1], high[1] + 1))
        e1, e2, d = c[1] - c[0], c[2] - c[0], np.stack([x - c[0][0], y - c[0][1]], -1)
        area = e1[0] * e2[1] - e1[1] * e2[0]
        if abs(area) < 1e-9:
            continue
        b = (d[..., 0] * e2[1] - d[..., 1] * e2[0]) / area
        g = (e1[0] * d[..., 1] - e1[1] * d[..., 0]) / area
        on = (b >= -0.02) & (g >= -0.02) & (b + g <= 1.02)
        p = pos[tri[t]]
        where[y[on], x[on]] = p[0] + b[on][:, None] * (p[1] - p[0]) + g[on][:, None] * (p[2] - p[0])
        face[y[on], x[on]] = t
    picture = np.zeros((size, size, 3))
    for k, (p, color, tris) in enumerate(sources):
        on = (face >= 0) & (part[tri[:, 0]][face] == k)
        n = normals(p, tris)
        area = np.linalg.norm(n, axis=1)
        pick = np.concatenate([rng.choice(len(tris), 1200000, p=area / area.sum()), np.arange(len(tris))])
        w = rng.dirichlet((1, 1, 1), len(pick))[..., None]
        spots, tint = (p[tris[pick]] * w).sum(1), (color[tris[pick]] * w).sum(1)
        bend = 0.006  # 裏表を取り違えないように、向きも近さに数える
        tree = cKDTree(np.c_[spots, unit(n)[pick] * bend])
        _, near = tree.query(np.c_[where[on], flat[face[on]] * bend], k=3, workers=4)
        picture[on] = tint[near].mean(1)
    _, (iy, ix) = distance_transform_edt(face < 0, return_indices=True)
    picture = picture[iy, ix]
    picture = np.where(picture <= 0.0031308, picture * 12.92, 1.055 * np.maximum(picture, 0) ** (1 / 2.4) - 0.055)
    return Image.fromarray((np.clip(picture, 0, 1) * 255 + 0.5).astype("u1"))


def weigh(name, p, number):
    """部品と位置から、骨の重み [点, 骨]"""
    w = np.zeros((len(p), len(number)))
    put = lambda bone, v: np.add.at(w, (slice(None), number[bone]), v)
    x, y, z = p.T
    if name[:2] in ("02", "04", "05", "06"):
        put("Head", 1.0)
    elif name[:2] == "01":
        head = smooth(y, 1.225, 1.265)
        put("Head", head); put("Hips", 1 - head)
    elif name[:2] == "03":
        hang = 1 - smooth(y, 1.05, 1.25)
        put("HairM", hang); put("Head", 1 - hang)
    elif name[:2] in ("07", "08", "09", "11"):
        hang = 1 - smooth(y, 0.80, 0.92) if name[:2] != "07" else np.zeros(len(p))
        turn = np.degrees(np.arctan2(z * 1.5, x)) % 360
        names, at = list(SKIRT), np.array([*SKIRT.values(), 360])
        i = np.clip(np.searchsorted(at, turn, "right") - 1, 0, 5)
        t = smooth(turn, at[i], at[i + 1])
        for k in range(6):
            put(names[k], hang * np.where(i == k, 1 - t, 0) + hang * np.where((i + 1) % 6 == k, t, 0))
        for s, side in ((1, "Left"), (-1, "Right")):  # 肩の布は、腕に少しついていく
            arm = (smooth(x * s, 0.095, 0.15) * smooth(y, 1.02, 1.12) * 0.6) if name[:2] == "09" else np.zeros(len(p))
            put(side + " arm", arm)
            hang = hang + arm
        neck = smooth(y, 1.212, 1.245) if name[:2] == "07" else np.zeros(len(p))  # えりの中の首。うつむいても顔へ突き抜けない
        put("Head", neck)
        put("Hips", 1 - hang - neck)
    elif name[:2] == "12":
        a, b, c = (np.array(LEFT[k]) * [-1, 1, 1] for k in ("arm", "elbow", "wrist"))
        across = unit(unit(b - a) + unit(c - b))
        low = smooth((p - b) @ across, -0.035, 0.035)
        end = smooth((p - c) @ unit(c - b), -0.02, 0.01)
        top = smooth(y, 1.13, 1.19) * 0.35
        put("Right wrist", end); put("Right elbow", low * (1 - end)); put("Right arm", (1 - low) * (1 - top)); put("Hips", (1 - low) * top)
    elif name[:2] == "13":
        put("Right wrist", 1.0)
    else:
        for s, side in ((1, "Left"), (-1, "Right")):
            on = x * s > 0
            if name[:2] == "14":
                shin, foot = 1 - smooth(y, 0.40, 0.50), 1 - smooth(y, 0.10, 0.14)
                put(side + " leg", on * (1 - shin)); put(side + " knee", on * (shin - foot)); put(side + " ankle", on * foot)
            else:
                shin, toe = smooth(y, 0.10, 0.155), smooth(z, 0.05, 0.09) * (1 - smooth(y, 0.05, 0.09))
                put(side + " knee", on * shin); put(side + " toe", on * toe * (1 - shin)); put(side + " ankle", on * (1 - toe) * (1 - shin))
    return w


def main(work):
    parts = read()
    straighten(parts)
    pos, color, _ = parts["14 Legs"]
    color[pos[:, 1] > 0.655] = np.array(people.SHORTS) ** 2.2  # スカートに隠れる所は、ショートパンツの色にする
    for name in ("03 Long hair", "03b Crown and mantle"):
        tidy_hair(parts[name][0])
    tail = parts["05 Side ponytail"][0]  # 横の髪束は頭の近くへ寄せる。頭より先に見えないように
    tail[:, 0] = np.where(tail[:, 0] > 0.09, 0.09 + (tail[:, 0] - 0.09) * 0.5, tail[:, 0])
    plan, sources = {}, {}
    for group, (_, _, wanted) in GROUPS.items():
        plan[group], sources[group] = [], []
        for k, (name, count) in enumerate(wanted.items()):
            pos, color, tri = parts[name]
            if group in MIRROR:
                tri = tri[(pos[tri][:, :, 0] < 0).all(1)]
            tri = tri[np.linalg.norm(normals(pos, tri), axis=1) > 1e-14]
            sources[group].append((pos, color, tri))
            spots, weld = np.unique(pos[tri.ravel()].round(6), axis=0, return_inverse=True)
            weld = weld.reshape(-1, 3)
            weld = weld[(weld[:, 0] != weld[:, 1]) & (weld[:, 1] != weld[:, 2]) & (weld[:, 0] != weld[:, 2])]
            file = "%s_%d" % (group, k)
            spots.astype("<f4").tofile(os.path.join(work, file + ".pos"))
            weld.astype("<i4").tofile(os.path.join(work, file + ".tri"))
            plan[group].append([file, count])
    json.dump(plan, open(os.path.join(work, "plan.json"), "w"))
    subprocess.run([GODOT, "--headless", "--path", ROOT, "--script", os.path.join(ROOT, "tools", "models", "aris.gd"), "--", work], timeout=100, stdin=subprocess.DEVNULL, check=True)

    place = {"Root": (None, (0, 0, 0)), "Hips": ("Root", (0, 0.88, 0)), "Head": ("Hips", (0.012, 1.25, -0.01))}
    for s, side in ((1, "Left"), (-1, "Right")):
        for bone, at in LEFT.items():
            place[side + " " + bone] = (PARENT[bone] if PARENT[bone] == "Hips" else side + " " + PARENT[bone], (at[0] * s, at[1], at[2]))
    place["HairM"] = ("Head", (0.0, 1.2, -0.1))
    hang = {"HairM": [0.0, -1.18, -0.06]}
    for bone, angle in SKIRT.items():
        c, n = np.cos(np.radians(angle)), np.sin(np.radians(angle))
        place[bone] = ("Hips", (c * 0.13, 0.9, n * 0.09))
        hang[bone] = [c * 0.07, -0.31, n * 0.03]
    number = {n: i for i, n in enumerate(place)}
    swap = [number[n.replace("Right", "Left")] for n in place]

    rng, surfaces, total = np.random.default_rng(1), [], 0
    for group, (role, size, wanted) in GROUPS.items():
        get = lambda end, kind, wide: np.fromfile(os.path.join(work, group + end), kind).reshape(-1, wide)
        pos, uv, part, tri = get(".opos", "<f4", 3).astype(float), get(".ouv", "<f4", 2).astype(float), get(".opart", "<i4", 1)[:, 0], get(".otri", "<i4", 3)
        image = "aris_%s.png" % group
        bake(size, pos, uv, tri, part, sources[group], rng).save(os.path.join(work, image))
        weight = np.zeros((len(pos), len(number)))
        for k, name in enumerate(wanted):
            weight[part == k] = weigh(name, pos[part == k], number)
        nor = np.zeros_like(pos)
        for k in range(3):
            np.add.at(nor, tri[:, k], normals(pos, tri))
        for flip in ((False, True) if group in MIRROR else (False,)):
            p, n, t, w = pos, unit(nor), tri, weight
            if flip:
                p, n, t, w = pos * [-1, 1, 1], n * [-1, 1, 1], tri[:, ::-1], np.zeros_like(weight)
                np.add.at(w, (slice(None), swap), weight)
            top = np.argsort(-w, axis=1)[:, :4]
            high = np.take_along_axis(w, top, 1)
            high /= high.sum(1, keepdims=True)
            surfaces.append({"role": role, "image": image, "index": t[:, ::-1].ravel().tolist(), "bone": top.ravel().tolist(),
                             **{k: np.round(v.ravel(), 5).tolist() for k, v in (("pos", p), ("nor", n), ("uv", uv), ("weight", high))}})
            total += len(t)
    print("面の合計", total)
    bones = [[n, number.get(up, -1), [float(v) for v in at]] for n, (up, at) in place.items()]
    json.dump({"aris": {"bones": bones, "surfaces": surfaces, "reach": 0.05, "hang": hang}}, open(os.path.join(work, "people.json"), "w"))
    subprocess.run([GODOT, "--headless", "--path", ROOT, "--script", os.path.join(ROOT, "tools", "models", "people.gd"), "--", work], timeout=50, stdin=subprocess.DEVNULL, check=True)


if __name__ == "__main__":
    folder = tempfile.mkdtemp()
    try:
        main(folder)
    finally:
        shutil.rmtree(folder)

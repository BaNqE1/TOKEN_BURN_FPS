"""GLBから、ノードの変形を反映した三角形を取り出す。骨は使わず、置かれた姿のまま読む。"""
import json, struct
import numpy as np

KIND = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def matrix(n):
    if "matrix" in n:
        return np.array(n["matrix"], float).reshape(4, 4).T
    x, y, z, w = n.get("rotation", [0, 0, 0, 1])
    r = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                  [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                  [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    m = np.eye(4)
    m[:3, :3] = r * np.array(n.get("scale", [1, 1, 1]))
    m[:3, 3] = n.get("translation", [0, 0, 0])
    return m


def read(path):
    """([(ノード名, 材質番号, 位置[n,3,3], 法線, UV)], 材質の一覧, 画像の中身の一覧)。材質は (名前, 画像番号, 色)"""
    raw = open(path, "rb").read()
    size = struct.unpack("<I", raw[12:16])[0]
    j = json.loads(raw[20:20 + size])
    data = raw[28 + size:]

    def view(i):
        v = j["bufferViews"][i]
        return v, v.get("byteOffset", 0)

    def array(i):
        a = j["accessors"][i]
        v, at = view(a["bufferView"])
        kind, wide = np.dtype(KIND[a["componentType"]]), WIDE[a["type"]]
        step = v.get("byteStride", kind.itemsize * wide)
        at += a.get("byteOffset", 0)
        rows = np.lib.stride_tricks.as_strided(np.frombuffer(data, "u1")[at:], (a["count"], kind.itemsize * wide), (step, 1))
        return np.ascontiguousarray(rows).view(kind).reshape(a["count"], wide)

    nodes, world = j["nodes"], {}

    def walk(i, m):
        world[i] = m @ matrix(nodes[i])
        for c in nodes[i].get("children", []):
            walk(c, world[i])

    for i in j["scenes"][j.get("scene", 0)]["nodes"]:
        walk(i, np.eye(4))
    parts = []
    for i, m in world.items():
        if "mesh" not in nodes[i]:
            continue
        bones = None
        if "skin" in nodes[i]:
            s = j["skins"][nodes[i]["skin"]]
            inv = array(s["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
            bones = np.array([world[b] @ k for b, k in zip(s["joints"], inv)])
        for p in j["meshes"][nodes[i]["mesh"]]["primitives"]:
            a = p["attributes"]
            pos = np.c_[array(a["POSITION"]), np.ones(j["accessors"][a["POSITION"]]["count"])]
            nor = array(a["NORMAL"]).astype(float) if "NORMAL" in a else np.zeros((len(pos), 3)) + [0, 1, 0]
            if bones is None:
                pos, nor = (pos @ m.T)[:, :3], nor @ np.linalg.inv(m[:3, :3])
            else:
                w = array(a["WEIGHTS_0"]).astype(float)
                w /= w.sum(1)[:, None]
                mix = np.einsum("vk,vkab->vab", w, bones[array(a["JOINTS_0"])])
                pos, nor = np.einsum("vab,vb->va", mix, pos)[:, :3], np.einsum("vab,vb->va", mix[:, :3, :3], nor)
            nor = nor / (np.linalg.norm(nor, axis=1)[:, None] + 1e-12)
            uv = array(a["TEXCOORD_0"]).astype(float) if "TEXCOORD_0" in a else np.zeros((len(pos), 2))
            tri = array(p["indices"]).reshape(-1, 3).astype(int) if "indices" in p else np.arange(len(pos)).reshape(-1, 3)
            parts.append((nodes[i].get("name", str(i)), p.get("material", 0), pos[tri], nor[tri], uv[tri]))
    images = []
    for im in j.get("images", []):
        v, at = view(im["bufferView"])
        images.append(data[at:at + v["byteLength"]])
    mats = []
    for x in j.get("materials", []):
        base = x.get("pbrMetallicRoughness", {})
        t = base.get("baseColorTexture") or x.get("extensions", {}).get("KHR_materials_pbrSpecularGlossiness", {}).get("diffuseTexture") or x.get("emissiveTexture")
        mats.append((x.get("name", ""), j["textures"][t["index"]]["source"] if t else None, base.get("baseColorFactor", [1, 1, 1, 1])))
    return parts, mats, images


def split(part):
    """つながった面ごとに分ける。面の多い順"""
    name, mat, pos, nor, uv = part
    _, weld = np.unique(pos.reshape(-1, 3).round(5), axis=0, return_inverse=True)
    weld = weld.reshape(-1, 3)
    parent = np.arange(weld.max() + 1)

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for a, b, c in weld:
        parent[find(b)] = find(a)
        parent[find(c)] = find(a)
    label = np.array([find(a) for a in weld[:, 0]])
    groups = sorted(set(label), key=lambda g: (-(label == g).sum(), pos[label == g].mean((0, 1)).tolist()))
    return [(f"{name}#{i}", mat, pos[label == g], nor[label == g], uv[label == g]) for i, g in enumerate(groups)]

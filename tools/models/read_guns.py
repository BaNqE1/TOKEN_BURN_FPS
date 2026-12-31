"""textures/ のZIPから銃の形を読む。DAEとOBJを、部品ごとの三角形の並びにそろえる。"""
import io, os, zipfile
import xml.etree.ElementTree as ET
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
N = "{http://www.collada.org/2005/11/COLLADASchema}"


def inner(outer, name):
    data = zipfile.ZipFile(os.path.join(ROOT, "textures", outer + ".zip")).read(name)
    return zipfile.ZipFile(io.BytesIO(data))


def read_dae(z, path):
    """[(部品名, 材質名, 位置[n,3,3], 法線[n,3,3], UV[n,3,2])]"""
    root = ET.fromstring(z.read(path))
    geo = {g.get("id"): g for g in root.iter(N + "geometry")}
    mats = {m.get("id"): m.get("name") for m in root.iter(N + "material")}
    out = []

    def arrays(mesh):
        src = {}
        for s in mesh.findall(N + "source"):
            f = s.find(N + "float_array")
            stride = int(s.find(f"{N}technique_common/{N}accessor").get("stride"))
            src[s.get("id")] = np.array((f.text or "").split(), float).reshape(-1, stride)
        v = mesh.find(N + "vertices")
        for i in v.findall(N + "input"):
            if i.get("semantic") == "POSITION":
                src[v.get("id")] = src[i.get("source")[1:]]
        return src

    def walk(node, parent):
        m = parent
        for t in node.findall(N + "matrix"):
            m = m @ np.array(t.text.split(), float).reshape(4, 4)
        for inst in node.findall(N + "instance_geometry"):
            names = {b.get("symbol"): mats.get(b.get("target")[1:], b.get("target")) for b in inst.iter(N + "instance_material")}
            mesh = geo[inst.get("url")[1:]].find(N + "mesh")
            src = arrays(mesh)
            for p in mesh.findall(N + "triangles") + mesh.findall(N + "polylist"):
                ins = {i.get("semantic"): (int(i.get("offset")), i.get("source")[1:]) for i in reversed(p.findall(N + "input"))}
                step = max(int(i.get("offset")) for i in p.findall(N + "input")) + 1
                idx = np.array(p.find(N + "p").text.split(), int).reshape(-1, step)
                vc = p.find(N + "vcount")
                counts = [int(c) for c in vc.text.split()] if vc is not None else [3] * (len(idx) // 3)
                tri, at = [], 0
                for c in counts:
                    tri += [[at, at + k, at + k + 1] for k in range(1, c - 1)]
                    at += c
                tri = np.array(tri)
                pos = src[ins["VERTEX"][1]][idx[:, ins["VERTEX"][0]]][:, :3]
                pos = pos @ m[:3, :3].T + m[:3, 3]
                nor = src[ins["NORMAL"][1]][idx[:, ins["NORMAL"][0]]] @ np.linalg.inv(m[:3, :3])
                nor /= np.linalg.norm(nor, axis=1)[:, None] + 1e-12
                uv = src[ins["TEXCOORD"][1]][idx[:, ins["TEXCOORD"][0]]][:, :2]
                if np.linalg.det(m[:3, :3]) < 0:
                    tri = tri[:, ::-1]
                out.append((node.get("name"), names.get(p.get("material"), p.get("material")), pos[tri], nor[tri], uv[tri]))
        for c in node.findall(N + "node"):
            walk(c, m)

    for scene in root.iter(N + "visual_scene"):
        for node in scene.findall(N + "node"):
            walk(node, np.eye(4))
    return out


def read_obj(z, path):
    """つながった面ごとに分けて返す。[(番号, 位置, 法線, UV)] 面の多い順"""
    v, vt, vn, faces = [], [], [], []
    for line in z.read(path).decode().splitlines():
        f = line.split()
        if not f:
            continue
        if f[0] == "v": v.append([float(x) for x in f[1:4]])
        elif f[0] == "vt": vt.append([float(x) for x in f[1:3]])
        elif f[0] == "vn": vn.append([float(x) for x in f[1:4]])
        elif f[0] == "f":
            q = [[int(x) - 1 for x in c.split("/")] for c in f[1:]]
            faces += [[q[0], q[i], q[i + 1]] for i in range(1, len(q) - 1)]
    v, vt, vn, faces = np.array(v), np.array(vt), np.array(vn), np.array(faces)
    _, weld = np.unique(v.round(5), axis=0, return_inverse=True)
    weld = weld.reshape(-1)
    parent = list(range(weld.max() + 1))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for f in faces:
        a = find(weld[f[0][0]])
        for c in f[1:]:
            parent[find(weld[c[0]])] = a
    label = np.array([find(weld[f[0][0]]) for f in faces])
    groups = sorted(set(label), key=lambda g: (-(label == g).sum(), v[faces[label == g][:, :, 0]].mean((0, 1)).tolist()))
    return [(i, v[faces[label == g][:, :, 0]], vn[faces[label == g][:, :, 2]], vt[faces[label == g][:, :, 1]]) for i, g in enumerate(groups)]


def shiroko():
    return read_dae(inner("blue-archive-shirokos-rifle", "source/shiroko_Gun.zip"), "model/model.dae")


def misaki():
    return read_obj(inner("blue-archive-weapon-shokuhou-misaki", "source/Misaki Toaru.zip"), "Mesh/CH9997_Weapon.obj")

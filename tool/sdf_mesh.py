"""Small signed-distance-field sculpting kit: numpy only, no external models.

Shapes are functions taking an (N, 3) array and returning N distances (metres).
`polygonise` turns a list of coloured groups into a smooth mesh (surface nets),
and `write_glb` stores it as a skinned glTF binary.
"""
import json
import struct

import numpy as np


def v(*a):
    return np.array(a, dtype=np.float64)


# --- noise -----------------------------------------------------------------
def _hash(ix, iy, iz, seed):
    h = (ix * 374761393 + iy * 668265263 + iz * 1274126177 + seed * 974711) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def noise(p, freq, seed=0):
    q = p * np.asarray(freq)
    i = np.floor(q).astype(np.int64)
    f = q - i
    f = f * f * (3 - 2 * f)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                out = out + w * _hash(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz, seed)
    return out * 2 - 1


def fbm(p, freq, seed=0, octaves=3):
    total, amp = 0, 0.5
    f = np.asarray(freq, dtype=np.float64)
    for o in range(octaves):
        total = total + amp * noise(p, f, seed + o * 17)
        amp *= 0.5
        f = f * 2.03
    return total


# --- shapes ----------------------------------------------------------------
def capsule(a, b, ra, rb=None):
    a, b = np.asarray(a, float), np.asarray(b, float)
    rb = ra if rb is None else rb
    ab = b - a
    L2 = max(ab @ ab, 1e-9)

    def f(p):
        t = np.clip(((p - a) @ ab) / L2, 0, 1)
        return np.linalg.norm(p - a - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t)

    return f


def ellipsoid(c, r):
    c, r = np.asarray(c, float), np.asarray(r, float)

    def f(p):
        q = (p - c) / r
        k0 = np.linalg.norm(q, axis=1)
        k1 = np.linalg.norm(q / r, axis=1)
        return k0 * (k0 - 1) / np.maximum(k1, 1e-9)

    return f


def box(c, half, r=0.01, rot=None):
    c, half = np.asarray(c, float), np.asarray(half, float)

    def f(p):
        q = p - c
        if rot is not None:
            q = q @ rot
        d = np.abs(q) - (half - r)
        return np.linalg.norm(np.maximum(d, 0), axis=1) + np.minimum(d.max(axis=1), 0) - r

    return f


def torus(c, R, r, squash=(1, 1, 1)):
    c, squash = np.asarray(c, float), np.asarray(squash, float)

    def f(p):
        q = (p - c) / squash
        d = np.hypot(np.hypot(q[:, 0], q[:, 2]) - R, q[:, 1]) - r
        return d * squash.min()

    return f


def rot_x(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def rot_y(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def rot_z(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def smooth(*shapes, k=0.03):
    def f(p):
        d = shapes[0](p)
        for s in shapes[1:]:
            e = s(p)
            h = np.clip(0.5 + 0.5 * (e - d) / k, 0, 1)
            d = e * (1 - h) + d * h - k * h * (1 - h)
        return d

    return f


def union(*shapes):
    return lambda p: np.min([s(p) for s in shapes], axis=0)


def carve(a, b, k=0.01):
    """a minus b, with a soft edge."""

    def f(p):
        d, e = a(p), -b(p)
        h = np.clip(0.5 - 0.5 * (e - d) / k, 0, 1) if k > 0 else (d > e) * 1.0
        return e * (1 - h) + d * h + k * h * (1 - h)

    return f


def displace(a, fn):
    return lambda p: a(p) + fn(p)


def mirror(a):
    """Union of a shape and its copy on the other side of the body."""

    def f(p):
        q = p.copy()
        q[:, 0] = np.abs(q[:, 0])
        return a(q)

    return f


# --- polygonising ----------------------------------------------------------
class Group:
    """One coloured part. `joint` pins it rigidly to a bone."""

    def __init__(self, name, sdf, color, joint=None, tint=None, material="body"):
        self.name, self.sdf, self.color = name, sdf, np.asarray(color, float)
        self.joint, self.tint, self.material = joint, tint, material


def field(groups, p):
    return np.min([g.sdf(p) for g in groups], axis=0)


def gradient(groups, p, e=0.002):
    g = np.zeros_like(p)
    for a in range(3):
        d = np.zeros(3)
        d[a] = e
        g[:, a] = field(groups, p + d) - field(groups, p - d)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


def polygonise(groups, lo, hi, cell):
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    n = np.ceil((hi - lo) / cell).astype(int) + 1
    axes = [lo[a] + np.arange(n[a]) * cell for a in range(3)]
    grid = np.stack(np.meshgrid(*axes, indexing="ij"), -1).reshape(-1, 3)
    vol = np.concatenate([field(groups, c) for c in np.array_split(grid, max(1, len(grid) // 200000))]).reshape(n)
    inside = vol < 0

    # One vertex per cell crossed by the surface, at the mean edge crossing.
    acc = np.zeros(tuple(n - 1) + (3,))
    cnt = np.zeros(tuple(n - 1))
    corners = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    for a in corners:
        for ax in range(3):
            if a[ax]:
                continue
            b = tuple(1 if t == ax else a[t] for t in range(3))
            sa = tuple(slice(a[t], n[t] - 1 + a[t]) for t in range(3))
            sb = tuple(slice(b[t], n[t] - 1 + b[t]) for t in range(3))
            va, vb = vol[sa], vol[sb]
            hit = inside[sa] != inside[sb]
            t = np.where(hit, va / np.where(hit, va - vb, 1), 0)
            for t2 in range(3):
                acc[..., t2] += np.where(hit, a[t2] + (t if t2 == ax else 0), 0)
            cnt += hit
    used = cnt > 0
    ids = -np.ones(tuple(n - 1), int)
    ids[used] = np.arange(used.sum())
    base = np.stack(np.nonzero(used), -1)
    pos = lo + (base + acc[used] / cnt[used][:, None]) * cell

    quads = []
    for ax in range(3):
        u, w = (ax + 1) % 3, (ax + 2) % 3
        s0 = [slice(1, n[t] - 1) for t in range(3)]
        s0[ax] = slice(0, n[ax] - 1)
        s1 = list(s0)
        s1[ax] = slice(1, n[ax])
        a, b = inside[tuple(s0)], inside[tuple(s1)]
        cells = np.stack(np.nonzero(a != b), -1)
        flip = b[tuple(cells.T)]
        cells = cells + np.array([0 if t == ax else 1 for t in range(3)])
        q = []
        for du, dw in ((0, 0), (1, 0), (1, 1), (0, 1)):
            c = cells.copy()
            c[:, u] -= du
            c[:, w] -= dw
            q.append(ids[tuple(c.T)])
        q = np.stack(q, -1)
        q[flip] = q[flip][:, ::-1]
        quads.append(q)
    quads = np.concatenate(quads)
    tri = np.concatenate([quads[:, [0, 1, 2]], quads[:, [0, 2, 3]]])

    # Pull the vertices back onto the true surface.
    for _ in range(2):
        nrm = gradient(groups, pos)
        step = np.clip(field(groups, pos), -cell * 0.4, cell * 0.4)
        pos = pos - nrm * step[:, None]
    nrm = gradient(groups, pos)
    # Outward winding, whatever the axis convention gave.
    fn = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
    if np.einsum("ij,ij->i", fn, nrm[tri[:, 0]]).sum() < 0:
        tri = tri[:, ::-1]
    ok = np.linalg.norm(np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]]), axis=1) > 1e-10
    return pos, nrm, tri[ok]


def shade(groups, pos, nrm, ao_reach=0.05):
    """Vertex colours: the nearest group's colour, its tint and baked occlusion."""
    d = np.stack([g.sdf(pos) for g in groups])
    owner = d.argmin(axis=0)
    col = np.zeros((len(pos), 3))
    for i, g in enumerate(groups):
        m = owner == i
        if not m.any():
            continue
        c = np.repeat(g.color[None], m.sum(), 0)
        if g.tint is not None:
            c = g.tint(pos[m], c)
        col[m] = c
    ao = np.ones(len(pos))
    for r, w in ((ao_reach * 0.4, 0.5), (ao_reach, 0.5)):
        ao -= w * np.clip(1 - field(groups, pos + nrm * r) / r, 0, 1)
    return np.clip(col, 0, 1) * (0.28 + 0.72 * np.clip(ao, 0, 1))[:, None], owner


# --- glTF ------------------------------------------------------------------
def srgb(hexa):
    c = np.array([int(hexa[i:i + 2], 16) for i in (1, 3, 5)]) / 255
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def write_glb(path, parts, materials, joints=None, name="model"):
    """parts: dicts with pos, nrm, col, tri, material, and optionally jnt/wgt.
    joints: list of (name, parent index, world position)."""
    blob, views, accessors, prims = bytearray(), [], [], []

    def add(arr, ctype, kind, target=None, minmax=False):
        while len(blob) % 4:
            blob.append(0)
        data = arr.tobytes()
        view = {"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)}
        if target:
            view["target"] = target
        views.append(view)
        blob.extend(data)
        acc = {"bufferView": len(views) - 1, "componentType": ctype, "count": len(arr), "type": kind}
        if minmax:
            acc["min"], acc["max"] = arr.min(0).tolist(), arr.max(0).tolist()
        accessors.append(acc)
        return len(accessors) - 1

    mats = list(materials)
    for p in parts:
        at = {
            "POSITION": add(p["pos"].astype("<f4"), 5126, "VEC3", 34962, True),
            "NORMAL": add(p["nrm"].astype("<f4"), 5126, "VEC3", 34962),
            "COLOR_0": add(np.concatenate([p["col"], np.ones((len(p["col"]), 1))], 1).astype("<f4"), 5126, "VEC4", 34962),
        }
        if joints:
            at["JOINTS_0"] = add(p["jnt"].astype("u1"), 5121, "VEC4", 34962)
            at["WEIGHTS_0"] = add(p["wgt"].astype("<f4"), 5126, "VEC4", 34962)
        tri = p["tri"].reshape(-1)
        big = len(p["pos"]) > 65535
        idx = add(tri.astype("<u4" if big else "<u2"), 5125 if big else 5123, "SCALAR", 34963)
        prims.append({"attributes": at, "indices": idx, "material": mats.index(p["material"])})

    nodes = [{"name": name, "mesh": 0}]
    doc = {"asset": {"version": "2.0", "generator": "DEAD DISTRICT tool/sdf_mesh.py"}, "scene": 0}
    scene_nodes = [0]
    if joints:
        for jn, parent, w in joints:
            local = w - (joints[parent][2] if parent >= 0 else 0)
            nodes.append({"name": jn, "translation": [float(x) for x in local]})
        for i, (_, parent, _) in enumerate(joints):
            if parent >= 0:
                nodes[parent + 1].setdefault("children", []).append(i + 1)
            else:
                scene_nodes.append(i + 1)
        ibm = np.zeros((len(joints), 16), "<f4")
        for i, (_, _, w) in enumerate(joints):
            m = np.eye(4)
            m[:3, 3] = -w
            ibm[i] = m.T.reshape(-1)
        nodes[0]["skin"] = 0
        doc["skins"] = [{"joints": list(range(1, len(joints) + 1)), "inverseBindMatrices": add(ibm, 5126, "MAT4"), "skeleton": 1}]
    doc.update({
        "scenes": [{"nodes": scene_nodes}],
        "nodes": nodes,
        "meshes": [{"name": name, "primitives": prims}],
        "materials": list(materials.values()),
        "accessors": accessors,
        "bufferViews": views,
    })
    while len(blob) % 4:
        blob.append(0)
    doc["buffers"] = [{"byteLength": len(blob)}]
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blob)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        f.write(struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
    tris = sum(len(p["tri"]) for p in parts)
    print(f"{path}: {sum(len(p['pos']) for p in parts)} vertices, {tris} triangles")


def pbr(name, rough=0.85, metal=0.0, emissive=None):
    m = {"name": name, "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "roughnessFactor": rough, "metallicFactor": metal}}
    if emissive is not None:
        m["emissiveFactor"] = [float(x) for x in emissive]
    return m

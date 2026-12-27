"""モデスタで作った鞘の基部を、刀3本のゲーム用モデルへ組み込む。
使い方: python3 tools/modeling_studio/katana_saya_slide_join.py <モデスタの model.glb> <もとの刀のフォルダー> <書き出し先フォルダー>
もとの鞘にあった固定の留め具と、腕の先の二股を外し、レール・台車・玉継手へ替える。ほかの部品・材質・画像は変えない。
もう一度作り直す時は、替える前の刀(v724 の WR03_K.glb / KTA.glb / KTB.glb)を渡す。
"""
import json
import struct
import sys

import numpy as np

FILES = {"WR03": "WR03_K.glb", "KTA": "KTA.glb", "KTB": "KTB.glb"}
# 外す留め具が収まる箱(鞘の座標)
HUBS = {"WR03": [((.349, .224, -.141), (.517, .296, -.042)), ((.369, .224, -.196), (.483, .296, -.082)), ((.403, .186, -.162), (.449, .334, -.116))]}
SLIM = [((.38, .20, -.19), (.51, .32, .001))]
# WR03 は色見本の画像を使う。材質名の代わりに、色の升目の場所を指す
CELLS = {"white": (.1172, .0313), "dark": (.0391, .0313), "silver": (.0703, .0313), "warm": (.0078, .0938), "amber": (.0078, .0313)}
FLAT_BACK = -.0797  # WR03 の鞘口の背。台車が通れるよう、ここまで平らにする


def open_glb(path):
    data = open(path, "rb").read()
    size = struct.unpack("<I", data[12:16])[0]
    return json.loads(data[20:20 + size]), data[28 + size:]


def accessor(j, b, i):
    a = j["accessors"][i]
    v = j["bufferViews"][a["bufferView"]]
    count = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    kind = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
    assert v.get("byteStride", 0) in (0, count * np.dtype(kind).itemsize)
    return np.frombuffer(b, kind, a["count"] * count, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, count).copy()


def triangles(j, b, mesh):
    """[(材質名, 三角形の角, 角の法線, 角の色座標かNone)]"""
    out = []
    for p in j["meshes"][mesh]["primitives"]:
        at = {k: accessor(j, b, i) for k, i in p["attributes"].items()}
        order = accessor(j, b, p["indices"]).reshape(-1) if "indices" in p else np.arange(len(at["POSITION"]))
        uv = at["TEXCOORD_0"][order].reshape(-1, 3, 2) if "TEXCOORD_0" in at else None
        out.append([j["materials"][p["material"]]["name"], at["POSITION"][order].reshape(-1, 3, 3), at["NORMAL"][order].reshape(-1, 3, 3), uv])
    return out


def studio_parts(path):
    """{刀: {取り付け先: [(材質名, 三角形の角)]}}。取り付け先の座標のまま"""
    j, b = open_glb(path)
    out = {}
    for group in j["nodes"]:
        kind, _, slot = group.get("name", "").partition("_")
        if kind not in FILES or slot not in ("Rails", "Carriage", "ArmTip"):
            continue
        made = out.setdefault(kind, {}).setdefault(slot, [])
        for i in group.get("children", []):
            node = j["nodes"][i]
            assert not set(node) & {"rotation", "scale", "matrix"}, node["name"]
            for _, t, _, _ in triangles(j, b, node["mesh"]):
                made.append((node["name"].split("__")[1].split(".")[0], t + np.array(node.get("translation", [0, 0, 0]))))
    return out


def islands(t):
    """つながった面ごとの番号"""
    _, at = np.unique(np.round(t.reshape(-1, 3), 5), axis=0, return_inverse=True)
    at = at.reshape(-1, 3)
    label = np.arange(at.max() + 1)
    while True:
        low = label[at].min(1)
        new = label.copy()
        for c in range(3):
            np.minimum.at(new, at[:, c], low)
        if (new == label).all():
            return label[at[:, 0]]
        label = new


def normals(t):
    n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    size = np.linalg.norm(n, axis=1)
    keep = size > 1e-10
    return keep, np.repeat((n[keep] / size[keep, None])[:, None], 3, 1)


def without(prims, wrong):
    """wrong(島の三角形) が真の島を外す"""
    gone = 0
    for p in prims:
        label = islands(p[1])
        keep = np.ones(len(label), bool)
        for i in np.unique(label):
            if wrong(p[1][label == i].reshape(-1, 3)):
                keep[label == i] = False
        gone += (~keep).sum()
        p[1:] = [x[keep] if x is not None else None for x in p[1:]]
    return gone


def redo(p, points):
    keep, n = normals(points)
    p[1], p[2] = points[keep], n
    if p[3] is not None:
        p[3] = p[3][keep]


def add(prims, made, kind):
    for name, t in made:
        keep, n = normals(t)
        t = t[keep]
        uv = None
        if kind == "WR03":
            cell = np.array(CELLS[name])
            uv = np.broadcast_to(cell + np.array([(-.003, -.004), (.003, -.004), (.003, .004)]), (len(t), 3, 2)).copy()
            name = "WR03_Amber" if name == "amber" else "WR03_Palette"
        home = next((p for p in prims if p[0] == name), None)
        if home is None:
            prims.append([name, t, n, uv])
        else:
            home[1:] = [np.concatenate([a, b]) if a is not None else None for a, b in zip(home[1:], (t, n, uv))]


def join(kind, source, made):
    j, b = open_glb(source)
    names = {n["mesh"]: n["name"] for n in j["nodes"] if "mesh" in n}
    model = {names[i]: triangles(j, b, i) for i in names}
    saya, arm = model["Scabbard"], model["Bridge"]
    boxes = HUBS.get(kind, SLIM)
    off = without(saya, lambda p: any((p > np.array(lo)).all() and (p < np.array(hi)).all() for lo, hi in boxes))
    off_arm = without(arm, lambda p: p[:, 0].max() >= .39 if kind == "WR03" else p[:, 0].min() > .41)
    for p in saya:
        if kind == "WR03":  # 外側だけ。鞘口の内壁(-0.079)はそのまま
            q = p[1].copy()
            back = (q[..., 0] < -.27) & (q[..., 2] < FLAT_BACK)
            q[back, 2] = FLAT_BACK
            redo(p, q)
    for p in arm:
        if kind != "WR03":  # 腕の梁を、玉の首の中で終わらせる
            q = p[1].copy()
            long = q[..., 0] > .345
            q[long, 0] = .345 + (q[long, 0] - .345) * .05
            redo(p, q)
    add(saya, made["Rails"], kind)
    add(arm, made["ArmTip"], kind)
    model["Carriage"] = []
    add(model["Carriage"], made["Carriage"], kind)
    if kind == "WR03":  # 読み込み側は、どの部品にも材質2つを求める
        model = {k: sorted(v, key=lambda p: p[0], reverse=True) for k, v in model.items()}
    print(kind, "外した面: 鞘", off, "腕", off_arm, "| 三角形", {k: sum(len(p[1]) for p in v) for k, v in model.items()})
    return j, b, model


def save(path, j, b, model):
    out = {k: j[k] for k in ("asset", "materials", "textures", "samplers", "extensionsUsed") if k in j}
    out.update(meshes=[], nodes=[], accessors=[], bufferViews=[])
    blob = bytearray()

    def view(data, target=None):
        blob.extend(b"\0" * (-len(blob) % 4))
        out["bufferViews"].append(dict(buffer=0, byteOffset=len(blob), byteLength=len(data), **({"target": target} if target else {})))
        blob.extend(data)
        return len(out["bufferViews"]) - 1

    if j.get("images"):
        out["images"] = []
        for image in j["images"]:
            v = j["bufferViews"][image["bufferView"]]
            at = v.get("byteOffset", 0)
            out["images"].append(dict(image, bufferView=view(b[at:at + v["byteLength"]])))
    materials = {m["name"]: i for i, m in enumerate(j["materials"])}
    for name, prims in model.items():
        made = []
        for material, t, n, uv in prims:
            columns = [t.reshape(-1, 3), n.reshape(-1, 3)] + ([uv.reshape(-1, 2)] if uv is not None else [])
            table, order = np.unique(np.concatenate(columns, 1).astype("<f4"), axis=0, return_inverse=True)
            attributes = {}
            for key, a, z in (("POSITION", 0, 3), ("NORMAL", 3, 6), ("TEXCOORD_0", 6, 8))[:2 + (uv is not None)]:
                x = table[:, a:z]
                entry = dict(bufferView=view(x.tobytes(), 34962), componentType=5126, count=len(x), type="VEC%d" % (z - a))
                if key == "POSITION":
                    entry.update(min=x.min(0).tolist(), max=x.max(0).tolist())
                out["accessors"].append(entry)
                attributes[key] = len(out["accessors"]) - 1
            out["accessors"].append(dict(bufferView=view(order.reshape(-1).astype("<u4").tobytes(), 34963), componentType=5125, count=order.size, type="SCALAR"))
            made.append(dict(attributes=attributes, indices=len(out["accessors"]) - 1, material=materials[material]))
        out["meshes"].append(dict(name=name, primitives=made))
        out["nodes"].append(dict(name=name, mesh=len(out["meshes"]) - 1))
    out["scenes"] = [dict(nodes=list(range(len(out["nodes"]))))]
    out["scene"] = 0
    blob.extend(b"\0" * (-len(blob) % 4))
    out["buffers"] = [dict(byteLength=len(blob))]
    text = json.dumps(out, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)) + struct.pack("<II", len(text), 0x4E4F534A) + text
                + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))


def main():
    studio, source, target = sys.argv[1:4]
    made = studio_parts(studio)
    for kind, file in FILES.items():
        save(f"{target}/{file}", *join(kind, f"{source}/{file}", made[kind]))


if __name__ == "__main__":
    main()

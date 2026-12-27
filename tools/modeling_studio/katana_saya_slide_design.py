"""刀(WR03 / KTA / KTB)の鞘の基部の設計データを作る。鞘が腕の先の玉継手で傾き、レールの上を滑るための部品。
使い方: python3 tools/modeling_studio/katana_saya_slide_design.py > tools/modeling_studio/katana_saya_slide_r01.json
単位はモデルのm(ゲーム内と同じ)。座標はゲームの各グループの座標(x, y, z)で書き、Blender の (x, -z, y) へ直して出す。
Rails=鞘(Katana_l3)に固定 / Carriage=腕の先に付いてレールを走る台車(Katana_l3 の待機の位置) / ArmTip=腕(Katana_l2)の先。
台車は3本で共通の寸法。鞘の太さの違いは、レールを支える腕木で受ける。すべて四角面。
"""
import json

import numpy as np

HUB = (.4260906, .26, -.182)           # 玉継手の中心。鞘の座標
TIP = (.4328996, .013, -.018323)       # 同じ点。腕の座標
REVIEW = {"WR03": 0.0, "KTA": .62, "KTB": 1.24}  # 画像で並べて見せるための横ずれ

# 役目ごとの材質名。もとの刀のモデルにある材質だけを使い、塗装の区分をそのまま受け継ぐ
ROLES = {
    "WR03": dict(rail="silver", bracket="dark", stop="white", bed="dark", yoke="white", socket="white", ring="warm",
                 side="white", claw="dark", roller="silver", lamp="amber", neck="dark", cuff="white", ball="silver", collar="warm"),
    "KTA": dict(rail="pewl", bracket="dark", stop="gunl", bed="dark", yoke="gunl", socket="gund", ring="pewd",
                side="gunl", claw="dark", roller="pewl", lamp="vio", neck="dark", cuff="gunl", ball="pewl", collar="pewd"),
    "KTB": dict(rail="pewl", bracket="navyd", stop="white", bed="navyd", yoke="white", socket="whited", ring="pewd",
                side="white", claw="black", roller="pewl", lamp="cyan", neck="navyd", cuff="white", ball="pewl", collar="pewd"),
}
# 腕木の置き場所: (鞘の長さ方向 x, 鞘の側面までの半幅, 腕木が鞘へ入る高さ z)
BRACKETS = {
    "WR03": [(x, .046, -.056) for x in (-.47, -.25, -.03, .19, .41)],
    "KTA": [(-.585, .026, -.016), (-.36, .025, -.016), (-.135, .021, -.014), (.09, .021, -.014), (.315, .021, -.014), (.528, .021, -.014)],
    "KTB": [(-.585, .027, -.016), (-.36, .015, .006), (-.135, .015, .007), (.09, .018, -.004), (.315, .019, -.026), (.528, .021, -.052)],
}
COLORS = {  # 画像で見るためだけの色。ゲームでは、もとの材質を使う
    "WR03": dict(silver=[.27, .26, .27], dark=[.033, .040, .051], white=[.79, .75, .71], warm=[.49, .45, .44], amber=[1, .39, .01]),
}


def outward(points, faces, centers):
    """面の向きを、立体の外側へそろえる"""
    points = np.array(points, float)
    out = []
    for face, center in zip(faces, centers):
        p = points[face]
        normal = np.cross(p[1] - p[0], p[2] - p[0])
        out.append(face if normal @ (p.mean(0) - points[center].mean(0)) > 0 else face[::-1])
    return points, out


CAP = {4: [[0, 1, 2, 3]], 8: [[7, 0, 1, 2], [7, 2, 3, 6], [6, 3, 4, 5]]}


def loft(rings):
    """同じ点数(4か8)の輪を順につないだ立体"""
    n, m = len(rings[0]), len(rings)
    faces = [[k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i] for k in range(m - 1) for i in range(n)]
    centers = [list(range(k * n, (k + 2) * n)) for k in range(m - 1) for _ in range(n)]
    for k, near in ((0, 0), (m - 1, m - 2)):
        for q in CAP[n]:
            faces.append([k * n + i for i in q])
            centers.append(list(range(near * n, (near + 2) * n)))
    return outward([p for r in rings for p in r], faces, centers)


def slab(axis, low, high, poly):
    """poly(残り2軸の座標、4か8点)を axis の方向へ押し出す"""
    ring = lambda v: [(a, b)[:axis] + (v,) + (a, b)[axis:] for a, b in poly]
    return loft([ring(low), ring(high)])


def strip(low, high, sections):
    """sections: (x, z下, z上)の並びを、y=low〜high の厚みの帯にする"""
    rings = [[(x, low, a), (x, high, a), (x, high, b), (x, low, b)] for x, a, b in sections]
    return loft(rings)


def rect(a0, a1, b0, b1, cut=0.0):
    if not cut:
        return [(a0, b0), (a1, b0), (a1, b1), (a0, b1)]
    return [(a0 + cut, b0), (a1 - cut, b0), (a1, b0 + cut), (a1, b1 - cut), (a1 - cut, b1), (a0 + cut, b1), (a0, b1 - cut), (a0, b0 + cut)]


def circle(cx, cy, r):
    return [(cx + r * np.cos(a), cy + r * np.sin(a)) for a in np.arange(8) * np.pi / 4 + np.pi / 8]


def rails(kind):
    out = []
    y = HUB[1]
    for s in (-1, 1):
        span = lambda a, b: sorted((y + s * a, y + s * b))
        out.append(("Rail", "rail", slab(0, -.612, .553, rect(*span(.063, .082), -.069, -.047, .004))))
        for x, half, z in BRACKETS[kind]:
            if kind == "WR03":
                out.append(("Bracket", "bracket", slab(1, *span(half, .066), rect(x - .02, x + .02, -.066, -.046, .005))))
            else:  # 細い鞘から、レールの内側へ斜めに張り出す腕木。根元を広く取る
                foot, head = (y + s * half, z), (y + s * .066, -.057)
                out.append(("Bracket", "bracket", loft([
                    [(x - w, p[0], p[1] - h), (x + w, p[0], p[1] - h), (x + w, p[0], p[1] + h), (x - w, p[0], p[1] + h)]
                    for p, w, h in ((foot, .024, .012), (((foot[0] + head[0]) / 2, (foot[1] + head[1]) / 2), .014, .008), (head, .018, .009))])))
        out.append(("Stop", "stop", slab(1, *span(.046, .086), rect(.545, .566, -.076, -.040, .005))))
    return out


def carriage():
    x, y = HUB[:2]
    out = [("Bed", "bed", slab(1, y - .030, y + .030, rect(x - .084, x + .084, -.110, -.0895, .007)))]
    for s in (-1, 1):
        a, b = sorted((x + s * .058, x + s * .086))
        out.append(("Yoke", "yoke", slab(1, y - .094, y + .094, rect(a, b, -.106, -.0895, .005))))
    ring = lambda z, r: [(a, b, z) for a, b in circle(x, y, r)]
    out.append(("Socket", "socket", loft([ring(-.108, .048), ring(-.120, .052), ring(-.146, .066), ring(-.153, .063)])))
    out.append(("SocketRing", "ring", loft([ring(-.1225, .0585), ring(-.128, .0625), ring(-.1335, .0655)])))
    for s in (-1, 1):
        span = lambda a, b: sorted((y + s * a, y + s * b))
        out.append(("Side", "side", strip(*span(.085, .096), [(x + dx, -.098 + c, -z) for dx, c, z in (
            (-.086, .008, .040), (-.078, 0, .034), (-.054, 0, .034), (-.040, 0, .050), (.040, 0, .050), (.054, 0, .034), (.078, 0, .034), (.086, .008, .040))])))
        for e in (-1, 1):
            a, b = sorted((x + e * .056, x + e * .084))
            out.append(("Claw", "claw", slab(1, *span(.0745, .090), rect(a, b, -.0445, -.0345, .003))))
            out.append(("Roller", "roller", slab(1, *span(.092, .101), circle(x + e * .070, -.062, .0125))))
        out.append(("Lamp", "lamp", slab(1, *span(.094, .0985), rect(x - .026, x + .026, -.0685, -.0605))))
    return out


def arm_tip():
    x, y, z = TIP
    r = .058
    box = lambda at, cy, cz, a, b, c: [(at, cy + p, cz + q) for p, q in rect(-a, a, -b, b, c)]
    ball = [[(x + r * np.sin(t), y + r * np.cos(t) * c, z + r * np.cos(t) * q) for c, q in circle(0, 0, 1.)]
            for t in np.radians([-67, -45, -22, 0, 22, 45, 67])]
    return [("Neck", "neck", loft([box(.318, .006, .0, .050, .046, .012), box(.350, .008, -.004, .047, .041, .012), box(.392, .012, -.015, .030, .030, .008)])),
            ("NeckRing", "cuff", loft([box(.326, .006, -.001, .0545, .050, .013), box(.340, .007, -.003, .0545, .049, .013)])),
            ("Ball", "ball", loft(ball)),
            ("BallCollar", "collar", loft([box(.378, .012, -.0135, .037, .037, .012), box(.389, .012, -.0155, .036, .036, .012)]))]


def pieces(kind):
    """[(取り付け先, 部品名, 役目, 頂点, 面)]"""
    return [(group, name, role, p, f) for group, made in (("Rails", rails(kind)), ("Carriage", carriage()), ("ArmTip", arm_tip()))
            for name, role, (p, f) in made]


def design(colors):
    parts = [{"name": "root", "shape": "pivot"}]
    materials = {}
    count = {}
    for kind, shift in REVIEW.items():
        for group in ("Rails", "Carriage", "ArmTip"):
            # 腕の先は、画像では玉の形が見えるよう、台車の椀から離して置く
            at = [HUB[0] - TIP[0], HUB[1] - TIP[1], HUB[2] - TIP[2] - .16] if group == "ArmTip" else [0, 0, 0]
            parts.append({"name": f"{kind}_{group}", "shape": "pivot", "parent": "root",
                          "location": [round(at[0], 6), round(-at[2], 6), round(at[1] + shift, 6)]})
        for group, name, role, points, faces in pieces(kind):
            count[kind, name] = count.get((kind, name), 0) + 1
            material = f"{kind}_{ROLES[kind][role]}"
            rgb = colors[kind][ROLES[kind][role]]
            materials[material] = {"rgb": rgb, "metallic": .45, "roughness": .4}
            if role == "lamp":
                materials[material].update(emission=rgb, emission_strength=1.0)
            parts.append({"name": f"{kind}_{name}{count[kind, name]:02d}__{ROLES[kind][role]}", "shape": "mesh", "parent": f"{kind}_{group}",
                          "material": material, "vertices": [[round(p[0], 6), round(-p[2], 6), round(p[1], 6)] for p in points.tolist()], "faces": faces})
    solid = [p for p in parts if "material" in p]
    reason = {"Rails": "レールと、それを支える腕木・止め", "Carriage": "1つの台車を作る部品どうし", "ArmTip": "腕の先に固定した首・輪・玉"}
    touch = [{"parts": [a["name"], b["name"]], "reason": reason[a["parent"].split("_")[1]]} for i, a in enumerate(solid) for b in solid[i + 1:] if a["parent"] == b["parent"]]
    return {"format": "SERA_MODELING_STUDIO_V1", "name": "Katana saya slide R01", "review_resolution": 1024, "clay_review": True,
            "materials": materials, "parts": parts, "intentional_overlaps": touch}


def main():
    import os
    import struct
    colors = dict(COLORS)
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "models", "modular")
    for kind in ("KTA", "KTB"):
        data = open(os.path.join(here, kind + ".glb"), "rb").read()
        head = json.loads(data[20:20 + struct.unpack("<I", data[12:16])[0]])
        colors[kind] = {m["name"]: [round(c, 4) for c in m["pbrMetallicRoughness"].get("baseColorFactor", [1, 1, 1, 1])[:3]] for m in head["materials"]}
    print(json.dumps(design(colors), ensure_ascii=False, separators=(",", ":")))


if __name__ == "__main__":
    main()

"""ビットタランの脚を伸縮させる筒の設計データを作る。
使い方: python3 tools/modeling_studio/bittaran_telescope_design.py > tools/modeling_studio/bittaran_telescope_r01.json
単位はモデルのm（ゲーム内では2倍）。どの部品も、関節の原点から次の関節へ向かう軸をZとし、
縮んだ時の位置で頂点を書く。ノードの location は、伸びた姿を画像で見るためだけのもの。
Gland=固定の押さえ / StageA=半分だけ進む外筒 / StageB=先端と一緒に進む内筒。
"""
import json
import math

SIDES = 10


def spline(outer, groove, bore, low, high):
    """5本の溝を持つ中空の軸。端も側面も四角面だけで閉じる。"""
    ring = []
    for k in range(5):
        for deg, r in ((-9, outer), (-9, groove), (9, groove), (9, outer), (36, outer)):
            a = math.radians(72 * k + deg)
            ring.append((r, a))
    n = len(ring)
    inner = [(bore, a) for r, a in ring]
    # 溝の壁は同じ角度に2点あるので、内側は少しずらして面をつぶさない。
    inner = [(bore, a + (math.radians(-1.5) if i % 5 == 0 else math.radians(1.5) if i % 5 == 3 else 0.0))
             for i, (r, a) in enumerate(inner)]
    verts = [[round(r * math.cos(a), 6), round(r * math.sin(a), 6), z]
             for row, z in ((ring, low), (ring, high), (inner, low), (inner, high)) for r, a in row]
    faces = []
    for i in range(n):
        j = (i + 1) % n
        faces += [[i, j, j + n, i + n], [i + 2 * n, i + 3 * n, j + 3 * n, j + 2 * n],
                  [i + n, j + n, j + 3 * n, i + 3 * n], [i, i + 2 * n, j + 2 * n, j]]
    return {"shape": "mesh", "vertices": verts, "faces": faces}


def ring(*profile):
    return {"shape": "revolve", "sides": SIDES, "profile": [list(p) for p in profile]}


JOINTS = {
    # すね：膝の玉から出て、踵側の受け口へ
    "Shin": {
        "Gland": [("Graphite", ring((.190, .500), (.262, .500), (.276, .545), (.262, .600), (.190, .600))),
                  ("Amber", ring((.200, .598), (.232, .598), (.232, .612), (.200, .612)))],
        "StageA": [("Titanium", ring((.150, .100), (.185, .100), (.185, .585), (.150, .585))),
                   ("Graphite", ring((.150, .575), (.200, .575), (.214, .600), (.214, .640), (.196, .665), (.150, .665))),
                   ("Amber", ring((.155, .664), (.182, .664), (.182, .676), (.155, .676)))],
        "StageB": [("Silver", spline(.145, .122, .075, .120, .625)),
                   ("Pewter", ring((.100, .575), (.160, .575), (.235, .600), (.235, .640), (.100, .640)))]},
    # 足首側：踵の玉から出て、足首の受け口へ
    "Hock": {
        "Gland": [("Graphite", ring((.155, .530), (.212, .530), (.224, .565), (.212, .615), (.155, .615))),
                  ("Amber", ring((.162, .613), (.190, .613), (.190, .626), (.162, .626)))],
        "StageA": [("Titanium", ring((.118, .080), (.150, .080), (.150, .600), (.118, .600))),
                   ("Graphite", ring((.118, .590), (.162, .590), (.174, .612), (.174, .648), (.160, .670), (.118, .670))),
                   ("Amber", ring((.122, .669), (.148, .669), (.148, .680), (.122, .680)))],
        "StageB": [("Silver", spline(.114, .094, .055, .100, .645)),
                   ("Pewter", ring((.070, .600), (.125, .600), (.178, .622), (.178, .655), (.070, .655)))]},
}
SHOWN = 0.80  # 画像で見せる伸び。1つの関節の最大。


def main():
    parts = [{"name": "root", "shape": "pivot"}]
    for i, (joint, groups) in enumerate(JOINTS.items()):
        parts.append({"name": joint, "shape": "pivot", "parent": "root", "location": [-.4 + .8 * i, 0, 0]})
        for group, pieces in groups.items():
            go = {"Gland": 0.0, "StageA": SHOWN / 2, "StageB": SHOWN}[group]
            for material, shape in pieces:
                parts.append(dict(shape, name="%s_%s__%s" % (joint, group, material), parent=joint,
                                  material=material, location=[0, 0, round(go, 4)]))
    inside = [[a["name"], b["name"]] for k, a in enumerate(parts) for b in parts[k + 1:]
              if "material" in a and "material" in b and a["parent"] == b["parent"]]
    print(json.dumps({
        "format": "SERA_MODELING_STUDIO_V1", "name": "Bittaran leg telescopes R01",
        "review_resolution": 768, "clay_review": True,
        "materials": {
            "Graphite": {"rgb": [.055, .060, .070], "metallic": .42, "roughness": .39},
            "Titanium": {"rgb": [.30, .32, .35], "metallic": .69, "roughness": .33},
            "Silver": {"rgb": [.52, .54, .57], "metallic": .32, "roughness": .40},
            "Pewter": {"rgb": [.17, .18, .20], "metallic": .42, "roughness": .42},
            "Amber": {"rgb": [.95, .42, .05], "metallic": .13, "roughness": .28,
                      "emission": [.72, .17, .01], "emission_strength": 1.0}},
        "parts": parts,
        "intentional_overlaps": [{"parts": p, "reason": "入れ子の筒と、それに付く輪"} for p in inside],
    }, ensure_ascii=False, separators=(",", ":")))


if __name__ == "__main__":
    main()

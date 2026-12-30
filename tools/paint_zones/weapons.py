#!/usr/bin/env python3
"""武器の塗装7区分のデータを作る道具。使い方は README_ja.md。

  python3 tools/paint_zones/weapons.py 作業フォルダ

武器は材質が細かく分かれているので、材質名と区分の表が中心。
1枚の絵に全部の色が入る武器（カタナ、メカニカルソード、スラスター大剣、クロー）だけ、
bake.py と同じ「区分図」を作る。結果は assets/sera_paint_weapon_data.gd と、作業フォルダの maps/*.png。
"""
import collections
import json
import os

import numpy as np
from PIL import Image

from bake import A, AS, F, FS, K, X, J, READY, WORK, areas, load, lum, middle, near, picture, raster, warm

OUT = "assets/sera_paint_weapon_data.gd"

# 武器での7区分の意味
#   A 本体や盾の広い面 / AS 2番目の面・鍔 / F 暗い骨組み / FS 斧の刃・刃先・金具 / K 金や差し色 / X 灯り・宝石 / J 握り・つなぎ目
# どの武器でも同じ意味で使われている材質名（小文字）。新しい武器も、同じ名前ならそのまま塗れる。
COMMON = {
    A: "main plate tip white armor arm armormain face",
    AS: "shell armorsub armordark armd olive2 navy pale umber taupe",
    F: "frame black dark gun",
    FS: "edge steel steel2 steeld metal metal_dark rim spine pew pewl pewd alloy",
    K: "gold goldl goldd brass brz brzl brzd cop copd copper bronze cream red redd deep ember",
    X: "glow amber pulse edge_light emission wr03_amber lens sheen pearl cyan grn ora sun eye "
       "ame amel vio viol cyanl emr emrl rub rubl cry cryl sap sapl",
    J: "grip gripl lea lead leal blk",
}
AXE = dict(plate=AS)          # 斧は胴体が装甲、刃の付け根が副装甲
KNIGHT = dict(steel=A, steeld=A, pew=AS, pewl=AS, pewd=AS)  # 刃の平らな面が装甲、しろめ色の鍔が副装甲
# 双剣・拳・長柄（WR45〜WR59）。広い面が gun と grey、黒いゴムと滑り止めが握り
TWIN = dict(gun=A, grey=AS, lgrey=AS, dark=F, black=J, steel=FS, edge=FS, od=K, tan=K, rust=K, mark=K, glow=X)
LONG = dict(steel=A, steel2=A, steeld=A, gunl=AS, gun=AS, gund=F)  # 長剣。刃の平らな面が装甲、鉄色のつばが副装甲
# 同じ名前でも役割がちがう武器
SETS = {
    **{k + c: TWIN for k in ("TB", "NK", "PL") for c in "ABCDE"},
    **{"AX" + c: AXE for c in "ABCEHJ"},
    "PBA": dict(armor=A, armord=AS, gun=F, dark=F, steel=FS, ora=K, red=K, brass=K, heat=X, black=J),  # パイルバンカー（WR75）
    **{"PB" + c: dict(armor=A, armord=AS, gun=F, steel=FS, ora=K, heat=X, black=J) for c in "BCDEF"},  # 白いパイルバンカー（WR76〜WR80）
    "SWC": dict(steel=A),
    "RPA": KNIGHT,
    "RPB": dict(steel=A, steel2=A, steeld=A, vio=AS),
    "RPC": dict(steel=A, pur=AS, purl=AS, purd=AS, dark2=F, deep=J, gun=FS, gund=FS),
    "J11": dict(pur=A, purl=A, purd=A, dark=AS, dark2=AS, deep=F, gun=FS, gund=FS),
    "KNA": KNIGHT,
    "KNB": dict(gun=A, pew=AS, pewl=AS, pewd=AS),
    "KNC": dict(cry=A, cryl=A, pew=AS, pewl=AS, pewd=AS),
    "KND": dict(black=A, pew=AS, pewl=AS, pewd=F),
    "KNE": dict(KNIGHT, gun=J),
    "GSB": dict(dark=A, arm=AS),
    **{"J%02d" % i: dict(gun=FS) for i in range(1, 11)},
    **{"LS" + c: LONG for c in "ABCDEH"},
    "LSF": dict(LONG, orad=K),
    "LSG": dict(navy=A, navyl=A, navyd=A, white=AS, whited=AS, gunl=F, gund=F, lime=K),  # 紺の刃が装甲、白い外装が副装甲
    "KTA": dict(gunl=A, gun=A, gund=AS),
    "KTB": dict(white=A, whited=A, navy=AS, navyl=AS, navyd=AS, gunl=F, gund=F),
    # 片手槍と盾の組（WR71〜WR74、WL18〜WL21）
    "LNA": dict(gun=A, gunl=AS, gund=F, white=AS, whited=AS),
    "J12": dict(gun=A, gunl=AS, gund=F),
    "LNB": dict(white=A, whited=AS, gund=F),
    "J13": dict(white=A, whited=AS, gund=F, navyd=F),
    "LND": dict(gunl=A, gun=AS, gund=F),
    "J14": dict(gunl=A, gun=AS, gund=F),
    "LNE": dict(navy=A, navyl=A, steel=AS, steel2=AS, gunl=F, gund=F, navyd=J),
    "J15": dict(navy=A, navyl=A, navyd=AS, gund=F),
    "AMB": dict(amber=K, framesub=FS, core=F),  # 剣は下の区分図、盾は材質名で分ける
}

# ---------------------------------------------------------------- 1枚の絵の武器

STEEL = {"fffaf0": FS, "e4dfd8": FS, "aca7a6": FS, "7d7879": FS, "34333d": F, "23222b": F, "15141b": F,
         "56545f": J, "77747f": J, "9c5510": K, "e39a1e": K}
IVORY = {"e3dbd0": A, "9c9289": A, "fffaf2": A, "c9bfb3": A}


def shades(zone, text):
    return {c: zone for c in text.split()}


CLAWS = {
    "CLA": IVORY,
    "CLB": {**shades(A, "5a4a6c 3f3550 9d8ab4 2a2438"), **shades(AS, "a196ad d2c8d6")},
    "CLC": {**shades(A, "45424c 5b5760 2b2932"), **shades(AS, "948d8b d6cfc9 8d8890")},
    "CLD": {**shades(A, "b95a1b e2762a ffa95a"), **shades(AS, "595861 7a7882")},
    "CLE": {**IVORY, **shades(AS, "2b5568 1c3a49 5b91a6")},
    "CLF": {**IVORY, **shades(K, "c4671a ee8a26")},
    "CLG": {**shades(A, "a8323b 531319 e0636a 7b2029"), **shades(AS, "efe8e2"), **shades(K, "d9791c")},
    "CLH": {**shades(A, "77727a 524e58 3b3840 4f4b52"), **shades(AS, "87817f a9a3a6 cdc6c0"),
            **shades(K, "2f5f63 1e4044 6da0a2 d08a34")},
    "CLI": {**shades(A, "d8d9dc dcdde0 b2b5bb a2a5ab 82858d ffffff"), **shades(AS, "34425a 4c5d74 7b90a8")},
    "CLJ": {**shades(A, "e6cfb4 b99c80 8a7260 fff0d8"), **shades(AS, "5b5762 77737c bdb8bd"),
            **shades(FS, "56545f 77747f")},  # この武器では細い爪の面
}


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4))


def claw(family):
    return lambda c: near(c, [(rgb(k), z) for k, z in {**STEEL, **CLAWS[family]}.items()])


def hull(second, third):  # メカニカルソード
    def rule(c):
        z = near(c, [(rgb(k), v) for k, v in {"edf0f4": A, "b5bac2": second, "232529": F, "101116": F,
                                              "424448": third, "686b71": FS}.items()])
        return np.where(warm(c, .45, .5), K, z)
    return rule


def slab(c):  # スラスター大剣
    v = lum(c)
    return np.where(warm(c, .45, .5), K, np.where(v > .8, A, np.where(v > .5, AS, np.where(v > .2, FS, F))))


def katana(c):  # 決まった色の升目と、握りの編み目の絵が1枚に入っている
    table = [(rgb(k), v) for k, v in {"e6e1db": A, "333840": AS, "171920": F, "0c0f17": F, "525660": FS,
                                      "8e8c8e": FS, "b9b3b1": FS, "b1b3bf": FS, "e2e5f0": FS, "bf7325": K}.items()]
    away = np.min([np.abs(c * 255 - k).max(-1) for k, _ in table], 0)
    return np.where(away < 2, near(c, table), J)


# (セット, 部位): (塗り分ける材質, 区分図の名前, 決まり)
MAPS = {("AMB", "weapon_r"): ("SERA_Sword_1000T_Hull", "w_amb_sword", hull(A, AS)),
        ("GS", "weapon_r"): ("Ceramic", "w_gs", slab),
        ("K", "weapon_r"): ("WR03_Palette", "w_k", katana),
        **{(f, "weapon_r"): ("paint", "w_" + f.lower(), claw(f)) for f in CLAWS}}
# 握りにも刃と同じ色が使われている武器。長い向きの、どこからどこまでが握りか。
# スラスター大剣の握りは刃と同じ画素を使っているので分けられず、フレームのまま。
GRIPS = {("AMB", "weapon_r"): (.74, .95)}


def mark_grip(zone_map, meshes, span):
    """握りの面だけが使っている画素のうち、暗い所を「握り」にする。"""
    points = np.concatenate([m["P"].reshape(-1, 3) for m in meshes])
    axis = np.linalg.svd(points - points.mean(0), full_matrices=False)[2][0]
    axis = axis * np.sign(axis[np.abs(axis).argmax()])
    along = points @ axis
    h, w = zone_map.shape
    grip, other = np.zeros((h, w), bool), np.zeros((h, w), bool)
    for m in meshes:
        at = (m["P"].mean(1) @ axis - along.min()) / (along.max() - along.min())
        for t, y, x in raster(m["U"], w, h, 0):
            (grip if span[0] <= at[t] <= span[1] else other)[y, x] = True
    zone_map[grip & ~other & np.isin(zone_map, [AS, F, FS])] = J
    print("握り", int((zone_map == J).sum()), "画素 / ほかの面と共用", int((grip & other).sum()))


def zone_of(family, material):
    word = material.lower()
    own = SETS.get(family, {})
    if word in own:
        return own[word]
    return next((z for z, words in COMMON.items() if word in words.split()), 0)


def main():
    os.makedirs(f"{WORK}/maps", exist_ok=True)
    groups = collections.OrderedDict()
    for m in load():
        if m["slot"] not in READY.get(m["set"], {}).get("maps", {}):
            groups.setdefault((m["set"], m["slot"]), []).append(m)
    maps, bright, native, lost = {}, {}, {}, []
    for key, meshes in groups.items():
        samples = collections.defaultdict(list)
        mapped, name, rule = MAPS.get(key, (None, "", None))
        zone_map, tones = None, collections.defaultdict(list)
        for m in meshes:
            weight, tint = areas(m["P"]), np.array(m["tint"], np.float32)
            image = picture(m["tex"]) if m["tex"] else None
            if m["mat"] == mapped:
                if zone_map is None:
                    zone_map = rule(image).astype(np.uint8)
                    if key in GRIPS:
                        mark_grip(zone_map, [n for n in meshes if n["mat"] == mapped], GRIPS[key])
                    Image.fromarray(zone_map).save(f"{WORK}/maps/{name}.png")
                for t, y, x in raster(m["U"], image.shape[1], image.shape[0], 0):
                    pick = slice(None, None, len(y) // 8 + 1)
                    color, found = image[y[pick], x[pick]], zone_map[y[pick], x[pick]]
                    for c, z in zip(color, found):
                        samples[int(z)].append((c * tint, weight[t] / len(found)))
                        tones[int(z)].append((c.max(), weight[t] / len(found)))
                continue
            zone = zone_of(m["set"], m["mat"])
            if zone == 0:
                lost.append(f"{key} {m['mat']}")
                continue
            color = tint
            if image is not None:
                rows = [(image[y, x], weight[t]) for t, y, x in raster(m["U"], image.shape[1], image.shape[0], 0)]
                color = tint * np.array([middle(np.array([np.median(p[:, i]) for p, _ in rows]),
                                                np.array([w for _, w in rows])) for i in range(3)])
                if not m["glow"]:
                    bright[f"{key[0]}/{m['mat']}"] = round(float(middle(
                        np.array([np.median(p.max(-1)) for p, _ in rows]), np.array([w for _, w in rows]), .7)), 3)
            samples[zone].append((color, weight.sum()))
        if zone_map is not None:
            maps["/".join(reversed(key))] = [name] + [
                round(float(middle(*map(np.array, zip(*tones[z])), .7)), 3) if tones[z] else 1.0 for z in range(8)]
        native["/".join(reversed(key))] = {z: "%02x%02x%02x" % tuple(
            int(round(255 * min(1.0, middle(np.array([r[0][i] for r in rows]), np.array([r[1] for r in rows])))))
            for i in range(3)) for z, rows in sorted(samples.items())}
    for family, made in READY.items():  # 区分図を制作の時に作ってある武器
        for slot, row in made["maps"].items():
            if slot.startswith("weapon"):
                maps[f"{slot}/{family}"] = row
                native[f"{slot}/{family}"] = {int(z): c for z, c in made["native"][slot].items()}
    if lost:
        raise SystemExit("区分の決まりが無い材質: " + ", ".join(sorted(set(lost))))

    def table(rows):
        return "{%s}" % ", ".join(f"{json.dumps(k) if isinstance(k, str) else k}: {json.dumps(v)}" for k, v in rows)

    lines = ["extends RefCounted", "## 武器の塗装7区分の表。tools/paint_zones/weapons.py が作る。手で直さない。",
             "## 区分番号は scripts/sera_paint_zones.gd の ZONES の並び + 1。", "",
             "## 材質名（小文字）と区分。どの武器でも共通",
             "const COMMON := " + table((w, z) for z, words in COMMON.items() for w in words.split()),
             "## 同じ名前でも役割がちがう武器 {セット: {材質名: 区分}}", "const SETS := {"]
    lines += [f"    {json.dumps(f)}: {table(rows.items())}," for f, rows in SETS.items()]
    lines += ["}", "## 1枚の絵に区分が混ざる武器 {部位/セット: [assets/paint_zones/の名前, 区分0〜7の明るさの基準]}",
              "const MAPS := {"]
    lines += [f"    {json.dumps(k)}: {json.dumps(row)}," for k, row in maps.items()]
    lines += ["}", "## 絵の付いた材質の明るさの基準 {セット/材質名: 明るさ}", f"const BRIGHT := {json.dumps(bright)}",
              "## 元の色 {部位/セット: {区分: 色}}。無い区分は、その武器に塗る所が無い。", "const NATIVE := {"]
    lines += [f"    {json.dumps(k)}: {table(rows.items())}," for k, rows in native.items()]
    open(OUT, "w").write("\n".join(lines + ["}", ""]))
    for k, rows in native.items():
        print(k, "".join(str(z) if z in rows else "-" for z in range(1, 8)), end="  ")
    print()


if __name__ == "__main__":
    main()

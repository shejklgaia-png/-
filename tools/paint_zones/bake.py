#!/usr/bin/env python3
"""塗装7区分のデータを焼く道具。使い方は README_ja.md。

  python3 tools/paint_zones/bake.py 作業フォルダ [機体セット ...] [--preview]

1枚の絵に装甲・フレーム・差し色が混ざる機体は、絵の1画素ごとに区分番号を持つ「区分図」を作る。
材質が区分ごとに分かれている機体は、材質名と区分の表だけを作る。
結果は assets/sera_paint_zone_data.gd と、作業フォルダの maps/*.png（zones.gd の pack で .res にする）。
"""
import collections
import functools
import json
import os
import re
import sys
from multiprocessing import Pool

os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

# 区分番号は scripts/sera_paint_zones.gd の ZONES の並び + 1。0 は塗らない所。
A, AS, F, FS, K, X, J = 1, 2, 3, 4, 5, 6, 7
OUT = "assets/sera_paint_zone_data.gd"
WORK = sys.argv[1]


# ---------------------------------------------------------------- 色の見分け

def hsv(c):
    mx, mn = c.max(-1), c.min(-1)
    d = np.maximum(mx - mn, 1e-6)
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    return h, (mx - mn) / np.maximum(mx, 1e-6), mx


def warm(c, s0, v0):
    h, s, v = hsv(c)
    return (h > 12) & (h < 62) & (s > s0) & (v > v0)


def red(c, s0=.4, v0=.35):
    h, s, v = hsv(c)
    return ((h < 12) | (h > 335)) & (s > s0) & (v > v0)


def cool(c, s0, v0):
    h, s, v = hsv(c)
    return (h > 165) & (h < 250) & (s > s0) & (v > v0)


def lum(c):
    return c.max(-1)


def near(c, table):
    p = np.array([row[0] for row in table], np.float32) / 255
    z = np.array([row[1] for row in table], np.uint8)
    return z[((c[..., None, :] - p) ** 2).sum(-1).argmin(-1)]


# ---------------------------------------------------------------- 機体ごとの決まり
# (材質名, 画素の色 n×3, 部品の代表色 n×3, 部品の情報 e) -> 区分。
# 部品 = つながった面。e: area 面積, x 中心の左右（絶対値）, y 高さ, z 前後（前がマイナス）, joint 骨, tri 三角形の代表色

def WHT(m, c, t, e):
    if "Visor" in m:
        return X
    return near(c, [((238, 241, 246), A), ((205, 211, 220), AS), ((162, 170, 181), AS), ((118, 127, 139), FS),
                    ((86, 92, 103), FS), ((67, 70, 78), F), ((39, 41, 51), F), ((16, 20, 28), F),
                    ((239, 155, 40), K), ((255, 237, 160), K)])


def ARIA(m, c, t, e):
    v = lum(t)
    z = np.where(v > .79, A, np.where(v > .47, AS, np.where(v > .30, FS, F)))
    return np.where(cool(c, .5, .5), X, np.where(red(c), K, z))


def D02(m, c, t, e):
    if "Visor" in m:
        return X
    if m == "FracturedMount":  # 失った左腕の付け根。赤い線だけを差し色にする
        return np.where(red(t, .42, .3), K, J)
    v = lum(e["tri"])
    if m == "D02 Worn":
        return np.where(v > .33, A, F)
    if e["joint"] == "Waist" and e["x"] < .03:  # 腰の中央の垂れ。WHT と同じく副装甲
        return np.where(v > .6, AS, np.where(v > .335, FS, F))
    z = np.where(v > .6, A, np.where(v > .335, FS, F))
    return np.where(warm(e["tri"], .5, .6), K, z)


def VSP(m, c, t, e):
    v = lum(c)
    z = np.where(v > .88, A, np.where(v > .55, AS, np.where(v > .225, FS, F)))
    return np.where(warm(c, .5, .3), K, z)


def R07(m, c, t, e):
    if "Visor" in m:
        return X
    v = lum(t)
    if m == "Ceramic_and_Frame":
        v = lum(c)
        z = np.where(v > .85, A, np.where(v > .68, AS, np.where(v > .4, FS, F)))
    elif m == "heavy_armor":
        z = np.where(v > .845, A, np.where(v > .4, AS, F))
    else:
        z = np.where(v > .36, FS, F)
    return np.where(warm(c, .4, .4), K, z)


def S04(m, c, t, e):
    v = lum(c)
    cream = (c[..., 0] > c[..., 2] * 1.05) & (v > .45)
    base = np.where(lum(t) > .82, A, AS)
    if e["joint"] == "Chest" and e["z"] < -.1 and e["x"] > .15:  # 胸の左右の丸い筒
        base = AS
    z = np.where(cream, base, np.where(v > .30, FS, F))
    return np.where(cool(c, .55, .35), X, np.where(warm(c, .45, .45), K, z))


def S13(m, c, t, e):
    if "core" in m:
        return J
    if "armor" not in m:
        return np.where(lum(t) > .62, F, FS)
    # 元は白一色なので、面の切れ目で分ける。
    j, x, y, z = e["joint"], e["x"], e["y"], e["z"]
    zone = A
    if (j == "Chest" and z < -.25) or (j == "Waist" and z < -.1 and x < .05) or (
            j.startswith("LowerLeg") and z < -.1):  # 胸のV字・腰の前・すねの前
        zone = K
    elif ("KneeArmor" in j or "HipArmor" in j or "Hand" in j
          or (j.startswith("Forearm") and e["area"] < .1)
          or ("ShoulderArmor" in j and (y < 1.5 or x > .54))
          or ("BOOSTER" in j and y < 1.7) or (j == "Chest" and x > .2)
          or (j.startswith("LowerLeg") and z > .09)):
        zone = AS
    return np.where(red(c) | warm(c, .45, .45), X, zone)


def FIN(m, c, t, e):
    v = lum(t)
    if "armor" in m:
        return np.where(v > .2, A, F)
    return np.where(v > .40, FS, np.where(v > .30, AS if e["area"] > .02 else FS, F))


def TIN(m, c, t, e):
    h, s, v = hsv(t)
    if "armor" in m:
        return np.where((h > 45) & (h < 170) & (s < .35) & (v > .5), K, np.where(s > .42, AS, A))
    return np.where((s > .46) & (v > .6), X, np.where(v > .4, F, FS))


def PAK(m, c, t, e):
    if m != "pak_armor":
        return {"pak_core": J, "pak_frame": F, "pak_metal": FS, "pak_armorsub": K, "pak_cable": X}[m]
    j, x, y = e["joint"], e["x"], e["y"]
    lower = (j.startswith("Forearm") and y < 1.5) or (j.startswith("LowerLeg") and y < .45) or (
        j.startswith("UpperArm") and x > .3) or (j == "Head" and (y < 1.72 or x > .08)) or (
        j == "Waist") or j.startswith("Foot")
    return AS if lower else A


def ORG(m, c, t, e):
    z = {"org_core": J, "org_frame": F, "org_framesub": FS, "org_metal": FS, "org_armorsub": AS, "org_armor": A,
         "org_accent": K}[m]
    return np.where(warm(c, .5, .5), K, z)


def KRG(m, c, t, e):
    if m == "frame":
        return np.where(lum(t) > .52, FS, F)
    return {"armorMain": A, "armorDark": AS, "bronze": K, "connector": J}[m]


def AST(m, c, t, e):
    if m == "Gold":
        return K
    v = lum(t)
    z = {"ArmorSub": AS, "Armor": np.where(v > .76, A, AS), "Frame": np.where(v > .47, FS, F)}[m]
    return np.where(cool(c, .35, .4), X, np.where(warm(c, .24, .5), K, z))


def D(m, c, t, e):  # H02の16×16の絵
    return near(c, [((184, 190, 196), A), ((93, 95, 96), FS), ((53, 54, 55), F), ((43, 141, 173), X)])


# 碍子機・釜胴機・紅甲機・板バネ機・巻上機。錆の色むらに引きずられないよう、画素ではなく部品ごとに決める。
def GAI(m, c, t, e):  # 差し色は白い碍子
    h, s, v = hsv(t)
    j = e["joint"]
    if m == "gai_metal":
        return X if j == "Chest" else FS  # 胸の中の銅のコイル
    if m == "gai_frame":
        return np.where(v > .26, FS, F)
    base = A if j in ("Chest", "Head") or "Foot" in j or "ShoulderArmor" in j else AS
    return np.where((v > .6) & (s < .32), K, base)


def KAM(m, c, t, e):  # 差し色は焚き口の扉と、肩・前腕の黄色い輪
    h, s, v = hsv(t)
    j = e["joint"]
    if m == "kam_metal":
        return FS
    if m == "kam_frame":
        return np.where(v > .3, FS, F)
    if j == "Chest" and e["z"] < -.42 and e["y"] < 1.4:
        return K
    base = A if j in ("Chest", "Head") or "ShoulderArmor" in j or "Hand" in j else AS
    if j == "Head" and e["area"] < .06:
        return np.where(s > .57, X, AS)
    return np.where((v > .55) & (j != "Head"), K, base)


def BEN(m, c, t, e):  # 差し色は太い排気管
    v = lum(t)
    j = e["joint"]
    if m == "ben_metal":
        return K if j.startswith("BOOSTER") or (j == "Chest" and e["y"] < 1.3) else FS
    if m == "ben_frame":
        return np.where(v > .25, FS, F)
    red_plate = "ShoulderArmor" in j or "LowerLeg" in j or "Forearm" in j or "Thigh" in j or j == "Head"
    return A if red_plate and e["z"] < .11 else AS


def BAN(m, c, t, e):  # 差し色は真ちゅうの筒
    v = lum(t)
    j = e["joint"]
    if m == "ban_metal":
        return AS if "Shoulder" in j else FS  # 肩の板バネ
    if m == "ban_frame":
        return np.where(v > .25, FS, F)
    if re.search("Thigh|LowerLeg|Forearm|UpperArm", j):
        return np.where(v > .38, K, FS)
    return A if j in ("Chest", "Head") and e["y"] > 1.2 and e["z"] < .06 or "Foot" in j else AS


def MAK(m, c, t, e):  # 差し色は胸の縄とフック
    v = lum(t)
    j = e["joint"]
    if m == "mak_metal":
        return K
    if m == "mak_frame":
        return A if j == "Head" else np.where(v > .26, FS, F)
    return A if j in ("Chest", "Head") or "ShoulderArmor" in j or "Forearm" in j or "Hand" in j else AS


def HKG(m, c, t, e):  # 白牙機。差し色は胸の両脇の柱と腹の金具
    v = lum(t)
    j = e["joint"]
    if m == "hkg_metal":
        return K if j == "Chest" or "Abdomen" in j else FS
    if m == "hkg_frame":
        return K if j == "Chest" and e["x"] > .23 else np.where(v > .3, FS, F)
    return AS if "Forearm" in j or j == "Waist" or e["area"] < .004 else np.where(v > .55, A, AS)


# 環翼機・単眼機・棘冠機・尾刃機・長刃機・車輪機。土台は材質で決め、絵の中の金の輪は差し色、灯りはアクセントに分ける。
def SIX(m, c, t, e):
    base = dict(Armor=A, ArmorSub=AS, Frame=F, Metal=FS, Steel=FS, Core=J, Gold=K)[m]
    h, s, v = hsv(c)
    gold = (h > 24) & (h < 58) & (s > (.34 if base in (A, AS) else .42)) & (v > .34)
    lamp = ((h < 24) | (h > 340)) & (s > .62) & (v > .55)
    return np.where(lamp, X, np.where(gold, K, base))


RNG = SPK = TAL = BLD = WHL = SIX


def MNO(m, c, t, e):  # 単眼機に金の輪は無い。装甲の赤い線を差し色にする
    r = SIX(m, c, t, e)
    return np.where(r == X, K, r)


# 1つの材質が1つの区分になる機体と、区分図の絵とは別の絵を使う材質。
# 光る材質（目・噴射口・灯り）は、ここに無ければアクセントになる。
MATERIALS = {
    "IVR": dict(ivr_armor=A, ivr_metal=AS, ivr_frame=F, ivr_framesub=FS, ivr_accent=K, ivr_core=J),
    "SUI": dict(sui_teal=A, sui_teallight=A, sui_tealmid=A, sui_tealdeep=A, sui_pearl=AS, sui_navy=K, sui_navymid=K, sui_navydark=F, sui_dark=F, sui_void=F, sui_glass=F, sui_eyehalo=F, sui_gun=FS, sui_steel=FS, sui_bronze=FS, sui_lens=X, sui_glow=X, sui_glowdim=X, sui_eye=X),
    "MAR": dict(mar_armor=A, mar_armorsub=AS, mar_core=J, mar_eye=X, mar_frame=F, mar_framesub=FS, mar_glow=X, mar_glowdim=K, mar_steel=FS, mar_visor=F),
    "TWN": dict(twn_armor=A, twn_armorsub=AS, twn_blade=FS, twn_core=J, twn_edge=AS, twn_eye=X, twn_frame=F, twn_framesub=FS, twn_glow=X, twn_glowdim=K, twn_steel=FS, twn_visor=F),
    "DME": dict(Armor=A, ArmorSub=AS, Frame=F, FrameSub=FS, FrameLink=J, KeyColor=K, Glow=X, Visor=X),
    "SOH": dict(Armor=A, ArmorSub=AS, Frame=F, FrameSub=FS, KeyColor=K, Glow=X),
    # サクラ・タルト・フジ：黒い装甲（core）は副装甲。桃色の光がキーカラー、目の光がアクセント
    "RAI": dict(rai_armor=A, rai_core=AS, rai_face=F, rai_frame=F, rai_framesub=FS, rai_glow=K, rai_lens=X),
    "TAR": dict(tar_armor=A, tar_core=AS, tar_face=F, tar_frame=F, tar_framesub=FS, tar_accent=FS, tar_glow=K, tar_lens=X),
    "FUJ": dict(fuj_armor=A, fuj_armorsub=AS, fuj_core=F, fuj_face=F, fuj_frame=F, fuj_framesub=FS, fuj_accent=X, fuj_lens=K),
    "LPS": dict(lps_armor=A, lps_window=AS, lps_metal=J, lps_frame=F, lps_dome=F, lps_void=F, lps_framesub=FS, lps_crystal=K, lps_crystallight=K, lps_crystaldeep=K, lps_glow=X),
    "SHR": dict(shr_armor=A, shr_armorsub=AS, shr_frame=F, shr_framesub=FS, shr_metal=FS, shr_accent=K, shr_accentsub=X, shr_glow=X, shr_glowsub=X, shr_core=J),
    "S01": dict(white=A, ivory=A, ice=AS, gray=AS, frame=F, steel=FS, blue=K, navy=K, azure=K, copper=X, amber=X,
                glint=X, glass=X, black=J),
    # 透ける外装（Rose・Cyan）が装甲、中に見える骨格（Bone〜）が副フレーム。
    "NEON": dict(Rose=A, RoseLit=A, Cyan=AS, CyanLit=AS, Frame=F, Steel=FS, BoneRose=FS, BoneCyan=FS, Lemon=K,
                 Iron=FS, Amber=X, Visor=X, Ink=J),
    "C": dict(plate=A, secondary=AS, inner_shingle=AS, rear_lap=AS, core=F, oblique_dark=F, underlap=FS, steel=FS,
              R02_steel=FS, oblique_trim=K, emitter=X, joint=J, R02_frame=J),
    "MNO": dict(GlowLine=K),  # 体の光る線が、この機体の差し色
    "SPK": dict(GlowLine=K),  # 体の光る線が、この機体の差し色
    "WHT": dict(Amber_Core=K),  # 正面の橙の灯りが、この機体の差し色
    "D02": {"D02 exposed fracture layers": AS, "Amber_Core": K},
    "FIN": {"fin_glow_yellow": K},
}
# H05は材質名を持たず、部位の名前だけがある。先に当たった行を使う。
PARTS = {"E": [("AuxLightFrame|OpticBezel", K), ("MonoLens|AuxLight", X), ("Neck|Bearing|Axle", J),
               ("ArmorMount|Cooling", FS), ("ArmorChin|CheekBridge|TempleInfill", AS), ("Armor", A), ("", F)]}
# 8色の升目だけの絵。ゲーム側が升目ごとに塗る（左上から右へ、2段）。
CELLS = {}
# さびや塗装のはがれが面をおおう材質。白い地が少しでも残る三角形は、代表色をその白にする。
WORN = {("D02", "Ceramic_and_Frame")}
# 平塗りの絵は、これより細い線を区分に数えない（画素）。差し色の線は残す。
SPECK = {"S04": 5, "VSP": 7, "WHT": 0, "D": 0}


# 区分図を機体の制作の時に作り、assets/paint_zones/ に入れてある機体。計算し直さず、ready.json の値をそのまま表へ書く。
READY = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "ready.json")))


# ---------------------------------------------------------------- 形と絵

def load():
    data = json.load(open(f"{WORK}/geo.json"))
    raw = np.fromfile(f"{WORK}/geo.bin", np.float32)
    for m in data["mesh"]:
        at, n = m["at"] // 4, m["n"]
        m["P"] = raw[at:at + 3 * n].reshape(-1, 3, 3)
        m["U"] = raw[at + 3 * n:at + 5 * n].reshape(-1, 3, 2)
        m["mat"] = re.sub(r"_\d$", "", m["mat"]) if m["set"] == "C" else m["mat"]
    return data["mesh"]


@functools.lru_cache(maxsize=4)
def picture(key):
    return np.asarray(Image.open(f"{WORK}/{key}.png").convert("RGB")).astype(np.float32) / 255


def raster(uv, w, h, grow):
    """三角形ごとの画素 (番号, y, x)。grow だけ外側まで含める。"""
    for t in range(len(uv)):
        p = uv[t] * [w, h]
        lo, hi = np.floor(p.min(0) - 1).astype(int), np.ceil(p.max(0) + 1).astype(int)
        x0, y0, x1, y1 = max(lo[0], 0), max(lo[1], 0), min(hi[0], w), min(hi[1], h)
        if x1 <= x0 or y1 <= y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5)
        area = (p[1, 0] - p[0, 0]) * (p[2, 1] - p[0, 1]) - (p[1, 1] - p[0, 1]) * (p[2, 0] - p[0, 0])
        inside = np.full(gx.shape, abs(area) > 1e-9)
        for q, r in ((p[0], p[1]), (p[1], p[2]), (p[2], p[0])):
            e = r - q
            inside &= np.sign(area) * (e[0] * (gy - q[1]) - e[1] * (gx - q[0])) / (np.hypot(*e) + 1e-9) >= -grow
        yy, xx = np.nonzero(inside)
        if len(yy) == 0:
            i = np.clip(np.floor(p.mean(0)).astype(int), 0, [w - 1, h - 1])
            yy, xx = np.array([i[1] - y0]), np.array([i[0] - x0])
        yield t, yy + y0, xx + x0


def areas(p):
    return np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1) / 2 + 1e-12


def middle(values, weights, at=.5):
    order = np.argsort(values)
    total = np.cumsum(weights[order])
    return values[order][min(np.searchsorted(total, total[-1] * at), len(values) - 1)]


def split_parts(m, image):
    """つながった面ごとの (番号, 代表色, 情報) と、三角形の代表色。"""
    key = np.round(m["P"] / 2e-4).astype(np.int64)
    corner = np.unique(key.reshape(-1, 3), axis=0, return_inverse=True)[1].reshape(-1, 3)
    link = np.arange(corner.max() + 1)
    while True:
        before, low = link.copy(), link[corner].min(1)
        for k in range(3):
            np.minimum.at(link, corner[:, k], low)
        link = link[link]
        if (link == before).all():
            break
    owner = np.unique(link[corner[:, 0]], return_inverse=True)[1]
    weight, tone = areas(m["P"]), np.zeros((len(owner), 3), np.float32)
    h, w = image.shape[:2]
    for t, y, x in raster(m["U"], w, h, 0):
        tone[t] = np.median(image[y, x], 0)
        if (m["set"], m["mat"]) in WORN:
            clean = np.percentile(image[y, x], 95, axis=0)
            tone[t] = clean if clean.max() > .6 else tone[t]
    parts = []
    for k in range(owner.max() + 1):
        i = owner == k
        center = np.average(m["P"][i].mean(1), axis=0, weights=weight[i])
        parts.append((np.array([middle(tone[i][:, j], weight[i]) for j in range(3)], np.float32),
                      dict(area=weight[i].sum(), x=abs(center[0]), y=center[1], z=center[2], joint=m["joint"])))
    return owner, parts, tone


def is_joint(bone):
    """scripts/sera_paint_zones.gd の is_joint と同じ決まり。"""
    return bool(re.search(r"Elbow|Knee|Neck|Wrist|Ankle", bone)) and "Armor" not in bone


def single_zone(m):
    if m["mat"] in MATERIALS.get(m["set"], {}):
        return MATERIALS[m["set"]][m["mat"]]
    for pattern, zone in PARTS.get(m["set"], []):
        if re.search(pattern, m["region"]):
            return zone
    if m["glow"]:
        return X
    r, g, b = m["tint"]  # scripts/sera_paint_zones.gd の by_tint と同じ決まり
    if max(r, g, b) - min(r, g, b) > .35 * max(r, g, b) and max(r, g, b) > .25:
        return K
    return A if max(r, g, b) > .55 else (FS if max(r, g, b) > .2 else F)


# ---------------------------------------------------------------- 焼き込み

def bake(family, meshes, want_preview):
    images, zones, common, users = {}, {}, {}, collections.defaultdict(set)
    rule = globals().get(family)
    for m in meshes:
        m["lut"] = np.arange(8)
        if is_joint(m["joint"]):
            m["lut"][[F, FS]] = J
        m["mapped"] = bool(m["tex"]) and not m["glow"] and m["mat"] not in MATERIALS.get(family, {}) and (family, m["slot"]) not in CELLS
        if (family, m["slot"]) in CELLS or not m["mapped"]:
            continue
        key = m["tex"]
        users[key].add(m["slot"])
        if key not in images:
            images[key] = picture(key)
            zones[key] = np.zeros(images[key].shape[:2], np.uint8)
            common[key] = zones[key].copy()
        m["parts"] = split_parts(m, images[key])
    for grow in (1.6, 0.0):  # 先に外側まで塗り広げ、本来の面を後から上書きする
        for m in meshes:
            if not m["mapped"]:
                continue
            image, zone, main = images[m["tex"]], zones[m["tex"]], common[m["tex"]]
            owner, parts, tone = m["parts"]
            spots = collections.defaultdict(list)
            for t, y, x in raster(m["U"], image.shape[1], image.shape[0], grow):
                spots[owner[t]].append((t, y, x))
            for k, rows in spots.items():  # 部品ごとにまとめて決める
                y, x = np.concatenate([r[1] for r in rows]), np.concatenate([r[2] for r in rows])
                size = np.array([len(r[1]) for r in rows])
                part, info = parts[k]
                info["tri"] = np.repeat(tone[[r[0] for r in rows]], size, 0)
                color = image[y, x]
                found = np.broadcast_to(rule(m["mat"], color, np.broadcast_to(part, color.shape), info),
                                        (len(color),)).astype(np.uint8)
                zone[y, x] = found
                counts = np.stack([np.add.reduceat(found == z, np.r_[0, np.cumsum(size)[:-1]], dtype=int)
                                   for z in range(8)])
                main[y, x] = np.repeat(counts.argmax(0), size).astype(np.uint8)
    for key, zone in zones.items():
        size = SPECK.get(family, 3)
        if size == 0:
            continue
        kept = np.zeros_like(zone)
        for z in range(1, 8):
            layer = Image.fromarray(((zone == z) * 255).astype(np.uint8))
            solid = np.asarray(layer.filter(ImageFilter.MinFilter(size)).filter(ImageFilter.MaxFilter(size))) > 0
            kept[solid & (zone == z)] = z
        fill = np.where((zone == K) | (zone == X), zone, common[key])
        zones[key] = np.where(kept > 0, kept, fill)
    names = {}
    for key, slots in users.items():
        whole = len(slots) > 1 or len(users) == 1
        names[key] = ("" if whole else next(iter(slots)), family.lower() + ("" if whole else "_" + next(iter(slots))))
        Image.fromarray(zones[key]).save(f"{WORK}/maps/{names[key][1]}.png")
    # 代表色と、色を乗せる時の明るさの基準。
    samples, tones = collections.defaultdict(list), collections.defaultdict(list)
    for m in meshes:
        weight, tint = areas(m["P"]), np.array(m["tint"], np.float32)
        if (family, m["slot"]) in CELLS:
            image = picture(m["tex"])
            for t, y, x in raster(m["U"], image.shape[1], image.shape[0], 0):
                cell = CELLS[family, m["slot"]][int(y[0] * 2 / image.shape[0]) * 4 + int(x[0] * 4 / image.shape[1])]
                samples[m["slot"], cell].append((image[y[0], x[0]], weight[t]))
            continue
        if not m["mapped"]:
            zone, color = int(m["lut"][single_zone(m)]), tint
            if m["tex"]:
                color = color * np.median(picture(m["tex"]).reshape(-1, 3), 0)
            samples[m["slot"], zone].append((color, weight.sum()))
            continue
        image, zone = images[m["tex"]], zones[m["tex"]]
        for t, y, x in raster(m["U"], image.shape[1], image.shape[0], 0):
            pick = slice(None, None, len(y) // 8 + 1)
            color, found = image[y[pick], x[pick]], zone[y[pick], x[pick]]
            for c, z in zip(color, found):
                if z:
                    samples[m["slot"], int(m["lut"][z])].append((c * tint, weight[t] / len(found)))
                    tones[m["tex"], int(z)].append((c.max(), weight[t] / len(found)))
    native = collections.defaultdict(dict)
    for (slot, zone), rows in sorted(samples.items()):
        c, w = np.array([r[0] for r in rows]), np.array([r[1] for r in rows])
        native[slot][zone] = "%02x%02x%02x" % tuple(
            int(round(255 * min(1.0, middle(c[:, i], w)))) for i in range(3))
    maps = {names[key][0]: [names[key][1]] + [round(float(middle(
        *map(np.array, zip(*tones[key, z])), .7)), 3) if tones[key, z] else 1.0 for z in range(8)] for key in zones}
    for m in meshes:  # 1区分の材質でも、絵が付いていれば明るさの基準がいる
        if m["tex"] and not m["mapped"] and not m["glow"] and (family, m["slot"]) not in CELLS:
            image = picture(m["tex"])
            tone = [(np.median(image[y, x].max(-1)), w) for (_, y, x), w in zip(
                raster(m["U"], image.shape[1], image.shape[0], 0), areas(m["P"]))]
            m["bright"] = round(float(middle(*map(np.array, zip(*tone)), .7)), 3)
    bright = {f"{family}/{m['mat']}": m["bright"] for m in meshes if "bright" in m}
    if want_preview:
        for m in meshes:
            m["zmap"] = zones.get(m["tex"]) if m["mapped"] else None
        preview(family, meshes)
    return family, maps, dict(native), bright


# ---------------------------------------------------------------- 目で見る用の図

SHOW = np.array([[90, 90, 90], [235, 235, 235], [120, 190, 255], [60, 60, 140], [150, 90, 200], [255, 60, 60],
                 [255, 210, 0], [0, 200, 90]], np.float32) / 255


def draw(meshes, zoned, back, h=700, w=480):
    out, depth = np.full((h, w, 3), .16, np.float32), np.full((h, w), -1e9, np.float32)
    points = np.concatenate([m["P"].reshape(-1, 3) for m in meshes])
    lo, hi = points.min(0), points.max(0)
    c, s, f = (lo + hi) / 2, min(h * .95 / (hi[1] - lo[1]), w * .95 / (hi[0] - lo[0])), 1 if back else -1
    for m in meshes:
        p, image = m["P"], picture(m["tex"]) if m["tex"] else None
        x, y, z = (p[..., 0] - c[0]) * s * f + w / 2, h / 2 - (p[..., 1] - c[1]) * s, p[..., 2] * f
        n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
        shade = .62 + .38 * np.abs(n @ np.array([.35 * f, .6, .72 * f]))
        cells = CELLS.get((m["set"], m["slot"]))
        for t in range(len(p)):
            x0, x1 = int(max(x[t].min(), 0)), int(min(x[t].max() + 1, w - 1))
            y0, y1 = int(max(y[t].min(), 0)), int(min(y[t].max() + 1, h - 1))
            d = (x[t, 1] - x[t, 0]) * (y[t, 2] - y[t, 0]) - (y[t, 1] - y[t, 0]) * (x[t, 2] - x[t, 0])
            if x1 < x0 or y1 < y0 or abs(d) < 1e-6:
                continue
            gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + .5 - x[t, 0], np.arange(y0, y1 + 1) + .5 - y[t, 0])
            b = (gx * (y[t, 2] - y[t, 0]) - gy * (x[t, 2] - x[t, 0])) / d
            g = ((x[t, 1] - x[t, 0]) * gy - (y[t, 1] - y[t, 0]) * gx) / d
            deep = (1 - b - g) * z[t, 0] + b * z[t, 1] + g * z[t, 2]
            ok = (b >= -1e-3) & (g >= -1e-3) & (b + g <= 1.001) & (deep > depth[y0:y1 + 1, x0:x1 + 1])
            if not ok.any():
                continue
            uv = (1 - b - g)[ok][:, None] * m["U"][t, 0] + b[ok][:, None] * m["U"][t, 1] + g[ok][:, None] * m["U"][t, 2]
            grid = image if image is not None else np.ones((1, 1, 3), np.float32)
            ty = np.clip((uv[:, 1] * grid.shape[0]).astype(int), 0, grid.shape[0] - 1)
            tx = np.clip((uv[:, 0] * grid.shape[1]).astype(int), 0, grid.shape[1] - 1)
            if not zoned:
                color = grid[ty, tx] * np.array(m["tint"], np.float32)
            elif cells:
                color = SHOW[[cells[int(v * 2 / grid.shape[0]) * 4 + int(u * 4 / grid.shape[1])] for v, u in zip(ty, tx)]]
            elif m["zmap"] is not None:
                color = SHOW[m["lut"][m["zmap"][ty, tx]]]
            else:
                color = SHOW[m["lut"][single_zone(m)]][None]
            depth[y0:y1 + 1, x0:x1 + 1][ok] = deep[ok]
            out[y0:y1 + 1, x0:x1 + 1][ok] = color * shade[t]
    return out


def preview(family, meshes):
    sheet = np.concatenate([draw(meshes, zoned, back) for zoned in (False, True) for back in (False, True)], 1)
    image = Image.fromarray((np.clip(sheet, 0, 1) * 255).astype(np.uint8))
    ImageDraw.Draw(image).text((8, 8), family, fill=(255, 255, 0))
    image.save(f"{WORK}/preview_{family}.png")


# ---------------------------------------------------------------- 書き出し

def write(results):
    def table(rows):
        return "{%s}" % ", ".join(f"{json.dumps(k) if isinstance(k, str) else k}: {v}" for k, v in rows)

    lines = ["extends RefCounted",
             "## 塗装7区分の表。tools/paint_zones/bake.py が作る。手で直さない。",
             "## 区分番号は scripts/sera_paint_zones.gd の ZONES の並び + 1。", "",
             "## 1枚の絵に区分が混ざる機体の区分図 {セット: {部位(空は共通): [assets/paint_zones/の名前, 区分0〜7の明るさの基準]}}",
             "const MAPS := {"]
    lines += [f"    {json.dumps(f)}: {table((s, json.dumps(row)) for s, row in sorted(maps.items()))},"
              for f, maps, _, _ in results if maps]
    lines += ["}", "## 1つの材質が1つの区分になるもの {セット: {材質名: 区分}}", "const MATERIALS := {"]
    lines += [f"    {json.dumps(f)}: {table(sorted(rows.items()))}," for f, rows in sorted(MATERIALS.items())]
    lines += ["}", "## 上のうち絵の付いた材質の明るさの基準 {セット/材質名: 明るさ}",
              f"const BRIGHT := {json.dumps({k: v for row in results for k, v in row[3].items()})}"]
    lines += ["## 材質名の無い機体。部位の名前に先に当たった行を使う。", "const PARTS := {"]
    lines += [f"    {json.dumps(f)}: {json.dumps(rows)}," for f, rows in PARTS.items()]
    lines += ["}", "## 升目だけの絵の区分 {セット/部位: 左上から右へ2段}", "const CELLS := {"]
    lines += [f"    {json.dumps('/'.join(k))}: {v}," for k, v in CELLS.items()]
    lines += ["}", "## 元の色 {セット: {部位: {区分: 色}}}。無い区分は、その部位に塗る所が無い。", "const NATIVE := {"]
    for f, _, native, _ in results:
        lines.append(f"    {json.dumps(f)}: {{")
        lines += [f"        {json.dumps(s)}: {table((z, json.dumps(c)) for z, c in sorted(rows.items()))},"
                  for s, rows in sorted(native.items())]
        lines.append("    },")
    open(OUT, "w").write("\n".join(lines + ["}", ""]))


def job(args):
    return bake(*args)


if __name__ == "__main__":
    os.makedirs(f"{WORK}/maps", exist_ok=True)
    options = [a for a in sys.argv[2:] if a.startswith("--")]
    only = [a for a in sys.argv[2:] if not a.startswith("--")]
    by_family = collections.OrderedDict()
    for mesh in load():
        if mesh["set"] in READY:
            continue
        by_family.setdefault(mesh["set"], []).append(mesh)
    unknown = [f for f, ms in by_family.items() if any(m["tex"] and not m["glow"] and m["mat"] not in MATERIALS.get(f, {}) for m in ms)
               and f not in globals()]
    if unknown:
        sys.exit("区分の決まりが無い機体: " + ", ".join(unknown))
    todo = [(f, ms, "--preview" in options) for f, ms in by_family.items() if not only or f in only]
    with Pool(min(4, os.cpu_count() or 1)) as pool:
        done = pool.map(job, todo, chunksize=1)
    if only:
        print("一部だけの確認なので、表は書き換えていません。")
    else:
        write(done + [(f, r["maps"], {s: {int(z): c for z, c in rows.items()} for s, rows in r["native"].items()}, {})
                      for f, r in READY.items()])
    for family, maps, native, _ in done:
        missing = [n for i, n in enumerate("装甲 副装甲 フレーム 副フレーム キーカラー アクセント ジョイント".split(), 1)
                   if not any(i in rows for rows in native.values())]
        print(family, "区分図", [row[0] for row in maps.values()], "無い区分", missing)

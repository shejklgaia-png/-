"""タイトル画面の SERA のロゴを作る。文字は下の図形だけで描く（フォントと画像生成AIは使わない）。
使い方: python3 tools/title_logo/make_logo.py    （numpy・scipy・pillow が要る）
出力: assets/title/sera_logo.png    オープニングのロゴ（opening/cinema/viewer_title/）とは別の物。
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

OUT = Path(__file__).resolve().parents[2] / "assets/title/sera_logo.png"
SCALE = 1.5            # 描く時の細かさ。最後に WIDE まで縮める
WIDE = 1280
PAD, GAP, TALL = 70, 34, 700
DROP = 34              # 下へ見える厚み

# 文字ごとに [幅, 塗る形, 抜く形]。単位は高さ700の升目
LETTERS = [
    [560, [[(80, 0), (560, 0), (560, 110), (510, 160), (510, 160), (190, 160), (190, 265), (480, 265), (560, 345),
            (560, 620), (480, 700), (0, 700), (0, 590), (50, 540), (370, 540), (370, 435), (80, 435), (0, 355), (0, 80)]], []],
    [530, [[(60, 0), (530, 0), (530, 110), (480, 160), (195, 160), (195, 265), (470, 265), (470, 385), (420, 435),
            (195, 435), (195, 540), (480, 540), (530, 590), (530, 700), (60, 700), (0, 640), (0, 60)]], []],
    [580, [[(0, 0), (490, 0), (570, 80), (570, 350), (500, 420), (580, 700), (375, 700), (300, 440), (195, 440),
            (195, 700), (0, 700)]], [[(195, 160), (375, 160), (375, 290), (195, 290)]]],
    [660, [[(205, 0), (455, 0), (660, 700), (455, 700), (418, 570), (242, 570), (205, 700), (0, 700)]],
     [[(330, 190), (375, 425), (285, 425)]]],
]
LAMP = [(330, 214), (368, 417), (292, 417)]


def main():
    wide = sum(row[0] for row in LETTERS) + GAP * 3 + PAD * 2
    size = (int(wide * SCALE), int((TALL + PAD * 2 + DROP) * SCALE))
    sheet, lamp = Image.new("L", size), Image.new("L", size)
    draw, x = ImageDraw.Draw(sheet), PAD

    def place(shape, left):
        return [((px + left) * SCALE, (py + PAD) * SCALE) for px, py in shape]

    for width, solid, holes in LETTERS:
        for shape in solid:
            draw.polygon(place(shape, x), fill=255)
        for shape in holes:
            draw.polygon(place(shape, x), fill=0)
        last, x = x, x + width + GAP
    ImageDraw.Draw(lamp).polygon(place(LAMP, last), fill=255)
    face = np.array(sheet) > 127
    glow = np.array(lamp) > 127
    high, across = face.shape
    yy, xx = np.mgrid[0:high, 0:across] / SCALE
    rng = np.random.default_rng(741)

    def noise(sy, sx):
        n = nd.gaussian_filter(rng.standard_normal(face.shape), (sy, sx))
        return n / n.std()

    # 面取り：縁からの距離を高さと見て、左上からの光で陰を付ける
    deep = nd.distance_transform_edt(face) / SCALE
    edge = 26.0
    rise = nd.gaussian_filter(np.minimum(deep, edge), 1.2)
    gy, gx = np.gradient(rise, 1 / SCALE)
    slope = deep < edge
    light = gx * 0.35 + gy * 0.94      # 上を向いた斜面が明るい
    v = (yy - PAD) / TALL
    plate = 0.90 - 0.24 * v + 0.012 * noise(1.0, 40) + 0.016 * noise(30, 30)
    plate = np.where((v > 0.5), plate - 0.055, plate)      # 中央から下は、床の暗さを映す
    tone = np.where(slope, 0.60 + 0.40 * light, plate)
    tone = np.where(np.abs(deep - edge) < 1.6, tone * 0.80, tone)
    # 使い込んだ縁の欠けと、下へ流れた錆
    chip = (deep < 8 + 6 * noise(12, 16)) & (noise(9, 12) > 1.45) & face
    rust = np.clip(noise(60, 16) * 0.6 + noise(10, 6) * 0.2 - 1.0 + 0.45 * v, 0, 1) * 0.5
    base = tone[..., None] * np.array([0.985, 1.0, 1.02])
    base = base * (1 - rust[..., None]) + np.array([0.52, 0.27, 0.12]) * tone[..., None] * rust[..., None]
    base[chip] = np.array([0.20, 0.16, 0.14]) + 0.05 * light[chip][..., None]

    # 厚みと、太い暗い縁
    body = face | glow
    step = int(DROP * SCALE)
    thick = body.copy()
    for i in range(1, step + 1):
        thick[i:] |= body[:-i]
    away = nd.distance_transform_edt(~thick) / SCALE
    rim = np.clip(15.5 - away, 0, 1)
    side = nd.gaussian_filter(thick.astype(float), 1) * 0.0 + np.where(thick, 0.24, 0.0)
    color = np.zeros(face.shape + (3,)) + np.array([0.030, 0.042, 0.055])
    color = np.where(thick[..., None], side[..., None] * np.array([0.86, 1.0, 1.16]), color)
    color = np.where(face[..., None], base, color)

    # A の中の灯り
    inside = nd.distance_transform_edt(glow) / SCALE
    hot = np.clip(inside / 16, 0, 1)[..., None]
    color = np.where(glow[..., None], np.array([1.0, 0.46, 0.06]) * (1 - hot) + np.array([1.0, 0.86, 0.50]) * hot, color)
    halo = nd.gaussian_filter(glow.astype(float), 24 * SCALE)
    color += (halo / halo.max() * 0.38 * ~glow)[..., None] * np.array([1.0, 0.45, 0.08]) * thick[..., None]

    shadow = nd.gaussian_filter((away < 15).astype(float), 13 * SCALE) * 0.55
    alpha = np.maximum(rim, shadow)
    color = np.where((rim > 0)[..., None], color, np.array([0.0, 0.01, 0.02]))
    art = np.dstack([np.clip(color, 0, 1), alpha])
    art[..., :3] *= art[..., 3:]        # 縮める間だけ、透明度を掛けておく
    small = [np.array(Image.fromarray(art[..., i].astype(np.float32)).resize(
        (WIDE, round(WIDE * high / across)), Image.Resampling.LANCZOS)) for i in range(4)]
    a = np.clip(small[3], 0, 1)
    rgb = np.stack(small[:3], -1) / np.maximum(a, 1e-3)[..., None]
    done = np.dstack([np.clip(rgb, 0, 1), a])
    OUT.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray((done * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT, optimize=True)
    print(OUT, small[0].shape[::-1], OUT.stat().st_size)


if __name__ == "__main__":
    main()

"""タイトル画面の SERA のロゴを作る。文字は下の図形だけで描く（フォントと画像生成AIは使わない）。
使い方: python3 tools/title_logo/make_logo.py    （numpy・scipy・pillow が要る）
出力: assets/title/sera_logo.png    オープニングのロゴ（opening/cinema/viewer_title/）とは別の物。
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

OUT = Path(__file__).resolve().parents[2] / "assets/title/sera_logo.png"
SCALE = 2.0            # 描く時の細かさ。最後に WIDE まで縮める
WIDE = 1280
PAD, GAP, TALL = 56, 92, 520

# 文字ごとに [幅, 塗る形, 抜く形]。縦の線は140、横の線は116、角の落としは56でそろえる
LETTERS = [
    [520, [(56, 0), (520, 0), (520, 116), (140, 116), (140, 202), (464, 202), (520, 258), (520, 464), (464, 520),
           (0, 520), (0, 404), (380, 404), (380, 318), (56, 318), (0, 262), (0, 56)], []],
    [480, [(56, 0), (480, 0), (480, 116), (140, 116), (140, 202), (436, 202), (436, 318), (140, 318), (140, 404),
           (480, 404), (480, 520), (56, 520), (0, 464), (0, 56)], []],
    [530, [(0, 0), (464, 0), (520, 56), (520, 262), (464, 318), (404, 318), (530, 520), (366, 520), (240, 318),
           (140, 318), (140, 520), (0, 520)], [(140, 116), (380, 116), (380, 202), (140, 202)]],
    [600, [(212, 0), (388, 0), (600, 520), (448, 520), (300, 150), (152, 520), (0, 520)], []],
]
LAMP = [(228, 398), (372, 398), (383, 426), (217, 426)]     # A の横棒は、細い灯り


def main():
    wide = sum(row[0] for row in LETTERS) + GAP * 3 + PAD * 2
    size = (int(wide * SCALE), int((TALL + PAD * 2) * SCALE))
    sheet, lamp = Image.new("L", size), Image.new("L", size)
    draw, x = ImageDraw.Draw(sheet), PAD

    def place(shape, left):
        return [((px + left) * SCALE, (py + PAD) * SCALE) for px, py in shape]

    for width, solid, hole in LETTERS:
        draw.polygon(place(solid, x), fill=255)
        if hole:
            draw.polygon(place(hole, x), fill=0)
        last, x = x, x + width + GAP
    ImageDraw.Draw(lamp).polygon(place(LAMP, last), fill=255)
    face, glow = np.array(sheet) > 127, np.array(lamp) > 127
    high, across = face.shape
    v = (np.mgrid[0:high, 0:across][0] / SCALE - PAD) / TALL

    # なめらかな白い面。上から下へ少しだけ沈め、縁に細い光と陰を1本ずつ
    deep = nd.distance_transform_edt(face) / SCALE
    gy, gx = np.gradient(nd.gaussian_filter(np.minimum(deep, 9.0), 1.0), 1 / SCALE)
    light = gx * 0.35 + gy * 0.94
    tone = 0.97 - 0.20 * np.clip(v, 0, 1) ** 1.3
    tone = tone + np.where(deep < 9.0, 0.15 * light - 0.05, 0.0)
    color = tone[..., None] * np.array([0.975, 1.0, 1.02])
    color = np.where(glow[..., None], np.array([1.0, 0.69, 0.27]), color)

    solid = face | glow
    halo = nd.gaussian_filter(glow.astype(float), 15 * SCALE)
    halo = halo / halo.max() * 0.34 * ~solid
    shadow = nd.gaussian_filter(solid.astype(float), 12 * SCALE) * 0.50 * ~solid
    alpha = np.where(solid, 1.0, np.maximum(halo, shadow))
    around = np.array([1.0, 0.55, 0.16]) * (halo / np.maximum(halo + shadow, 1e-4))[..., None]
    color = np.where(solid[..., None], color, around)

    art = np.dstack([np.clip(color, 0, 1), alpha])
    art[..., :3] *= art[..., 3:]        # 縮める間だけ、透明度を掛けておく
    small = [np.array(Image.fromarray(art[..., i].astype(np.float32)).resize(
        (WIDE, round(WIDE * high / across)), Image.Resampling.LANCZOS)) for i in range(4)]
    a = np.clip(small[3], 0, 1)
    rgb = np.stack(small[:3], -1) / np.maximum(a, 1e-3)[..., None]
    done = np.dstack([np.clip(rgb, 0, 1), a])
    OUT.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray((done * 255 + 0.5).astype(np.uint8)).save(OUT, optimize=True)
    print(OUT, small[0].shape[::-1], OUT.stat().st_size)


if __name__ == "__main__":
    main()

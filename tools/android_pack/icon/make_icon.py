#!/usr/bin/env python3
"""アプリのアイコンを作る。head.png は、セラホワイトの頭部(H06)をゲームの中で撮った物(戦闘の光、画角14度、透明)。画像生成AIは使っていない。
  python3 tools/android_pack/icon/make_icon.py   main・foreground・background・monochrome を作り直す(要 pillow numpy)
大きさは432で、見えるのは真ん中の288、丸く切られても欠けないのは直径264。"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
HERE = Path(__file__).parent
INK, TOP, BOTTOM, WIDTH = (16, 28, 38), (250, 168, 46), (226, 120, 24), 224   # 枠線、背景の上と下、頭の幅


def outlined(im, px):
    """ゲームと同じ色の枠線を、外側だけに付ける。"""
    im = im.crop(im.getbbox()); m = px + 2; c = Image.new("RGBA", (im.width + 2*m, im.height + 2*m)); c.alpha_composite(im, (m, m))
    a = np.asarray(c.getchannel("A")) > 127; grow = np.zeros_like(a)
    for y in range(-px, px + 1):
        for x in range(-px, px + 1):
            if x*x + y*y <= px*px: grow |= np.roll(np.roll(a, y, 0), x, 1)
    o = Image.fromarray(np.dstack([np.full(a.shape, v, "uint8") for v in INK] + [(grow * 255).astype("uint8")]), "RGBA"); o.alpha_composite(c); return o


def center(im):
    out = Image.new("RGBA", (432, 432)); h = round(im.height * WIDTH / im.width)
    out.alpha_composite(im.resize((WIDTH, h), Image.LANCZOS), ((432 - WIDTH) // 2, (432 - h) // 2)); return out


head = outlined(Image.open(HERE / "head.png").convert("RGBA"), 10)
t = np.linspace(0, 1, 432)[:, None, None]
back = Image.fromarray(np.broadcast_to(np.array(TOP) * (1 - t) + np.array(BOTTOM) * t, (432, 432, 3)).round().astype("uint8").copy(), "RGB").convert("RGBA")
front = center(head)
# 1色のアイコン(端末のテーマに合わせる設定)は、白い装甲だけを残す
p = np.asarray(head).astype(float); mono = np.zeros_like(p); mono[..., :3] = 255; mono[..., 3] = np.clip((p[..., :3].mean(2) - 95) / 60, 0, 1) * p[..., 3]
whole = back.copy(); whole.alpha_composite(front); edge = Image.new("L", (1152, 1152)); ImageDraw.Draw(edge).rounded_rectangle((0, 0, 1151, 1151), radius=270, fill=255)
main = whole.crop((72, 72, 360, 360)); main.putalpha(edge.resize((288, 288), Image.LANCZOS))
for name, im in (("foreground", front), ("background", back.convert("RGB")), ("monochrome", center(Image.fromarray(mono.astype("uint8"), "RGBA"))), ("main", main.resize((192, 192), Image.LANCZOS))):
    im.save(HERE / f"{name}.png", optimize=True)

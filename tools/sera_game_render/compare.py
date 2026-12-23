"""ゲームの描画と移植側の描画を画素ごとに比べる。python3 compare.py ゲーム.png 移植.png [...2枚ずつ]"""
import sys
import numpy as np
from PIL import Image
BG, INK = np.array([0x70, 0x89, 0x9a]), np.array([20, 31, 46])      # 背景と、枠線 #17212f の画面での実際の色
for a, b in zip(sys.argv[1::2], sys.argv[2::2]):
    x, y = (np.asarray(Image.open(p).convert('RGB')).astype(int) for p in (a, b))
    if x.shape != y.shape: sys.exit(f'大きさが違います: {a} {b}')
    d = abs(x - y).max(2); m = (abs(x - BG).max(2) > 2) | (abs(y - BG).max(2) > 2); i, j = (abs(p - INK).max(2) < 3 for p in (x, y))
    if not m.any(): sys.exit(f'機体が写っていません: {a} {b}')
    print(f'{a}: 差2以下 {100 * (d[m] <= 2).mean():.2f}%  差が8超 {100 * (d[m] > 8).mean():.2f}%  枠線の一致 {100 * (i & j).sum() / max(1, (i | j).sum()):.2f}%')

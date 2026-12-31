#!/usr/bin/env python3
"""ダウンバーストの効果音を計算で作る(録音や素材は使わない)。python3 tools/downburst/make_sound.py → downburst_gate/sound/*.ogg"""
import subprocess, os, numpy as np
R = 44100; rng = np.random.default_rng(11); OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../downburst_gate/sound")
def t(s): return np.arange(int(R * s)) / R
def noise(s): return rng.standard_normal(int(R * s))
def band(x, lo, hi):
    f = np.fft.rfft(x); w = np.fft.rfftfreq(len(x), 1 / R)
    return np.fft.irfft(f / (1 + (w / hi) ** 4) * (1 - 1 / (1 + (w / max(lo, 1)) ** 4)), len(x))
def env(x, a, d): n = np.arange(len(x)) / R; return x * np.minimum(1, n / a) * np.exp(-n / d)
def tone(s, f0, f1, k): n = t(s); return np.sin(2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-n * k)) / R)
def norm(x): return x / np.max(np.abs(x))
def ring(s, fs, d): n = t(s); return sum(np.sin(2 * np.pi * f * n + i) * np.exp(-n / (d / (1 + i * .5))) for i, f in enumerate(fs))
def glide(s, lo, hi):          # 周波数の変わる羽根の鳴り(倍音つき)。lo → hi
    n = t(s); f = lo * (hi / lo) ** (n / s); p = 2 * np.pi * np.cumsum(f) / R
    return np.sin(p) + .5 * np.sin(2 * p) + .28 * np.sin(3 * p)
def sweep(s, lo0, lo1, wide):  # 通る高さが動く風。短い区切りをつないで作る
    x = noise(s); y = np.zeros(len(x)); m = 2048; w = np.hanning(m)
    for i in range(0, len(x) - m, m // 2):
        c = lo0 * (lo1 / lo0) ** (i / len(x)); y[i:i + m] += band(x[i:i + m] * w, c, c * wide)
    return y
def bell(s, p=1.): return np.sin(np.linspace(0, np.pi, int(R * s))) ** p
def mix(s, *xs):
    y = np.zeros(int(R * s))
    for x, g, at in xs: i = int(at * R); m = min(len(x), len(y) - i); y[i:i + m] += norm(x)[:m] * g
    return np.tanh(y * 1.5)
def loop(x, s):                # 終わりを頭へ重ねて、切れ目なく回す
    n = int(R * s); f = np.linspace(0, 1, len(x) - n); y = x[:n].copy(); y[:len(f)] = y[:len(f)] * np.sqrt(f) + x[n:] * np.sqrt(1 - f); return y
S = {}
S["cannon"] = mix(2.0, (env(tone(1.2, 150, 30, 14), .001, .36), 1.0, 0), (env(band(noise(.5), 300, 7000), .0005, .035), .8, 0), (env(band(noise(2.0), 40, 380), .004, .45), .85, .01), (ring(1.2, [187, 293, 461], .3), .16, .05))
S["gun"] = mix(.14, (env(band(noise(.14), 600, 7000), .0005, .018), 1.0, 0), (env(tone(.1, 290, 80, 60), .0005, .026), .7, 0))
S["blast"] = mix(1.3, (env(tone(.9, 110, 30, 12), .001, .28), 1.0, 0), (env(band(noise(1.3), 60, 1500), .002, .22), .9, 0), (env(band(noise(1.0), 900, 5000), .01, .12), .3, .05))
S["stomp"] = mix(1.1, (env(tone(.8, 84, 28, 13), .001, .26), 1.0, 0), (env(band(noise(1.0), 50, 700), .002, .18), .7, 0), (env(band(noise(.7), 700, 6000), .004, .11), .45, .01), (ring(.7, [131, 214, 377], .16), .18, .01))
# 吹き下ろし: 空気の塊が床を打つ低い一発と、外へ抜けていく風
S["burst"] = mix(2.4, (env(tone(1.4, 96, 26, 9), .001, .42), 1.0, 0), (env(band(noise(2.4), 40, 600), .003, .4), .9, 0), (env(sweep(2.2, 1800, 220, 3.0), .01, .55), .75, .02))
S["gust"] = mix(1.6, (bell(1.5, .7) * sweep(1.5, 300, 900, 2.6), 1.0, 0), (bell(1.5, .7) * sweep(1.5, 1400, 700, 2.0), .35, 0), (env(tone(.7, 70, 38, 6), .03, .3), .4, 0))
S["latch"] = mix(.4, (env(band(noise(.1), 1200, 8000), .0005, .012), .8, 0), (ring(.4, [640, 1070, 1690], .07), .5, 0), (env(band(noise(.1), 900, 6000), .0005, .015), .7, .09))
S["load"] = mix(1.1, (env(band(noise(.1), 900, 7000), .0005, .016), .8, 0), (ring(.5, [380, 610, 960], .10), .5, 0), (env(band(noise(.45), 250, 1600), .08, .3), .28, .15), (env(band(noise(.1), 700, 6000), .0005, .02), .9, .62), (ring(.45, [300, 500, 810], .12), .6, .62), (env(tone(.3, 110, 46, 20), .001, .08), .7, .62))
S["servo"] = mix(1.0, (bell(1.0, .5) * (np.sign(tone(1.0, 70, 118, 2)) * .4 + band(noise(1.0), 500, 2000) * .5), 1.0, 0), (env(band(noise(.1), 900, 6000), .0005, .015), .5, .92))
# 巨大送風機: 回り始め、急に止まる鳴き、羽根が空を切る脈
S["spool"] = mix(1.7, (np.linspace(.1, 1, int(R * 1.7)) ** 1.5 * glide(1.7, 55, 230), .8, 0), (np.linspace(0, 1, int(R * 1.7)) ** 2 * sweep(1.7, 260, 1100, 2.4), .7, 0))
S["brake"] = mix(.8, (env(glide(.8, 900, 260), .004, .22), .55, 0), (env(sweep(.8, 2600, 700, 2.0), .004, .2), .7, 0), (env(tone(.4, 120, 44, 12), .001, .12), .7, .22))
S["ignite"] = mix(1.5, (env(tone(.8, 130, 42, 12), .002, .2), .9, 0), (env(sweep(1.5, 500, 260, 5.0), .015, .5), 1.0, 0), (env(band(noise(1.2), 1500, 8000), .01, .25), .3, 0))
S["whirl"] = mix(2.4, (bell(2.4, .6) * sweep(2.4, 260, 700, 2.2) * (1 + .5 * np.sin(2 * np.pi * 3.1 * t(2.4))), 1.0, 0))
S["alarm"] = mix(.55, *[(bell(.13, .4) * np.sign(tone(.13, 740, 740, 1)) * .5, .5, .17 * i) for i in range(3)])
S["crash"] = mix(2.4, (env(tone(1.4, 78, 22, 7), .002, .55), 1.0, 0), (env(band(noise(2.4), 40, 900), .004, .55), .9, 0), (ring(1.8, [157, 251, 409, 661], .45), .38, .02), (env(band(noise(.6), 700, 5000), .001, .06), .5, .3), (env(band(noise(.6), 700, 5000), .001, .06), .4, .72))
# 鳴り続ける音
S["hover"] = loop(norm(band(noise(3.4), 45, 420)) * .8 + norm(band(noise(3.4), 700, 3200)) * .16 + .22 * np.sin(2 * np.pi * 62 * t(3.4)), 3.0)
S["intake"] = loop(norm(band(noise(3.4), 220, 1300)) * (1 + .28 * np.sin(2 * np.pi * 11 * t(3.4))) * .7 + .2 * np.sin(2 * np.pi * 118 * t(3.4)) + .1 * np.sin(2 * np.pi * 236 * t(3.4)), 3.0)
# 鉄片の渦: 大小の鉄が当たり続ける音
_y = norm(band(noise(3.4), 300, 1500)) * .22
for _i in range(150):
    _f = rng.uniform(700, 3600); _c = ring(.16, [_f, _f * 1.62, _f * 2.71], rng.uniform(.02, .06)) * rng.uniform(.12, .55); _p = int(rng.uniform(0, 3.2) * R); _y[_p:_p + len(_c)] += _c
S["scrap"] = loop(_y, 3.0)
os.makedirs(OUT, exist_ok=True)
for k, y in S.items():
    if k not in ("hover", "intake", "scrap"): n = min(len(y), int(R * .02)); y[-n:] *= np.linspace(1, 0, n)
    raw = (np.clip(norm(y) * .89, -1, 1) * 32767).astype('<i2').tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(R), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "3", os.path.join(OUT, k + ".ogg")], input=raw, check=True)
print({k: round(len(v) / R, 2) for k, v in S.items()})

#!/usr/bin/env python3
"""クアッド・アウトリガーの効果音を計算で作る(録音や素材は使わない)。python3 tools/quadtwin/make_sound.py → quadtwin_gate/sound/*.ogg"""
import subprocess, os, numpy as np
R = 44100; rng = np.random.default_rng(19); OUT = os.path.join(os.path.dirname(__file__), "../../quadtwin_gate/sound")
def t(s): return np.arange(int(R * s)) / R
def noise(s): return rng.standard_normal(int(R * s))
def band(x, lo, hi):
    f = np.fft.rfft(x); w = np.fft.rfftfreq(len(x), 1 / R)
    g = 1 / (1 + (w / hi) ** 4) * (1 - 1 / (1 + (w / max(lo, 1)) ** 4)); return np.fft.irfft(f * g, len(x))
def env(x, a, d): n = np.arange(len(x)) / R; return x * np.minimum(1, n / a) * np.exp(-n / d)
def tone(s, f0, f1, k): n = t(s); return np.sin(2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-n * k)) / R)
def norm(x): return x / np.max(np.abs(x))
def ring(s, fs, d): n = t(s); return sum(np.sin(2 * np.pi * f * n + i) * np.exp(-n / (d / (1 + i * .5))) for i, f in enumerate(fs))
def mix(s, *xs):
    y = np.zeros(int(R * s))
    for x, g, at in xs: i = int(at * R); m = min(len(x), len(y) - i); y[i:i + m] += norm(x)[:m] * g
    return np.tanh(y * 1.5)
S = {}
# 主砲: 腹に来る低い一発、鋭い破裂、長い鳴り
S["cannon"] = mix(1.9, (env(tone(1.2, 170, 34, 16), .001, .34), 1.0, 0), (env(band(noise(.5), 300, 7000), .0005, .035), .8, 0), (env(band(noise(1.9), 40, 420), .004, .42), .8, .01), (ring(1.2, [212, 331, 497], .28), .14, .05))
S["gun"] = mix(.16, (env(band(noise(.16), 500, 6500), .0005, .022), 1.0, 0), (env(tone(.1, 320, 90, 60), .0005, .03), .7, 0))
# 着弾と踏みつけ
S["blast"] = mix(1.3, (env(tone(.9, 110, 30, 12), .001, .28), 1.0, 0), (env(band(noise(1.3), 60, 1500), .002, .22), .9, 0), (env(band(noise(1.0), 900, 5000), .01, .12), .3, .05))
S["stomp"] = mix(1.1, (env(tone(.8, 92, 30, 14), .001, .24), 1.0, 0), (env(band(noise(1.0), 50, 700), .002, .18), .7, 0), (ring(.7, [146, 233, 409], .16), .22, .01))
S["step"] = mix(.6, (env(tone(.4, 76, 36, 16), .002, .13), 1.0, 0), (env(band(noise(.6), 60, 600), .003, .1), .6, 0), (ring(.4, [188, 307], .1), .12, .02))
# 機構: 閂、装填、花が開く
S["latch"] = mix(.4, (env(band(noise(.1), 1200, 8000), .0005, .012), .8, 0), (ring(.4, [690, 1130, 1730], .07), .5, 0), (env(band(noise(.1), 900, 6000), .0005, .015), .7, .09))
S["load"] = mix(1.1, (env(band(noise(.1), 900, 7000), .0005, .016), .8, 0), (ring(.5, [410, 655, 1010], .10), .5, 0), (env(band(noise(.45), 250, 1600), .08, .3), .28, .15), (env(band(noise(.1), 700, 6000), .0005, .02), .9, .62), (ring(.45, [330, 540, 870], .12), .6, .62), (env(tone(.3, 120, 50, 20), .001, .08), .7, .62))
S["servo"] = mix(.6, (np.sin(np.linspace(0, np.pi, int(R * .6))) * (np.sign(tone(.6, 95, 150, 3)) * .4 + band(noise(.6), 600, 2400) * .5), 1.0, 0))
S["whistle"] = mix(.75, (np.sin(np.linspace(0, np.pi * .98, int(R * .75))) ** 1.4 * tone(.75, 1750, 620, 1.7), .7, 0))
S["steam"] = mix(1.2, (env(band(noise(1.2), 900, 9000), .02, .4), 1.0, 0), (env(tone(.5, 90, 44, 10), .002, .15), .6, 0))
S["crash"] = mix(2.2, (env(tone(1.4, 84, 24, 7), .002, .5), 1.0, 0), (env(band(noise(2.2), 40, 900), .004, .5), .9, 0), (ring(1.8, [173, 271, 443, 701], .4), .35, .02), (env(band(noise(.6), 700, 5000), .001, .06), .5, .3), (env(band(noise(.6), 700, 5000), .001, .06), .4, .72))
# 杭: 火薬で打ち込む短い破裂と、鉄が岩を割る鳴り。抜く時は、こすれて外れる
S["pile"] = mix(.8, (env(band(noise(.3), 600, 8000), .0005, .02), .9, 0), (env(tone(.5, 210, 46, 26), .0008, .13), 1.0, 0), (ring(.8, [587, 934, 1490, 2210], .16), .32, .004), (env(band(noise(.6), 120, 1100), .004, .12), .5, .015))
S["pull"] = mix(.55, (np.linspace(.3, 1, int(R * .22)) * band(noise(.22), 400, 2600), .6, 0), (ring(.35, [402, 655, 1033], .08), .6, .2), (env(tone(.25, 140, 62, 20), .001, .07), .7, .2))
S["case"] = mix(.7, (ring(.6, [1180, 1910, 2870, 4120], .13), .8, 0), (ring(.4, [1240, 2010, 3020], .08), .45, .16), (ring(.3, [1300, 2100], .06), .25, .27))
S["rocket"] = mix(.8, (env(band(noise(.8), 500, 5200), .008, .17), 1.0, 0), (env(tone(.4, 260, 80, 14), .001, .1), .5, 0))
# 車輪: 回転を上げるモーター、転がる履帯の拍、床をこする音、走り出し
S["rev"] = mix(1.0, (np.linspace(.25, 1, R) ** 1.3 * np.sign(tone(1.0, 62, 168, 1.6)), .35, 0), (np.linspace(.2, 1, R) ** 1.4 * tone(1.0, 128, 342, 1.6), .6, 0), (np.linspace(.1, 1, R) ** 2 * band(noise(1.0), 300, 3400), .45, 0))
beat = np.zeros(int(R * .62))
for i in range(8):
    p = env(band(noise(.07), 220, 2400), .001, .016); j = int(R * i * .07); beat[j:j + len(p)] += p[:len(beat) - j]
S["roll"] = mix(.62, (beat, .8, 0), (np.sin(np.linspace(0, np.pi, int(R * .62))) * band(noise(.62), 40, 240), .8, 0))
S["squeal"] = mix(.75, (np.sin(np.linspace(0, np.pi, int(R * .75))) ** .6 * band(noise(.75), 700, 2600), .8, 0), (np.sin(np.linspace(0, np.pi, int(R * .75))) * tone(.75, 940, 610, 3), .25, 0))
S["rush"] = mix(1.0, (env(tone(.8, 128, 44, 5), .004, .3), .8, 0), (env(band(noise(1.0), 120, 1900), .02, .3), 1.0, 0))
os.makedirs(OUT, exist_ok=True)
for k, y in S.items():
    n = min(len(y), int(R * .02)); y[-n:] *= np.linspace(1, 0, n)
    raw = (np.clip(norm(y) * .89, -1, 1) * 32767).astype('<i2').tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(R), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "3", os.path.join(OUT, k + ".ogg")], input=raw, check=True)
print({k: round(len(v) / R, 2) for k, v in S.items()})

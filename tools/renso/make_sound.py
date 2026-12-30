#!/usr/bin/env python3
"""ドレッドノートの効果音を計算で作る(録音や素材は使わない)。python3 tools/renso/make_sound.py → renso_gate/sound/*.ogg"""
import subprocess, os, numpy as np
R = 44100; rng = np.random.default_rng(7); OUT = os.path.join(os.path.dirname(__file__), "../../renso_gate/sound")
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
S["light"] = mix(1.0, (env(tone(.6, 240, 58, 22), .001, .16), 1.0, 0), (env(band(noise(.4), 500, 8000), .0005, .03), .8, 0), (env(band(noise(1.0), 80, 700), .003, .2), .6, .01))
S["gun"] = mix(.16, (env(band(noise(.16), 500, 6500), .0005, .022), 1.0, 0), (env(tone(.1, 320, 90, 60), .0005, .03), .7, 0))
S["mortar"] = mix(.9, (env(tone(.6, 130, 48, 18), .001, .2), 1.0, 0), (env(band(noise(.9), 60, 900), .002, .16), .7, 0))
# 着弾と踏みつけ
S["blast"] = mix(1.3, (env(tone(.9, 110, 30, 12), .001, .28), 1.0, 0), (env(band(noise(1.3), 60, 1500), .002, .22), .9, 0), (env(band(noise(1.0), 900, 5000), .01, .12), .3, .05))
S["stomp"] = mix(1.1, (env(tone(.8, 92, 30, 14), .001, .24), 1.0, 0), (env(band(noise(1.0), 50, 700), .002, .18), .7, 0), (ring(.7, [146, 233, 409], .16), .22, .01))
S["step"] = mix(.6, (env(tone(.4, 76, 36, 16), .002, .13), 1.0, 0), (env(band(noise(.6), 60, 600), .003, .1), .6, 0), (ring(.4, [188, 307], .1), .12, .02))
# 鋤が床を割る
S["spade"] = mix(.9, (env(band(noise(.5), 700, 6000), .0005, .03), .7, 0), (env(tone(.6, 120, 40, 18), .001, .17), 1.0, 0), (ring(.9, [523, 811, 1307, 1889], .20), .30, .0), (env(band(noise(.8), 100, 900), .005, .16), .5, .02))
S["sweep"] = mix(.7, (np.sin(np.linspace(0, np.pi, int(R * .7))) ** 2 * band(noise(.7), 180, 1500), 1.0, 0))
# 機構: 閂、装填、花が開く
S["latch"] = mix(.4, (env(band(noise(.1), 1200, 8000), .0005, .012), .8, 0), (ring(.4, [690, 1130, 1730], .07), .5, 0), (env(band(noise(.1), 900, 6000), .0005, .015), .7, .09))
S["load"] = mix(1.1, (env(band(noise(.1), 900, 7000), .0005, .016), .8, 0), (ring(.5, [410, 655, 1010], .10), .5, 0), (env(band(noise(.45), 250, 1600), .08, .3), .28, .15), (env(band(noise(.1), 700, 6000), .0005, .02), .9, .62), (ring(.45, [330, 540, 870], .12), .6, .62), (env(tone(.3, 120, 50, 20), .001, .08), .7, .62))
S["servo"] = mix(.6, (np.sin(np.linspace(0, np.pi, int(R * .6))) * (np.sign(tone(.6, 95, 150, 3)) * .4 + band(noise(.6), 600, 2400) * .5), 1.0, 0))
# 子機: 発進、灯り、細い光
S["launch"] = mix(.55, (env(band(noise(.55), 700, 5200), .01, .13), 1.0, 0), (env(tone(.4, 300, 760, 7), .01, .1), .3, 0))
S["charge"] = mix(.45, (np.linspace(0, 1, int(R * .45)) ** 1.6 * tone(.45, 520, 1500, 4), .8, 0), (np.linspace(0, 1, int(R * .45)) ** 2 * band(noise(.45), 2000, 7000), .3, 0))
S["beam"] = mix(.5, (env(tone(.5, 2300, 420, 16), .001, .09), .8, 0), (env(band(noise(.5), 1600, 9000), .0005, .05), .6, 0), (env(tone(.3, 210, 90, 20), .001, .08), .5, 0))
S["whistle"] = mix(.75, (np.sin(np.linspace(0, np.pi * .98, int(R * .75))) ** 1.4 * tone(.75, 1750, 620, 1.7), .7, 0))
S["steam"] = mix(1.2, (env(band(noise(1.2), 900, 9000), .02, .4), 1.0, 0), (env(tone(.5, 90, 44, 10), .002, .15), .6, 0))
S["crash"] = mix(2.2, (env(tone(1.4, 84, 24, 7), .002, .5), 1.0, 0), (env(band(noise(2.2), 40, 900), .004, .5), .9, 0), (ring(1.8, [173, 271, 443, 701], .4), .35, .02), (env(band(noise(.6), 700, 5000), .001, .06), .5, .3), (env(band(noise(.6), 700, 5000), .001, .06), .4, .72))
os.makedirs(OUT, exist_ok=True)
for k, y in S.items():
    n = min(len(y), int(R * .02)); y[-n:] *= np.linspace(1, 0, n)
    raw = (np.clip(norm(y) * .89, -1, 1) * 32767).astype('<i2').tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(R), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "3", os.path.join(OUT, k + ".ogg")], input=raw, check=True)
print({k: round(len(v) / R, 2) for k, v in S.items()})

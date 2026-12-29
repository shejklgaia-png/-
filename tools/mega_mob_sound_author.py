#!/usr/bin/env python3
"""超巨大重機戦の v808 素材を切り出し、小型機と機構の効果音に再編集する。

python3 tools/mega_mob_sound_author.py
必要なものは NumPy、SciPy、FFmpeg（libvorbis 対応）。
元の音は読み取り専用。mega/snd/mob_*.snd のみを書き出す。
"""
from functools import lru_cache
from pathlib import Path
import subprocess

import numpy as np
from scipy.signal import butter, sosfilt

ROOT = Path(__file__).resolve().parents[1] / "mega" / "snd"
RATE = 48000
PCM = ["-ar", str(RATE), "-ac", "2", "-f", "f32le"]


def ffmpeg(*args, data=None):
    return subprocess.run(["ffmpeg", "-v", "error", *args], check=True,
                          input=data, stdout=subprocess.PIPE).stdout


@lru_cache(None)
def source(name):
    raw = ffmpeg("-i", str(ROOT / (name + ".snd")), *PCM, "-")
    return np.frombuffer(raw, "<f4").reshape(-1, 2).astype(float)


def band(x, low, high):
    filt = butter(2, (low, high), "bandpass", fs=RATE, output="sos")
    return sosfilt(filt, x, axis=0)


def layer(name, ms, speed, gain, *, at=0, cut=0, hz=(55, 14000),
          rise=1, tail=0.45, pan=0, pulse=0):
    """時刻は ms。speed は固定倍率か、始点から終点まで変える倍率の組。"""
    src = source(name)
    n = round(ms * RATE / 1000)
    t = np.arange(n) / RATE
    rates = np.linspace(*speed, n) if isinstance(speed, tuple) else np.full(n, speed)
    if rates.max() > 1:
        src = sosfilt(butter(4, 20000 / rates.max(), fs=RATE, output="sos"), src, axis=0)
    idx = (cut * RATE / 1000) + np.cumsum(rates) - rates[0]
    x = np.column_stack([np.interp(idx, np.arange(len(ch)), ch, right=0) for ch in src.T])
    x = band(x, *hz)
    # 低音、鳴り、鋭い金属成分を別々のレベルで合わせる。
    x *= gain / max(0.001, np.max(np.abs(x)))
    env = np.minimum(t * 1000 / rise, 1) * np.minimum((t[-1] - t) * 1000 / (ms * tail), 1)
    if pulse:
        env *= 0.42 + 0.58 * np.cos(np.pi * t * pulse) ** 4
    x *= (env ** 1.35)[:, None] * np.sqrt([1 - pan, 1 + pan])
    return at * RATE // 1000, x


def print_mix(name, *layers, room=0.08):
    # 反射は近い鋼板だけ。低音は中央に保ち、連射の隙間を残す。
    audio = np.zeros((max(at + len(x) for at, x in layers), 2))
    for at, x in layers:
        audio[at:at + len(x)] += x
    early = band(audio, 350, 6200)
    for delay, pan in [(11, [1, .35]), (19, [.26, .76]), (33, [.38, .23])]:
        offset = delay * RATE // 1000
        audio[offset:] += early[:-offset, ::-1] * room * pan
    audio = band(audio, 48, 16300)
    audio = np.tanh(audio * (1.38 / np.max(np.abs(audio))))
    fade = np.linspace(0, 1, RATE // 100)
    audio[-len(fade):] *= fade[::-1, None] ** 2
    audio *= 0.65 / np.max(np.abs(audio))
    raw = ffmpeg(*PCM, "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis",
                 "-q:a", "5", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                 "-f", "ogg", "-", data=audio.astype("<f4").tobytes())
    path = ROOT / ("mob_" + name + ".snd")
    path.write_bytes(raw)
    print(path.name, round(len(audio) * 1000 / RATE), "ms", len(raw), "bytes")


def aircraft():
    L = layer
    print_mix("rotor",
              L("exhaust", 790, (1.82, 1.22), 1, cut=470, pulse=24, rise=91, tail=.55),
              L("engine", 710, (1.74, 1.04), .76, at=50, cut=750, hz=(110, 680), pulse=12, rise=90),
              L("steam", 425, .95, .36, at=172, hz=(1450, 8000), rise=83, tail=.77, pan=.21))
    print_mix("jump",
              L("step", 235, 1.21, .82, hz=(160, 7200)),
              L("jet", 393, (.82, 1.62), .73, cut=24, at=13, rise=31, tail=.75),
              L("steam", 251, (1.37, .66), .36, at=27, hz=(500, 7700), pan=-.2))
    print_mix("land",
              L("sole", 270, .86, 1.0), L("clank", 263, 1.21, .68, at=8),
              L("land", 350, 1.58, .82, at=12, hz=(65, 430), tail=.82),
              L("shield", 206, 1.75, .39, at=62, hz=(550, 8400), pan=.19),
              L("steam", 212, 1.2, .23, at=83, rise=18), room=.14)
    print_mix("depart",
              L("swing", 418, (1.5, .52), .82, rise=4, tail=.87),
              L("boost", 604, (1.47, .69), .77, rise=17, tail=.75, pan=.15),
              L("missile", 535, (.93, .45), .5, cut=180, at=28, hz=(570, 9500), tail=.92))
    print_mix("flyby",
              L("engine", 1660, (1.35, .61), .83, cut=580, rise=474, tail=.64),
              L("roar", 1390, (1.41, .44), .70, cut=92, at=126, hz=(55, 680), rise=453, tail=.69),
              L("exhaust", 1060, (1.79, .64), .7, cut=860, at=246, rise=321, tail=.65, pan=-.12),
              L("steam", 531, (1.26, .47), .34, at=425, rise=134, hz=(370, 5400), tail=.70))
    print_mix("attach",
              L("guard", 208, 1.55, .82), L("ricochet", 131, .82, .62, at=19, pan=-.21),
              L("clank", 275, .88, .7, at=41, pan=.21),
              L("chain", 248, 1.39, .46, at=50, cut=414, hz=(500, 7800), tail=.91),
              L("foot", 315, 1.18, .73, at=30, hz=(108, 430), tail=.68))


def projectiles():
    L = layer
    print_mix("fly_shot",
              L("shot", 97, 1.46, 1.0, rise=.45, tail=.8),
              L("pop", 90, (.92, .61), .85, at=2, hz=(110, 610), tail=.88),
              L("crack", 51, 1.87, .56, hz=(1750, 13300), tail=.91),
              L("clank", 63, 1.71, .36, at=44, hz=(680, 7120), tail=.82), room=.035)
    print_mix("run_shot",
              L("cannon", 218, .93, 1, tail=.82),
              L("slam", 182, (1.84, .77), .96, at=4, hz=(78, 540), tail=.88),
              L("armor", 101, .77, .6, hz=(450, 6900), tail=.66),
              L("sole", 102, 1.62, .5, at=69, hz=(300, 5300), tail=.82))
    print_mix("turret",
              L("cannon", 139, 1.41, .86, hz=(78, 9800), tail=.78),
              L("hit2", 126, .95, .74, at=2, hz=(160, 1500), tail=.76),
              L("break", 65, 1.09, .77, cut=6, hz=(800, 9800), tail=.9),
              L("guard", 82, 1.44, .42, at=53, hz=(440, 7000), tail=.88), room=.045)
    print_mix("ricochet",
              L("sting", 90, 1.24, .78, tail=.76),
              L("ricochet", 126, (1.64, .74), 1.0, hz=(390, 13200), tail=.92),
              L("clank", 105, 1.84, .5, at=14, hz=(270, 820), tail=.95), room=.04)
    print_mix("release",
              L("clank", 114, 1.48, .8, tail=.79), L("sole", 107, .76, .53, at=3),
              L("chain", 84, 1.55, .67, cut=523, at=43, hz=(700, 7800), tail=.82), room=.04)
    print_mix("bomb",
              L("boom", 340, 1.14, .93, tail=.91),
              L("pop", 147, .74, .91, at=3, hz=(105, 570), tail=.95),
              L("wall", 183, 1.8, .69, at=8, hz=(240, 4700), tail=.89),
              L("crack", 153, .74, .59, hz=(870, 9900), tail=.93), room=.06)
    print_mix("rocket",
              L("shot", 133, .78, .85, hz=(80, 2300)),
              L("steam", 347, (.75, 1.76), .68, at=13, hz=(620, 9700), rise=8, tail=.67),
              L("missile", 516, (1.52, .86), .76, at=19, rise=21, tail=.81),
              L("jet", 332, (.68, 1.73), .86, at=6, rise=19, tail=.87))
    print_mix("burst",
              L("cannon", 465, .68, .95, tail=.86),
              L("crack", 264, .9, .79, at=9, tail=.76),
              L("shatter", 446, 1.21, .75, cut=147, at=22, hz=(150, 5900), tail=.92),
              L("boom", 378, 1.56, .68, at=6, hz=(82, 490), tail=.86), room=.13)
    print_mix("wreck",
              L("break", 490, 1.22, 1), L("hit3", 305, 1.17, .99, at=13, hz=(80, 1100)),
              L("pop", 345, .89, .71, at=30),
              L("shatter", 552, 1.76, .69, at=76, cut=125, hz=(340, 9600), pan=-.17, tail=.81),
              L("chain", 330, 1.48, .37, at=135, cut=212, pan=.19, tail=.92), room=.18)


def beam_and_machines():
    L = layer
    print_mix("scan",
              L("charge", 550, (.73, 1.77), .79, cut=103, rise=75, tail=.1),
              L("coil", 510, (.56, 1.28), .59, hz=(660, 5600), at=32, rise=120, pulse=15, tail=.09),
              L("siren", 517, (.46, 1.08), .45, hz=(300, 1530), cut=320, at=23, rise=240, tail=.08))
    print_mix("lock",
              L("coil", 600, (.61, 1.04), .64, rise=17, tail=.15),
              L("lock", 261, 1.28, .89, hz=(445, 8900), tail=.78),
              L("lock", 250, 1.57, .8, at=254, hz=(570, 9200), tail=.66),
              L("charge", 310, 1.46, .65, at=286, cut=215, rise=95, tail=.12))
    print_mix("beam",
              L("cannon", 203, 1.28, .84, tail=.79), L("crack", 102, 1.28, .59, tail=.84),
              L("coil", 405, (1.75, .62), .88, at=7, hz=(125, 3600), pulse=44, tail=.36),
              L("missile", 405, (.98, .7), .61, at=15, hz=(880, 11800), tail=.44),
              L("roar", 368, (1.14, .56), .69, at=26, cut=345, hz=(75, 440), tail=.48))
    print_mix("hoist",
              L("winch", 1120, (.58, 1.08), .89, rise=46, tail=.24),
              L("chain", 970, .89, .68, at=47, pulse=9, hz=(230, 6800), rise=46),
              L("creak", 875, (.75, .97), .63, at=125, rise=64, pan=.14),
              L("engine", 1020, (1.11, 1.59), .51, cut=630, hz=(65, 510), rise=57, tail=.41))
    print_mix("brake",
              L("drag", 283, (1.45, .55), .64, cut=66, tail=.39),
              L("foot", 313, .92, .9, at=8),
              L("clank", 314, .95, .87, at=93), L("armor", 319, .68, .67, at=105, tail=.81),
              L("steam", 260, 1.17, .37, at=123, pan=.19, tail=.85), room=.12)
    print_mix("shield",
              L("guard", 359, .74, .88, tail=.72),
              L("swing", 228, 1.62, .82, hz=(128, 3400), rise=30),
              L("shield", 354, 1.08, .9, at=57), L("clank", 290, 1.15, .54, at=103, pan=-.18),
              L("hit1", 160, .94, .41, at=118, pan=.2, hz=(480, 5900), tail=.83), room=.12)
    print_mix("vent",
              L("jet", 394, .81, .94, hz=(86, 1020), tail=.81),
              L("steam", 650, .74, .9, hz=(680, 9600), tail=.58),
              L("missile", 651, (.96, .48), .42, at=31, cut=208, hz=(440, 6100), tail=.77),
              L("boost", 598, (1.08, .81), .42, at=34, cut=106, rise=31, tail=.96))


if __name__ == "__main__":
    aircraft()
    projectiles()
    beam_and_machines()

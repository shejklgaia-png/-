"""剣の動きの記録(record.gd)から、振りごとに刃が通る道 assets/sword_fx/paths.gd を作る。
使い方: python3 tools/sword_fx/make_paths.py <記録のフォルダ>        作り直して書き込む
        python3 tools/sword_fx/make_paths.py <記録のフォルダ> show   数値を見るだけ
        python3 tools/sword_fx/make_paths.py <記録のフォルダ> add    記録した動きだけ入れ替える
絵(assets/v35_cutout_frames)の中心線 MID も同じ表へ入れる。絵を弧に沿って曲げる sera_sword_cuts.gd が使う。"""
import glob, json, os, re, sys
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
N = 13; HEAD = [.02, .30, .52, .78, .98]
# 動きの名前の頭 → (形, 刃の根元から先のどこを芯が通るか, 道の長さの上限m)
FORM = {'GHEAVY': ('GREAT', .86, 7.5), 'FLOW': ('GREAT', .86, 7.5), 'Heavy': ('GREAT', .86, 7.5), 'ROYAL': ('LONG', .86, 6.5), 'IAI': ('KATANA', .88, 6.5), 'KHEAVY': ('KATANA', .88, 6.5), 'Melee': ('KATANA', .86, 6.5),
        'RUSH': ('TWIN', .82, 4.6), 'QUICK': ('TWIN', .82, 4.6), 'SCYTHE': ('SABRE', .80, 6.0), 'RAPIER': ('RAPIER', .9, 5.0)}


def rot(turn):
    """strike_aim の傾き(上へ, 左へ)"""
    a, b = turn; cx, sx, cy, sy = np.cos(a), np.sin(a), np.cos(b), np.sin(b)
    return np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])


def series(rows, side, line, core):
    seen = {}
    for r in rows:
        if len(r[side]) > line * 2 + 1: seen.setdefault(round(r['f'], 3), r)
    F = np.array(sorted(seen)); P = []; E = []; R = []
    for f in F:
        r = seen[f]; a, b = np.array(r[side][line * 2]), np.array(r[side][line * 2 + 1]); c = np.array(r['chest']); M = rot(r['turn']).T
        P.append(M @ (a + (b - a) * core - c)); E.append(M @ (b - a) / np.linalg.norm(b - a)); R.append(np.linalg.norm(b - c))
    g = np.arange(F[0], F[-1], .1)
    at = lambda V: np.stack([np.interp(g, F, np.array(V)[:, k]) for k in range(3)], 1)
    P, E = at(P), at(E)
    k = np.hanning(9); k /= k.sum()                     # 0.4コマの細かい揺れだけならす
    P = np.stack([np.convolve(np.pad(P[:, i], 4, 'edge'), k, 'valid') for i in range(3)], 1)
    return g, P, E, np.interp(g, F, R)


def cut(rows, side, line, hit, lo, hi, core, most, still=.20):
    g, P, E, R = series(rows, side, line, core)
    v = np.append(0, np.linalg.norm(np.diff(P, axis=0), axis=1)) / .1
    near = (g > max(lo, hit - 6)) & (g < min(hi, hit + 5)); i = np.where(near)[0][v[near].argmax()]
    a = b = i
    while a > 0 and g[a - 1] > lo and v[a - 1] > still * v[i]: a -= 1
    while b < len(g) - 1 and g[b + 1] < hi and v[b + 1] > still * v[i]: b += 1
    s = np.append(0, np.cumsum(np.linalg.norm(np.diff(P[a:b + 1], axis=0), axis=1)))
    if s[-1] > most:                                    # 長すぎる時は、当たりの前後を残して両端を切る
        h = np.interp(hit, g[a:b + 1], s); x0 = np.clip(h - most * .55, 0, s[-1] - most); q = (s >= x0) & (s <= x0 + most); w = np.where(q)[0]; a, b = a + w[0], a + w[-1]
        s = np.append(0, np.cumsum(np.linalg.norm(np.diff(P[a:b + 1], axis=0), axis=1)))
    u = np.linspace(0, s[-1], N); pt = np.stack([np.interp(u, s, P[a:b + 1, k]) for k in range(3)], 1)
    ed = np.stack([np.interp(u, s, E[a:b + 1, k]) for k in range(3)], 1); ed /= np.linalg.norm(ed, axis=1)[:, None]
    head = [float(np.interp(s[-1] * h, s, g[a:b + 1])) for h in HEAD]
    T = np.diff(pt, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
    n = np.linalg.svd(pt - pt.mean(0))[2][2]
    return dict(head=head, path=pt, edge=ed, reach=float(R[a]), length=s[-1], sweep=np.degrees(np.arccos(np.clip((T[1:] * T[:-1]).sum(1), -1, 1)).sum()),
                at=float(np.interp(hit, g[a:b + 1], s) / s[-1]), normal=n, off=np.abs((pt - pt.mean(0)) @ n).max(), peak=v[i])


# 表(poses.gd)に命中コマの無い、ふつうの連撃。名前 → (記録の動きの名前, 形, 振りの真ん中のコマ)。突きは、伸び始めと伸び切りのコマ、長さ、剣先より前へ抜ける長さ、手元側の開き
NORMAL = {'Heavy_01': ('Heavy_01', 'GREAT', 19), 'Heavy_02': ('Heavy_02', 'GREAT', 32), 'Heavy_03': ('Heavy_03', 'GREAT', 63),
          'Melee_katana': ('Melee_katana', 'KATANA', 9), 'Melee_katana2': ('Melee_katana2', 'KATANA', 16), 'RAPIER_2': ('Melee2', 'RAPIER', 10)}
# 腕の甲の刃(ツインブレード腕)。爪と同じ動きを使うので、名前を分ける。名前 → (記録の動きの名前, 命中コマ, 左右)
BLADE = {'BLADE_1': ('Claw_01', 10, 'R'), 'BLADE_2': ('Claw_02', 10, 'L'), 'BLADE_3': ('Claw_03', 21, 'RL')}
THRUST = {'RAPIER_1': ('melee1', 6, 11.5, 2.7, .55, .95), 'RAPIER_3': ('Melee3', 17.5, 23, 3.5, .95, 1.2)}


def thrust(rows, a, b, long, ahead, open_):
    """突き。剣の線のまわりから、剣先の少し前へすぼまる3本の筋"""
    g, P, E, R = series(rows, 'R', 0, 1.)
    i = int(np.abs(g - b).argmin()); e = E[i]; q = np.linspace(0, 1, N); out = []
    x = np.cross([0, 1., 0], e); x /= np.linalg.norm(x); y = np.cross(e, x)
    for k in range(3):
        t = np.radians(90 + 120 * k); away = x * np.cos(t) + y * np.sin(t)
        pt = P[i] + e * (ahead - long + long * q)[:, None] + away * (open_ * (1 - q) ** 1.3 + .02)[:, None]
        out.append(dict(head=[a + (b - a) * h for h in HEAD], path=pt, edge=np.tile(away, (N, 1)), reach=float(R[int(np.abs(g - a).argmin())]), length=long, sweep=0., at=.8, normal=e, off=0., peak=0., side='R', line=0, form='THRUST', hit=b))
    return out


def show(clip, cuts):
    for c in cuts: print('%-13s %-7s%s 当%5.1f 時 %5.1f-%5.1f(%4.1f) 長%4.1fm 回%4.0f° 当の位置%.2f 平面ずれ%.2f 法線(%.1f %.1f %.1f) 最速%.2f' % (clip, c['form'], c['side'], c['hit'], c['head'][0], c['head'][4], c['head'][4] - c['head'][0], c['length'], c['sweep'], c['at'], c['off'], *c['normal'], c['peak']))


def middle():
    """片手剣の絵の三日月を、尾から先へなぞる中心線(絵の中の場所、33点)。点は、4枚目の絵のいちばん明るい所を読んだもの"""
    P = np.array([(.1245, .7355), (.140, .699), (.171, .641), (.201, .589), (.232, .542), (.266, .500), (.303, .460), (.345, .423), (.392, .390), (.446, .365), (.505, .350),
                  (.567, .350), (.627, .364), (.682, .393), (.731, .430), (.773, .475), (.810, .524), (.843, .577), (.874, .634), (.8895, .6625)])
    t = np.append(0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1)))
    tt = np.linspace(0, t[-1], 400)
    L = np.stack([np.polyval(np.polyfit(t, P[:, k], 5), tt) for k in (0, 1)], 1)
    s = np.append(0, np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1)))
    return np.stack([np.interp(np.linspace(0, s[-1], 33), s, L[:, k]) for k in (0, 1)], 1)


def main():
    src = open(ROOT + '/assets/arms/poses.gd').read(); info = {}
    for m in re.finditer(r'"([A-Za-z0-9_]+)": (?=\{"start")', src):
        info[m[1]] = json.JSONDecoder().raw_decode(src, m.end())[0]
    out = {}
    for p in sorted(glob.glob(sys.argv[1] + '/*.json')):
        rapier = p.endswith('RAPIER.json')
        for clip, rows in json.load(open(p)).items():
            if clip == 'NORMAL':
                have = {r['clip'] for r in rows}
                of = lambda key: [r for r in rows if r['clip'] == key]
                for name, (key, form, mid) in NORMAL.items():
                    if key in have and name.startswith('RAPIER') == rapier:
                        c = cut(of(key), 'R', 0, mid, mid - 14, mid + 10, *{'GREAT': (.86, 7.5), 'KATANA': (.88, 6.5), 'RAPIER': (.92, 5.0)}[form])
                        c.update(side='R', line=0, form=form, hit=mid); out[name] = [c]
                for name, (key, mid, sides) in BLADE.items():
                    if key in have:
                        out[name] = [dict(cut(of(key), side, 0, mid, mid - 9, mid + 9, .9, 5.0), side=side, line=0, form='BLADE', hit=mid) for side in sides]
                for name, (key, *v) in THRUST.items():
                    if rapier: out[name] = thrust(of(key), *v)
            elif clip in info:
                out[clip] = moves(rows, clip, info[clip])
    for clip in sorted(out): show(clip, out[clip])
    return out


def moves(rows, clip, I):
    """コンボセットの1つの動き。命中(hits)ごと、左右(sides)ごとに1枚の弧"""
    form, core, most = FORM[clip.split('_')[0]]; H, SD = I['hits'], I['sides']; cuts = []
    for i, (h, sd) in enumerate(zip(H, SD)):
        if sd == 'P': continue                          # 柄で打つ動きは、弧なし
        for side in ('R', 'L'):
            if sd in ('R', 'L') and sd != side or sd == 'S' and side == 'L': continue
            if not rows or not rows[0][side]: continue
            same = [x for j, x in enumerate(H) if j != i and (side in SD[j] or SD[j] not in ('R', 'L', 'RL'))]
            lead, tail = (7., 5.) if sd == 'S' else (14., 12.)
            lo = max([(x + h) / 2 for x in same if x < h] + [h - lead]); hi = min([(x + h) / 2 for x in same if x > h] + [h + tail])
            c = cut(rows, side, 1 if sd == 'S' else 0, h, lo, hi, core, most)
            c.update(side=side, line=1 if sd == 'S' else 0, form='SHEATH' if sd == 'S' else form, hit=h); cuts.append(c)
    return sorted(cuts, key=lambda c: c['head'][0])


def write(out, path, add=False):
    n = lambda v: ('%.3f' % v).rstrip('0').rstrip('.') or '0'
    L = ['extends RefCounted', '## tools/sword_fx/ で作った表。手で直さない。剣の振りごとの、刃が通る道。',
         '## head=刃が絵の1〜5枚目の先を通るコマ(60コマ/秒) side・line=どの刃か reach=作った時の、胸から刃先まで(m) path=胸から見た[場所3, 刃先の向き3]を13点',
         'const MID: Array[Vector2] = [%s]' % ', '.join('Vector2(%.4f, %.4f)' % tuple(c) for c in middle()), 'const CUTS := {']
    for k in sorted(out):
        L.append('    "%s": [%s],' % (k, ',\n        '.join('{"form": "%s", "side": "%s", "line": %d, "head": [%s], "reach": %.3f, "path": [%s]}' % (
            c['form'], c['side'], c['line'], ', '.join('%.2f' % h for h in c['head']), c['reach'], ', '.join(n(x) for a, b in zip(c['path'], c['edge']) for x in (*a, *b))) for c in out[k])))
    if add:                                             # 記録した動きだけを入れ替え、ほかの行はそのまま残す
        keep = open(path).read(); body = re.split(r'\n(?=    ")', keep[keep.index('const CUTS := {'):].rstrip()[:-1].rstrip())
        body = [b for b in body[1:] if re.match(r'\s*"([^"]+)"', b)[1] not in out] + L[5:]
        L = [keep[:keep.index('const CUTS := {')].rstrip('\n'), 'const CUTS := {'] + sorted(body, key=lambda b: re.match(r'\s*"([^"]+)"', b)[1])
    open(path, 'w').write('\n'.join(L) + '\n}\n')
    print('動き', len(out), '弧', sum(map(len, out.values())), 'バイト', os.path.getsize(path))


if __name__ == '__main__':
    out = main()
    if 'show' not in sys.argv[2:]: write(out, ROOT + '/assets/sword_fx/paths.gd', 'add' in sys.argv[2:])

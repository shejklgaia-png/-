#!/usr/bin/env python3
"""武器の振りを、手本と決まりに照らす。入力は、実際のゲームを film.tscn の log= で記録した JSON。
  swing.py table 記録…                      1振りごとの時間割・角度・ひじ・剣の高さ
  swing.py check 記録… [--arm std|other]    決まりごとに ○ × 注意
  swing.py compare 記録 --to 手本 [--clip 技]  手本(docs/agent/swing_reference/)との差を、5つの場面で並べる
  swing.py save 記録 技 何撃目 名前 "説明"     了承された振りを手本に加える
当たりのコマは表(assets/arms/poses.gd の hits、assets/wr05/poses.gd の HIT)から取る。表に無い技は --hit 技:コマ,コマ で渡す。
角度は、標的の方を0度、右を＋、左を−、真後ろを±180度とする。前傾は剣先が下で −。"""
import json, os, re, sys
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
REF = ROOT + '/docs/agent/swing_reference/'
BONES = ['Waist', 'Torso', 'Chest', 'Head', 'UpperArm_R', 'Forearm_R', 'Hand_R', 'UpperArm_L', 'Forearm_L', 'Hand_L']
PALM = {'R': [(.168, -.058, 0.), (.110, -.061, 0.)], 'L': [(-.168, -.058, 0.), (-.110, -.061, 0.)]}
SLOW = 4.      # これより遅い(度/コマ)間を「止まっている」とみなす


def ang(a, b):
    return np.degrees(np.arccos(np.clip((a * b).sum(-1) / np.linalg.norm(a, axis=-1) / np.linalg.norm(b, axis=-1), -1, 1)))


def mats(q):
    x, y, z, w = (np.asarray(q, float) / np.linalg.norm(q, axis=1)[:, None]).T
    return np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w), 2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w),
                     2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)], 1).reshape(-1, 3, 3)


def hits_of():
    out = {}
    for m in re.finditer(r'^    "(\w+)": (\{"start".*\}),?$', open(ROOT + '/assets/arms/poses.gd').read(), re.M):
        out[m[1]] = json.loads(m[2])['hits']
    t = open(ROOT + '/assets/wr05/poses.gd').read()
    g = lambda k: json.loads(re.search(r'const %s = (\[[^\]]+\])' % k, t)[1])
    for i, (a, h) in enumerate(zip(g('START'), g('HIT'))):
        out['Heavy_0%d' % (i + 1)] = [h - a]
    return out


def read(path, extra=()):
    """記録 → 1振りごとの辞書。値は標的の方を前とした座標(右, 上, 前)"""
    rows = [q for q in json.load(open(path)) if len(q.get('seg', [])) == 6 and 'Hand_R' in q]
    P = {b: np.array([q[b][:3] for q in rows]) for b in BONES}; M = {b: mats([q[b][3:] for q in rows]) for b in BONES}
    aim = np.array([q.get('aim', [0, -1]) for q in rows], float); aim /= np.linalg.norm(aim, axis=1)[:, None]
    F = np.stack([aim[:, 0], 0 * aim[:, 0], aim[:, 1]], 1); RI = np.stack([-aim[:, 1], 0 * aim[:, 0], aim[:, 0]], 1); U = np.tile([0., 1, 0], (len(rows), 1))
    B = np.stack([RI, U, F], 1)                                     # 行=右,上,前
    loc = lambda v: np.einsum('nij,nj->ni', B, v)
    S = np.array([q['seg'] for q in rows]); a, tip = S[:, :3], S[:, 3:]; dw = tip - a; dw /= np.linalg.norm(dw, axis=1)[:, None]
    d = loc(dw); speed = np.r_[0, ang(d[1:], d[:-1])]
    yaw = lambda b: (lambda f: np.degrees(np.arctan2(f[:, 0], f[:, 2])))(loc(M[b] @ np.array([0, 0, -1.])))
    out = {b.lower(): yaw(b) for b in ('Waist', 'Torso', 'Chest', 'Head')}
    side = loc(M['Head'] @ np.array([1., 0, 0])); out['roll'] = np.degrees(np.arcsin(np.clip(side[:, 1], -1, 1)))
    for s in 'RL':
        fore = P['Hand_' + s] - P['Forearm_' + s]
        out['elbow' + s] = ang(P['Forearm_' + s] - P['UpperArm_' + s], fore); out['open' + s] = ang(fore, dw)
        g = []
        for q in PALM[s]:                                            # コンボセットとノーマルで、手のひらの基準点が違う
            v = P['Hand_' + s] + M['Hand_' + s] @ np.array(q) - a; g.append(np.linalg.norm(v - (v * dw).sum(1)[:, None] * dw, axis=1))
        out['far' + s] = np.min(g, 0)
    out.update(d=d, speed=speed, az=np.degrees(np.arctan2(d[:, 0], d[:, 2])), el=np.degrees(np.arcsin(d[:, 1])), grip=loc(a - P['Chest']), mid=loc((a + tip) / 2 - P['Chest']), low=np.minimum(a[:, 1], tip[:, 1]))
    rot = {b: np.r_[0, np.degrees(np.arccos(np.clip((np.einsum('nij,nij->n', M[b][1:], M[b][:-1]) - 1) / 2, -1, 1)))] for b in BONES}
    out['joint'] = np.max([rot[b] for b in BONES], 0); out['joint_name'] = np.array(BONES)[np.argmax([rot[b] for b in BONES], 0)]
    H = {**hits_of(), **dict(extra)}; clips = []
    for i, q in enumerate(rows):
        if not clips or clips[-1][0] != q['clip']: clips.append([q['clip'], i, i])
        clips[-1][2] = i
    swings = []
    for name, x, y in clips:
        if name not in H or y - x < 8: continue
        late = 0                                                     # ここまでの、当たりの止めの合計
        for n, h in enumerate(H[name]):
            at = _impact(speed, x + h + late, x, y); end = at
            if at >= y: continue
            while end < y and speed[end + 1] < 5 and end - at < 14: end += 1
            late += max(0, end - at); swings.append(_swing(out, name, n, x, y, at, min(y, end + 1)))
    return out, swings


def _impact(v, want, x, y):
    """当たりのコマ。当たると画面がごく遅くなるので、速い振りが急に止まる所を、表のコマの近くで探す。空振りなら表のコマ"""
    c = [i for i in range(max(x + 2, want - 6), min(y - 2, want + 7)) if v[i - 1] > 12 and v[i] < 5 and v[i + 1] < 5]
    return min(c, key=lambda i: abs(i - want)) if c else min(want, y)


def _swing(o, name, n, x, y, h, f):
    v = o['speed']; s = h - 1
    while s > x and v[s] >= SLOW: s -= 1                             # 振り出し
    w = s
    while w > x and v[w - 1] < SLOW: w -= 1                          # 溜めの始め
    e = f
    while e < y and v[e + 1] >= SLOW: e += 1                         # 振り抜きの終わり
    g = e
    while g < y and v[g + 1] < SLOW: g += 1
    a = max(s, h - 5); pts = o['d'][list(range(a, h)) + [f]]
    nrm = np.linalg.svd(pts)[2][2]; dev = float(np.degrees(np.arcsin(np.clip(np.abs(pts @ nrm), 0, 1))).max())
    z = np.r_[v[max(s, h - 7):h], v[f:e + 1]]; pk = 0; low = min(z[0], 10.); top = 0.         # 速さの山。当たりの止めを抜いてつなぎ、山から半分以下へ落ちて、また上がったら2つ目
    for u in z:
        if top and u < top * .5: top = 0.; low = u
        low = min(low, u)
        if not top and u > max(20., low * 2): pk += 1; top = u
        elif top: top = max(top, u)
    return dict(clip=name, n=n + 1, start=x, end=y, hold=w, go=s, hit=h, after=f, stop=e, rest=g, plane=float(np.degrees(np.arccos(abs(nrm[1])))), dev=dev, peaks=pk)


def shots(w):
    """5つの場面: 溜めの深い所・振り出し・当たり・振り抜き・止め"""
    return {'溜め': (w['hold'] + w['go']) // 2, '振り出し': max(w['go'], w['hit'] - 2), '当たり': w['hit'], '振り抜き': (w['after'] + w['stop']) // 2, '止め': (w['stop'] + w['rest']) // 2}


FIELDS = [('剣の向き', 'az', 0), ('剣の上下', 'el', 0), ('腰', 'waist', 0), ('腹', 'torso', 0), ('胸', 'chest', 0), ('右ひじ', 'elbowR', 0), ('左ひじ', 'elbowL', 0)]


def holder(o, i):
    r, l = o['farR'][i] < .15, o['farL'][i] < .15
    return '両手' if r and l else '右手' if r else '左手' if l else 'なし'


def table(path, extra):
    o, W = read(path, extra); print('\n' + os.path.basename(path))
    for w in W:
        v = o['speed']; print('■ %s %d撃目  出だし→溜め %d  溜め %d  振り出し→当たり %d  振り抜き %d  止め %dコマ  一番速い1コマ %.0f度  斬る面の傾き %.0f度' % (
            w['clip'], w['n'], w['hold'] - w['start'], w['go'] - w['hold'], w['hit'] - w['go'], w['stop'] - w['after'], w['rest'] - w['stop'], v[w['go']:w['stop'] + 1].max(), w['plane']))
        for k, i in shots(w).items():
            print('   %-5s' % k, ' '.join('%s%4.0f' % (n, o[f][i]) for n, f, _ in FIELDS), '柄(右%.2f 上%.2f 前%.2f)' % tuple(o['grip'][i]), holder(o, i), '低い所%.2f' % o['low'][i])


def check(path, extra, arm):
    o, W = read(path, extra); bad = 0; print('\n%s  (腕: %s)' % (os.path.basename(path), '標準機' if arm == 'std' else 'ほかの機体')); most = 5 if arm == 'std' else 15
    for w in W:
        h, x, y = w['hit'], w['start'], w['end']; a, b = max(x, w['hold']), w['stop']; near = [h - 1, h, min(w['after'], y)]
        rows = [('当たりの右ひじ', max(o['elbowR'][i] for i in near), most, '度', 1), ('当たりの前腕と剣の開き', o['openR'][h], 10 if arm == 'std' else 20, '度', 0),
                ('斬る面からのずれ', w['dev'], 5, '度', 1), ('速さの山', w['peaks'], 1, '回', 1),
                ('振りかぶりで剣の真ん中が胸の手前へ', o['mid'][x if w['n'] == 1 else a:w['go'] + 1, 2].min(), 0, 'm', 1), ('剣の一番低い所', -o['low'][x:y + 1].min(), 0, 'm', 1),
                ('頭の横の傾き(当たり)', abs(o['roll'][h]), 15, '度', 0), ('関節の1コマの最大', o['joint'][a:b + 1].max(), 60, '度', 0)]
        res = []
        for n, val, lim, u, must in rows:
            ok = val <= lim + .5 * (u == '度'); must = must and not (n == '斬る面からのずれ' and val < 6.5); bad += (not ok) and must   # 了承済みの切り上げは5.5〜6度
            res.append('%s %s %.*f%s' % ('○' if ok else '×' if must else '注意', n, 2 if u == 'm' else 1 if u == '度' else 0, -val if n == '剣の一番低い所' else val, u))
        print('■ %s %d撃目: ' % (w['clip'], w['n']) + ' / '.join(res))
    print('×は %d 件。○だけでも了承ではない。後ろ・横・ゲームの画角の動画を見てから、ユーザーに見せる。' % bad); return bad


def pack(o, w):
    I = list(range(w['start'], min(w['end'], w['rest']) + 1)); r = lambda k, d=0: [round(float(o[k][i]), d) for i in I]
    return dict(clip=w['clip'], hit_number=w['n'], fps=60, frames={'溜めの始め': w['hold'] - I[0], '振り出し': w['go'] - I[0], '当たり': w['hit'] - I[0], '当たりの止めの後': w['after'] - I[0], '振り抜きの終わり': w['stop'] - I[0], '止めの終わり': w['rest'] - I[0]},
                plane_tilt=round(w['plane']), sword_azimuth=r('az'), sword_elevation=r('el'), waist_yaw=r('waist'), torso_yaw=r('torso'), chest_yaw=r('chest'), right_elbow=r('elbowR'), left_elbow=r('elbowL'),
                grip_from_chest_m=[[round(float(v), 2) for v in o['grip'][i]] for i in I], sword_speed=r('speed'), held_by=[holder(o, i) for i in I])


def compare(path, extra, to, clip):
    R = json.load(open(REF + to + '.json')); o, W = read(path, extra); W = [w for w in W if not clip or w['clip'] == clip]; q = R['frames']; T = [(q['溜めの始め'] + q['振り出し']) // 2, max(q['振り出し'], q['当たり'] - 2), q['当たり'], (q['当たりの止めの後'] + q['振り抜きの終わり']) // 2, (q['振り抜きの終わり'] + q['止めの終わり']) // 2]
    K = ['sword_azimuth', 'sword_elevation', 'waist_yaw', 'torso_yaw', 'chest_yaw', 'right_elbow', 'left_elbow']
    print('手本 %s: 溜め %d 振り出し→当たり %d 振り抜き %d 止め %dコマ  最高速 %d度' % (to, q['振り出し'] - q['溜めの始め'], q['当たり'] - q['振り出し'], q['振り抜きの終わり'] - q['当たりの止めの後'], q['止めの終わり'] - q['振り抜きの終わり'], max(R['sword_speed'])))
    for w in W:
        print('■ %s %d撃目: 溜め %d 振り出し→当たり %d 振り抜き %d 止め %dコマ  最高速 %.0f度   (今の値 / 手本との差)' % (w['clip'], w['n'], w['go'] - w['hold'], w['hit'] - w['go'], w['stop'] - w['after'], w['rest'] - w['stop'], o['speed'][w['go']:w['stop'] + 1].max()))
        for (k, i), t in zip(shots(w).items(), T):
            print('   %-5s' % k, ' '.join('%s%4.0f/%+4.0f' % (n, o[f][i], (o[f][i] - R[kk][t] + 180) % 360 - 180) for (n, f, _), kk in zip(FIELDS, K)), '持つ手 %s/%s' % (holder(o, i), R['held_by'][t]))


if __name__ == '__main__':
    A = sys.argv[1:]; opt = {'--arm': 'std', '--to': '袈裟斬り', '--clip': '', '--hit': ''}
    for k in opt:
        if k in A: i = A.index(k); opt[k] = A[i + 1]; del A[i:i + 2]
    extra = {s.split(':')[0]: [int(v) for v in s.split(':')[1].split(',')] for s in opt['--hit'].split() if s}
    if len(A) < 2: sys.exit(__doc__)
    if A[0] == 'table': [table(p, extra) for p in A[1:]]
    elif A[0] == 'check': sys.exit(1 if sum(check(p, extra, opt['--arm']) for p in A[1:]) else 0)
    elif A[0] == 'compare': compare(A[1], extra, opt['--to'], opt['--clip'])
    elif A[0] == 'save':
        o, W = read(A[1], extra); w = [w for w in W if w['clip'] == A[2] and w['n'] == int(A[3])][0]; os.makedirs(REF, exist_ok=True)
        D = {'about': A[5], **pack(o, w)}; open(REF + A[4] + '.json', 'w').write('{\n' + ',\n'.join(' %s: %s' % (json.dumps(k, ensure_ascii=False), json.dumps(v, ensure_ascii=False)) for k, v in D.items()) + '\n}\n'); print(REF + A[4] + '.json')

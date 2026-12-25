"""姿勢と動作。設計座標(u)での各節の変換を求める。Blenderには依存せずmathutilsだけを使う。"""
import math
from mathutils import Vector as V, Matrix as M, Quaternion as Q
from parts import NODES, W, PV, HN, HF, HO, DR, HP, SH, SK, HIP, KNEE, ANK, TB, TJ, LB, WL, SHD, ELB, WRI, LEGR, UAR, FAR, LT, LS, LU, LF, T
rad = math.radians
def rx(a): return M.Rotation(rad(a), 3, 'X')
def ry(a): return M.Rotation(rad(a), 3, 'Y')
def rz(a): return M.Rotation(rad(a), 3, 'Z')
I3 = M.Identity(3)
S = M.Diagonal((-1, 1, 1))
BODY = SH.copy()

# ---- 全節(左右)と人型の基準変換(世界)
ORDER, PARENT, PART, HW = ['Body'], {'Body': None}, {'Body': None}, {'Body': (BODY, I3)}
def add(n, parent, pos, rot, part, mir):
    ORDER.append(n); PARENT[n] = parent; PART[n] = (part, mir); HW[n] = (V(pos), rot)
FLAP_H = (W(119, 203, 513), rz(17) @ ry(78))
NOSE_TH = -279.0
NOSE_H = (W(0, 203, 552), rx(NOSE_TH))
ARM_H = math.degrees(math.atan2(TJ.z - TB.z, TJ.y - TB.y))          # 背骨アームの角度(人型)。後ろ向き水平=0
HPOS = {'Flap_L': FLAP_H, 'Nose': NOSE_H, 'TailBoom': (TB, rx(ARM_H)), 'WingLight_L': (WL + V((-8, 16, 4)), I3)}
for n, d in NODES.items():
    pos, rot = d['world'], d['rot']
    if n in HPOS: pos, rot = HPOS[n]
    add(n, d['parent'], pos, rot, d['part'], False)
    if n.endswith('_L'):
        par = d['parent']; par = par[:-2] + '_R' if par.endswith('_L') else par
        add(n[:-2] + '_R', par, S @ pos, S @ rot @ S, d['part'], True)
def local(wp, n):
    p, r = wp[n]; q = PARENT[n]
    if not q: return p.copy(), r.copy()
    pp, pr = wp[q]; i = pr.inverted(); return i @ (p - pp), i @ r
HL = {n: local(HW, n) for n in ORDER}        # 人型の局所変換

# ---- 飛行形態の目標(胸装甲を固定した座標)
def rows(x, y, z): return M((x, y, z)).transposed()
def aim(d, x):                                     # 局所-zをdへ、局所+xをx側へ
    z = -V(d).normalized(); x = V(x); x = (x - z * x.dot(z)).normalized(); return rows(x, z.cross(x), z)
ARMF = ((153, 86, 489), (110, 41, 470), (107, 152, 462))      # 飛行時の肩・肘・手首
FW = dict(HW)
def setf(n, pos, rot=None):
    pos = V(pos); rot = rot if rot is not None else HW[n][1]
    FW[n] = (pos, rot)
    if n.endswith('_L'): FW[n[:-2] + '_R'] = (S @ pos, S @ rot @ S)
def setl(n, dpos=(0, 0, 0), rot=None):            # 親の目標に対する局所差分で決める
    q = PARENT[n]; pp, pr = FW[q]; lp, lr = HL[n]
    setf(n, pp + pr @ (lp + V(dpos)), pr @ lr @ (rot if rot is not None else I3))
NOSE_FL = 5.5                                    # 飛行時の機首下げ(度)
setf('Nose', W(0, 103, 543), rx(NOSE_FL))          # 機首は胸の前板へ寝かせる
WP = rx(-2) @ rz(-3.5); wp = NODES['Wing_L']['world'] + V((-4, -8, -1))
setf('Wing_L', wp, WP)
def setw(n, pos, rot=I3): setf(n, wp + WP @ (V(pos) - NODES['Wing_L']['world']), WP @ rot)
setf('Hood', HO + V((0, 36, -13)), I3)             # 頭上の盛り上がりは後ろへずれて、背の稜線になる
setl('VentBar_L', (0, 14, -13)); setw('Flap_L', HF); setw('WingLight_L', WL)
setf('Drum_L', (94, 52, 518), WP)                  # 円盤は翼の裏の格納庫へ滑り込む
setf('RearPanel_L', HP + V((-3, -4, 9)), rz(12) @ rx(118))      # 後ろへ跳ね上げ、腿の付け根にかぶさる
setl('Collar', (0, -6, 1), rx(-38)); setl('Head', (0, 0, -6))
# 腕: 肩は翼の下のレールを後ろへ滑り、肘を畳んで翼の下に寝かせる
AS, AE, AW = V(ARMF[0]), V(ARMF[1]), V(ARMF[2])
AE = AS + (AE - AS).normalized() * LU; AW = AE + (AW - AE).normalized() * LF
AX = (AE - AS).cross(AW - AE).normalized(); AX = AX if AX.z < 0 else -AX      # 肘の蝶番の軸(ほぼ真下)
setf('Shoulder_L', AS, I3); setf('UpperArm_L', AS, aim(AE - AS, AX)); setf('Forearm_L', AE, aim(AW - AE, AX)); setf('Hand_L', AW, aim((.45, .9, .05), AX))
for k in '1234': setl(f'Finger{k}A_L', (0, 0, 0), ry(60)); setl(f'Finger{k}B_L', (0, 0, 0), ry(60))
setl('ThumbA_L', (0, 0, 0), ry(30)); setl('ThumbB_L', (0, 0, 0), ry(75))
FLIGHT_PITCH = -5.0

# ---- 変形。部品の大きさは一切変えず、蝶番(回転)と滑り台(平行移動)だけで動く。各動きの (開始, 終了)
ST = {'RearPanel': (.02, .20), 'VentBar': (.02, .20), 'Collar': (.06, .28), 'Head': (.04, .26), 'Flap': (.08, .44), 'Drum': (.30, .52), 'Wing': (.30, .60), 'Nose': (.22, .74), 'Hood': (.36, .60), 'WingLight': (.80, .95), 'Body': (.10, .60),
      'Shoulder': (.24, .62), 'UpperArm': (.20, .70), 'Forearm': (.14, .50), 'Hand': (.30, .66), 'Finger': (.16, .40), 'Thumb': (.16, .40),
      'waist': (.04, .24),                        # 腹の二段が胸の中へ伸縮で入る
      'arm': (.20, .70), 'pel': (.24, .74),       # 背骨アームが後ろへ振り上がり、腰がその先で寝る
      'hipx': (.04, .22), 'hip': (.08, .60), 'knee': (.08, .60), 'calf': (.12, .40), 'skirt': (.30, .72), 'foot': (.46, .80), 'toe': (.50, .82)}
def ease(x): x = max(0., min(1., x)); return x * x * x * (x * (6 * x - 15) + 10)
def base(n): b = n[:-2] if n[-2:] in ('_L', '_R') else n; return 'Finger' if b.startswith('Finger') else 'Thumb' if b.startswith('Thumb') else b
def at(n, k): a, b = ST[n]; return ease((k - a) / (b - a))
HX, HF_, HO_, HT_ = 10., 70., -9., 2.              # 股関節: 軸の伸び(u)・前振り・開き・ひねり
KN, KD = 160., V((0, 8, -4))                       # 膝: 折れ角・二重関節のずれ
CALF = V((0, 0, -86))                              # ふくらはぎの覆いが足首側へ滑る量
def face(u, n):                                     # 長手uと外向き法線nから回転を作る
    n = V(n).normalized(); u = V(u); u = (u - n * u.dot(n)).normalized(); return rows(u, n.cross(u), n)
SKC = V((0, 24, 30))                              # 腰装甲の付け根の滑り(腰から見て)
SKU, SKN = (.05, 1, -.12), (.3, 0, 1)             # 飛行時の長手と面の向き(世界)。腿の上にかぶさり、機関部の覆いになる
def skr(): return rx(-90) @ face(SKU, SKN) @ face(W(108, 168, 326) - W(45, 106, 437), (1, -.35, .35)).transposed()
FD, TC = (.04, .85, .5), -100.                      # 足裏(噴射口)の向き・前爪の折り
ELB_ = math.degrees(math.atan2(*(lambda q: (q.y, -q.z))(FW['UpperArm_L'][1].transposed() @ (AW - AE).normalized() * 1.))); ELB_ = ELB_ if ELB_ > 0 else ELB_ + 360
def slerp(a, b, t): return a.to_quaternion().slerp(b.to_quaternion(), t).to_matrix()
lerpm = slerp
def lower(w, k):
    """腹・背骨アーム・腰・脚。wは胸装甲より上の節の変換(世界)"""
    def put(n, p, r):
        w[n] = (p, r)
        if n.endswith('_L'): w[n[:-2] + '_R'] = (S @ p, S @ r @ S)
    def child(n, dp=V(), rot=I3, pre=I3): pp, pr = w[PARENT[n]]; lp, lr = HL[n]; put(n, pp + pr @ (lp + dp), pr @ pre @ lr @ rot)
    t = lambda n: at(n, k); q = t('waist'); child('Waist_A', V((0, 0, 44 * q))); child('Waist_B', V((0, 0, 14 * q)))
    sp, sr = w['Shell']; A = rx(ARM_H + (4 - ARM_H) * t('arm')); o = sp + sr @ (TB - SH); put('TailBoom', o, sr @ A)
    R_ = rx(90 * t('pel')); j = o + sr @ A @ V((0, LB, 0)); put('Pelvis', j - sr @ R_ @ (TJ - PV), sr @ R_)
    q = t('skirt'); child('Skirt_L', SKC * q, pre=slerp(I3, skr(), q))
    q = t('hip'); hp = w['Pelvis'][0] + w['Pelvis'][1] @ (HIP - PV + V((HX * t('hipx'), 0, 0)))
    rT = sr @ rx(-HF_ * q) @ ry(-HO_ * q) @ LEGR @ rz(HT_ * q); put('Thigh_L', hp, rT)
    q = t('knee'); rS = rT @ rx(KN * q); kp = hp + rT @ (V((0, 0, -LT)) + KD * q); put('Shin_L', kp, rS)
    child('Calf_L', CALF * t('calf')); rF = rS @ LEGR.transposed() @ rx(-(KN - HF_) * q * (1 - ease(q / .62))); put('Foot_L', kp + rS @ V((0, 0, -LS)), slerp(rF, sr @ aim(FD, (1, 0, 0)), t('foot')))      # 折り始めは足裏を水平に保ち、爪先を床へ当てない
    q = t('toe'); child('ToeC_L', rot=rx(TC * q)); child('ToeOut_L', rot=ry(-5 * q)); child('ToeIn_L', rot=ry(5 * q)); child('Heel_L', rot=rx(10 * q))
    return w
LOWER = {'Waist_A', 'Waist_B', 'TailBoom', 'Pelvis', 'Skirt', 'Thigh', 'Shin', 'Calf', 'Foot', 'ToeC', 'ToeOut', 'ToeIn', 'Heel'}
lower(FW, 1.)
FL = {n: local(FW, n) for n in ORDER}
UAM = aim((.25, -1, -.25), (1, 0, 0)); NBUMP = 32.                    # 機首の根元は背の盛り上がりの上を滑って前へ出る
def morph(n, k):
    """胸装甲より上の節の、人型(0)→飛行(1)の局所変換"""
    if base(n) not in ST: return HL[n][0].copy(), HL[n][1].copy()
    t = at(base(n), k); (hp, hr), (fp, fr) = HL[n], FL[n]
    if t <= 0: return hp.copy(), hr.copy()
    p = hp.lerp(fp, t)
    if n.startswith('Drum'): m = V((fp.x, fp.y, hp.z)); p = hp.lerp(m, t).lerp(m.lerp(fp, t), t)      # 翼の下を内へ滑ってから格納庫へ上がる
    if n.startswith('UpperArm'):             # 肘を前へ上げて縦に畳み、最後に寝かせる
        m = UAM if n.endswith('_L') else S @ UAM @ S; return p, slerp(slerp(hr, m, t), slerp(m, fr, t), t)
    if n == 'Nose': p.z += NBUMP * (1 - t) ** .45 * ease(t / .2); return p, rx(NOSE_TH + (NOSE_FL - NOSE_TH) * t)
    if n.startswith('Forearm'): return p, rx(ELB_ * t) @ slerp(hr, rx(-ELB_) @ fr, t)
    return p, slerp(hr, fr, t)
def morph_pose(k):
    w, L = {}, {}
    for n in ORDER:
        if base(n) in LOWER or n in LOWER: continue
        if n == 'Body': w[n] = (BODY.copy(), I3.copy()); continue
        if n == 'Thorax': p, r = HL[n]
        else: p, r = morph(n, k)
        q = w[PARENT[n]]; w[n] = (q[0] + q[1] @ p, q[1] @ r)
    lower(w, k); L = {n: local(w, n) for n in ORDER}
    L['Body'] = (BODY.copy(), rx(FLIGHT_PITCH * at('Body', k))); return L
def world(L):
    w = {}
    for n in ORDER:
        p, r = L[n]; q = PARENT[n]
        w[n] = (p.copy(), r.copy()) if not q else (w[q][0] + w[q][1] @ p, w[q][1] @ r)
    return w
def delta(L, n, rot=None, pos=None):
    p, r = L[n]; L[n] = (p + (V(pos) if pos else V()), r @ rot if rot is not None else r)
def both(L, b, rot=None, pos=None):
    delta(L, b + '_L', rot, pos)
    delta(L, b + '_R', S @ rot @ S if rot is not None else None, S @ V(pos) if pos else None)
def tail(L, a):                                    # 背骨アームを振る。先に付いた腰と脚も一緒に動く
    if abs(a) < 1e-6: return
    w = {'Shell': (V(), I3)}
    for n in ('Thorax', 'Waist_A', 'Waist_B', 'Pelvis'): p, r = L[n]; q = w[PARENT[n]]; w[n] = (q[0] + q[1] @ p, q[1] @ r)
    o = L['TailBoom'][0]; R_ = rx(a); L['TailBoom'] = (o, R_ @ L['TailBoom'][1]); p, r = w['Pelvis']; p, r = o + R_ @ (p - o), R_ @ r
    pp, pr = w['Waist_B']; i = pr.inverted(); L['Pelvis'] = (i @ (p - pp), i @ r)
def scales(L): return max(abs(r.col[i].length - 1) for _, r in L.values() for i in range(3))      # 拡縮が無いことの検査
SCALED = []                                        # 倍率が変わる節は無い(拡縮の禁止)
def split(r): return r, 1.

"""姿勢と動作。設計座標(u)での各節の変換を求める。Blenderには依存せずmathutilsだけを使う。"""
import math
from mathutils import Vector as V, Matrix as M, Quaternion as Q
from parts import NODES, W, PV, HN, HF, HO, DR, HP, SH, SK, HIP, KNEE, ANK, TB, WL, SHD, ELB, WRI, LEGR, UAR, FAR, LT, LS, LU, LF, T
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
HPOS = {'Flap_L': FLAP_H, 'Nose': NOSE_H, 'TailBoom': (TB + V((0, -134, -8)), I3), 'WingLight_L': (WL + V((-8, 16, 4)), I3)}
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
setl('VentBar_L', (0, 14, -13)); setf('TailBoom', TB + V((0, 0, -3)), I3); setw('Flap_L', HF); setw('WingLight_L', WL)
setw('Drum_L', W(104, 170, 526), I3 * .55)
setf('RearPanel_L', HP + V((-3, -4, 1)), rz(12) @ rx(82))      # 後ろへ跳ね上げ、脛の付け根にかぶさる
setf('Collar', NODES['Collar']['world'] + V((0, 0, 1)), rx(-50))
setf('Head', W(0, 108, 516), I3 * .7)
setf('Thorax', W(0, 122, 507), I3 * .66)
setf('Waist_A', W(0, 112, 514), I3 * .7); setf('Waist_B', W(0, 124, 514), I3 * .7)
setf('Pelvis', W(0, 140, 516), rx(90) * .7)         # 股間の盾が下を向き、下面の中央になる
# 脚: 腿を前へ上げて膝を折り、脛を機体の下で後ろへ流す。脛は外側の面が上を向き、そのまま機関部になる
KS, TS = .80, .45
RT = rx(-90) @ rz(-90); RK = 180.0
LEGF = rx(3) @ rz(-1)                                        # 後ろほど内へ寄せる
KF = W(33.5, 126, 501); AF = KF + LEGF @ V((0, LS * KS, 0))
setf('Thigh_L', KF + LEGF @ V((0, LT * TS, 0)), LEGF @ RT * TS); setf('Shin_L', KF, LEGF @ RT @ rx(RK) * KS)
FA = 128.0                                           # 足首を伸ばす角度。足裏の噴射口が後ろ上を向く
setf('Foot_L', AF + V((0, 2, -5)), rx(FA) @ rz(-9) * .95)
for n, p in (('ToeC_L', (0, -14, 5)), ('ToeOut_L', (1, -40, 4)), ('ToeIn_L', (-1, -40, 4)), ('Heel_L', (0, -40, 4))): setf(n, AF + V(p), I3 * .3)
def face(u, n, k=1.):                                # 長手uと外向き法線nから回転を作る
    n = V(n).normalized(); u = V(u); u = (u - n * u.dot(n)).normalized(); return rows(u, n.cross(u), n)
SKH = face(W(108, 168, 326) - W(45, 106, 437), (1, -.35, .35))
setf('Skirt_L', W(20, 64, 497), face((.42, 1, .0), (.12, -.1, -1)) @ SKH.inverted() * .8)      # 腰の装甲は下面の両脇になる
SPAR = rz(-45); ARM = .4                            # 腕は主翼の厚い稜線に沿って畳む
arm_b = SPAR @ rows((1, 0, 0), (0, 0, 1), (0, -1, 0)); arm_f = SPAR @ rows((1, 0, 0), (0, 0, -1), (0, 1, 0))
sp = lambda d, z=527: W(88, 150, z) + SPAR @ V((0, d, 0))
setw('Shoulder_L', sp(LU * ARM), I3 * ARM); setw('UpperArm_L', sp(LU * ARM), arm_f * ARM)
setw('Forearm_L', sp(0), arm_b @ rz(90) * ARM); setw('Hand_L', sp(LF * ARM - 4), arm_b @ rz(90) * ARM)
for k in '1234': setl(f'Finger{k}A_L', (0, 0, 0), ry(66)); setl(f'Finger{k}B_L', (0, 0, 0), ry(62))
setl('ThumbA_L', (0, 0, 0), ry(20)); setl('ThumbB_L', (0, 0, 0), ry(50))
FL = {n: local(FW, n) for n in ORDER}
FLIGHT_PITCH = -5.0

# ---- 変形の順序 (開始, 終了)。前面を開ける→脚腕を畳む→翼と機首→噴射口
def stage(n):
    b = n[:-2] if n[-2:] in ('_L', '_R') else n
    t = {'RearPanel': (.02, .20), 'Collar': (.10, .32), 'Head': (.04, .26), 'Thorax': (.16, .42), 'Waist_A': (.16, .46), 'Waist_B': (.16, .46), 'Pelvis': (.14, .52),
         'Skirt': (.18, .60), 'Thigh': (.12, .60), 'Shin': (.14, .52), 'Foot': (.44, .80), 'Shoulder': (.20, .50), 'UpperArm': (.16, .54), 'Forearm': (.26, .68),
         'Hand': (.30, .62), 'Flap': (.12, .50), 'Drum': (.30, .52), 'Wing': (.30, .60), 'TailBoom': (.60, .90), 'WingLight': (.80, .95), 'Nose': (.22, .74), 'Body': (.10, .60), 'Hood': (.44, .78), 'VentBar': (.02, .20)}
    if b in t: return t[b]
    if b.startswith('Toe') or b == 'Heel': return (.40, .66)
    return (.20, .44)                          # 指
FOLD = -180                                   # 前腕を畳む向き。翼の上へ飛び出さない側
def ease(x): x = max(0., min(1., x)); return x * x * x * (x * (6 * x - 15) + 10)
SHR = 1.6
OUT = 14.
TWIST = (.42, .70)                              # 腿のひねり。膝を縦に畳み終えてから回すと、脛が横へ振れない
def split(r): s = r.col[0].length; return r * (1 / s), s        # 回転と等倍率(収納のための縮小)に分ける
def slerp(a, b, t):
    (a, x), (b, y) = split(a), split(b); u = 1 - (1 - t) ** SHR if y < x else t ** SHR      # 縮む時は早めに、戻る時は遅めに
    return a.to_quaternion().slerp(b.to_quaternion(), t).to_matrix() * (x * (y / x) ** u)
def morph(n, k):
    """人型(0)→飛行(1)の局所変換"""
    a, b = stage(n); t = ease((k - a) / (b - a)); (hp, hr), (fp, fr) = HL[n], FL[n]
    p = hp.lerp(fp, t)
    if t <= 0: return hp.copy(), hr.copy()
    if n == 'Nose':
        p.z += 10 * math.sin(math.pi * t); return p, rx(NOSE_TH + (NOSE_FL - NOSE_TH) * t)
    if n.startswith('Forearm') and FOLD: return p, rx(-FOLD * t) @ slerp(hr, rx(FOLD) @ fr, t)
    if n.startswith('Shin'):                 # 膝の軸だけで折る
        s0, s1 = split(hr)[1], split(fr)[1]; return p, rx(RK * t) * (s0 * (s1 / s0) ** t)
    return p, slerp(hr, fr, t)
def shell_path(n, k):
    """胸装甲から見た経路で決める節: 腿・足・腰の装甲"""
    a, b = stage(n); t = ease((k - a) / (b - a)); (hp, hr), (fp, fr) = HW[n], FW[n]
    if n.startswith('Thigh'):
        m = n.endswith('_R'); h, f, lf = (S @ hr @ S, S @ fr @ S, S @ LEGF @ S) if m else (hr, fr, LEGF); s1 = split(fr)[1]
        tw = ease((k - TWIST[0]) / (TWIST[1] - TWIST[0])); q = slerp(I3, LEGF, t) @ rx(-90 * t) @ rz(-90 * tw) @ slerp(split(h)[0], I3, t) * (s1 ** (1 - (1 - t) ** SHR))
        o = V((OUT * math.sin(math.pi * tw) * (-1 if m else 1), 0, 0)); return hp.lerp(fp, t) + o, (S @ q @ S if m else q)
    return hp.lerp(fp, t), slerp(hr, fr, t)
def morph_pose(k):
    L = {n: morph(n, k) for n in ORDER}
    w = {}
    for n in ORDER:                          # 経路を胸装甲基準で決めた節は、親の姿勢から局所値へ戻す
        p, r = L[n]; q = PARENT[n]
        if n.startswith('Thigh') and k > stage(n)[0]:      # ひねる間は左右の脚が触れないよう少し開く
            W_ = shell_path(n, k); pp, pr = w[q]; i = pr.inverted(); L[n] = p, r = i @ (W_[0] - pp), i @ W_[1]
        w[n] = (p, r) if not q else (w[q][0] + w[q][1] @ p, w[q][1] @ r)
    a, b = stage('Body'); t = ease((k - a) / (b - a))
    L['Body'] = (BODY.copy(), rx(FLIGHT_PITCH * t)); return L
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

# 収納で倍率が変わる節(全ての動作に倍率トラックを持たせる)
SCALED = [n for n in ORDER if abs(split(HL[n][1])[1] - 1) > 1e-4 or abs(split(FL[n][1])[1] - 1) > 1e-4]

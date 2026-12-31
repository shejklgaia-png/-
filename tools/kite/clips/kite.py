"""KITE: a delta-wing machine knight, 3.6 m. The chest (Body) is the root and the pelvis hangs below it, legs and arms are IK,
and the whole machine folds into an aircraft whose long axis is the chest's front. Hover, not dance: tilt first, then move, brake, settle.
Controls are key lists; anything not given stays in the rest stance (HOVER or GROUND). Positions are metres in the frame of the travelling root."""
from shop import *
ORIG = SP+'/orig/KITE.glb'; OUT = SP+'/out/KITE.glb'
BODY0 = np.array([0, 3.23865, 0]); I4 = np.array([0, 0, 0, 1.])
HOVER = dict(hip=(0, 2.86, -.05), pel=(-8, 6, 0), chest=(-14, 11, 0), footL=(.36, 1.02, .14), footR=(-.33, .66, -.34), ankL=(14, 0, 0), ankR=(24, 0, 0), solL=(0, 0, 0), solR=(0, 0, 0), gndL=0., gndR=0., kneeL=(.20, 0, 1), kneeR=(-.24, 0, 1),
    handL=(.97, 2.12, .20), handR=(.99, 2.13, -.20), palmL=(-10, 0, 0), palmR=(-10, 0, 0), elbL=(.6, -.2, -1), elbR=(.7, -.2, -1), gripL=.24, gripR=.34, armL=0., armR=0., tipL=(0, 1, 2.), tipR=(0, 1, 2.), wingL=(0, 0, 0), wingR=(0, 0, 0), flapL=3., flapR=3., clawL=10., clawR=10.,
    spin=0., tw=0., body=(0, 3.4, 0), bodyw=0., legL=(.36, 1.0, .1), legR=(-.33, .62, -.3), carL=0., carR=0., look=(0, 1.35, 5.0), gaze=1., fold=0., fly=(0, 3.4, 0, 0, 0, 0), glide=-1.)
GROUND = dict(HOVER, hip=(-.02, 2.33, -.03), pel=(-12, 7, 0), chest=(-19, 12, 0), footL=(.50, .299, .36), footR=(-.52, .299, -.44), solL=(4, 0, 0), solR=(-26, 0, 0), gndL=1., gndR=1., kneeL=(.25, 0, 1), kneeR=(-.45, 0, 1), handL=(.97, 2.12, .22), handR=(1.00, 2.10, -.16), clawL=0., clawR=0., flapL=0., flapR=0.)
class _Fold:
    """The machine's own hinge path, sampled from its first transformation (0 = knight, 2 = aircraft)."""
    def __init__(s, r):
        n = 241; s.n = n; T = np.linspace(0, 1.9999, n); s.q = {}; s.p = {}; s.a = {}
        P = [clip_pose(r, 'Transform', t) for t in T]
        for i in range(r.n):
            if r.name[i] in ('KITE', 'Body') or i not in P[0][0]: continue
            q = np.array([x[0].get(i, r.q0[i]) for x in P]); p = np.array([x[1].get(i, r.t0[i]) for x in P])
            for k in range(1, n):
                if np.dot(q[k], q[k-1]) < 0: q[k] = -q[k]
            s.q[i] = q; s.p[i] = p; m = np.degrees(2*np.arccos(np.clip(np.abs(q@q[0]), 0, 1))); m = np.maximum(m/max(m.max(), 1.), np.linalg.norm(p-p[0], axis=1)/max(np.linalg.norm(p-p[0], axis=1).max(), .02)); on = np.nonzero(m > .03)[0]; off = np.nonzero(m < .97)[0]
            s.a[i] = (T[on[0]], T[min(off[-1]+1, n-1)]) if len(on) and m.max() > .9 else (.25, 1.15)
    def at(s, D, i, tau): u = np.clip(tau/1.9999*(s.n-1), 0, s.n-1); k = np.minimum(u.astype(int), s.n-2); f = u-k; return (slerp(D[i][k], D[i][k+1], f) if D is s.q else D[i][k]*(1-f)[:, None]+D[i][k+1]*f[:, None])
    def done(s, i, tau): a, b = s.a[i]; x = np.clip((tau-a)/max(b-a, .1), 0, 1); return x*x*(3-2*x)
FOLD = None
def _keys(A, given, base, end):
    if given is None: given = []
    if isinstance(given, np.ndarray): return given
    if not isinstance(given, list): given = [(0, given)]; return A.k(given)
    if A.loop: return A.k(given or [(0, base)])
    K = list(given)
    if not K or K[0][0] > 1e-6: K = [(0, base)]+K
    if K[-1][0] < A.T-1e-6: K = K+[(A.T, end)]
    return A.k([(k[0], np.atleast_1d(np.asarray(k[1], float)), *k[2:]) for k in K])
def reach(A, joint, target, length, a=.92, m=.992):
    """A limb never snaps straight: the last few percent are approached softly."""
    H = A.W(joint)[0]; v = target-H; D = np.linalg.norm(v, axis=1); r = D/length; q = np.where(r > a, a+(m-a)*(1-np.exp(-(np.maximum(r, a)-a)/(m-a))), r); return H+v*(q/np.maximum(r, 1e-9))[:, None], float((D-q*length).max())
def under(A, s, H, e, BQ):
    """The arm hangs under its shoulder armour: hand and elbow never rise above the shoulder line (seen from the chest). Bend the body instead."""
    top = getattr(A, 'armtop', 0.); S0 = A.W('UpperArm_'+s)[0]; v = qrot(qinv(BQ), H-S0); r = np.linalg.norm(v, axis=1); flat = np.linalg.norm(v[:, [0, 2]], axis=1); el = np.degrees(np.arctan2(v[:, 1], flat)); lim = np.where(el > top-8, top-8*np.exp(-(el-(top-8))/8), el)
    m = 1 if s == 'L' else -1; w = np.radians(lim); u = v[:, [0, 2]]/np.maximum(flat, 1e-6)[:, None]; over = np.clip((el-55)/30, 0, 1)[:, None]; u = unit(np.concatenate([u*(1-over)+np.array([[m, 0.]])*over, 0*u[:, :1]], 1))[:, :2]
    v2 = np.stack([u[:, 0]*np.cos(w), np.sin(w), u[:, 1]*np.cos(w)], 1)*r[:, None]; e = np.array(e); e[:, 1] = np.minimum(e[:, 1], -.05); return S0+qrot(BQ, v2), e
def lash(A, V, s, keys, on):
    """腕をムチとして振る。keys: (秒, (上腕の上下, 上腕の前後, 前腕の上下, 前腕の前後)) 胸から見た度。0,0 = 真横へ水平、前後は + が前。on: 効かせる重み。
    ひじの曲がりは2つの向きの差。引く時は上腕だけが後ろ、前腕は前。振る時は上腕が先、前腕が後ろへ残り、当たる瞬間に同じ向き。"""
    k0 = getattr(A, 'k0', A.k); k = np.radians(k0(keys)); d = lambda e, z: np.stack([np.cos(e)*np.cos(z), np.sin(e), np.cos(e)*np.sin(z)], 1); u, f = d(k[:, 0], k[:, 1]), d(k[:, 2], k[:, 3]); w = np.clip(k0(on), 0, 1)
    H = np.array([.741, 3.077, -.143])+.392*u+.667*f; e = u-f; n = np.linalg.norm(e, axis=1); good = np.where(n > .16)[0]; e = unit(e+1e-9)          # まっすぐな間は、前後のひじの向きをつなぐ
    e = np.stack([np.interp(np.arange(A.F), good, e[good, i]) for i in range(3)], 1)
    V['hand'+s] = V['hand'+s]*(1-w)+H*w; V['elb'+s] = unit(np.asarray(V['elb'+s], float))*(1-w)+unit(e)*w; A.flex = getattr(A, 'flex', {}); A.flex[s] = np.degrees(np.arccos(np.clip((u*f).sum(1), -1, 1)))
def pose(A, start=HOVER, end=None, **c):
    global FOLD
    A.floor = getattr(A, 'floor', 0.)
    r = A.r; end = end or start; F = A.F
    if FOLD is None: FOLD = _Fold(r)
    bad = set(c)-set(HOVER); assert not bad, bad
    V = {n: _keys(A, c.get(n), start[n], end[n]) for n in HOVER}; A.V = V; E = lambda n: qyxz(V[n][:, 0], V[n][:, 1], V[n][:, 2])
    for s, (keys, on) in getattr(A, 'whip', {}).items(): lash(A, V, s, keys, on)
    # torso: the chest is the parent, so place it where the hips come out right
    SP_ = qaxis([0, 1, 0], V['spin'][:, 0]); C = qmul(E('chest'), qaxis([0, 1, 0], V['spin'][:, 0]+V['tw'][:, 0])); PL = qmul(E('pel'), SP_); D = qmul(qinv(C), PL); D = np.where(D[:, 3:4] < 0, -D, D)
    A.put('Body', np.zeros((F, 3))); A.w('Body', C)
    for j, sh in (('Thorax', .22), ('Waist_A', .24), ('Waist_B', .26), ('Pelvis', .28)): A.d(j, slerp(np.broadcast_to(I4, D.shape), D, sh))
    b = np.clip(V['bodyw'], 0, 1); A.put('Body', (V['hip']-A.W('Pelvis')[0])*(1-b)+V['body']*b); HP, HQ = A.W('Pelvis')[0], A.getw('Pelvis'); HIP0 = r.P0[r.i('Pelvis')]
    for s in 'LR':
        m = 1 if s == 'L' else -1; g = np.clip(V['gnd'+s], 0, 1); th, sh, ft = 'Thigh_'+s, 'Shin_'+s, 'Foot_'+s
        c = np.clip(V['car'+s], 0, 1); T = V['foot'+s]*(1-c)+(HP+qrot(HQ, V['leg'+s]-HIP0))*c; a = V['ank'+s]; flat = E('sol'+s); cl = V['claw'+s][:, 0]
        A.d('ToeC_'+s, qaxis([1, 0, 0], cl)); A.d('ToeIn_'+s, qaxis([0, 0, 1], -m*cl*.5)); A.d('ToeOut_'+s, qaxis([0, 0, 1], m*cl*.5)); A.d('Heel_'+s, qaxis([1, 0, 0], -cl*.9)); lift = np.zeros(F); n0 = len(A.notes)
        for k in range(4):                                 # the sole is solved, looked at, and raised out of the floor where the ankle asks for too much
            del A.notes[n0:]; T2, short = reach(A, th, T+np.stack([0*lift, lift, 0*lift], 1), 2.2155, .985 if hasattr(A, 'legmax') else .92, getattr(A, 'legmax', .992))
            if short > .16: A.notes.append(f'脚{s}: 届かない {short:.2f}m @{A.t[int(np.argmax(np.linalg.norm(T-A.W(th)[0], axis=1)))]:.2f}')
            A.limb(th, sh, ft, T2, qrot(PL, V['knee'+s]), (0, 0, 1), name='脚'+s); air = qmul(A.getw(sh), qyxz(m*a[:, 1], a[:, 0], m*a[:, 2])); A.w(ft, slerp(air, flat, g[:, 0])); dig = np.maximum(-sole(A, s)-.012, 0)
            if A.floor is None or dig.max() < .004: break
            lift = lift+dig
        u0 = unit(r.P0[r.i(sh)]-r.P0[r.i(th)]); sw = qrot(A.getd(th), np.broadcast_to(u0, (F, 3))); an = np.degrees(np.arccos(np.clip(sw@u0, -1, 1))); v = ease(A, unit(np.cross(u0, sw)+np.array([1e-6, 0, 0]))*(40*np.tanh(.5*an/40))[:, None], 2.2); A.d('Skirt_'+s, qaxis(unit(v+np.array([1e-9, 0, 0])), np.linalg.norm(v, axis=1)))
        # arms: the hand is carried by the chest, unless arm = 1 gives it a place of its own
        BP, BQ = A.W('Body')[0], A.getw('Body'); h = V['hand'+s]*np.array([m, 1, 1.]); H = BP+qrot(BQ, h-BODY0); w = np.clip(V['arm'+s], 0, 1); H = H*(1-w)+V['tip'+s]*w; e = V['elb'+s]*np.array([m, 1, 1.]); H, e = under(A, s, H, e, BQ); H, short = reach(A, 'UpperArm_'+s, H, 1.0665, getattr(A, 'armsoft', .95), getattr(A, 'armmax', .995))
        A.limb('UpperArm_'+s, 'Forearm_'+s, 'Hand_'+s, H, qrot(BQ, e), (0, 0, -1), name='腕'+s); p = V['palm'+s]; A.d('Hand_'+s, qyxz(m*p[:, 0], p[:, 1], m*p[:, 2])); grip(A, s, V['grip'+s][:, 0])
        w = V['wing'+s]; A.d('Wing_'+s, qmul(qaxis([0, 0, 1], m*w[:, 0]), qmul(qaxis([0, 1, 0], -m*w[:, 1]), qaxis([1, 0, 0], w[:, 2]))))
        A.d('Flap_'+s, qaxis(unit([.145, -m*.18, m*.973]), V['flap'+s][:, 0]))
    # the head keeps the target; the visor sits deep under the hood, so it turns little
    P, Q = A.W('Head'); B = A.getw('Shell'); v = qrot(qinv(B), unit(V['look']-P)); y = np.degrees(np.arctan2(v[:, 0], np.maximum(v[:, 2], .15))); p = -np.degrees(np.arcsin(np.clip(v[:, 1], -1, 1))); g = V['gaze'][:, 0]; hm = getattr(A, 'headmax', 30.); A.d('Head', qyxz(hm*np.tanh(y/hm)*g, 20*np.tanh(p/20)*g, 0*g))
    A.legpts = None
def ease(A, v, sig):
    """A hanging plate has weight: gaussian over sig frames."""
    n = int(sig*3+1); k = np.exp(-.5*(np.arange(-n, n+1)/sig)**2); k /= k.sum(); p = np.concatenate([v[-n-1:-1], v, v[1:n+1]]) if A.loop else np.concatenate([np.repeat(v[:1], n, 0), v, np.repeat(v[-1:], n, 0)]); return np.stack([np.convolve(p[:, i], k, 'valid') for i in range(v.shape[1])], 1)
_SOLE = {}
def sole(A, s):
    """Height of the lowest point of a foot."""
    r = A.r; lo = np.full(A.F, 9.)
    for j in ('Foot_', 'ToeC_', 'ToeIn_', 'ToeOut_', 'Heel_'):
        i = r.i(j+s)
        if i not in _SOLE: v = r.rigid_points()[i]; _SOLE[i] = v[np.unique(np.concatenate([np.argsort(v@u)[-3:] for u in np.array(np.meshgrid([-1, 0, 1], [-1, 0, 1], [-1, 0, 1])).reshape(3, -1).T if np.any(u)]))]
        P, Q = A.W(i); R = matq(Q); lo = np.minimum(lo, (np.einsum('fk,nk->fn', R[:, 1, :], _SOLE[i]*r.S0[i])+P[:, 1:2]).min(1))
    return lo
def grip(A, s, g):
    m = 1 if s == 'L' else -1
    for n in '1234':
        for ab, k in (('A', 62), ('B', 66)): A.d(f'Finger{n}{ab}_{s}', qaxis([0, m*.02, -m], k*g*(1+.05*(int(n)-2))))
    A.d('ThumbA_'+s, qaxis([0, -m*.298, -m*.955], 34*g)); A.d('ThumbB_'+s, qaxis([0, -m*.098, -m*.995], 60*g))
def polar(A, keys, base, end, centre=(0, 0)):
    """A foot that swings round the body: keys (t, bearing in degrees (left +, 0 = straight ahead), radius, height). base/end: plain places at both ends."""
    c = lambda p, near: (lambda b: (b+360*round((near-b)/360), math.hypot(p[0]-centre[0], p[2]-centre[1]), p[1]))(math.degrees(math.atan2(p[0]-centre[0], p[2]-centre[1])))
    K = [(0, c(base, keys[0][1]))]+[(k[0], tuple(k[1:4]), *k[4:]) for k in keys]+[(A.T, c(end, keys[-1][1]))]; v = A.k(K); a = np.radians(v[:, 0]); return np.stack([centre[0]+v[:, 1]*np.sin(a), v[:, 2], centre[1]+v[:, 1]*np.cos(a)], 1)
def turned(A, yaw, keys, base):
    """Places that turn with the machine: keys in its own frame, yaw (F,) degrees."""
    return qrot(qaxis([0, 1, 0], yaw), A.k([(k[0], np.asarray(k[1], float), *k[2:]) for k in keys]))
def blend(A, P, Q, keys):
    """Path P at weight 0, path Q at weight 1."""
    w = A.k(keys); return np.asarray(P)*(1-w)+np.asarray(Q)*w
def finish(A, trail=True):
    """Follow-through of the hanging wing panels, then the fold and the flight path."""
    r = A.r; V = A.V; tau = V['fold'][:, 0]
    if trail:
        for s in 'LR':
            m = 1 if s == 'L' else -1; A.trail('Flap_'+s, (m*1.004, 1.981, -1.256), freq=2.0, damp=1.0, drag=.55, limit=9.0)
        A.trail('Nose', (0, 2.258, -.695), freq=2.6, damp=1.0, drag=.5, limit=2.5)
    if tau.max() > 1e-4:
        for i in FOLD.q:
            free = getattr(A, 'free', {}).get(r.name[i]); part = tau if free is None else tau*(1-free)          # a part that stays out while the rest folds
            s = FOLD.done(i, part); q = np.broadcast_to(A.rot.get(i, r.q0[i]), (A.F, 4)); d = qmul(q, qinv(r.q0[i])); d = np.where(d[:, 3:4] < 0, -d, d); A.rot[i] = qnorm(qmul(slerp(np.broadcast_to(I4, d.shape), d, 1-s), FOLD.at(FOLD.q, i, part)))
            if np.ptp(FOLD.p[i], axis=0).max() > 1e-4: A.pos[i] = np.asarray(FOLD.at(FOLD.p, i, part), float)
        g = V['glide'][:, 0]; w = np.where(g < 0, np.clip((tau-.35)/.9, 0, 1), g); w = w*w*(3-2*w); f = V['fly']; i = r.i('Body'); P, Q = A.W('Body'); P2 = f[:, :3]; Q2 = qmul(qyxz(f[:, 3], f[:, 4], f[:, 5]), r.Q0[i]); A.put('Body', P*(1-w)[:, None]+P2*w[:, None]); A.w('Body', qmul(slerp(Q, Q2, w), qinv(r.Q0[i])))
    return A
def write_every(src, out, clips, rtol=.05, ptol=.0005, keep=False):
    """Every joint gets a rotation in every clip, and every joint that slides in the fold gets a place too:
    a player that finds a track in one clip and not in the next would otherwise show the wrong pose."""
    g = Glb(src); new = []; slide = {i for i, p in FOLD.p.items() if np.ptp(p, axis=0).max() > 1e-4}
    for name, (A, ex) in clips.items():
        if A.loop: A.close()
        r = A.r; an = {'name': name, 'samplers': [], 'channels': []}; cache = {}
        def add(i, v, quat):
            k = reduce_keys(A.t, v, math.radians(rtol) if quat else ptol, quat)
            if not k[1:-1].any() and np.abs(v[-1]-v[0]).max() < 1e-7: k[-1] = False
            ts = A.t[k]; key = tuple(np.round(ts, 6))
            if key not in cache: cache[key] = g.put(ts, 'SCALAR')
            an['samplers'].append({'input': cache[key], 'output': g.put(v[k], 'VEC4' if quat else 'VEC3'), 'interpolation': 'LINEAR'}); an['channels'].append({'sampler': len(an['samplers'])-1, 'target': {'node': i, 'path': 'rotation' if quat else 'translation'}})
        for i in r.order:
            if r.name[i] == 'KITE': continue
            q = qnorm(np.broadcast_to(A.rot.get(i, r.q0[i]), (A.F, 4))).copy()
            for f in range(1, len(q)):
                if np.dot(q[f], q[f-1]) < 0: q[f] = -q[f]
            add(i, q, True)
            if i in slide or i in A.pos: add(i, np.broadcast_to(A.pos.get(i, r.t0[i]), (A.F, 3)).astype(float)-(np.stack([0*A.up, A.up, 0*A.up], 1) if r.name[i] == 'Body' else 0), False)
        if ex: an['extras'] = ex
        new.append(an)
    g.j['animations'] = ([a for a in g.j['animations'] if a['name'] not in clips] if keep else [])+new; g.save(out)
def rows(A):
    """[s, left, up, ahead, left turn deg], thinned."""
    v = np.stack([A.root[:, 0], A.up, A.root[:, 1], A.root[:, 2]/57.3], 1); q = np.concatenate([v[:, :3], v[:, 3:]], 1); keep = reduce_keys(A.t, q[:, :3], .004, False) | reduce_keys(A.t, np.stack([q[:, 3]]*3, 1), .004, False)
    return [[round(float(t), 4), round(float(a), 4), round(float(u), 4), round(float(b), 4), round(float(y)*57.3, 3)] for t, (a, u, b, y) in zip(A.t[keep], q[keep])]
class KiteShop(Shop):
    """A.ride: travel [left, ahead, left turn deg]; the pose is written in the travelling frame, so nothing is subtracted.
    A.up: how far the whole machine is carried above its stance; taken out of the pose and handed over with the travel."""
    def build(s, name):
        A = Shop.build(s, name); ride = getattr(A, 'ride', None); up = getattr(A, 'up', None); A.up = np.zeros(A.F) if up is None else np.asarray(up, float).reshape(-1)
        if ride is not None or up is not None:
            A.root = np.zeros((A.F, 3)) if ride is None else ride; A.ex = {'travel': rows(A)}
        return A
    def main(s, argv=None):
        argv = sys.argv[1:] if argv is None else argv; names = argv[0].split(',') if argv and argv[0] != 'all' else list(s.clips); done = {}
        for n in names: A = s.build(n); done[n] = (A, A.ex); print(n, f'{A.T:.2f}s', *A.notes, sep='\n   '); check.floor(A); check.smooth(A, s.skip)
        write_every(s.src, s.out, done); print(os.path.getsize(s.out)//1024, 'KB', len(done), 'clips'); return done
    def show(s, name, ts, out, views=None, size=9, c=(0, 2.6, 0), px=360, cols=6, stand=None, **k):
        A = s.build(name); r = A.root if A.root is not None else np.zeros((A.F, 3)); f = [min(int(round(t*60)), A.F-1) for t in ts]; film.film(s.out, name.replace('-loop', ''), ts, out, views=views or (film.GAME, 'side'), size=size, c=c, px=px, cols=cols, root=[[r[i, 0], A.up[i], r[i, 1], r[i, 2]] for i in f], stand=stand, **k)
    def world(s, A, j, local=(0, 0, 0)):
        """World path (travel included) of a point given in the joint's own space."""
        P, Q = A.W(j); p = P+qrot(Q, np.broadcast_to(np.asarray(local, float), (A.F, 3)))
        if A.root is None: return p
        return qrot(qaxis([0, 1, 0], A.root[:, 2]), p)+np.stack([A.root[:, 0], np.zeros(A.F), A.root[:, 1]], 1)
# the points that strike, in the joints' own space (measured on the meshes)
TIPS = {'body': ('Shell', (0, 0, 0)), 'nose': ('Nose', (0, -.262063, 1.152235)), 'wing_l': ('Wing_L', (1.446549, .136438, -1.305969)), 'wing_r': ('Wing_R', (-1.446549, .136438, -1.305969)), 'foot_l': ('ToeC_L', (.094808, -.193719, .516384)), 'foot_r': ('ToeC_R', (-.094808, -.193719, .516384)),
    'knee_l': ('Shin_L', (0, 0, 0)), 'knee_r': ('Shin_R', (0, 0, 0)), 'hand_l': ('Finger2B_L', (0, 0, 0)), 'hand_r': ('Finger2B_R', (0, 0, 0)), 'palm_r': ('Hand_R', (0, 0, 0)), 'elbow_l': ('Forearm_L', (0, 0, 0)), 'elbow_r': ('Forearm_R', (0, 0, 0)), 'heel_l': ('Heel_L', (0, 0, 0)), 'heel_r': ('Heel_R', (0, 0, 0)), 'hood': ('Hood', (0, -.12, .60)), 'hip': ('Pelvis', (0, 0, 0)), 'root_l': ('Wing_L', (0, 0, 0)), 'root_r': ('Wing_R', (0, 0, 0))}
def tip(S, A, key): return S.world(A, *TIPS[key])
def segs(S, A, *pairs): return [(tip(S, A, a), tip(S, A, b)) for a, b in pairs]

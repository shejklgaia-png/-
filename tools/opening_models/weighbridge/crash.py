"""The reclaimer drives through the roof. Small-step position dynamics with
yielding steel, breaking joints and the machine's own shape; one pass, baked.
Usage: crash.py OUT.npz [seconds]"""
import sys, os, json, gzip, math, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, numba as nb
from scipy import ndimage
from shape import *

FPS, SUB, SPEED = 30, 120, 2.3264
STOP = -5.1                                # it never slows while the film is on it
START_Z = -18.30                          # the machine's root on frame 0
rng = np.random.default_rng(3)

# --- the machine --------------------------------------------------------------------
def load_machine():
    d = json.load(gzip.open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'machine.json.gz'))); parts, pose = {}, {}
    for r in d:
        B, o = np.array(r[2:11]).reshape(3,3), np.array(r[11:14]); pose.setdefault(r[1], {})[r[0]] = (B, o)
        if r[0] == 50.75: parts[r[1]] = np.array(r[14]).reshape(-1,3,3)
    return parts, pose
FLIP = np.array([-1.,1.,-1.])              # model -Z is the world's +Z
def grid_of(parts, pose, h=.05):
    lo, hi = np.array([-2.6,-.1,-3.4]), np.array([2.6,4.6,4.6]); n = np.ceil((hi-lo)/h).astype(int)+1; occ = np.zeros(n, bool)
    for k, t in parts.items():
        body = k.startswith('Reclaimer/') and not any(w in k for w in ('Wing','Crane','Roller','Platen','Optic','Amber','Drive'))
        if not body: continue
        B, o = pose[k][50.75]; v = (t.reshape(-1,3)@B+o)*FLIP; v = v.reshape(-1,3,3)
        a, b, c = v[:,0], v[:,1], v[:,2]; L = np.maximum(np.linalg.norm(b-a,axis=1), np.linalg.norm(c-a,axis=1)); m = np.ceil(L/(h*.45)).astype(int)+1
        for q in np.unique(m):
            s = m == q; u, w = np.meshgrid(np.linspace(0,1,q+1), np.linspace(0,1,q+1)); f = u+w <= 1.0001; u, w = u[f], w[f]
            p = a[s][:,None]+(b-a)[s][:,None]*u[None,:,None]+(c-a)[s][:,None]*w[None,:,None]
            i = np.round((p.reshape(-1,3)-lo)/h).astype(int); ok = ((i >= 0)&(i < n)).all(1); i = i[ok]; occ[i[:,0],i[:,1],i[:,2]] = True
    dist = ndimage.distance_transform_edt(~occ)*h
    return lo, h, dist.astype(np.float32), occ
def boxes(parts, pose):
    """The moving parts as oriented boxes: rest box and pose at five instants."""
    out = []; names = {}
    for k in parts:
        g = '/'.join(k.split('/')[:-1]); g = g.split('/Finger')[0]
        if any(w in g for w in ('Wing','Platen','Optic')): names.setdefault(g, []).append(k)
    for g, ks in names.items():
        # one frame for the group: that of its first part
        B0, o0 = pose[ks[0]][50.75]; P = []
        for k in ks: B, o = pose[k][50.75]; P.append((parts[k].reshape(-1,3)@B+o-o0)@np.linalg.inv(B0))
        P = np.concatenate(P); lo, hi = P.min(0), P.max(0); key = []
        for t in (50.75,51.0,51.2,53.0,57.0):
            B, o = pose[ks[0]][t]; U, _, Vt = np.linalg.svd(B); key.append((U@Vt, o+((lo+hi)/2)@B))
        out.append((g, (hi-lo)/2, key))
    return out
def box_pose(b, u):
    """u: 0..4 between the instants; world axes, relative to the root."""
    i = min(int(u), 3); f = u-i; (A, a), (B, c) = b[2][i], b[2][i+1]; R = A*(1-f)+B*f; U, _, Vt = np.linalg.svd(R)
    return (U@Vt)*FLIP, (a*(1-f)+c*f)*FLIP

# --- the steel ----------------------------------------------------------------------
P, M, RAD, KIND = [], [], [], []           # kind: 0 sheet, 1 member, 2 prop, 3 chip
E_i, E_j, E_a, E_y, E_lo, E_hi, E_brk, E_tag = [], [], [], [], [], [], [], []
def add(p, m, r, k): P.append(np.array(p, float)); M.append(m); RAD.append(r); KIND.append(k); return len(P)-1
def link(i, j, a, y, lo=.9, hi=1.1, brk=0., tag=0):
    """a: compliance; y: yield strain; lo, hi: how far it may set; brk: newtons at which it lets go."""
    E_i.append(i); E_j.append(j); E_a.append(a); E_y.append(y); E_lo.append(lo); E_hi.append(hi); E_brk.append(brk); E_tag.append(tag)
MEM = {}; tri = [(0,1.),(math.tau/3,1.),(2*math.tau/3,1.)]
for n, p, q, k, sec, mass in MEMBERS:
    d = q-p; L = np.linalg.norm(d); d /= L; s = np.cross(d, (0,1,0) if abs(d[1]) < .9 else (0,0,1)); s /= np.linalg.norm(s); u = np.cross(s, d); r = max(sec)*.62; ids = []
    for t in np.linspace(0,1,k):
        c = p+(q-p)*t; ids.append([add(c+r*(math.cos(a+math.pi/2)*u+math.sin(a+math.pi/2)*s), mass*L/k/3, max(sec)*.42, 1) for a,_ in tri])
    big = sec[0] >= .13; y = .010 if big else .006; al = 2e-9 if big else 2e-8
    for a in range(k):
        for x in range(3): link(ids[a][x], ids[a][(x+1)%3], al, .5)
        if a+1 < k:
            for x in range(3):
                link(ids[a][x], ids[a+1][x], al, y, .55, 1.25)
                link(ids[a][x], ids[a+1][(x+1)%3], al*2, y, .6, 1.25); link(ids[a][(x+1)%3], ids[a+1][x], al*2, y, .6, 1.25)
    MEM[n] = np.array(ids)
SH = {}
for q_, s in enumerate(SHEETS):
    g = sheet_nodes(s); ids = np.zeros((NU,NV), int); area = (s[2]-s[1])*(s[3]-s[4])
    for i in range(NU):
        for j in range(NV): ids[i,j] = add(g[i,j]+rng.normal(0,.004,3), 9.5*area/(NU*NV), .014+.0055*q_, 0)
    for i in range(NU):
        for j in range(NV):
            if i+1 < NU: link(ids[i,j], ids[i+1,j], 4e-7, .012, .60, 1.06)      # across the ribs they fold up like a fan
            if j+1 < NV: link(ids[i,j], ids[i,j+1], 6e-8, .006, .80, 1.05)
            if i+1 < NU and j+1 < NV: link(ids[i,j], ids[i+1,j+1], 6e-7, .03, .7, 1.12); link(ids[i+1,j], ids[i,j+1], 6e-7, .03, .7, 1.12)
            if i+2 < NU: link(ids[i,j], ids[i+2,j], 2e-5, .02, .15, 1.)
            if j+2 < NV: link(ids[i,j], ids[i,j+2], 1.2e-6, .0035, .12, 1.)     # along them they are stiff until they kink
    SH[s[0]] = ids
PR = {}
for n, c, h, m in PROPS:
    PR[n] = np.array([add(np.array(c)+np.array(h)*(a,b,d), m/8, .004, 2) for a in (-1,1) for b in (-1,1) for d in (-1,1)])
rest = np.array(P)
def tie(ids_a, ids_b, brk, al=3e-8, near=3):
    """Bolt a node (or three) to the nearest nodes of another part."""
    for i in np.atleast_1d(ids_a).ravel():
        d = np.linalg.norm(rest[ids_b.ravel()]-rest[i], axis=1)
        for j in ids_b.ravel()[np.argsort(d)[:near]]: link(i, int(j), al, 9., 1., 1., brk, 1)
for i in range(2):
    for q in 'FR':
        tie(MEM[f'Post{q}{i}'][-1], MEM[f'Beam{q}'], 9000.); tie(MEM[f'Brace{q}{i}'][0], MEM[f'Post{q}{i}'], 2600.); tie(MEM[f'Brace{q}{i}'][-1], MEM[f'Beam{q}'], 2600.)
    tie(MEM[f'BraceS{i}'][0], MEM[f'PostF{i}'], 2600.); tie(MEM[f'BraceS{i}'][-1], MEM[f'Rafter{0 if i==0 else 2}'], 2600.)
for i in range(3):
    r = MEM[f'Rafter{i}']; zz = rest[r[:,0],2]
    for q, z in (('F',ZF),('R',ZR)): tie(r[np.argmin(abs(zz-z))], MEM[f'Beam{q}'], 4200.)
    for k, z in enumerate(PURLIN_Z): tie(r[np.argmin(abs(zz-z))][:2], MEM[f'Purlin{k}'], 1500.)
for s in SHEETS:
    ids = SH[s[0]]; zz = rest[ids[0],2]
    for k, z in enumerate(PURLIN_Z):
        j = int(np.argmin(abs(zz-z)))
        if abs(zz[j]-z) > .30: continue
        for i in (0,NU-1) if k % 2 else (0,1,NU-1): tie(ids[i,j], MEM[f'Purlin{k}'], float(rng.uniform(900,3200)), 2e-7, 3)
CH = []                                     # rust scale, bolts and torn strips
for n in range(46):
    s = SHEETS[rng.integers(len(SHEETS))]; g = SH[s[0]]; i = g[rng.integers(NU), rng.integers(NV)]; CH.append((add(rest[i]+(0,-.05,0), .05, .02, 3), int(i)))
for a, b in CH: link(a, b, 1e-6, 9., 1., 1., float(rng.uniform(8,90)), 1)
x = np.array(P); N = len(x); im = 1./np.array(M); rad = np.array(RAD); kind = np.array(KIND)
Ei, Ej = np.array(E_i), np.array(E_j); Ea, Ey, Elo, Ehi, Eb = map(lambda v: np.array(v, float), (E_a,E_y,E_lo,E_hi,E_brk)); L0 = np.linalg.norm(x[Ei]-x[Ej], axis=1); Lr = L0.copy()
order = rng.permutation(len(Ei)); Ei, Ej, Ea, Ey, Elo, Ehi, Eb, L0, Lr = (v[order] for v in (Ei,Ej,Ea,Ey,Elo,Ehi,Eb,L0,Lr))
foot = np.concatenate([MEM[f'Post{q}{i}'][0] for q in 'FR' for i in range(2)]); footed = np.ones(len(foot), bool); foot_at = x[foot].copy()
print('nodes', N, 'links', len(Ei))

@nb.njit(cache=False, fastmath=True)
def step(x, v, im, rad, kind, Ei, Ej, Ea, Ey, Elo, Ehi, Eb, Ef, L0, Lr, alive, caught, h, root, speed, lo, gh, D, nb_, bR, bc, bv, bh, om, floor, state, cut):
    N = len(x); px = x.copy()
    for i in range(N):
        if caught[i] > 0:
            # held by the rolls: carried in through the nip, then kept in the dark
            fz = x[i,2]-root; k = min(1., h*9.); x[i,1] += (1.47-x[i,1])*k
            if fz > .25: fz -= h*(1.05 if fz > .9 else .8)
            x[i,2] = root+speed*h+fz; continue
        v[i,1] -= 9.81*h; q = 1.-h*(.9 if kind[i] == 0 else .15); v[i,0] *= q; v[i,1] *= q; v[i,2] *= q
        x[i,0] += v[i,0]*h; x[i,1] += v[i,1]*h; x[i,2] += v[i,2]*h
    h2 = h*h; broke = 0
    for e in range(len(Ei)):
        if not alive[e]: continue
        i, j = Ei[e], Ej[e]; wi = 0. if caught[i] > 0 else im[i]; wj = 0. if caught[j] > 0 else im[j]
        if wi+wj == 0.: continue
        d0, d1, d2 = x[i,0]-x[j,0], x[i,1]-x[j,1], x[i,2]-x[j,2]; l = math.sqrt(d0*d0+d1*d1+d2*d2)+1e-9; C = l-L0[e]
        if Eb[e] > 0.:
            Ef[e] += (max(C,0.)/(wi+wj+Ea[e]/h2)/h2-Ef[e])*.05
            if Ef[e] > Eb[e]*(.12 if cut[i] or cut[j] else 1.): alive[e] = 0; broke += 1; continue
        else:
            s = C/Lr[e]
            if s > Ey[e]: L0[e] = min(L0[e]+(C-Ey[e]*Lr[e])*.5, Ehi[e]*Lr[e])
            elif s < -Ey[e]: L0[e] = max(L0[e]+(C+Ey[e]*Lr[e])*.5, Elo[e]*Lr[e])
            C = l-L0[e]
        g = -C/(wi+wj+Ea[e]/h2)/l
        # what the rolls hold may stretch a sheet but not fling it
        m = .02
        a = g*wi; b = g*wj
        x[i,0] += a*d0; x[i,1] += a*d1; x[i,2] += a*d2; x[j,0] -= b*d0; x[j,1] -= b*d1; x[j,2] -= b*d2
    # the machine
    nx, ny, nz = D.shape
    for i in range(N):
        if caught[i] > 0: continue
        r = rad[i]; root1 = root+speed*h
        X, Y, Z = x[i,0], x[i,1], x[i,2]-root1
        # rolls: they bite what comes against them and take it in
        for k in range(2):
            cy = 1.045 if k == 0 else 1.915; cz = 1.24; R = .43
            if abs(X) < 1.50:
                dy, dz = Y-cy, Z-cz; q = math.sqrt(dy*dy+dz*dz)+1e-9
                if q < R+r+.03:
                    if kind[i] != 2 and dz > -.05 and abs(Y-1.48) < (.42 if kind[i] == 0 else .24): caught[i] = 1; break
                    if q < R+r:
                        a = (R+r-q)/q; x[i,1] += dy*a; x[i,2] += dz*a
                    s = 1. if k == 0 else -1.; u = om*R*h*.9     # surface runs up and in below, down and in above
                    x[i,1] += s*dz/q*u; x[i,2] += speed*h*.0-s*dy/q*u*(1. if s*dy > 0 else .2)
                    Y, Z = x[i,1], x[i,2]-root1
        if caught[i] > 0: continue
        # the lip gets under sheet iron and lifts it on to the apron
        if kind[i] == 0 and abs(X) < 1.95 and 3.95 < Z < 4.36 and Y < .17 and (i//32)%5 != 1:
            x[i,1] += min(.17-Y, 2.6*h); Y = x[i,1]
        # the apron draws iron up to the rolls
        if kind[i] == 0 and abs(X) < 1.55 and 1.5 < Z < 4.05 and Y < 1.25 and (i//32)%4 != 1:
            rz = x[i,2]-px[i,2]-speed*h; k = min(1., 260.*h); cut[i] = 1; x[i,2] += (-2.1*h-rz)*k; ry = x[i,1]-px[i,1]; x[i,1] += (max(ry, .42*h)-ry)*k; Y = x[i,1]; Z = x[i,2]-root1
        # hull
        a, b, c = (X-lo[0])/gh, (Y-lo[1])/gh, (Z-lo[2])/gh
        if a > 1 and b > 1 and c > 1 and a < nx-2 and b < ny-2 and c < nz-2:
            ia, ib, ic = int(a), int(b), int(c); fa, fb, fc = a-ia, b-ib, c-ic
            def_ = 0.; gx = gy = gz = 0.
            for oa in range(2):
                wa = fa if oa else 1-fa
                for ob in range(2):
                    wb = fb if ob else 1-fb
                    for oc in range(2):
                        wc = fc if oc else 1-fc; w = wa*wb*wc; A, B, K = ia+oa, ib+ob, ic+oc; def_ += w*D[A,B,K]
                        gx += w*(D[A+1,B,K]-D[A-1,B,K]); gy += w*(D[A,B+1,K]-D[A,B-1,K]); gz += w*(D[A,B,K+1]-D[A,B,K-1])
            rr = r+.035
            if def_ < rr:
                q = math.sqrt(gx*gx+gy*gy+gz*gz)
                if q > 1e-6:
                    pen = min(rr-def_, .03); gx /= q; gy /= q; gz /= q; x[i,0] += gx*pen; x[i,1] += gy*pen; x[i,2] += gz*pen
                    belt = abs(X) < 1.55 and 1.6 < Z < 4.25 and gy > .2 and kind[i] != 2; rx, ry, rz = x[i,0]-px[i,0], x[i,1]-px[i,1], x[i,2]-px[i,2]-speed*h+(1.5*h if belt else 0.); vn = rx*gx+ry*gy+rz*gz; rx -= vn*gx; ry -= vn*gy; rz -= vn*gz; t = math.sqrt(rx*rx+ry*ry+rz*rz)
                    if t > 1e-9: f = min(1., (1.2 if belt else .30)*pen/t+h*(9. if belt else 2.)); x[i,0] -= rx*f; x[i,1] -= ry*f; x[i,2] -= rz*f
        X, Y, Z = x[i,0], x[i,1], x[i,2]-root1
        # arms, jaw and mask
        for k in range(nb_):
            d0, d1, d2 = X-bc[k,0], Y-bc[k,1], Z-bc[k,2]
            l0 = d0*bR[k,0,0]+d1*bR[k,0,1]+d2*bR[k,0,2]; l1 = d0*bR[k,1,0]+d1*bR[k,1,1]+d2*bR[k,1,2]; l2 = d0*bR[k,2,0]+d1*bR[k,2,1]+d2*bR[k,2,2]
            p0, p1, p2 = bh[k,0]+r-abs(l0), bh[k,1]+r-abs(l1), bh[k,2]+r-abs(l2)
            if p0 > 0 and p1 > 0 and p2 > 0:
                if p0 < p1 and p0 < p2: ax = 0; p = p0 if l0 > 0 else -p0
                elif p1 < p2: ax = 1; p = p1 if l1 > 0 else -p1
                else: ax = 2; p = p2 if l2 > 0 else -p2
                p = max(-.03, min(.03, p)); x[i,0] += bR[k,ax,0]*p; x[i,1] += bR[k,ax,1]*p; x[i,2] += bR[k,ax,2]*p
                rx, ry, rz = x[i,0]-px[i,0], x[i,1]-px[i,1], x[i,2]-px[i,2]-speed*h; f = min(.25, h*8.); x[i,0] -= rx*f; x[i,1] -= ry*f; x[i,2] -= rz*f
                X, Y, Z = x[i,0], x[i,1], x[i,2]-root1
    for i in range(N):
        if caught[i] > 0: continue
        r = rad[i]
        # floor
        if x[i,1] < floor+r:
            pen = floor+r-x[i,1]; x[i,1] = floor+r; tx, tz = x[i,0]-px[i,0], x[i,2]-px[i,2]; t = math.sqrt(tx*tx+tz*tz)
            if t > 1e-9: f = min(1., .55*pen/t+ (h*1.2)); x[i,0] -= tx*f; x[i,2] -= tz*f
    for i in range(N):
        for c in range(3):
            w = (x[i,c]-px[i,c])/h; v[i,c] = max(-14., min(14., w))
    state[0] += broke

def omega(p, u):
    q = p-p.mean(0); I = np.eye(3)*(q*q).sum()-q.T@q; return np.linalg.solve(I+1e-6*np.eye(3), np.cross(q, u-u.mean(0)).sum(0))

def shape_match(x, ids, r0):
    c = x[ids].mean(0); A = (x[ids]-c).T@(r0-r0.mean(0)); U, _, Vt = np.linalg.svd(A); S = np.diag([1,1,np.sign(np.linalg.det(U@Vt))]); R = U@S@Vt
    x[ids] = (r0-r0.mean(0))@R.T+c; return R

if __name__ == '__main__':
    out = sys.argv[1]; T = float(sys.argv[2]) if len(sys.argv) > 2 else 7.6
    parts, pose = load_machine(); lo, gh, D, occ = grid_of(parts, pose); BX = boxes(parts, pose); print('boxes', [(b[0][-22:], np.round(b[1],2).tolist()) for b in BX])
    v = np.zeros_like(x); alive = np.ones(len(Ei), np.uint8); Ef = np.zeros(len(Ei)); cut = np.zeros(N, np.uint8); caught = np.zeros(N, np.int8); h = 1/FPS/SUB; root = START_Z; frames = [x.copy()]; held = [caught.copy()]; state = np.zeros(2)
    # let it settle under its own weight before anything touches it
    t0 = time.time(); nb_ = len(BX); bh = np.array([b[1] for b in BX])
    for s in range(3600):
        fx = foot[footed]; step(x, v, im, rad, kind, Ei, Ej, Ea, Ey, Elo, Ehi, Eb*1e6, Ef, L0, Lr, alive, caught, h, -60., 0., lo, gh, D, 0, np.zeros((1,3,3)), np.zeros((1,3)), np.zeros((1,3)), np.zeros((1,3)), 0., FLOOR, state, cut)
        x[fx] = foot_at; v *= .994
        for n in PR: shape_match(x, PR[n], rest[PR[n]])
    j = Eb > 0; print('loads at rest: over', int((Ef[j] > Eb[j]).sum()), 'of', int(j.sum()), 'max %.0f' % Ef[j].max()); Eb = np.where(j, np.maximum(Eb, 2.2*Ef), 0.)
    print('settled: moved at most %.0f mm' % (1000*np.linalg.norm(x[:len(rest)]-rest,axis=1).max()), 'joints gone', state[0]); v[:] = 0; frames = [x.copy()]
    for f in range(int(T*FPS)):
        for s in range(SUB):
            speed = SPEED if root < STOP else 0.
            z = root; at = 50.63+(z+18.12)*(51.255-50.63)/(-10.1802+18.12)       # authored second at this place
            u = np.interp(at, (50.75,51.0,51.2,51.35,53.), (0,1,2,2.6,3)) ; q = [box_pose(b, u) for b in BX] if s % 24 == 0 else q
            bR = np.array([a[0] for a in q]); bc = np.array([a[1] for a in q])
            fx = foot[footed]; keep = x[fx].copy()
            step(x, v, im, rad, kind, Ei, Ej, Ea, Ey, Elo, Ehi, Eb, Ef, L0, Lr, alive, caught, h, root, speed, lo, gh, D, nb_, bR, bc, bc, bh, 3.2, FLOOR, state, cut)
            # anchor plates: they hold until the post is levered out
            off = np.linalg.norm(x[foot]-foot_at, axis=1); footed &= off < .012; g = foot[footed]; x[g] = foot_at[footed]; v[g] = 0
            for k, n in enumerate(PR):
                i = PR[n]; o = x[i].copy(); shape_match(x, i, rest[i]); v[i] = .4*v[i]+.6*(v[i].mean(0)+np.cross(omega(x[i], v[i]), x[i]-x[i].mean(0))); v[i] = np.clip(v[i], -7, 7)
            root += speed*h
        frames.append(x.copy()); held.append(caught.copy())
        if f % 20 == 0: print(f, 'root %.2f' % root, 'joints gone', int(state[0]), 'in the rolls', int(caught.sum()), 'feet', int(footed.sum()), 'top', round(float(x[:,1].max()),2), 'far', np.round(np.abs(x[:,0]).max(),1), '%.0fs' % (time.time()-t0), flush=True)
    np.savez_compressed(out, x=np.array(frames, np.float32), held=np.array(held), start=START_Z, stop=STOP, speed=SPEED, fps=FPS, chips=np.array(CH), **{'m_'+k: w for k, w in MEM.items()}, **{'s_'+k: w for k, w in SH.items()}, **{'p_'+k: w for k, w in PR.items()})

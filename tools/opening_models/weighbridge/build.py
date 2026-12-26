"""Dresses the baked crash: corrugated sheets, steel sections, plates and scale
on the solver's nodes. Writes raw arrays for pack_roof.gd.
build.py CRASH.npz RAWDIR"""
import sys, os, json, math; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, HERE+'/../yard']
import numpy as np
from scipy.spatial.transform import Rotation as Rn
from shape import *; from yardkit import C, tone
z = np.load(sys.argv[1]); X, HELD = z['x'].astype(float), z['held']; OUT = sys.argv[2]; os.makedirs(OUT, exist_ok=True)
LAST = X.shape[0]; rng = np.random.default_rng(11)
def unit(v): return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-9)
def frame(a, b):
    """Columns: a, normal, b' (right-handed), from two tangents. a x-like, b z-like."""
    n = unit(np.cross(b, a)); a = unit(a-0*b); a = unit(a-n*(a*n).sum(-1,keepdims=True)); return np.stack([a, n, np.cross(a, n)], -1)
bones = []                                     # design position, frames positions (F,3), rotations (F,3,3) relative to design
def bone(x0, x, R): bones.append((x0, x, R)); return len(bones)-1
V, N_, COL, BI, BW, REST, PART = [], [], [], [], [], [], []
def put(tri, col, bi, bw, part, a=0.):
    """tri (n,3,3) design shape; bi, bw (n,3,4)"""
    tri = np.asarray(tri,float); n = np.cross(tri[:,1]-tri[:,0], tri[:,2]-tri[:,0]); L = np.linalg.norm(n,axis=1); k = L > 1e-9; n = n[k]/L[k,None]
    col = np.broadcast_to(np.asarray(col,float), (len(tri),3))[k]
    V.append(tri[k]); N_.append(np.repeat(n[:,None],3,1)); COL.append(np.concatenate([np.repeat(col[:,None],3,1), np.full((k.sum(),3,1),a)],-1)); BI.append(np.asarray(bi)[k]); BW.append(np.asarray(bw,float)[k]); PART.append(np.full(k.sum(),part))
parts = []                                     # name, node ids
# --- sheets --------------------------------------------------------------------------
TONES = [('rustM',1.0),('st5',1.12),('teal',1.25),('sandL',.86),('st4',1.05),('rustM',.92)]
COLSR, PITCH = [], 7
for si, s in enumerate(SHEETS):
    name, x0, x1, z0, z1, up = s; ids = z['s_'+name]; g0 = sheet_nodes(s); F = X[:, ids]                    # (T,NU,NV,3)
    def tang(q): return np.gradient(q, axis=-3), np.gradient(q, axis=-2)
    a, b = tang(g0); R0 = frame(a, -b); a, b = tang(F); R = frame(a, -b); base = len(bones); parts.append((name, ids.ravel()))
    for i in range(NU):
        for j in range(NV): bone(g0[i,j], F[:,i,j], np.einsum('tab,cb->tac', R[:,i,j], R0[i,j]))
    c = si//2; tn, k = TONES[c]; col = np.array(tone(tn, k)); col = col*.72+np.array(C['st4'])*.28 if tn.startswith('rust') else col; col = col*(1. if si%2 == 0 else .90); W = x1-x0
    prof = [(0,0)]
    for q in range(PITCH):
        for t, o in ((.10,0),(.32,1),(.62,1),(.84,0)): prof.append(((q+t)/PITCH, o))
    prof += [(1,0)]; U = np.array([p for p,_ in prof]); O = np.array([o for _,o in prof])*.030; rows = 12; Q = np.linspace(0,1,rows)
    jag0, jag1 = rng.uniform(0,.012,len(U)), rng.uniform(0,.03,len(U)); rust = rng.random((len(U),rows))
    P = np.zeros((len(U),rows,3)); I = np.zeros((len(U),rows,4),int); WW = np.zeros((len(U),rows,4))
    for i,u in enumerate(U):
        fi = min(int(u*(NU-1)), NU-2); fu = u*(NU-1)-fi
        for j,v in enumerate(Q):
            v = jag0[i]+(1-jag0[i]-jag1[i])*v; fj = min(int(v*(NV-1)), NV-2); fv = v*(NV-1)-fj
            w = np.array([(1-fu)*(1-fv),fu*(1-fv),(1-fu)*fv,fu*fv]); id4 = [(fi,fj),(fi+1,fj),(fi,fj+1),(fi+1,fj+1)]
            P[i,j] = sum(w[k]*g0[id4[k]] for k in range(4))+R0[fi,fj][:,1]*O[i]; I[i,j] = [base+a_*NV+b_ for a_,b_ in id4]; WW[i,j] = w
    holes = set()
    if si in (3,8,10):
        r, q = int(rng.integers(6,22)), int(rng.integers(3,8)); holes = {(r+d,q+e) for d in range(3) for e in range(2)}-{(r+2,q+1)}
    for i in range(len(U)-1):
        top_, side = O[i] == O[i+1] and O[i] > 0, O[i] != O[i+1]
        for j in range(rows-1):
            if (i,j) in holes: continue
            e = min(Q[j],1-Q[j+1]); k = (1.0 if top_ else (.84 if side else .72)); m = np.clip((.16-e)/.16,0,1)*.75*rust[i,j]
            if any((i+d,j+f) in holes for d in (-1,0,1) for f in (-1,0,1)): m = .9
            cc = (col*(1-m)+np.array(C['rustM'])*m)*k*rng.uniform(.94,1.05); q = [(i,j),(i,j+1),(i+1,j+1),(i+1,j)]
            p = np.array([P[a_] for a_ in q]); bi = [I[a_] for a_ in q]; bw = [WW[a_] for a_ in q]; n = R0[0,0][:,1]
            t = [0,2,1],[0,3,2]
            if np.dot(np.cross(p[2]-p[0],p[1]-p[0]), n) < 0: t = [0,1,2],[0,2,3]
            for tri in t:
                put([p[list(tri)]], cc, [[bi[x] for x in tri]], [[bw[x] for x in tri]], len(parts)-1, 1.)
                r = [tri[0],tri[2],tri[1]]; under = cc*.62+np.array(C['rustD'])*.20
                put([p[r]-n*.005], under, [[bi[x] for x in r]], [[bw[x] for x in r]], len(parts)-1, 1.)
    # screws with their washers, along the purlins
    for pz in PURLIN_Z:
        v = (pz-z0)/(z1-z0)
        if not .02 < v < .98: continue
        j = int(round(v*(rows-1)))
        for i in range(3,len(U)-2,8):
            c0 = P[i,j]+R0[0,0][:,1]*.006; e1, e2 = R0[0,0][:,0]*.017, R0[0,0][:,2]*.017; tip = c0+R0[0,0][:,1]*.012; ring = [c0+e1,c0+e2,c0-e1,c0-e2]
            for k in range(4): put([[ring[k],ring[(k+1)%4],tip]], tone('st5',.8), [[I[i,j]]*3], [[WW[i,j]]*3], len(parts)-1, 0.)
# --- steel sections ------------------------------------------------------------------
def section(kind, w, h):
    x, y = w/2, h/2; t = .016
    if kind == 'I': return [(-x,-y),(x,-y),(x,-y+t),(t/2,-y+t),(t/2,y-t),(x,y-t),(x,y),(-x,y),(-x,y-t),(-t/2,y-t),(-t/2,-y+t),(-x,-y+t)]
    if kind == 'C': return [(-x,-y),(x,-y),(x,-y+.012),(-x+.012,-y+.012),(-x+.012,y-.012),(x,y-.012),(x,y),(-x,y)]
    c = min(x,y)*.28; return [(-x+c,-y),(x-c,-y),(x,-y+c),(x,y-c),(x-c,y),(-x+c,y),(-x,y-c),(-x,-y+c)]
ST = {}
def member(n, p, q, k, sec):
    ids = z['m_'+n]; F = X[:, ids]; c = F.mean(2); d = q-p; L = np.linalg.norm(d); d /= L
    s = np.cross(d, (0,1,0) if abs(d[1]) < .9 else (0,0,1)); s /= np.linalg.norm(s); u = np.cross(s,d); R0 = np.stack([s,u,d],1)
    ax = unit(np.gradient(c,axis=1)); upv = F[:,:,0]-(F[:,:,1]+F[:,:,2])/2; sv = unit(upv-ax*(upv*ax).sum(-1,keepdims=True)); uv = np.cross(sv, ax); R = np.stack([sv,uv,ax],-1); base = len(bones)
    for a in range(k): bone(p+(q-p)*a/(k-1), c[:,a], np.einsum('tab,cb->tac', R[:,a], R0))
    ST[n] = (base, k, p, q, s, u, d, L); parts.append((n, ids.ravel())); return ST[n]
def loft(M, sec, col, rows=2, part=None, off=(0,0), t0=0., t1=1., stripe=None, capcol=None):
    base, k, p, q, s, u, d, L = M; ns = max(1, int(round((k-1)*(t1-t0)*rows))); part = len(parts)-1 if part is None else part; rings = []; W = []; I = []
    for a in range(ns+1):
        t = t0+(t1-t0)*a/ns; f = t*(k-1); i = min(int(f), k-2); w = f-i; rings.append(np.array([p+(q-p)*t+s*(x+off[0])+u*(y+off[1]) for x,y in sec])); I.append([base+i,base+i+1,0,0]); W.append([1-w,w,0,0])
    n = len(sec); area = sum(sec[i][0]*sec[(i+1)%n][1]-sec[(i+1)%n][0]*sec[i][1] for i in range(n)); hand = np.dot(np.cross(s,u),d)*area > 0
    for a in range(ns):
        cc = np.array(col if stripe is None else stripe(t0+(t1-t0)*(a+.5)/ns), float)
        for i in range(n):
            j = (i+1)%n; quad = [(a,i),(a,j),(a+1,j),(a+1,i)]
            if not hand: quad = quad[::-1]
            shade = cc*rng.uniform(.95,1.05)
            for tri in ((0,1,2),(0,2,3)): put([[rings[quad[x][0]][quad[x][1]] for x in tri]], shade, [[I[quad[x][0]] for x in tri]], [[W[quad[x][0]] for x in tri]], part)
    for e, flip in ((0,hand),(ns,not hand)):
        for i in range(1,n-1):
            tri = [0,i+1,i] if flip else [0,i,i+1]
            put([[rings[e][x] for x in tri]], np.array(capcol if capcol is not None else col)*.8, [[I[e]]*3], [[W[e]]*3], part)
def plate(M, t, size, off, col, part=None):
    """A box that rides one station: size along s, u, d."""
    base, k, p, q, s, u, d, L = M; i = int(round(t*(k-1))); c = p+(q-p)*t+s*off[0]+u*off[1]+d*off[2]; part = len(parts)-1 if part is None else part
    R = np.stack([s,u,d],1); R = R if np.linalg.det(R) > 0 else np.stack([-s,u,d],1); a = np.array([[x,y,w] for x in (-1,1) for y in (-1,1) for w in (-1,1)])*np.array(size)/2@R.T+c
    for f in ((0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)):
        for tri in out(a,f): put([a[list(tri)]], col, [[[base+i,0,0,0]]*3], [[[1,0,0,0]]*3], part)
def out(a, f):
    """The two triangles of a face, turned to look away from the middle."""
    n = np.cross(a[f[1]]-a[f[0]], a[f[2]]-a[f[0]]); f = f if n@(a[f[0]]-a.mean(0)) > 0 else f[::-1]
    return (f[0],f[1],f[2]),(f[0],f[2],f[3])
haz, ink, wh = np.array(C['haz'])*1.05, np.array(C['ink'])*1.25, np.array(C['white'])
for n, p, q, k, sec, mass in MEMBERS:
    M = member(n, p, q, k, sec); H = np.linalg.norm(q-p); ky = n[:-1] if n[-1].isdigit() else n
    if ky.startswith('Post'):
        steel = np.array(tone('teal',1.10)); loft(M, section('T',.17,.17), steel, 2, stripe=lambda t: (haz if int(t*H/.19)%2 == 0 else ink) if t*H < 1.14 else steel)
        plate(M, 0, (.34,.34,.022), (0,0,-.066), tone('st3',1.))
        for sx in (-1,1):
            plate(M, 0, (.012,.26,.18), (sx*.03,0,.02), tone('st4',.9))
            for sy in (-1,1): plate(M, 0, (.034,.034,.035), (sx*.125,sy*.125,-.04), tone('st5',1.))
        plate(M, 1, (.26,.24,.03), (0,0,.0), tone('st4',1.)); plate(M, .52, (.19,.19,.05), (0,0,0), tone('st3',1.1))
    elif ky.startswith('Beam'):
        loft(M, section('I',.14,.22), np.array(tone('teal',.98)), 1)
        for t in np.linspace(0,1,k)[1::3]: plate(M, t, (.13,.18,.014), (0,0,0), tone('teal',.8))
        if ky == 'BeamF':
            # a dented name board without its name, one lamp and the gutter
            plate(M, 6/13, (.03,.36,1.55), (.095*(-1 if M[4][2] < 0 else 1),-.03,0), tone('sandL',.86)); plate(M, 6/13, (.035,.10,1.55), (.097*(-1 if M[4][2] < 0 else 1),-.16,0), tone('red',1.1))
    elif ky == 'Rafter': loft(M, section('I',.10,.13), np.array(tone('st3',1.12)), 1)
    elif ky == 'Purlin': loft(M, section('C',.06,.075), np.array(tone('rustD',1.25)), 1)
    else:
        loft(M, section('T',.062,.062), np.array(tone('st3',1.)), 1); plate(M, 0, (.09,.13,.05), (0,0,0), tone('st4',.9)); plate(M, 1, (.09,.13,.05), (0,0,0), tone('st4',.9))
# --- scale, bolts and strips that come away ------------------------------------------
for q, (c, i) in enumerate(z['chips']):
    x = X[:,c]; go = np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(x,axis=0),axis=1))]); axis = unit(rng.normal(size=3)); R = Rn.from_rotvec(axis[None]*np.minimum(go,6.)[:,None]*rng.uniform(1.4,3.2)).as_matrix(); b = bone(x[0], x, R)
    s = np.array([rng.uniform(.03,.15), .006, rng.uniform(.02,.06)]); parts.append((f'Chip{q}', np.array([c]))); a = np.array([[u,v,w] for u in (-1,1) for v in (-1,1) for w in (-1,1)])*s/2+x[0]+[0,.03,0]; a[4:,1] += rng.uniform(-.03,.03); col = tone(['rustM','rustL','st4','teal'][q%4],1.)
    for f in ((0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)):
        for tri in out(a,f): put([a[list(tri)]], col, [[[b,0,0,0]]*3], [[[1,0,0,0]]*3], len(parts)-1)
V, N_, COL, BI, BW, PART = map(np.concatenate, (V,N_,COL,BI,BW,PART))
for pi,(n,ids) in enumerate(parts):
    if n.startswith('Sheet'): continue
    k = PART == pi; q = V[k]; vol = np.einsum('na,na->n', q[:,0]-q.mean((0,1)), np.cross(q[:,1]-q[:,0], q[:,2]-q[:,0])).sum()/6
    if vol <= 0: print('INSIDE OUT', n, vol)
print('triangles', len(V), 'bones', len(bones))
# --- write ----------------------------------------------------------------------------
B0 = np.array([b[0] for b in bones]); BX = np.array([b[1] for b in bones]); BR = np.array([b[2] for b in bones]); qn = Rn.from_matrix(BR.reshape(-1,3,3)).as_quat().reshape(len(bones),-1,4)
for t in range(1,qn.shape[1]): f = (qn[:,t]*qn[:,t-1]).sum(-1) < 0; qn[f,t] *= -1
def save(n, a, ty): np.ascontiguousarray(a, ty).tofile(f'{OUT}/{n}.bin')
def weld(v, n, c, extra):
    key = np.concatenate([np.round(v.reshape(-1,3),5), np.round(n.reshape(-1,3),3), np.round(c.reshape(-1,4),3)]+extra, 1); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); return first, inv.ravel()
first, idx = weld(V, N_, COL, [BI.reshape(-1,4), np.round(BW.reshape(-1,4),4)]); print('vertices', len(first))
idx = idx.reshape(-1,3)[:,::-1]
save('v', V.reshape(-1,3)[first], '<f4'); save('n', N_.reshape(-1,3)[first], '<f4'); save('c', COL.reshape(-1,4)[first], '<f4'); save('b', BI.reshape(-1,4)[first], '<i4'); save('w', BW.reshape(-1,4)[first], '<f4'); save('i', idx, '<i4')
save('bones', B0, '<f4'); save('pos', BX[:,:LAST], '<f4'); save('rot', qn[:,:LAST], '<f4')
# the wreck as it stays: whatever ended low and outside the machine
end = X.shape[0]-1; root = float(z['stop']); keep = []; names = []
for pi, (n, ids) in enumerate(parts):
    x = X[end][ids]; h = HELD[end][ids]; rel = x-[0,0,root]; ride = ((abs(rel[:,0]) < 2.1)&(rel[:,2] < 4.15)&(rel[:,1] > .16)).any(); ok = not h.any() and not ride and x[:,1].max() < .30 and np.abs(x[:,0]).max() < 9
    if ok: keep.append(pi); names.append(n)
    if ok and 'Chip' not in n: print('lies %-9s top %.2f x %.1f..%.1f z %.1f..%.1f' % (n, x[:,1].max(), x[:,0].min(), x[:,0].max(), x[:,2].min(), x[:,2].max()))
clear = lambda i: not ((X[end][i][:,0].max() > -1.9) & (X[end][i][:,0].min() < 2.9) & (X[end][i][:,2].max() > -2.2) & (X[end][i][:,2].min() < 3.2)); keep = [pi for pi in keep if 'Chip' in parts[pi][0] or clear(parts[pi][1])]; low = [pi for pi in keep if 'Chip' in parts[pi][0]]; sheet = [pi for pi in keep if parts[pi][0] == 'Sheet00']; print('left lying', len(keep), [n for n in names if 'Chip' not in n]); 
for tag, which in (('e', low+sheet), ('t', [pi for pi in keep if pi not in low])):   # the loose sheet is kicked aside in the fight
    sel = np.isin(PART, which)
    v = np.zeros_like(V[sel]); n = np.zeros_like(v); bi, bw = BI[sel], BW[sel]
    for k in range(4):
        R, t, o = BR[bi[...,k],end], BX[bi[...,k],end], B0[bi[...,k]]; v += bw[...,k,None]*(np.einsum('nvab,nvb->nva', R, V[sel]-o)+t)
    v[np.isin(PART[sel], sheet) if tag == 'e' else slice(0,0)] += np.array([0,0,-4.]); v[...,1] = np.maximum(v[...,1], FLOOR+.004); n = np.cross(v[:,1]-v[:,0], v[:,2]-v[:,0]); L = np.linalg.norm(n,axis=1); k = L > 1e-9; v = v[k]; n = np.repeat((n[k]/L[k,None])[:,None],3,1); c = COL[sel][k]; rest = V[sel][k]; rn = N_[sel][k]
    first, idx = weld(v, n, c, [np.round(rest.reshape(-1,3),4)]); print('wreck triangles', len(v), 'top %.2f' % v[...,1].max(), 'z', v[...,2].min().round(2), v[...,2].max().round(2), 'x', v[...,0].min().round(2), v[...,0].max().round(2)); idx = idx.reshape(-1,3)[:,::-1]
    save(tag+'v', v.reshape(-1,3)[first], '<f4'); save(tag+'n', n.reshape(-1,3)[first], '<f4'); save(tag+'c', c.reshape(-1,4)[first], '<f4'); save(tag+'r', rest.reshape(-1,3)[first], '<f4'); save(tag+'m', rn.reshape(-1,3)[first], '<f4'); save(tag+'i', idx, '<i4')
# the things that stood under it: motion of their boxes, as rest -> now
prop = {}
for n, c, h, m in PROPS:
    r0 = X[0][z['p_'+n]]; o = []; prev = None
    for t in range(LAST):
        x = X[t][z['p_'+n]]; U, _, Vt = np.linalg.svd((x-x.mean(0)).T@(r0-r0.mean(0))); R = U@np.diag([1,1,np.sign(np.linalg.det(U@Vt))])@Vt; q = Rn.from_matrix(R).as_quat(); q = -q if prev is not None and (q*prev).sum() < 0 else q; prev = q; o.append(list(map(float, [*(x.mean(0)-r0.mean(0)), *q])))
    prop[n] = dict(at=list(map(float, r0.mean(0))), low=float(r0[:,1].min()), keys=o)
floor_hit = {}
for n in ('BeamR','BeamF','Purlin2','Purlin4','Rafter1','Sheet21','Sheet31'):
    ids = (z['m_'+n] if 'm_'+n in z.files else z['s_'+n]).ravel(); low = X[:,ids,1].min(1); f = np.nonzero(low < FLOOR+.12)[0]; floor_hit[n] = int(f[0]) if len(f) else -1
print('first on the floor (frame)', floor_hit); gone = {n: np.nonzero(np.linalg.norm(X[:,z['m_'+n][0]]-X[0][z['m_'+n][0]],axis=-1).max(1) > .02)[0] for n in ('PostR0','PostR1','PostF0','PostF1')}; foot = {n: int(a[0]) if len(a) else -1 for n, a in gone.items()}; print('feet gone', foot); roll = [int(t) for t in range(1,LAST) if HELD[t].sum()-HELD[t-1].sum() >= 6]; print('rolls bite at', roll)
json.dump(dict(fps=float(z['fps']), start=float(z['start']), stop=float(z['stop']), speed=float(z['speed']), frames=LAST, bones=len(bones), props=prop, floor=floor_hit, feet=foot), open(f'{OUT}/index.json','w'))

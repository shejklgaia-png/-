"""The heaps for the high-model mode. Takes the pieces of yard_shell.scn as they
lie (probe/ydump.gd arrays) and makes each again with yardkit_hi.py: bars become
rolled sections, drums and collars go round, plates get lips, ribs and bolts,
spoil gets broken faces, the far slabs become works. The great wheel, the kiln
and the ore carrier are made new in their old places.
Usage: heaps_hi.py OUTDIR DUMPDIR [CAMERA_TRACK]
       heaps_hi.py kit OUTDIR DUMPDIR CAMERA_TRACK"""
import sys, os, random, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
import yardkit as Y

def lumps(tri):
    """Welded pieces of (n,3,3) as lists of triangle numbers."""
    _, at = np.unique(np.round(tri.reshape(-1,3),3), axis=0, return_inverse=True); q = at.ravel().reshape(-1,3); k = q.max()+1
    _, l = connected_components(coo_matrix((np.ones(2*len(q)),(np.r_[q[:,0],q[:,1]],np.r_[q[:,1],q[:,2]])),shape=(k,k)),directed=False); l = l[q[:,0]]
    o = np.argsort(l,kind='stable'); return np.split(o, np.where(np.diff(l[o]))[0]+1)

# what the plain heaps.py laid itself, so that it is not made twice
import heaps as P
def laid():
    g = random.Random(4); s, w = Y.Sector('South'), Y.Sector('Wrecks'); P.kiln(s,g); Y.bank(s,g,[(-1,18.6),(8,17.6),(17,16.4)],2.4,5.,pieces=26,steps=7); P.carrier(w,g)
    v = np.concatenate(s.v); return {tuple(np.round(np.r_[v[k].min((0,1)),v[k].max((0,1))],1)) for k in lumps(v)}
OLD = laid()

import yardkit_hi as H
from yardkit import *
import road_yard_hi as RH
from yardkit_hi import wear, whole
for n in H.PLAIN: setattr(P, n, getattr(Y, n))
D = lambda *k: random.Random(H.dice(*[round(float(q),2) for q in k]))

def out(tri, mid):
    f = np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]); bad = ((tri.mean(1)-mid)*f).sum(1) < 0; tri = tri.copy(); tri[bad] = tri[bad][:,::-1]; return tri

def faces(V):
    """Planar faces of the hull of V as ordered loops, with outward normals."""
    from scipy.spatial import ConvexHull
    h = ConvexHull(V, qhull_options='Qt'); F = []; thin = np.sort(np.ptp((V-V.mean(0))@np.linalg.svd(V-V.mean(0),full_matrices=False)[2].T,axis=0))[0]; tol = min(.012+.004*np.ptp(V,axis=0).max(),.004+.12*thin)
    for eq in h.equations:
        n, d = eq[:3], eq[3]
        for f in F:
            if f[0]@n > .995 and abs((V@f[0]).max()-(V@n).max()) < 2*tol: break
        else: F.append((n,d))
    L = []
    for n, d in F:
        k = np.where(np.abs(V@n+d) < tol)[0]
        if len(k) < 3: continue
        c = V[k].mean(0); u = V[k[0]]-c; u -= n*(u@n); u /= np.linalg.norm(u)+1e-9; w = np.cross(n,u); a = np.arctan2((V[k]-c)@w,(V[k]-c)@u); L.append((n,k[np.argsort(a)]))
    return L, h.volume

def bevel(s, V, col, e):
    """A convex piece with broad worn edges."""
    F, _ = faces(V); mid = V.mean(0); at = {}; flat = []; edge = {}
    for fi,(n,k) in enumerate(F):
        q = V[k]; m = len(k); c = q.mean(0); r = []
        for i in range(m):
            a, b = q[i-1]-q[i], q[(i+1)%m]-q[i]; la, lb = np.linalg.norm(a), np.linalg.norm(b); a, b = a/max(la,1e-9), b/max(lb,1e-9); sn = max(.35,np.linalg.norm(np.cross(a,b))); ee = min(e,.3*la,.3*lb); p = q[i]+(a+b)*ee/sn; r.append(p); at.setdefault(k[i],[]).append((fi,p)); 
            edge.setdefault(tuple(sorted((k[i],k[(i+1)%m]))),{})[fi] = None
        r = np.array(r); flat += [[r[0],r[i],r[i+1]] for i in range(1,m-1)]
        for i in range(m): edge[tuple(sorted((k[i],k[(i+1)%m])))][fi] = {k[i]:r[i],k[(i+1)%m]:r[(i+1)%m]}
    s.tris(out(np.array(flat),mid),col); E = []
    for (a,b),f in edge.items():
        if len(f) == 2: x, y = f.values(); E += [[x[a],x[b],y[b]],[x[a],y[b],y[a]]]
    for k, ps in at.items():
        if len(ps) >= 3:
            P_ = np.array([p for _,p in ps]); c = P_.mean(0); n = V[k]-mid; n /= np.linalg.norm(n); u = P_[0]-c; u -= n*(u@n); u /= np.linalg.norm(u)+1e-9; w = np.cross(n,u); o = P_[np.argsort(np.arctan2((P_-c)@w,(P_-c)@u))]; E += [[o[0],o[i],o[i+1]] for i in range(1,len(o)-1)]
    if E: s.tris(out(np.array(E),mid),wear(col,.22))
    return F

def ribs(s, V, F, col, g, gap=1.25):
    """Stiffeners, a bolted lip and a hatch on the broad faces of a plate or box."""
    for n, k in F:
        q = V[k]; m = len(k)
        if m != 4: continue
        a, b = q[1]-q[0], q[3]-q[0]; la, lb = np.linalg.norm(a), np.linalg.norm(b)
        if la < lb: q = np.roll(q,-1,0); la, lb = lb, la
        if lb < .55 or la < 1.3: continue
        at = lambda u,v: (q[0]*(1-u)+q[1]*u)*(1-v)+(q[3]*(1-u)+q[2]*u)*v; i0 = .07/lb+.03; j0 = .07/la+.015; h = min(.10,.03+lb*.012); w = h*.9; N = max(1,min(14,round(la/gap)))
        for v in (i0,1-i0): s.beam(at(j0,v)+n*h*.4,at(1-j0,v)+n*h*.4,w,h,tone(col,.92),up=n,kind='bar')
        for i in range(N+1): u = j0+(1-2*j0)*i/N; s.beam(at(u,i0)+n*h*.4,at(u,1-i0)+n*h*.4,w,h,tone(col,g.uniform(.84,1.0)),up=n,kind='bar')
        s.bolts([at(j0+(1-2*j0)*(i+.5)/N,v)+n*h*.9 for i in range(N) for v in (i0,1-i0)],n,.035,.03)
        if lb > 1.4:
            for i in range(N):
                if g.random() < .30:
                    u0, u1 = [j0+(1-2*j0)*(i+t)/N for t in (.2,.8)]; v0 = g.uniform(.2,.4); v1 = v0+min(.4,1./lb); p = [at(u0,v0),at(u1,v0),at(u1,v1),at(u0,v1)]; c = tone(col,g.uniform(.72,1.15)); s.hull([[x+n*.004 for x in p],[x+n*.035 for x in p]],c)
                    s.bolts([p[j]*.88+sum(p)/4*.12+n*.035 for j in range(4)],n,.025,.02)

def prism(V):
    """(axis, centre, [(height, radius)], sides) when V is regular rings on one axis."""
    F, _ = faces(V)
    for n, k in sorted(F,key=lambda f:-len(f[1])):
        m = len(k)
        if m < 8 or len(V)%m: break
        c = V[k].mean(0); h = (V-c)@n; r = np.linalg.norm(V-c-np.outer(h,n),axis=1)
        R_, _ = along((0,0,0),n); q = (V[k]-c)@R_; an = np.sort(np.arctan2(q[:,1],q[:,0])); an = np.diff(np.r_[an,an[0]+math.tau])
        if np.std(r[k]) > .04*r[k].mean() or np.abs(an*m/math.tau-1).max() > .22: continue
        o = np.argsort(-h); rows = [o[i*m:(i+1)*m] for i in range(len(V)//m)]
        if all(np.ptp(h[q]) < .02+.03*r.max() and np.std(r[q]) < .05*r[q].mean()+.01 for q in rows): return n, c, [(h[q].mean(),r[q].mean()) for q in rows], m
    return None

@whole
def turned(s, n, c, rows, col, g):
    """A drum, pipe or collar: smooth, with rolled hoops, flanges and bolts by its size."""
    R = max(r for _,r in rows); L = rows[0][0]-rows[-1][0]; N = 36 if R > 2 else 28 if R > .8 else 20 if R > .3 else 14
    Rm, _ = along((0,0,0),n); ring = lambda h,r: [c+n*h+Rm@np.array([r*math.cos(math.tau*i/N),r*math.sin(math.tau*i/N),0]) for i in range(N)]
    rr = [(rows[0][0],rows[0][1]*.94)]+[(rows[0][0]-.05*R,rows[0][1])]+rows[1:-1]+[(rows[-1][0]+.05*R,rows[-1][1])]+[(rows[-1][0],rows[-1][1]*.94)]; rr = rr[::-1]
    s.loft([ring(h,r) for h,r in rr],[c+n*h for h,_ in rr],[wear(col,.2)]+[col]*(len(rr)-3)+[wear(col,.2)] if len(rr) > 3 else col,(True,True),hard=(1,2,len(rr)-2,len(rr)-3))
    lo, hi = rows[-1], rows[0]; rad = lambda t: lo[1]+(hi[1]-lo[1])*t
    if L > 2.2*R and len(rows) == 2:
        k = max(1,int(L/max(1.6,2.2*R)))
        for i in range(k+1):
            t = .03+.94*i/k; h = lo[0]+L*t; r = rad(t); w = .05+.03*R; s.loft([ring(h-w,r*1.0),ring(h-w,r*1.07+.02),ring(h+w,r*1.07+.02),ring(h+w,r*1.0)],[c+n*(h+q) for q in (-w,-w,w,w)],[tone(col,.8),wear(col,.15),tone(col,.9)],(False,False),hard=(0,1,2,3))
            if R > .22: m = 16 if R > .8 else 10; s.bolts([c+n*(h+w)+Rm@np.array([(r*1.035+.01)*math.cos(math.tau*q/m),(r*1.035+.01)*math.sin(math.tau*q/m),0]) for q in range(m)],n,.02+.02*min(R,1.5),.03)
        if R > .45: s.beam(c+n*(lo[0]+.05*L)+Rm@np.array([rad(.05)*1.01,0,0]),c+n*(lo[0]+.95*L)+Rm@np.array([rad(.95)*1.01,0,0]),.06,.03,tone(col,.7),up=Rm[:,0],kind='bar')
    elif R > .5:                                               # a wheel, lid or collar: a dished end and studs
        for h,sg,r in ((hi[0],1,hi[1]),(lo[0],-1,lo[1])):
            s.loft([ring(h,r*.78),ring(h+sg*.03*R,r*.74),ring(h+sg*.03*R,r*.40),ring(h-sg*.02*R,r*.36)],[c+n*(h+sg*q*R) for q in (0,.03,.03,-.02)],[wear(col,.2),tone(col,1.06),tone(col,.7)],(False,True),hard=(0,1,2,3))
            m = 12 if R < 1.5 else 20; s.bolts([c+n*(h+sg*.0)+Rm@np.array([r*.86*math.cos(math.tau*q/m),r*.86*math.sin(math.tau*q/m),0]) for q in range(m)],n*sg,.03*R+.01,.03*R)

@whole
def spoil(s, V, col, g, tri=None):
    """A lump of spoil: the old hull, its faces broken up, with scrap lying on it."""
    F, _ = faces(V) if tri is None else (None,0); T = np.array([[V[k[0]],V[k[i]],V[k[i+1]]] for n,k in F for i in range(1,len(k)-1)]) if tri is None else tri; mid = V.mean(0); T = out(T,mid) if tri is None else T
    size = np.ptp(V,axis=0).max(); cell = max(.55,min(1.25,size/9)); low = V[:,1].min()
    for _ in range(5):
        L = np.stack([np.linalg.norm(T[:,(i+1)%3]-T[:,i],axis=1) for i in range(3)],1); big = L.max(1) > cell
        if not big.any(): break
        B, k = T[big], L[big].argmax(1); r = np.arange(len(B)); a, b, c = B[r,k], B[r,(k+1)%3], B[r,(k+2)%3]; m = (a+b)/2; T = np.concatenate([T[~big],np.stack([a,m,c],1),np.stack([m,b,c],1)])
    u, inv = np.unique(np.round(T.reshape(-1,3),2),axis=0,return_inverse=True); inv = inv.ravel(); N = np.zeros((len(u),3)); f = np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); np.add.at(N,inv,np.repeat(f,3,0)); N /= np.linalg.norm(N,axis=1,keepdims=True)+1e-9
    q = np.random.default_rng(g.randrange(1<<30)); d = q.normal(size=len(u))*.13*cell-.04*cell; d[u[:,1] < low+.15] = 0; u = u+N*d[:,None]+q.normal(size=u.shape)*.05*cell*(d != 0)[:,None]; T = u[inv].reshape(-1,3,3)
    sh = q.uniform(.84,1.14,len(T)); alt = [tone(H.rust(col,.35),1.), tone(col,.8), col]; pickc = q.integers(0,7,len(T))
    for j in range(3):
        for b in range(4):
            k = (np.minimum(pickc,2) == j)&(np.digitize(sh,(.92,1.0,1.07)) == b)
            if k.any(): s.tris(T[k],tone(alt[j],(.88,.96,1.03,1.1)[b]))
    f = np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); ar = np.linalg.norm(f,axis=1)/2; up = np.where((f[:,1] > .35*2*ar)&(ar > .02))[0]
    if len(up):
        for k in q.choice(up,min(26,max(3,int(ar[up].sum()*.30)))): Y.scrap(s,random.Random(int(q.integers(1<<30))),T[k].mean(0)+np.array([0,.03,0]),float(q.uniform(.25,.75)))

@whole
def far_works(s, V, col, g):
    """A far slab: a storeyed front of the same outline, seen from the yard."""
    c = V.mean(0); F, _ = faces(V*1.); eye = np.array([0,3.,-5.]); n, k = max(((n,k) for n,k in F if abs(n[1]) < .5),key=lambda f:(f[0]@(eye-c)/np.linalg.norm(eye-c))*np.ptp(V[f[1]],axis=0).max()**2)
    n = np.array([n[0],0,n[2]]); n /= np.linalg.norm(n); u = np.array([n[2],0,-n[0]]); q = V[k]; X, Yv = q@u, q[:,1]; d = (V@n).min(); dep = (V@n).max()-d; face = (q@n).max(); W = V.copy(); bevel(s, c+(W-c)*np.array([.985,.99,.985]), tone(col,.86), .12)
    def span(y):
        xs = []
        for i in range(len(q)):
            j = (i+1)%len(q); y0, y1 = Yv[i], Yv[j]
            if (y0-y)*(y1-y) <= 0 and abs(y1-y0) > 1e-6: xs.append(X[i]+(X[j]-X[i])*(y-y0)/(y1-y0))
        return (min(xs),max(xs)) if len(xs) > 1 else None
    y0, y1 = max(-1,Yv.min()), Yv.max(); fl = 2.9; N = int((y1-y0)/fl)
    fn = lambda x,y,o: u*x+n*(plane(x,y)+o)+np.array([0,y,0]); A = np.c_[X,Yv,np.ones(len(q))]; co = np.linalg.lstsq(A,q@n,rcond=None)[0]; plane = lambda x,y: co[0]*x+co[1]*y+co[2]
    for i in range(N):
        ya, yb = y0+fl*i, y0+fl*(i+1); a, b = span(ya+.02), span(yb-.02)
        if not a or not b: continue
        x0, x1 = max(a[0],b[0]), min(a[1],b[1])
        if x1-x0 < 1.6: continue
        cc = tone(col,g.uniform(.92,1.08)); m = max(1,round((x1-x0)/2.2)); lo, hi = tone(col,.80), wear(col,.12); o = .32
        P0 = lambda x,y,o_=o: fn(x,y,o_)
        s.beam(P0(x0-.1,yb,o*.7),P0(x1+.1,yb,o*.7),.55,.22,hi,up=(0,1,0),kind='bar')
        for j in range(m+1): x = x0+(x1-x0)*j/m; s.beam(P0(x,ya,o*.45),P0(x,yb,o*.45),.34,.40,cc,up=n,kind='bar')
        for j in range(m):
            xa, xb = x0+(x1-x0)*j/m+.2, x0+(x1-x0)*(j+1)/m-.2; r = g.random(); s.quad(*[P0(x,y,.03) for x,y in ((xa,ya),(xb,ya),(xb,yb),(xa,yb))][::1 if np.cross(P0(xb,ya,0)-P0(xa,ya,0),P0(xb,yb,0)-P0(xa,ya,0))@n > 0 else -1],tone('st1',g.uniform(1.0,1.5)) if r < .62 else lo)
            s.beam(P0(xa,ya+.55,.16),P0(xb,ya+.55,.16),.30,1.0,tone(cc,.95),up=(0,1,0),kind='bar')
            if r < .62: xm = (xa+xb)/2; s.beam(P0(xm,ya+1.,.10),P0(xm,yb,.10),.08,.08,lo,up=n,kind='bar'); s.beam(P0(xa,ya+1.95,.10),P0(xb,ya+1.95,.10),.08,.08,lo,kind='bar')
        if i%2 == 1 and g.random() < .6: s.rail([P0(x0,yb+.1,.75),P0(x1,yb+.1,.75)],1.1,lo,2.2)
    t = span(y1-.3)
    if t and t[1]-t[0] > 2: x = t[0]+(t[1]-t[0])*g.uniform(.3,.7); s.cyl(fn(x,y1-1.,-1.),fn(x,y1+2.6,-1.),.42,col=tone(col,.9)); s.cyl(fn(x,y1+2.6,-1.),fn(x,y1+2.8,-1.),.6,col=tone(col,.7))
    x = X.min()+(np.ptp(X))*g.uniform(.2,.8); sp = span(y0+.5)
    if sp and sp[0] < x < sp[1]: s.pipe([fn(x,y0,.85),fn(x,y0+(y1-y0)*.55,.85)],.26,10,tone(col,.92))

# --- the great wheel ----------------------------------------------------------------------
AX = np.array([.225,0,.9744]); WC = np.array([-11.1,6.9,-35.8]); WX = np.array([.9744,0,-.225]); WY = np.array([0,1.,0])
def in_wheel(V):
    m = (V.min(0)+V.max(0))/2; d = V-WC; h = d@AX; r = np.linalg.norm(d-np.outer(h,AX),axis=1); md = m-WC; hm = md@AX; rm = np.linalg.norm(md-AX*hm)
    return (len(V) >= 48 and rm < 1.7 and r.max() < 11.2 and abs(hm) < 5) or (rm < 6.1 and r.max() < 8.9 and -5 < hm < 5 and m[1] > 1.2) or (len(V) >= 36 and rm < 2.6 and abs(hm) < 5)
@whole
def wheel(s):
    g = random.Random(9); P_ = lambda r,a,h: WC+AX*h+(WX*math.cos(a)+WY*math.sin(a))*r
    def revolve(prof, col, n=96, segs=None):
        """prof: closed loop of (r,h), going round with the solid on its left."""
        prof = [np.array(p,float) for p in prof]
        for i in range(len(prof)):
            p, q = prof[i], prof[(i+1)%len(prof)]; nr, nh = q[1]-p[1], p[0]-q[0]; l = math.hypot(nr,nh); nr, nh = nr/l, nh/l; T = {}; M = {}
            for k in range(n):
                a, b = math.tau*k/n, math.tau*(k+1)/n; A, B, C_, D_ = P_(p[0],a,p[1]), P_(p[0],b,p[1]), P_(q[0],b,q[1]), P_(q[0],a,q[1]); Na, Nb = [(WX*math.cos(t)+WY*math.sin(t))*nr+AX*nh for t in (a,b)]; key = segs[k*len(segs)//n] if segs else 0
                w = [[A,B,C_],[A,C_,D_]]; m = [[Na,Nb,Nb],[Na,Nb,Na]]
                if np.cross(B-A,C_-A)@Na < 0: w = [t[::-1] for t in w]; m = [t[::-1] for t in m]
                T.setdefault(key,[]).extend(w); M.setdefault(key,[]).extend(m)
            f = 1.0 if abs(nh) > .7 else .84
            for key in T: s.tris(np.array(T[key]),tone(key if segs else col,f),np.array(M[key]))
    ring = lambda r0,r1,h0,h1,e=.06: [(r0,h1-e),(r0,h0+e),(r0+e,h0),(r1-e,h0),(r1,h0+e),(r1,h1-e),(r1-e,h1),(r0+e,h1)]
    base = lambda *cs: [tone(rgb_(c),g.uniform(.88,1.1)) for c in cs for _ in range(1)]
    rgb_ = H.rgb; R1, R2, S1, S2, T1 = np.array([.44,.27,.20]), np.array([.40,.36,.32]), np.array([.24,.29,.33]), np.array([.40,.43,.46]), np.array([.19,.29,.30])
    pal = [R1,S1,R2,S2,R1,T1,S1,R2]; sg = [tone(pal[g.randrange(8)],g.uniform(.85,1.12)) for _ in range(24)]; sg2 = [tone(pal[g.randrange(8)],g.uniform(.7,.95)) for _ in range(16)]
    revolve(ring(8.2,9.72,-2.8,2.3),R1,segs=sg2)                 # the drum
    revolve(ring(8.1,10.2,-4.5,-3.2),S1,segs=sg2[::-1]); revolve(ring(8.05,9.95,2.15,2.95),R2,segs=sg)
    revolve(ring(7.45,8.06,2.45,3.05),S2,segs=[tone(S2,g.uniform(.9,1.1)) for _ in range(12)]); revolve(ring(6.15,6.9,-2.4,2.7),tone(S1,.55)); revolve(ring(6.85,7.5,1.7,2.35),tone(T1,.7),segs=[tone(T1,g.uniform(.6,.85)) for _ in range(12)])
    # ring gear, cast teeth on the front rim
    m = 84
    for k in range(m):
        if k in (11,12,37,60): continue                          # teeth it has lost
        a = math.tau*k/m; w0, w1 = .30/9.95, .155/10.4; pr = [(9.93,-w0),(10.12,-w0*.86),(10.40,-w1),(10.40,w1),(10.12,w0*.86),(9.93,w0)]; f = [P_(r,a+t,2.86) for r,t in pr]; b = [P_(r,a+t,2.24) for r,t in pr]; c = tone(sg[k*24//m],.95); mid = P_(10.1,a,2.55)
        T = [[f[0],f[i],f[i+1]] for i in range(1,5)]+[[b[0],b[i],b[i+1]] for i in range(1,5)]; s.tris(out(np.array(T),mid),c); T = sum([[[f[i],f[i+1],b[i+1]],[f[i],b[i+1],b[i]]] for i in range(5)],[]); s.tris(out(np.array(T),mid),wear(c,.25))
    for k in range(24):                                          # segment joints: a strap and its bolts
        a = math.tau*k/24; q = [P_(r,a+t/r,2.955) for r,t in ((8.18,-.24),(9.75,-.24),(9.75,.24),(8.18,.24))]; c = tone(S1,g.uniform(.7,1.0)); q = q[::-1] if np.cross(q[1]-q[0],q[2]-q[0])@AX < 0 else q; s.hull([q,[p+AX*.05 for p in q]],c)
        s.bolts([P_(r,a+t/r,3.005) for r in (8.35,8.75,9.2,9.6) for t in (-.14,.14)],AX,.045,.045)
        a += math.tau/48; s.bolts([P_(r,a+t,2.955) for r in (8.3,9.7) for t in (-.07,-.02,.03,.08)],AX,.035,.035)
        if k%2 == 0: q = [P_(r,a+t/r,2.956) for r,t in ((8.6,-.34),(9.35,-.34),(9.35,.34),(8.6,.34))]; q = q[::-1] if np.cross(q[1]-q[0],q[2]-q[0])@AX < 0 else q; s.poly(q,'ink')
    for k in range(48): a = math.tau*k/48; s.bolts([P_(7.75,a,3.05)],AX,.055,.05)
    for k in range(36): a = math.tau*k/36; s.beam(P_(6.9,a,2.05),P_(7.5,a,2.05),.05,.55,tone(S1,.6),up=AX,kind='bar')
    # spokes: box girders with flanges and lightening holes
    for k in range(9):
        a = math.tau*k/9+.16; c = tone(S1 if k%3 else R1,g.uniform(.55,.72)); e = WX*-math.sin(a)+WY*math.cos(a); d = WX*math.cos(a)+WY*math.sin(a); r0, r1 = 1.9, 6.3; w = lambda r: .62-.05*(r-r0)
        for sd in (-1,1): s.beam(P_(r0,a,1.3)+e*sd*w(r0),P_(r1,a,1.3)+e*sd*w(r1),.09,1.7,tone(c,1.1),up=AX,kind='bar')
        cells = np.linspace(r0,r1,6)
        for ra, rb in zip(cells[:-1],cells[1:]):
            rm = (ra+rb)/2; hr = .27; K = 16; o = []; h = []
            for i in range(K):
                t = math.tau*(i+.5)/K; x, y = math.cos(t), math.sin(t); f = 1/max(abs(x),abs(y)); o.append(WC+AX*1.95+d*(rm+x*f*(rb-ra)/2)+e*y*f*w(rm+x*f*(rb-ra)/2)); h.append(WC+AX*1.95+d*(rm+x*hr)+e*y*hr)
            for i in range(K): j = (i+1)%K; T = np.array([[o[i],o[j],h[j]],[o[i],h[j],h[i]]]); T = T if np.cross(T[0,1]-T[0,0],T[0,2]-T[0,0])@AX > 0 else T[:,::-1]; s.tris(T,c); b0, b1 = h[i]-AX*.5, h[j]-AX*.5; W = np.array([[h[i],h[j],b1],[h[i],b1,b0]]); m_ = (h[i]+h[j])/2-(WC+AX*1.95+d*rm); W = W if np.cross(W[0,1]-W[0,0],W[0,2]-W[0,0])@m_ < 0 else W[:,::-1]; s.tris(W,wear(c,.12) if i%2 else tone(c,.7))
            s.beam(WC+AX*1.3+d*rb-e*w(rb),WC+AX*1.3+d*rb+e*w(rb),.06,1.2,tone(c,.8),up=AX,kind='bar')
    revolve(ring(3.6,4.25,-.4,2.25),tone(S1,.6)); revolve(ring(.0+.3,2.35,-1.2,2.5),T1,n=48); revolve(ring(1.0,2.0,2.45,3.7),S2,n=48); revolve(ring(.02,1.5,3.6,4.9),tone(S1,.9),n=40); revolve(ring(1.35,1.78,4.0,4.3),S2,n=40)
    s.bolts([P_(2.17,math.tau*k/20,2.5) for k in range(20)],AX,.085,.09); s.bolts([P_(1.75,math.tau*k/12,3.7) for k in range(12)],AX,.11,.12); s.bolts([P_(1.0,math.tau*k/8,4.9) for k in range(8)],AX,.09,.09)
    for k in range(9): a = math.tau*(k+.5)/9+.16; s.beam(P_(2.2,a,1.),P_(3.7,a,1.),.10,1.3,tone(S1,.55),up=AX,kind='bar')

# --- everything else ------------------------------------------------------------------------
def remake(name, dump, kit='yard_shell'):
    yard = kit == 'yard_shell'; f = lambda i,t,w: np.fromfile(f'{dump}/{kit}.{name}__0_{i}.bin',t).reshape(-1,w); p, c, i = f(0,'<f4',3).astype(float), f(3,'<f4',4)[:,:3], f(12,'<i4',3); s = Sector(name); tri = p[i][:,::-1]; col = c[i].mean(1).astype(float); n = dict(old=0,wheel=0,bar=0,turned=0,spoil=0,works=0,box=0,kept=0)
    from scipy.spatial import ConvexHull
    def settle(k, m0):
        """Nothing made again may leave the room its old piece took up."""
        if len(s.v) == m0: return
        v = np.concatenate([x.reshape(-1,3) for x in s.v[m0:]]); T = tri[k]; pad = .45 if yard else .12+.02*np.ptp(T,axis=(0,1)).max(); pad = 3. if name == 'Skyline' and yard else pad
        if (v.min(0) < T.min((0,1))-pad).any() or (v.max(0) > T.max((0,1))+pad).any() or not np.isfinite(v).all():
            if os.environ.get('SAY'): print('  back',len(T),T.min((0,1)).round(2),T.max((0,1)).round(2),'->',v.min(0).round(2),v.max(0).round(2))
            for L in (s.v,s.c,s.nn,s.gg): del L[m0:]
            H.GROUP[1] += 1; H.GROUP[0] = H.GROUP[1]; s.tris(tri[k],tuple(col[k].mean(0))); H.GROUP[0] = 0; n['put back'] = n.get('put back',0)+1
    last = None
    for k in lumps(tri):
        if last is not None: settle(*last)
        last = (k,len(s.v))
        T = tri[k]; b0, b1 = T.min((0,1)), T.max((0,1))
        if yard and name == 'South' and tuple(np.round(np.r_[b0,b1],1)) in OLD: n['old'] += 1; continue
        V = np.unique(np.round(T.reshape(-1,3),3),axis=0); C_ = tuple(col[k].mean(0)); ar = np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1); C_ = tuple((col[k]*ar[:,None]).sum(0)/max(ar.sum(),1e-9)); g = D(*b0,*b1)
        if yard and name == 'North' and in_wheel(V): n['wheel'] += 1; continue
        U = V-V.mean(0); E = np.linalg.svd(U,full_matrices=False)[2]; d = np.sort(np.ptp(U@E.T,axis=0))[::-1]; vol = abs(np.einsum('ij,ij->i',T[:,0]-V[0],np.cross(T[:,1]-V[0],T[:,2]-V[0])).sum()/6)
        if d[0] < .07:
            H.GROUP[1] += 1; H.GROUP[0] = H.GROUP[1]
            for cc in np.unique(np.round(col[k],3),axis=0): s.tris(T[(np.abs(col[k]-cc) < .002).all(1)],tuple(cc))
            H.GROUP[0] = 0; n['kept'] += 1; continue
        try: hv = ConvexHull(V).volume
        except Exception: hv = 1e9
        convex = len(V) >= 6 and vol > .97*hv; flatcol = np.ptp(col[k],axis=0).max() < .12
        if yard and name == 'Skyline':
            if len(V) == 12 or (d[0] > 9 and d[1] > 4 and convex and len(V) == 8): far_works(s,V,C_,g); n['works'] += 1; continue
        pr = prism(V) if convex or len(V) in (24,28,32,40) else None
        if pr and flatcol: turned(s,*pr[:3],C_,g); n['turned'] += 1; continue
        if convex and len(V) == 8 and d[0] > 4.5*d[1] and d[1] < 1.6:
            F,_ = faces(V); a = max(range(3),key=lambda q:0) ; e = sorted([(np.linalg.norm(V[x]-V[y]),x,y) for x in range(8) for y in range(x)],reverse=True)
            ends = sorted(F,key=lambda f:np.linalg.norm(np.ptp(V[f[1]],axis=0)))[:2]
            if len(ends) == 2 and all(len(f[1]) == 4 for f in ends) and not set(ends[0][1])&set(ends[1][1]):
                A, B = [V[f[1]] for f in ends]; q0, q1 = A.mean(0), B.mean(0); wA = sorted((np.linalg.norm(A[1]-A[0]),np.linalg.norm(A[2]-A[1]))); wB = sorted((np.linalg.norm(B[1]-B[0]),np.linalg.norm(B[2]-B[1])))
                if abs(wA[1]-wB[1]) < .18*wA[1] and abs(wA[0]-wB[0]) < .25*wA[0]:
                    j = 0 if np.linalg.norm(A[1]-A[0]) >= np.linalg.norm(A[2]-A[1]) else 1; up = A[(j+1)%4]-A[j]; up /= np.linalg.norm(up); s.beam(q0,q1,wA[0],wA[1],C_,up=up)
                    L_ = np.linalg.norm(q1-q0); dr = (q1-q0)/L_; sd = np.cross(dr,up)
                    if wA[0] > .28 and L_ > 3:                    # splices
                        for t in np.arange(1.4,L_-.8,2.9):
                            for e_ in (-1,1): c_ = q0+dr*t+up*e_*(wA[1]/2+.012); s.beam(c_-dr*.34,c_+dr*.34,wA[0]*.86,.026,wear(C_,.12),up=up,kind='bar'); s.bolts([c_+dr*x+sd*y*wA[0]+up*e_*.013 for x in (-.24,-.08,.08,.24) for y in (-.30,.30)],up*e_,.030,.026)
                    n['bar'] += 1; continue
        if yard and convex and (len(V) == 12 or (len(V) == 16 and d[2] > 1.2)) and d[2] > .55 and b0[1] < 1.6 and name != 'Wrecks': spoil(s,V,C_,g); n['spoil'] += 1; continue
        if convex:
            H.GROUP[1] += 1; H.GROUP[0] = H.GROUP[1]; F = bevel(s,V,C_,min(.12,max(.004,d[2]*.10)))
            if d[1] > .9: ribs(s,V,F,C_,g)
            H.GROUP[0] = 0; n['box'] += 1; continue
        H.GROUP[1] += 1; H.GROUP[0] = H.GROUP[1]
        for cc in np.unique(np.round(col[k],3),axis=0): m = (np.abs(col[k]-cc) < .002).all(1); s.tris(T[m],tuple(cc))
        if d[0] > 2.5 and d[2] < .6 and len(V) == 32:              # corrugated sheet and stepped plate: bolts along both ends
            ax = E[0]; h = U@ax; f_ = E[2] if E[2]@(np.array([0,2,-5.])-V.mean(0)) > 0 else -E[2]
            for e_ in (h.min()+.25,h.max()-.25): w = np.ptp(U@E[1]); m = max(3,int(w/.5)); s.bolts([V.mean(0)+ax*e_+E[1]*w*((i+.5)/m-.5)+f_*np.ptp(U@E[2])/2 for i in range(m)],f_,.05,.05)
        H.GROUP[0] = 0; n['kept'] += 1
    settle(*last); print(name,n); return s

def kit(out_, dump, track):
    """The film kit's pieces for the same place (Foundry.res), and the hiding box."""
    a = [remake(n,dump,'foundry') for n in ('North','East','South','West','Skyline','ApronEdge')]; H.FAR_PX = 22.; H.CAMS = track; H.CAST = False; ground = [remake(n,dump) for n in ('North','East','South','West','ApronEdge')]
    m = H.write_raw(out_+'/yard',a,np.concatenate([g.arrays()[0] for g in ground])); H.CAMS = None; m += sum((H.write_raw(out_+'/'+n.lower(),[remake(n,dump,'foundry')]) for n in ('Pod','Shutter')),[]); print(sum(k['tris'] for k in m),sum(k['verts'] for k in m))

if __name__ == '__main__':
    if sys.argv[1] == 'kit': kit(sys.argv[2],sys.argv[3],(sys.argv[4],'heaps')); sys.exit()
    out_, dump = sys.argv[1:3]; H.FAR_PX = 22.; H.CAMS = (sys.argv[3],'heaps') if len(sys.argv) > 3 else None
    secs = {n:remake(n,dump) for n in ('North','East','South','West','Skyline','ApronEdge')}; wheel(secs['North'])
    g = random.Random(4); P.kiln(secs['South'],g); Y.bank(secs['South'],g,[(-1,18.6),(8,17.6),(17,16.4)],2.4,5.,pieces=26,steps=7); w = Sector('Wrecks'); P.carrier(w,g); secs['Wrecks'] = w; H.ground(secs['ApronEdge'],False,5); H.drain(secs['ApronEdge'],(-9.5,-9.62),(9.,-9.62))
    m = H.write_raw(out_,list(secs.values())); print(sum(k['tris'] for k in m),sum(k['verts'] for k in m)); H.water(out_,os.path.join(out_,'contact.png'),False)

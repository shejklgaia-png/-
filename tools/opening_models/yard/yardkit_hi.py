"""Finer make of everything in yardkit.py, for the high-model mode. Importing it
swaps the makers in place, so road_yard.py lays out the very same yard with
them: every maker draws on its own dice and leaves the layout's dice exactly
where the plain one would have left them.
What is worth modelling: the film looks at the yard through long lenses, one
picture dot is 2-10 mm on the near things and about 10-15 mm on the skyline."""
import math, random, zlib
import numpy as np
import yardkit as Y
from yardkit import C, rot, along, tone, pick

PLAIN = {n: getattr(Y, n) for n in ('container','bale','wreck_car','scrap','bank','lamp_post','barrier','drum','tyre','pallet')}
S = Y.Sector
raw_tris = S.tris
def rgb(c): return np.array(C[c] if isinstance(c, str) else c, float)
def dice(*k): return zlib.crc32(repr(k).encode())
def wear(c, k=.30): return tuple(rgb(c)*(1-k)+np.array([.50,.50,.49])*k)       # a rubbed edge
def rust(c, k=.5): return tuple(rgb(c)*(1-k)+rgb('rustM')*k)

# --- core: optional smooth normals, finer rounds, edges with a width -----------------
GROUP = [0, 0]                                                 # the piece in hand, pieces so far
def tris(self, t, col, n=None):
    if not hasattr(self, 'nn'): self.nn = []; self.gg = []
    raw_tris(self, t, col); k = len(self.v[-1]); self.gg.append(np.full(k, GROUP[0]))
    if n is None: self.nn.append(np.full((k,3,3), np.nan))
    else: R, o = self.stack[-1]; self.nn.append(np.asarray(n, float).reshape(-1,3,3)@R.T)
S.tris = tris

def arrays(self):
    v = np.concatenate(self.v); c = np.concatenate(self.c); m = np.concatenate(self.nn)
    n = np.cross(v[:,1]-v[:,0], v[:,2]-v[:,0]); L = np.linalg.norm(n, axis=1); k = L > 1e-9; self.keepmask = k; v, c, n, m = v[k], c[k], n[k]/L[k,None], m[k]
    flat = np.repeat(n[:,None], 3, 1); q = m/np.maximum(np.linalg.norm(m, axis=2, keepdims=True), 1e-9); bad = np.isnan(m[:,0,0]); q[bad] = flat[bad]
    away = (q*flat).sum(2) < .05; q[away] = flat[away]
    return v, q, np.repeat(c[:,None], 3, 1)
S.arrays = arrays

def seg(r, big=1.):
    """Sides of a round thing of this radius."""
    return 6 if r < .035 else 8 if r < .09 else 10 if r < .2 else 14 if r < .45 else 20 if r < 1. else 28 if r < 2.5 else 40

def loft(self, rings, axis, col, cap=(True,True), hard=()):
    """Smooth round loft; rings (k,n,3) counter-clockwise seen from the far end; axis (k,3) centres."""
    rings = np.asarray(rings, float); axis = np.asarray(axis, float); n = rings.shape[1]; cols = col if isinstance(col, list) else [col]*(len(rings)-1)
    for j in range(len(rings)-1):
        a, b = rings[j], rings[j+1]; A, B = np.roll(a,-1,0), np.roll(b,-1,0); d = axis[j+1]-axis[j]; L = np.linalg.norm(d)
        ra, rb = a-axis[j], b-axis[j+1]
        if L < 1e-6:                                          # a washer: flat
            t = np.concatenate([np.stack([a,A,B],1), np.stack([a,B,b],1)]); self.tris(t, cols[j]); continue
        d = d/L; ra = ra-np.outer(ra@d, d); rb = rb-np.outer(rb@d, d); la, lb = np.linalg.norm(ra,axis=1).mean(), np.linalg.norm(rb,axis=1).mean(); s = (la-lb)/L
        na = ra/max(la,1e-6)+d*s if la > 1e-6 else rb/max(lb,1e-6)+d*s; nb = rb/max(lb,1e-6)+d*s if lb > 1e-6 else na
        NA, NB = np.roll(na,-1,0), np.roll(nb,-1,0)
        self.tris(np.concatenate([np.stack([a,A,B],1), np.stack([a,B,b],1)]), cols[j], np.concatenate([np.stack([na,NA,NB],1), np.stack([na,NB,nb],1)]))
    for e, on in ((0,cap[0]),(-1,cap[1])):
        if not on: continue
        r = rings[e]; t = [[r[0], r[i+1], r[i]] if e == 0 else [r[0], r[i], r[i+1]] for i in range(1, n-1)]; self.tris(t, cols[e])
S.loft = loft

def cyl(self, p, q, r0, r1=None, n=12, col='st3', cap=True, bands=(), phase=0.):
    r1 = r0 if r1 is None else r1; R, L = along(p, q); p = np.array(p, float); n = max(seg(max(r0,r1)), 5); big = max(r0,r1)
    e = min(.012 if big < .3 else .025, big*.2, L*.2) if big > .05 else 0
    def ring(t, r): return np.array([(r*math.cos(phase+math.tau*i/n), r*math.sin(phase+math.tau*i/n), t) for i in range(n)])@R.T+p
    c0 = lambda t: p+R[:,2]*t
    cols = [col]
    prof = [(0,r0),(L,r1)] if not e or not cap else [(0,r0-e),(e,r0),(L-e,r1),(L,r1-e)]
    if e and cap: cols = [wear(col,.2), col, wear(col,.2)]
    self.loft([ring(t,r) for t,r in prof], [c0(t) for t,_ in prof], cols, (cap,cap))
    for a, b, k, cc in bands:
        ra, rb = (r0+(r1-r0)*a)*k, (r0+(r1-r0)*b)*k; ia, ib = ra/k*.98, rb/k*.98; w = min((b-a)*L*.2, .02)
        pr = [(a*L,ia),(a*L,ra-w),(a*L+w,ra),(b*L-w,rb),(b*L,rb-w),(b*L,ib)]
        rings = [ring(t,r) for t,r in pr]
        self.loft(rings[1:-1], [c0(t) for t,_ in pr[1:-1]], [wear(cc,.2), cc, wear(cc,.2)], (True,True) if k > 1.3 else (False,False))
        if k <= 1.3:
            for x, y in ((0,1),(4,5)):
                u, v = rings[x], rings[y]; U, V_ = np.roll(u,-1,0), np.roll(v,-1,0); self.tris(np.concatenate([np.stack([u,U,V_],1),np.stack([u,V_,v],1)]), tone(cc,.8))
S.cyl = cyl

def pipe(self, pts, r, n=8, col='rustM'):
    pts = [np.array(p, float) for p in pts]; n = max(4 if r < .04 else 6, min(n if r < .04 else 99, seg(r)))
    if r > .08 and len(pts) > 2:                              # an elbow is bent, not mitred
        out = [pts[0]]
        for a, b, c in zip(pts[:-2], pts[1:-1], pts[2:]):
            u, w = a-b, c-b; lu, lw = np.linalg.norm(u), np.linalg.norm(w); k = min(r*2.4, lu*.45, lw*.45); u, w = u/lu, w/lw
            if u@w > -.995: out += [b+u*k*(1-t)**2+w*k*t**2 for t in (0,.33,.67,1)]
            else: out.append(b)
        pts = out+[pts[-1]]
    rings = []; side = None
    for i, p in enumerate(pts):
        d = pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]; d /= np.linalg.norm(d)
        if side is None: side = np.cross(d,(0,1,0)) if abs(d[1]) < .9 else np.array([1.,0,0])
        side = side-d*side.dot(d); side /= np.linalg.norm(side); o = np.cross(d, side)
        rings.append(np.array([p+r*(math.cos(math.tau*k/n)*side+math.sin(math.tau*k/n)*o) for k in range(n)]))
    self.loft(rings, pts, col, (r > .03, r > .03))
S.pipe = pipe

plain_box, plain_beam = S.box, S.beam
def box(self, c, s, col, r=(0,0,0), ch=0., taper=1., shear=0.):
    m = min(s)
    if ch <= 0 and m < .07: return plain_box(self, c, s, col, r, 0., taper, shear)
    e = ch if ch > 0 else min(.018, m*.12)
    x, y, z = [k/2 for k in s]; R = rot(*r); c = np.array(c, float); hi = wear(col, .22)
    def corner(sx, sy, sz):
        k = taper if sy > 0 else 1.; sh = shear if sy > 0 else 0.; X, Z = x*k, z*k
        return [np.array(p)@R.T+c for p in ((sx*X+sh, sy*(y-e), sz*(Z-e)), (sx*(X-e)+sh, sy*y, sz*(Z-e)), (sx*(X-e)+sh, sy*(y-e), sz*Z))]
    K = {(a,b,d): corner(a,b,d) for a in (-1,1) for b in (-1,1) for d in (-1,1)}; mid = c+np.array([shear/2,0,0])@R.T; F = []; E = []
    def add(lst, p):
        p = np.array(p); 
        if np.cross(p[1]-p[0], p[2]-p[0])@(p.mean(0)-mid) < 0: p = p[::-1]
        lst += [[p[0],p[i],p[i+1]] for i in range(1,len(p)-1)]
    for a in (-1,1):
        add(F, [K[a,u,v][0] for u,v in ((-1,-1),(1,-1),(1,1),(-1,1))]); add(F, [K[u,a,v][1] for u,v in ((-1,-1),(1,-1),(1,1),(-1,1))]); add(F, [K[u,v,a][2] for u,v in ((-1,-1),(1,-1),(1,1),(-1,1))])
        for b in (-1,1):
            add(E, [K[a,b,-1][0],K[a,b,1][0],K[a,b,1][1],K[a,b,-1][1]]); add(E, [K[a,-1,b][0],K[a,1,b][0],K[a,1,b][2],K[a,-1,b][2]]); add(E, [K[-1,a,b][1],K[1,a,b][1],K[1,a,b][2],K[-1,a,b][2]])
            for d in (-1,1): add(E, K[a,b,d])
    self.tris(F, col); self.tris(E, hi)
S.box = box

def bolts(self, spots, up, r=.022, h=.016, col='st5'):
    """Hexagon heads at spots, standing on a face that looks along up."""
    up = np.array(up, float); up /= np.linalg.norm(up); R, _ = along((0,0,0), up); t = []
    for p in spots:
        a = [np.array(p, float)+R@np.array([r*math.cos(math.tau*i/6), r*math.sin(math.tau*i/6), 0]) for i in range(6)]; b = [q+up*h for q in a]
        for i in range(6): j = (i+1)%6; t += [[a[i],a[j],b[j]],[a[i],b[j],b[i]]]
        t += [[b[0],b[i],b[i+1]] for i in range(1,5)]
    self.tris(t, col)
S.bolts = bolts

def beam(self, p, q, w, h, col, up=(0,1,0), ch=0., kind=None):
    """Small ones stay bars with a bevel; what is a foot across is rolled steel."""
    p, q = np.array(p, float), np.array(q, float); L = np.linalg.norm(q-p); m = min(w,h)
    if m < .05 or L < 1e-3: return plain_beam(self, p, q, w, h, col, up, 0.)
    if m < .125 or L < 4*max(w,h) or kind == 'bar': return plain_beam(self, p, q, w, h, col, up, ch if ch > 0 else m*.13)
    R, L = along(p, q, up); o = (p+q)/2; x, y = w/2, h/2; f = max(.012, h*.085); g = max(.010, w*.07); e = min(.35*f, .012)
    sec = [(-x,-y),(x,-y),(x,-y+f),(g,-y+f*1.35),(g,y-f*1.35),(x,y-f),(x,y),(-x,y),(-x,y-f),(-g,y-f*1.35),(-g,-y+f*1.35),(-x,-y+f)]
    lo = tone(col,.80); web = tone(col,.86); edge = wear(col,.32); cols = [tone(col,.92),edge,lo,web,lo,edge,wear(col,.08),edge,lo,web,lo,edge]
    a = np.array([(u,v,-L/2) for u,v in sec])@R.T+o; b = np.array([(u,v,L/2) for u,v in sec])@R.T+o
    for i in range(12): j = (i+1)%12; self.tris([[a[i],a[j],b[j]],[a[i],b[j],b[i]]], cols[i])
    for r, s in ((a,1),(b,-1)):
        for quad in ((0,1,2,11),(5,6,7,8),(10,3,4,9)): z = [r[k] for k in quad]; z = z[::-1] if s > 0 else z; self.tris([[z[0],z[1],z[2]],[z[0],z[2],z[3]]], edge)
    if m > .19:                                               # stiffeners and splice plates
        k = max(1, int(L/2.6)); d = (q-p)/L; u = R[:,1]; s_ = R[:,0]
        for i in range(1, k+1):
            c = p+d*L*i/(k+1)
            for s in (-1,1):
                n0 = c+s_*s*g; n1 = c+s_*s*(x-.008); z = [n0-u*(y-f), n1-u*(y-f), n1+u*(y-f), n0+u*(y-f)]
                self.tris([[z[0],z[1],z[2]],[z[0],z[2],z[3]],[z[2],z[1],z[0]],[z[3],z[2],z[0]]], lo)
S.beam = beam

def ibeam(self, p, q, w, h, col, up=(0,1,0), t=.12): beam(self, p, q, w, h, col, up)
S.ibeam = ibeam

def gusset(self, c, d1, d2, size, col='st4', t=.02):
    """A triangular plate in the corner of two members."""
    c, d1, d2 = [np.array(k, float) for k in (c,d1,d2)]; d1 /= np.linalg.norm(d1); d2 /= np.linalg.norm(d2); n = np.cross(d1,d2); n /= np.linalg.norm(n)
    o = [c, c+d1*size, c+d1*size+d2*size*.25, c+d2*size+d1*size*.25, c+d2*size]; a = [k+n*t for k in o]; b = [k-n*t for k in o]
    self.poly(a, col); self.poly(b[::-1], col)
    for i in range(5): j = (i+1)%5; self.quad(b[i],b[j],a[j],a[i],wear(col,.3))
    for s, f in ((1,a),(-1,b)): self.bolts([k+d1*size*u+d2*size*v+n*s*t for k in (c,) for u,v in ((.25,.2),(.65,.15),(.2,.65))], n*s, .020, .014)
S.gusset = gusset

def rail(self, pts, h=1.05, col='haz', post=1.5):
    """Tubular hand rail along a path at floor height."""
    pts = [np.array(p, float) for p in pts]
    for a, b in zip(pts[:-1], pts[1:]):
        L = np.linalg.norm(b-a); k = max(1, int(round(L/post)))
        for i in range(k+1): c = a+(b-a)*i/k; self.pipe([c, c+(0,h,0)], .024, 6, col)
        for y in (h, h*.52): self.pipe([a+(0,y,0), b+(0,y,0)], .024 if y == h else .018, 6, col)
        R, _ = along(a, b); self.beam(a+(0,.06,0), b+(0,.06,0), .012, .11, tone(col,.8))
S.rail = rail

def own(rng, *key):
    """Dice of its own for one piece, from the layout's state; then the layout's are moved on as before."""
    return random.Random(zlib.crc32(repr((rng.getstate()[1][:8], rng.getstate()[1][-1], key)).encode()))
class Dummy(S):
    def __init__(self): S.__init__(self, 'none')
def spend(name, rng, *a, **k):
    """Let the plain maker roll the layout's dice, its work thrown away."""
    f = PLAIN[name]; sv = {n: getattr(Y, n) for n in PLAIN}
    for n in PLAIN: setattr(Y, n, PLAIN[n])
    try: return f(Dummy(), rng, *a, **k)
    finally:
        for n, v in sv.items(): setattr(Y, n, v)

# --- a wall with a grid of recesses --------------------------------------------------
def panel(self, a, b, h, nx, ny, col, back='ink', deep=.18, pier=.22, sill=.30, g=None, dead=.35):
    """Piers and sills standing out of a dark back, some openings boarded. a -> b on the ground, faces cross(b-a, up)."""
    a, b = np.array(a, float), np.array(b, float); u = b-a; W = np.linalg.norm(u); u /= W; n = np.cross(u,(0,1,0)); P = lambda x,y,z: a+u*x+np.array([0,y,0])+n*z
    self.quad(P(0,0,0),P(W,0,0),P(W,h,0),P(0,h,0),back); hi = wear(col,.12); lo = tone(col,.62)
    for i in range(nx+1):
        x0 = max(0, i*W/nx-pier/2); x1 = min(W, i*W/nx+pier/2)
        self.quad(P(x0,0,deep),P(x1,0,deep),P(x1,h,deep),P(x0,h,deep),col); self.quad(P(x0,0,0),P(x0,0,deep),P(x0,h,deep),P(x0,h,0),lo); self.quad(P(x1,0,deep),P(x1,0,0),P(x1,h,0),P(x1,h,deep),lo)
    for j in range(ny+1):
        y0 = max(0, j*h/ny-sill/2); y1 = min(h, j*h/ny+sill/2); z = deep*.86
        self.quad(P(0,y0,z),P(W,y0,z),P(W,y1,z),P(0,y1,z),tone(col,.94)); self.quad(P(0,y1,z),P(W,y1,z),P(W,y1,0),P(0,y1,0),hi); self.quad(P(0,y0,0),P(W,y0,0),P(W,y0,z),P(0,y0,z),lo)
    if g:
        for i in range(nx):
            for j in range(ny):
                k = g.random(); x0, x1 = (i*W/nx+pier/2, (i+1)*W/nx-pier/2); y0, y1 = j*h/ny+sill/2, (j+1)*h/ny-sill/2
                if k < dead: cc = tone(g.choice([col,'rustD','st4','st3']), g.uniform(.7,1.)); f = g.choice([1.,1.,.5]); self.quad(P(x0,y0,deep*.45),P(x1,y0,deep*.45),P(x1,y0+(y1-y0)*f,deep*.45),P(x0,y0+(y1-y0)*f,deep*.45),cc)
                elif k < dead+.35:
                    xm = (x0+x1)/2; ym = y0+(y1-y0)*.6
                    self.quad(P(xm-.03,y0,.05),P(xm+.03,y0,.05),P(xm+.03,y1,.05),P(xm-.03,y1,.05),lo); self.quad(P(x0,ym-.03,.05),P(x1,ym-.03,.05),P(x1,ym+.03,.05),P(x0,ym+.03,.05),lo)
S.panel = panel

# --- the pieces -----------------------------------------------------------------------
def ribbed(s, a, u, L, h, n, d, col, g, out, rows=3, dent=.02):
    """Trapezoid cladding from a along u, with dents. Outer face only."""
    a, u, out = np.array(a,float), np.array(u,float), np.array(out,float); xs = [(0.,0.)]
    for i in range(n):
        for t, o in ((i+.10,0),(i+.26,1),(i+.60,1),(i+.76,0)): xs.append((t/n*L,o*d))
    xs.append((L,0.)); ys = np.linspace(0,h,rows+1); dn = [(g.uniform(0,L),g.uniform(.2,.9)*h,g.uniform(.25,.8),g.uniform(.4,1.)*dent*2) for _ in range(3)]
    P = np.zeros((len(xs),rows+1,3))
    for i,(x,o) in enumerate(xs):
        for j,y in enumerate(ys):
            k = 0 if i in (0,len(xs)-1) or j in (0,rows) else sum(q*math.exp(-((x-dx)**2+(y-dy)**2)/w**2) for dx,dy,w,q in dn); P[i,j] = a+u*x+np.array([0,y,0])+out*(o-k)
    lo, sd, hi = tone(col,.80), tone(col,.90), col; flip = np.cross(u,(0,1,0))@out < 0
    for i in range(len(xs)-1):
        o0, o1 = xs[i][1], xs[i+1][1]; c0 = hi if o0 == o1 and o0 else (lo if o0 == o1 else sd); v = tone(c0, g.uniform(.96,1.04))
        for j in range(rows):
            q = [P[i,j],P[i+1,j],P[i+1,j+1],P[i,j+1]]; s.quad(*(q[::-1] if flip else q), v)

def container(s, at, yaw, L=6.06, col='rustM', door=None, detail=True, roll=0., pitch=0., frame=None):
    W, H = 2.44, 2.59; g = random.Random(dice(round(at[0],3),round(at[1],3),round(at[2],3),L)); frame = frame or tone(col,.74); hi = tone(col,1.10); ed = wear(frame,.25)
    with s.push(at, (pitch,yaw,roll)):
        # corner posts and rails, castings with their eyes
        for x in (-1,1):
            for z in (-1,1):
                s.box((x*(W/2-.075),H/2,z*(L/2-.075)),(.15,H-.24,.15),frame,ch=.02)
                for y in (.06,H-.06):
                    s.box((x*(W/2-.085),y,z*(L/2-.09)),(.18,.12,.18),ed,ch=.014)
                    if detail:
                        o = [(.032*math.cos(t)*(1.), .052*math.sin(t)) for t in np.linspace(0,math.tau,8,endpoint=False)]
                        f = [(x*(W/2+.0065), y+a, z*(L/2-.09)+b) for a,b in o]; s.poly(f if x < 0 else f[::-1], 'ink'); f = [(x*(W/2-.085)+a, y+b*.8, z*(L/2+.0015)) for a,b in o]; s.poly(f if z > 0 else f[::-1], 'ink')
            s.box((x*(W/2-.05),.08,0),(.10,.16,L-.34),frame,ch=.014 if detail else 0); s.box((x*(W/2-.045),H-.05,0),(.09,.09,L-.34),frame,ch=.012 if detail else 0)
            if detail:
                for z in (-.95,.95): s.quad(*[(x*(W/2+.002),y,z+q*x) for y,q in ((.03,.18),(.03,-.18),(.125,-.18),(.125,.18))],'ink')
        for z in (-1,1): s.box((0,.08,z*(L/2-.05)),(W-.34,.16,.10),frame,ch=.014 if detail else 0); s.box((0,H-.06,z*(L/2-.05)),(W-.34,.12,.10),frame,ch=.014 if detail else 0)
        n = int(L/(.29 if detail else .46)); h0, h = .16, H-.255; rw = 3 if detail else 1
        for x in (-1,1): ribbed(s,(x*(W/2-.075),h0,-L/2+.15),(0,0,1),L-.30,h,n,.040,col,g,(x,0,0),rw,.03 if detail else 0)
        ribbed(s,(-W/2+.15,h0,L/2-.075),(1,0,0),W-.30,h,8 if detail else 5,.040,col,g,(0,0,1),rw,.03 if detail else 0)
        # roof: shallow pressed fields
        k = max(5,int(L/.42)) if detail else 3; y = H-.035
        for i in range(k):
            z0 = -L/2+.1+(L-.2)*i/k; z1 = z0+(L-.2)/k; X = W/2-.09; a = [(-X,y-.0,z0),(X,y,z0),(X,y,z1),(-X,y,z1)]; b = [(-X+.12,y+.018,z0+.05),(X-.12,y+.018,z0+.05),(X-.12,y+.018,z1-.05),(-X+.12,y+.018,z1-.05)]; cc = tone(hi,g.uniform(.94,1.05))
            s.poly(b[::-1],cc)
            for q in range(4): r = (q+1)%4; s.quad(a[r],a[q],b[q],b[r],tone(cc,.88))
        s.quad((-W/2+.1,.05,-L/2+.1),(W/2-.1,.05,-L/2+.1),(W/2-.1,.05,L/2-.1),(-W/2+.1,.05,L/2-.1),'ink')
        z0 = -L/2+.06
        def leaf(x):
            """One door, hung at local x=0, reaching to -x*1.06; looks at -Z."""
            w, hh = 1.045, H-.33; c = -x*w/2; s.box((c,H/2,0),(w,hh,.05),hi,ch=.008)
            if not detail: return
            for i in range(5):
                yy = .30+i*(hh-.10)/5; t = (hh-.10)/5-.10; a = [(c-w/2+.07,yy),(c+w/2-.07,yy),(c+w/2-.07,yy+t),(c-w/2+.07,yy+t)]; b = [(c-w/2+.10,yy+.05),(c+w/2-.10,yy+.05),(c+w/2-.10,yy+t-.05),(c-w/2+.10,yy+t-.05)]
                A = [(p,q,-.026) for p,q in a]; B = [(p,q,-.050) for p,q in b]; s.poly(B[::-1],tone(hi,1.04))
                for q in range(4): r = (q+1)%4; s.quad(A[r],A[q],B[q],B[r],tone(hi,.80))
            for k in (.30,.76):
                xx = -x*k; s.cyl((xx,.17,-.085),(xx,H-.17,-.085),.021,n=8,col='st5')
                for yy in (.24,.92,1.66,H-.24): s.box((xx,yy,-.072),(.11,.055,.05),'st4')
                for yy in (.155,H-.155): s.box((xx+.02,yy,-.085),(.13,.05,.06),'st5')
                s.box((xx-x*.17,1.06,-.112),(.36,.035,.018),'st5'); s.box((xx-x*.33,1.06,-.085),(.06,.09,.06),'st4')
            for yy in (.35,.95,1.65,2.22): s.box((-x*.035,yy,-.035),(.10,.13,.05),ed)
            s.box((-x*.60,2.06,-.056),(.40,.17,.012),'sandL')
        for x in (-1,1):
            if door is None:
                with s.push((x*(W/2-.12),0,z0)): leaf(x)
            else:
                with s.push((x*(W/2-.04),0,z0-.03),(0,door*x,0)): leaf(x)
        if door is None: s.box((0,H/2,z0-.02),(.03,H-.36,.05),'ink'); s.quad((W/2-.1,.1,z0+.03),(-W/2+.1,.1,z0+.03),(-W/2+.1,H-.06,z0+.03),(W/2-.1,H-.06,z0+.03),tone('ink',1.))
        else:
            I = W/2-.13; zb, zf = L/2-.14, -L/2+.12
            s.quad((I,.17,zb),(-I,.17,zb),(-I,H-.12,zb),(I,H-.12,zb),'st1')
            s.quad((-I,.172,zf),(-I,.172,zb),(I,.172,zb),(I,.172,zf),tone('rustD',.7)); s.quad((-I,H-.12,zb),(-I,H-.12,zf),(I,H-.12,zf),(I,H-.12,zb),'ink')
            for x in (-1,1): ribbed(s,(x*I,.17,zf),(0,0,1),zb-zf,H-.30,n,.040,tone(col,.45),g,(-x,0,0),1,0)

def crumple(s, g, c, w, h, out, u, up, col, k=5, amp=.07):
    """A torn, creased skin lying on a face: a lumpy grid with a ragged outline."""
    c, out, u, up = [np.array(q,float) for q in (c,out,u,up)]; G = {}
    for i in range(k+1):
        for j in range(k+1):
            a, b = i/k-.5, j/k-.5; edge = i in (0,k) or j in (0,k); r = g.uniform(.80,1.04) if edge else 1.
            G[i,j] = c+u*(a*w*r+g.uniform(-.03,.03)*w)+up*(b*h*r+g.uniform(-.03,.03)*h)+out*(0.004 if edge else g.uniform(.15,1.)*amp)
    fl = np.cross(u,up)@out < 0
    for i in range(k):
        for j in range(k):
            q = [G[i,j],G[i+1,j],G[i+1,j+1],G[i,j+1]]; q = q[::-1] if fl else q; cc = tone(col,g.uniform(.82,1.14)); s.tris([[q[0],q[1],q[2]],[q[0],q[2],q[3]]] if g.random() < .5 else [[q[0],q[1],q[3]],[q[1],q[2],q[3]]],cc)

def bale(s, rng, at, size, yaw=0., col=None, detail=True):
    g = own(rng,'bale'); st = rng.getstate(); c0 = col or pick(rng,'st2','st3','rustD','rustM','teal','st4','sand'); tx = rng.uniform(-.03,.03); tz = rng.uniform(-.03,.03); rng.setstate(st); spend('bale',rng,at,size,yaw,col,detail)
    w, h, d = size; far = at[2] < -40
    with s.push(at,(tx,yaw,tz)):
        # body: a creased block, every face a coarse lumpy grid
        m = 2 if far else 3; e = min(size)*.05; faces = [((0,h/2,d/2),(0,0,1),(1,0,0),(0,1,0),w,h),((0,h/2,-d/2),(0,0,-1),(-1,0,0),(0,1,0),w,h),((w/2,h/2,0),(1,0,0),(0,0,-1),(0,1,0),d,h),((-w/2,h/2,0),(-1,0,0),(0,0,1),(0,1,0),d,h),((0,h,0),(0,1,0),(1,0,0),(0,0,-1),w,d)]
        for c,out,u,up,a,b in faces:
            c,out,u,up = [np.array(q,float) for q in (c,out,u,up)]; na = max(m,int(a/(.8 if far else .42))); nb = m; Q = {}
            for i in range(na+1):
                for j in range(nb+1):
                    x, y = (i/na-.5)*a, (j/nb-.5)*b; ed = i in (0,na) or j in (0,nb); jx = 0 if i in (0,na) else g.uniform(-.25,.25)*a/na; jy = 0 if j in (0,nb) else g.uniform(-.25,.25)*b/nb
                    Q[i,j] = c+u*(x+jx)+up*(y+jy)-out*(.0 if ed else g.uniform(-.055,.05))
            for i in range(na):
                for j in range(nb):
                    q = [Q[i,j],Q[i+1,j],Q[i+1,j+1],Q[i,j+1]]; cc = tone(g.choice([c0,c0,c0,'rustM','st3','rustD','teal']),g.uniform(.62,.98)); s.tris([[q[0],q[1],q[2]],[q[0],q[2],q[3]]] if g.random() < .5 else [[q[0],q[1],q[3]],[q[1],q[2],q[3]]],cc)
        if far: return
        for side in (-1,1):                                   # skins and ends that stick out of the long faces
            for k in range(2):
                y = h*(.28+.42*k)+g.uniform(-.05,.05); z = g.uniform(-.34,.34)*d; crumple(s,g,(side*w/2,y,z),g.uniform(.4,.75),g.uniform(.25,.40),(side,0,0),(0,0,-side),(0,1,0),g.choice(['rustM','st4','teal','sand','red','rustL','st5']),2,.08)
            z = g.uniform(-.4,.4)*d; y = g.uniform(.2,.8)*h; s.cyl((side*(w/2-.1),y,z),(side*(w/2+g.uniform(.06,.2)),y+g.uniform(-.05,.05),z+g.uniform(-.1,.1)),g.uniform(.03,.07),n=8,col=g.choice(['rustL','st4','st3']))
        for x in (-d*.28,d*.28):                              # straps with buckles
            for q in ((( w/2+.022,h/2,x),(.012,h+.05,.055)),((-w/2-.022,h/2,x),(.012,h+.05,.055)),((0,h+.022,x),(w+.05,.012,.055))): plain_box(s,*q,'st1')

def wreck_car(s, rng, at, yaw, col=None, squash=1.):
    g = own(rng,'car'); st = rng.getstate(); c0 = col or pick(rng,'rustM','teal','white','red','st4','sand'); tx = rng.uniform(-.08,.08); tz = rng.uniform(-.10,.10); rng.setstate(st); spend('wreck_car',rng,at,yaw,col,squash)
    hi, lo = tone(c0,1.06), tone(c0,.78); q = .48*squash; inn = 'ink'
    with s.push(at,(tx,yaw,tz)):
        # cross sections along the car: (z, sill y, belt y, belt half width, bonnet y)
        Z = [-2.08,-1.98,-1.62,-1.08,-.5,.1,.7,1.15,1.6,1.95,2.08]; top = [.62,.80,.86,.90,.92,.92,.92,.92,.88,.80,.60]; hw = [.66,.78,.83,.84,.84,.84,.84,.84,.83,.77,.64]
        jit = [[g.uniform(-.025,.025) for _ in range(6)] for _ in Z]
        def ring(i,x):
            w, t, j = hw[i], top[i], jit[i]; return [(x*(w-.06),.22,Z[i]),(x*(w+.0),.36+j[0],Z[i]),(x*(w+.02+j[1]),.58,Z[i]),(x*(w-.02+j[2]),t-.05,Z[i]),(x*(w-.09),t+j[3]*.6,Z[i]),(0,t+.03+j[4],Z[i])]
        for x in (-1,1):
            for i in range(len(Z)-1):
                a, b = ring(i,x), ring(i+1,x)
                for j in range(5):
                    if j == 4 and 3 <= i <= 6: continue       # open to the cabin
                    f = [a[j],b[j],b[j+1],a[j+1]] if x < 0 else [b[j],a[j],a[j+1],b[j+1]]; s.quad(*f,tone(lo if j < 2 else hi,g.uniform(.94,1.05)))
            for z in (-1.28,1.28):                            # arches with hubs in the dark
                r = .37; o = [(x*(.862),.30+r*math.sin(t)*1.02,z+r*math.cos(t)) for t in np.linspace(-.25,math.pi+.25,11)]; s.poly(o if x < 0 else o[::-1],inn)
                p = [((x*.87,.30+(r+.05)*math.sin(t),z+(r+.05)*math.cos(t)),(x*.88,.30+r*math.sin(t),z+r*math.cos(t))) for t in np.linspace(0,math.pi,9)]
                for (u0,v0),(u1,v1) in zip(p[:-1],p[1:]): f = [u0,u1,v1,v0]; s.quad(*(f[::-1] if x < 0 else f),wear(lo,.25))
                if g.random() < .7: s.cyl((x*.70,.29,z),(x*.80,.29,z),.13,n=10,col='rustL')
            # pillars, roof rail, door seams, handles
            pil = [(-1.02,-.62),(-.14,-.12),(.92,.52)]
            for zb,zt in pil: s.beam((x*.80,.90,zb),(x*.62,.90+q,zt),.055,.075,lo,kind='bar')
            s.beam((x*.63,.90+q,-.66),(x*.62,.90+q,.56),.06,.05,hi,kind='bar')
            for z in (-.98,-.12,.80): s.beam((x*.855,.34,z),(x*.835,.88,z),.012,.016,inn)
            for z in (-.30,.60): s.box((x*.865,.74,z),(.02,.03,.14),'st5')
            s.box((x*.52,.62,2.06),(.30,.13,.06),'st6',ch=.012); s.box((x*.55,.66,-2.05),(.24,.12,.05),'red',ch=.01)
        n = 4; R = {(i,j):(-.60+1.20*i/n,.90+q+(0 if i in (0,n) or j in (0,n) else g.uniform(-.10,.03)*(1.4-squash))+.03*(i not in (0,n)),-.66+1.22*j/n) for i in range(n+1) for j in range(n+1)}
        for i in range(n):
            for j in range(n): f = [R[i,j+1],R[i+1,j+1],R[i+1,j],R[i,j]]; cc = tone(hi,g.uniform(.93,1.07)); s.quad(*f,cc); s.quad(*f[::-1],inn)
        s.quad((-.78,.60,-1.05),(-.78,.60,1.0),(.78,.60,1.0),(.78,.60,-1.05),inn)
        for z in (-.55,.25):
            for x in (-.36,.36): s.box((x,.74,z),(.44,.24,.44),'st1',ch=.05); s.box((x,1.0,z-.24),(.42,.42,.10),'st1',r=(-.2,0,0),ch=.04)
        s.box((0,.44,2.10),(1.50,.16,.10),'st3',ch=.03); s.box((0,.44,-2.10),(1.50,.16,.10),'st3',ch=.03,r=(0,0,.05)); s.box((0,.63,2.05),(.62,.12,.05),inn)
        s.beam((-.60,.90+q,.55),(.60,.90+q,.55),.05,.05,hi,kind='bar')

def scrap(s, rng, at, k=1.):
    g = own(rng,'scrap'); st = rng.getstate(); kind = rng.random(); r = (rng.uniform(-.6,.6),rng.uniform(0,6.28),rng.uniform(-.6,.6)); x, y, z = at
    col = pick(rng,'rustD','rustM','rustL','st2','st3','st4','teal','sand','red','st1'); at = np.array(at,float); far = math.hypot(x,z+5) > 38
    if kind < .30:
        a, t, b = rng.uniform(.5,1.6)*k, rng.uniform(.05,.14)*k, rng.uniform(.5,1.4)*k
        with s.push(at,r):                                    # a plate bent across, its edges torn
            m = 2 if far else 4; bend = g.uniform(-.35,.35)*a*.5; P = {}
            for i in range(m+1):
                for j in range(3):
                    u, v = i/m-.5, j/2-.5; e = 1 if (0 < i < m) else g.uniform(.86,1.05); P[i,j] = np.array([u*a*(1 if j == 1 else g.uniform(.86,1.04)),bend*math.sin(math.pi*(u+.5))+g.uniform(-.02,.02)*k,v*b*e])
            T = np.array([0,max(.012,t*.16),0])
            for i in range(m):
                for j in range(2):
                    q = [P[i,j],P[i,j+1],P[i+1,j+1],P[i+1,j]]; cc = tone(col,g.uniform(.86,1.1)); s.quad(*[p+T for p in q],cc); s.quad(*[p-T for p in q[::-1]],tone(cc,.6))
            rim = [P[i,0] for i in range(m+1)]+[P[m,1],P[m,2]]+[P[i,2] for i in range(m-1,-1,-1)]+[P[0,1]]
            for p,q in zip(rim,rim[1:]+rim[:1]): s.quad(p-T,p+T,q+T,q-T,wear(col,.4))
            if not far and g.random() < .5:
                for i in range(1,m): plain_box(s,(P[i,1]+T*2.2),(.05*k,.045*k,b*.9),tone(col,.8))
    elif kind < .50:
        d = np.array([math.cos(r[1])*rng.uniform(.6,1),rng.uniform(.05,.9),math.sin(r[1])]); a, b = at-d*.5*k, at+d*1.3*k
        if g.random() < .5: S.ibeam(s,a,b,.13*k,.20*k,col)
        else:
            m = (a+b)/2+np.array([g.uniform(-.12,.12),g.uniform(-.1,.1),g.uniform(-.12,.12)])*k; s.beam(a,m,.10*k,.13*k,col,kind='bar'); s.beam(m,b,.10*k,.13*k,col,kind='bar')
    elif kind < .66:
        d = np.array([math.cos(r[1]),rng.uniform(-.1,.5),math.sin(r[1])]); q = rng.uniform(.10,.26)*k; a, b = at-d*k, at+d*k; R, L = along(a,b); n = 8 if far else seg(q)
        ring = lambda t,rr: a+R[:,2]*t+np.array([(rr*math.cos(math.tau*i/n),rr*math.sin(math.tau*i/n),0) for i in range(n)])@R.T
        c = lambda t: a+R[:,2]*t; w = q*.84
        s.loft([ring(0,q),ring(L,q)],[c(0),c(L)],col,(False,False))
        for t, e in ((0,-1),(L,1)):                            # it is hollow: a wall, and dark inside
            o, i_ = ring(t,q), ring(t,w); O, I = np.roll(o,-1,0), np.roll(i_,-1,0); tt = np.concatenate([np.stack([o,O,I],1),np.stack([o,I,i_],1)]); s.tris(tt if e > 0 else tt[:,::-1],wear(col,.45)); z_ = ring(t-e*min(.25,L*.2),w); s.poly(list(z_ if e > 0 else z_[::-1]),'ink')
            Z_, zz = np.roll(z_,-1,0), z_; u = np.concatenate([np.stack([i_,I,Z_],1),np.stack([i_,Z_,zz],1)]); s.tris(u[:,::-1] if e < 0 else u,tone(col,.35))
        t = L*.92; s.cyl(c(t-.02*k),c(t+.03*k),q*1.35,n=n,col=tone(col,1.12))
        if not far: s.bolts([c(t+.03*k)+R@np.array([q*1.17*math.cos(math.tau*i/8),q*1.17*math.sin(math.tau*i/8),0]) for i in range(8)],R[:,2],.02*k,.018*k)
    elif kind < .82:
        a, b, d = rng.uniform(.4,.9)*k, rng.uniform(.3,.8)*k, rng.uniform(.4,1.)*k; s.box(at,(a,b,d),col,r,ch=.05*k)
        with s.push(at,r):                                    # a casting: feet, a boss, ribs
            if not far:
                w = g.choice([0,1])
                if w: s.cyl((0,b/2-.02,0),(0,b/2+.07*k,0),min(a,d)*.33,n=12,col=tone(col,1.08)); s.cyl((0,b/2+.05*k,0),(0,b/2+.074*k,0),min(a,d)*.20,n=10,col='ink')
                for i in range(3): plain_box(s,(a/2+.012*k,0,(i-1)*d*.28),(.03*k,b*.7,.03*k),tone(col,.85)); plain_box(s,(-a/2-.012*k,0,(i-1)*d*.28),(.03*k,b*.7,.03*k),tone(col,.85))
                plain_box(s,(0,-b/2+.02*k,0),(a*1.14,.05*k,d*1.1),tone(col,.8))
    else:
        o = [(-.6*k,-.4*k),(.1*k,-.55*k),(.6*k,-.2*k),(.45*k,.45*k),(-.3*k,.5*k)]
        with s.push(at,r):
            if g.random() < .5 and not far:                   # a torn length of cladding
                n = 5
                with s.push((0,0,0),(-math.pi/2,0,0)): ribbed(s,(-.55*k,-.42*k,0),(1,0,0),1.1*k,.84*k,n,.035*k,col,g,(0,0,1),2,.05*k); ribbed(s,(-.55*k,-.42*k,-.004),(1,0,0),1.1*k,.84*k,n,-.035*k,tone(col,.6),g,(0,0,-1),2,.05*k)
            else: s.slab(o,-.012*k,.012*k,col); [plain_box(s,((o[i][0]+o[(i+1)%5][0])*.42,.03*k,(o[i][1]+o[(i+1)%5][1])*.42),(.10*k,.03*k,.10*k),tone(col,.8)) for i in range(0,5,2)]

def bank(s, rng, pts, height, depth, pieces=30, steps=7, col=('mud','rustD','st1'), k=1., ref=None):
    g = own(rng,'bank'); P0 = [np.array(p,float) for p in pts]
    # the plain mound, for its grid; its loose pieces are made here again, finer
    pts = P0; segl = [np.linalg.norm(b-a) for a,b in zip(pts[:-1],pts[1:])]; T = sum(segl)
    def at(t):
        d = t*T
        for a,b,L in zip(pts[:-1],pts[1:],segl):
            if d <= L or b is pts[-1]: return a+(b-a)*min(d/L,1),(b-a)/L
            d -= L
    prof = [(0,0),(.16,.24),(.34,.56),(.55,.86),(.78,1.),(1.,.72)]; grid = []
    for i in range(steps+1):
        p,d = at(i/steps); n = np.array([-d[1],d[0]]); away = p-np.array(ref(p) if ref else (0.,-5.)); n = n if n.dot(away) > 0 else -n; f = math.sin(math.pi*min(1,max(0,(i+.35)/(steps+.7))))**.35; row = []
        for j,(o,h) in enumerate(prof):
            jo = 0 if j == 0 else rng.uniform(-.05,.05); jh = 0 if j == 0 else rng.uniform(-.13,.13); q = p+n*(o+jo)*depth+d*rng.uniform(-.25,.25)*(T/steps)*(j > 0); row.append(np.array([q[0],max(0,(h+jh)*height*f)-.03,q[1]]))
        grid.append(row)
    G = np.array(grid); cc = [[tone(pick(rng,*col),rng.uniform(.82,1.12)) for j in range(5)] for i in range(steps)]
    mound(s,g,G,cc)
    for _ in range(pieces):
        i = rng.randrange(steps); j = rng.choice([0,1,1,2,2,3,3,4]); u,v = rng.random(),rng.random()
        p = (grid[i][j]*(1-u)+grid[i+1][j]*u)*(1-v)+(grid[i][min(j+1,5)]*(1-u)+grid[i+1][min(j+1,5)]*u)*v; Y.scrap(s,rng,p+np.array([0,.10*k,0]),rng.uniform(.7,1.5)*k)
    # what the plain mound only hinted at: smaller bits where the eye reaches it
    area = T*depth
    for _ in range(int(min(90,area*.35))):
        i = g.randrange(steps); j = g.choice([0,0,1,1,2,2,3]); u,v = g.random(),g.random(); p = (grid[i][j]*(1-u)+grid[i+1][j]*u)*(1-v)+(grid[i][j+1]*(1-u)+grid[i+1][j+1]*u)*v
        if math.hypot(p[0],p[2]+5) > 42: continue
        Y.scrap(s,random.Random(g.random()),p+np.array([0,.04,0]),g.uniform(.22,.5))
    return grid

def mound(s, g, G, cols, cell=1.15):
    """A slope of spoil from a coarse grid (n,m,3): finer facets, broken by lumps."""
    n, m = G.shape[:2]; L = np.linalg.norm(np.diff(G,axis=0),axis=2).mean(); H = np.linalg.norm(np.diff(G,axis=1),axis=2).mean(); a, b = min(4,max(1,round(L/cell))), min(3,max(1,round(H/cell))); N, M = (n-1)*a+1, (m-1)*b+1; F = np.zeros((N,M,3))
    for i in range(N):
        for j in range(M):
            x, y = i/a, j/b; i0, j0 = min(int(x),n-2), min(int(y),m-2); u, v = x-i0, y-j0; F[i,j] = (G[i0,j0]*(1-u)+G[i0+1,j0]*u)*(1-v)+(G[i0,j0+1]*(1-u)+G[i0+1,j0+1]*u)*v
            if j > 0: F[i,j] += np.array([g.uniform(-.16,.16),g.uniform(-.20,.12),g.uniform(-.16,.16)])*cell*(.5 if j < 2 else 1.); F[i,j,1] = max(F[i,j,1],-.03)
    up = None
    for i in range(N-1):
        for j in range(M-1):
            q = [F[i,j],F[i+1,j],F[i+1,j+1],F[i,j+1]]; t = [[q[0],q[1],q[2]],[q[0],q[2],q[3]]] if g.random() < .5 else [[q[0],q[1],q[3]],[q[1],q[2],q[3]]]
            for w in t:
                if np.cross(np.subtract(w[1],w[0]),np.subtract(w[2],w[0]))[1] < 0: w = w[::-1]
                s.tris([w],tone(cols[min(i//a,n-2)][min(j//b,m-2)],g.uniform(.86,1.14)))

def lamp_post(s, at, h, yaw, lean=(0,0), arm=1.6, lit=False):
    with s.push(at,(lean[0],yaw,lean[1])):
        s.box((0,.22,0),(.62,.44,.62),'sand',ch=.05); s.box((0,.455,0),(.38,.03,.38),'st4',ch=.008); s.bolts([(x*.15,.47,z*.15) for x in (-1,1) for z in (-1,1)],(0,1,0),.024,.04)
        s.cyl((0,.45,0),(0,1.9,0),.115,.110,12,'st3'); s.cyl((0,1.9,0),(0,h-.35,0),.082,.060,12,'st3'); s.cyl((0,1.86,0),(0,1.98,0),.125,.09,12,'st4')
        s.pipe([(0,h-.4,0),(0,h-.12,0),(0,h+.10,-.22),(0,h+.17,-.7),(0,h+.18,-arm)],.045,8,'st3'); s.pipe([(0,h-.9,-.05),(0,h-.2,-.55),(0,h+.12,-.95)],.018,6,'st4')
        # the head: a shell, its glass sagging out on a hinge
        with s.push((0,h+.16,-arm-.28),(.06,0,0)):
            o = lambda k,y: [(x*k,y,z*k) for x,z in ((-.13,.36),(.13,.36),(.16,.1),(.12,-.34),(-.12,-.34),(-.16,.1))]; s.hull([o(1.,-.03),o(1.,.03),o(.72,.10)],'st4')
            s.hull([o(.86,-.055),o(.86,-.03)],'white'); s.cyl((0,.10,.2),(0,.17,.2),.03,n=8,col='st3')
        s.box((0,1.35,-.155),(.24,.40,.11),'haz',ch=.015); s.box((0,1.35,-.215),(.19,.33,.012),tone('haz',1.15)); s.box((.07,1.33,-.226),(.02,.06,.015),'st1'); s.pipe([(0,1.14,-.15),(0,.6,-.13),(0,.45,-.12)],.018,6,'ink')
        for y in (3.1,3.22): s.cyl((0,y,0),(0,y+.03,0),.088,n=10,col='st5')

def barrier(s, at, yaw, L=2., col='sand', stripes=True):
    g = random.Random(dice(round(at[0],3),round(at[2],3))); n = 6
    with s.push(at,(0,yaw,0)):
        sec = [(-.30,0),(-.30,.075),(-.275,.10),(-.15,.31),(-.125,.36),(-.095,.76),(-.07,.80),(.07,.80),(.095,.76),(.125,.36),(.15,.31),(.275,.10),(.30,.075),(.30,0)]; J = [[(0,0)]*14 for _ in range(n+1)]
        for i in range(n+1):
            for q in (5,6,7,8): J[i][q] = (g.uniform(-.004,.012)*(-1 if q > 6 else 1),-abs(g.gauss(0,.012))-(g.uniform(.05,.11) if g.random() < .13 else 0))
        P = [[(x+J[i][q][0],y+J[i][q][1],L/2-L*i/n) for q,(x,y) in enumerate(sec)] for i in range(n+1)]
        for i in range(n):
            for q in range(13): c = wear('sandL',.1) if q in (1,5,7,11) or min(J[i][q][1],J[i+1][q][1]) < -.05 else col; s.quad(P[i][q],P[i][q+1],P[i+1][q+1],P[i+1][q],tone(c,g.uniform(.94,1.05)))
        s.poly(P[0][::-1],col); s.poly(P[n],col)
        for z in (-1,1):
            s.box((0,.42,z*(L/2+.012)),(.06,.30,.03),'st3'); s.pipe([(0,.79,z*L*.28-.09),(0,.88,z*L*.28-.06),(0,.88,z*L*.28+.06),(0,.79,z*L*.28+.09)],.014,6,'rustM')
            for x in (-1,1): s.box((x*.272,.045,z*L*.25),(.06,.09,.26),'ink')
        if stripes:
            for i in range(4):
                z = -L/2+.25+i*L/4
                for x in (-1,1): a = [(x*.1245,.40,z),(x*.1245,.40,z+.24),(x*.1000,.735,z+.36),(x*.1000,.735,z+.12)]; s.poly(a if x < 0 else a[::-1],'haz')

def drum(s, at, col, r=(0,0,0), k=1.):
    n = 18; g = random.Random(dice(round(at[0],3),round(at[2],3))); dent = g.uniform(0,6.28); hi = wear(col,.25)
    with s.push(at,r):
        pr = [(.0,.290),(.012,.300),(.03,.300),(.045,.288),(.27,.288),(.29,.300),(.305,.300),(.325,.288),(.56,.288),(.58,.300),(.595,.300),(.615,.288),(.84,.288),(.855,.300),(.88,.300),(.885,.292)]
        R = [[(rr*k*(1-(.07*math.exp(-((math.tau*i/n-dent+math.pi)%math.tau-math.pi)**2*5)*math.sin(math.pi*min(1,y/.88)) if .03 < y < .84 else 0))*math.cos(-math.tau*i/n),y*k,rr*k*math.sin(-math.tau*i/n)) for i in range(n)] for y,rr in pr]
        s.loft(R,[(0,y*k,0) for y,_ in pr],[hi if 1 <= i <= 2 or i in (5,9,13) else col for i in range(len(pr)-1)],(True,False))
        rim = [(.278*k*math.cos(-math.tau*i/n),.885*k,.278*k*math.sin(-math.tau*i/n)) for i in range(n)]; inn = [(x,.862*k,z) for x,_,z in rim]; s.loft([R[-1],rim],[(0,.885*k,0)]*2,hi,(False,False)); s.loft([rim,inn],[(0,.885*k,0),(0,.8849*k,0)],tone(col,.7),(False,False)); s.poly(inn,tone(col,.92))
        s.cyl((.18*k,.86*k,0),(.18*k,.885*k,0),.035*k,n=10,col='st5'); s.cyl((-.19*k,.86*k,.03),(-.19*k,.88*k,.03),.022*k,n=8,col='st5')

def tyre(s, at, R, w, r=(0,0,0)):
    n = 28; m = 28
    with s.push(at,r):
        pr = [(R*.52,w*.36),(R*.56,w*.44),(R*.66,w*.475),(R*.82,w*.50),(R*.90,w*.49),(R*.955,w*.42),(R*.955,-w*.42),(R*.90,-w*.49),(R*.82,-w*.50),(R*.66,-w*.475),(R*.56,-w*.44),(R*.52,-w*.36),(R*.52,w*.36)]
        rings = [[(rr*math.cos(math.tau*i/n),y,rr*math.sin(math.tau*i/n)) for i in range(n)] for rr,y in pr]; q = np.array(rings); N = np.roll(q,-1,1)
        for j in range(len(pr)-1):
            a,b,A,B = q[j],q[j+1],N[j],N[j+1]; s.tris(np.concatenate([np.stack([a,A,B],1),np.stack([a,B,b],1)]),tone('st1',1.12 if j in (2,9) else .82 if j == 5 else 1.))
        for i in range(m):                                    # lugs, staggered on the two shoulders
            for e in (-1,1):
                t = math.tau*(i+(.5 if e > 0 else 0))/m; d = np.array([math.cos(t),0,math.sin(t)]); u = np.array([-math.sin(t),0,math.cos(t)]); h = math.pi*R/m*.62
                a = [d*R*.95+u*(-h)+np.array([0,e*w*.03,0]),d*R*.95+u*h+np.array([0,e*w*.03,0]),d*R*.93+u*h*1.05+np.array([0,e*w*.45,0]),d*R*.93-u*h*.95+np.array([0,e*w*.45,0])]; b = [p+d*R*.05 for p in a]
                a, b = (a,b) if e < 0 else (a[::-1],b[::-1]); s.poly(b,'st1')
                for x in range(4): y = (x+1)%4; s.quad(a[x],a[y],b[y],b[x],tone('st1',.8))

def pallet(s, at, yaw, pile=None):
    g = random.Random(dice(round(at[0],3),round(at[2],3)))
    with s.push(at,(0,yaw,0)):
        for x in (-.54,0,.54):
            for z in (-.52,0,.52): s.box((x,.06,z),(.12,.085,.13),'rustD',ch=.008)
            plain_box(s,(x,.009,0),(.11,.018,1.18),tone('sand',.8)); plain_box(s,(x,.112,0),(.11,.02,1.18),tone('sand',.85))
        for i in range(7):
            if g.random() < .12: continue
            plain_box(s,(g.uniform(-.01,.01),.131,-.54+i*.18),(1.20,.019,.125),tone('sand',g.uniform(.85,1.15)),(0,g.uniform(-.02,.02),0))
        if pile: pile()

def whole(f):
    def made(*a, **k):
        old = GROUP[0]
        if not old: GROUP[1] += 1; GROUP[0] = GROUP[1]
        try: return f(*a, **k)
        finally: GROUP[0] = old
    return made
for n in PLAIN: setattr(Y, n, globals()[n] if n == 'bank' else whole(globals()[n]))

# --- finish ---------------------------------------------------------------------------
def occlusion(tri, nrm, others, reach=1.6, rays=40, floor=-.0335):
    """How much of the open sky a corner sees, near things only. tri (n,3,3)."""
    import trimesh
    from trimesh.ray.ray_pyembree import RayMeshIntersector
    f = np.array([[[-90,floor,-95],[90,floor,85],[90,floor,-95]],[[-90,floor,-95],[-90,floor,85],[90,floor,85]]],float)
    allt = np.concatenate([others, f]); M = trimesh.Trimesh(allt.reshape(-1,3), np.arange(len(allt)*3).reshape(-1,3), process=False); I = RayMeshIntersector(M, scale_to_box=False)
    cen = tri.mean(1, keepdims=True); d = cen-tri; L = np.linalg.norm(d, axis=2, keepdims=True); P = tri+d/np.maximum(L,1e-9)*np.minimum(L*.34,.28); fn = np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]); fn /= np.maximum(np.linalg.norm(fn,axis=1,keepdims=True),1e-9); P = (P+fn[:,None]*.006).reshape(-1,3); N = np.repeat(fn,3,0)
    r = np.random.default_rng(3); g = (1+5**.5)/2; k = np.arange(rays); ct = np.sqrt(1-(k+.5)/rays); st = np.sqrt(1-ct**2); ph = math.tau*k/g; H = np.stack([st*np.cos(ph),st*np.sin(ph),ct],1)
    a = np.where(np.abs(N[:,1:2])<.9,[[0.,1.,0.]],[[1.,0.,0.]]); X = np.cross(a,N); X /= np.linalg.norm(X,axis=1,keepdims=True); Yv = np.cross(N,X); acc = np.zeros(len(P))
    for h in H:
        D = X*h[0]+Yv*h[1]+N*h[2]; loc, ri, _ = I.intersects_location(P, D, multiple_hits=False); q = np.zeros(len(P)); dist = np.linalg.norm(loc-P[ri],axis=1); q[ri] = np.clip(1-dist/reach,0,1)**.7; acc += q
    return (1-acc/rays).reshape(-1,3)

FAR_PX = 12.                                                 # far pieces stand in haze
CAST = True                                                   # these pieces throw shadows
CAMS = None                                                   # set to (track file, place) to leave out what no shot shows
def write_raw(path, sectors, more=None):
    import json, os
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    os.makedirs(path, exist_ok=True); meta = []; A = {s.name: s.arrays() for s in sectors}; every = np.concatenate([a[0] for n,a in A.items()])
    if more is not None: every = np.concatenate([every, more])
    if CAMS: import trim; cams = trim.track(*CAMS)
    for s in sectors:
        v, n, c = A[s.name]; gg = (np.concatenate(s.gg) if s.gg else np.zeros(0))[s.keepmask]; was = len(v)
        if CAMS and s.name != 'Apron':
            fn = np.cross(v[:,1]-v[:,0],v[:,2]-v[:,0]); fn /= np.maximum(np.linalg.norm(fn,axis=1,keepdims=True),1e-12); fn *= np.sign((fn*n.mean(1)).sum(1,keepdims=True)+1e-12)
            ok, ppm, ext, area = trim.seen(v, fn, cams, every, FAR_PX if s.name == 'Skyline' else 3.5); cast = (ext[:,2] > 1.5)&(ext[:,1] > .25)&(area > .30)&(s.name != 'Skyline')&CAST; print(s.name, was, 'seen', ok.sum(), 'kept for shadows', (cast&~ok).sum()); ok |= cast; v, n, c, gg = v[ok], n[ok], c[ok], gg[ok]
        m = len(v); lo, hi = v.min((0,1))-2, v.max((0,1))+2; near = ((every.max(1) > lo) & (every.min(1) < hi)).all(1)
        far = s.name == "Skyline"; ao = occlusion(v, n, every[near], 5. if far else 1.7, 32 if far else 40)
        ao = np.clip(ao,0,1)**1.15
        same = np.concatenate([np.round(v.reshape(-1,3),3), np.round(n.reshape(-1,3),2), np.repeat(gg,3)[:,None]],1); _, sm = np.unique(same,axis=0,return_inverse=True); sm = sm.ravel()
        ao = (np.bincount(sm,ao.ravel())/np.bincount(sm))[sm].reshape(-1,3); key = np.concatenate([np.round(v.reshape(-1,3),3), np.round(n.reshape(-1,3),2), np.round(c.reshape(-1,3),3), np.round(ao.reshape(-1,1)*16)/16, np.repeat(gg,3)[:,None]], 1)
        u, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); turn = np.argsort(first); back = np.empty_like(turn); back[turn] = np.arange(len(turn)); first = first[turn]; inv = back[inv]; idx = inv.reshape(-1,3)[:, ::-1].astype('<i4')
        w = lambda a, tag, ty='<f4': np.ascontiguousarray(a, ty).tofile(f'{path}/{s.name}_{tag}.bin')
        pos = v.reshape(-1,3)[first]; w(pos,'v'); w(n.reshape(-1,3)[first],'n'); w(np.concatenate([c.reshape(-1,3)[first], ao.reshape(-1,1)[first]],1),'c'); w(idx,'i','<i4')
        # one ball per piece: a maker's piece whole, the rest by what touches
        _, at = np.unique(np.round(pos,3), axis=0, return_inverse=True); at = at.ravel(); q = at[inv.reshape(-1,3)]; k = at.max()+1
        _, lab = connected_components(coo_matrix((np.ones(2*len(q)), (np.r_[q[:,0],q[:,1]], np.r_[q[:,1],q[:,2]])), shape=(k,k)), directed=False); lab = lab[at]; gv = np.repeat(gg,3)[first]; lab = np.where(gv > 0, lab.max()+gv.astype(int), lab); _, lab = np.unique(lab, return_inverse=True)
        lo = np.full((lab.max()+1,3), 1e9); hi = -lo; np.minimum.at(lo, lab, pos); np.maximum.at(hi, lab, pos); mid = (lo+hi)/2; R = np.linalg.norm(hi-lo, axis=1)/2
        w(mid[lab][:,[0,2]],'u'); w(np.stack([mid[lab][:,1],R[lab]],1),'w'); meta.append(dict(name=s.name, verts=int(len(first)), tris=int(m))); print(meta[-1], 'ao', ao.min().round(2), ao.mean().round(2))
    json.dump(meta, open(f'{path}/index.json','w')); return meta

FLOOR = -.0335
def _hash(x, y):
    f = lambda a: a-np.floor(a); a, b, c = f(x*.11369), f(y*.13787), f(x*.11023); d = a*(b+19.19)+b*(c+19.19)+c*(a+19.19); a, b, c = a+d, b+d, c+d; return f((a+b)*c)
def _dust(x, y):
    i, j = np.floor(x), np.floor(y); u, v = x-i, y-j; u, v = u*u*(3-2*u), v*v*(3-2*v); return (_hash(i,j)*(1-u)+_hash(i+1,j)*u)*(1-v)+(_hash(i,j+1)*(1-u)+_hash(i+1,j+1)*u)*v
def _fields(x, y): f = _dust(x*.19+.33, y*.143+.33); return f, _dust(x*.85+f*.6, y*1.51+f*.6)
_ss = lambda a,b,x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def _seams(x, y, loading):
    """yard_pad.gdshader's slabs: metres to the nearest joint either way, and the slab's number."""
    lx, ly = (x, y) if loading else (y*1.31+.74, x*1.19+1.93); a = (lx+1.8)/3.65; b = (ly+.32)/5.20+np.floor(a)*.34; return np.abs(a-np.floor(a+.5))*3.65, np.abs(b-np.floor(b+.5))*5.20, np.floor(a), np.floor(b)

def water(path, contact, loading):
    """Depth of standing rain, 0-1: 512 px over 64 m, laid like the contact shade.
    Follows the dark wet field of yard_pad.gdshader, so both lie in one place."""
    from PIL import Image
    N = 1024; y, x = np.mgrid[0:N,0:N]; x, y = [((q+.5)/N-.5)*64 for q in (x,y)]; f, sa = _fields(x,y); c = np.asarray(Image.open(contact).convert('L').resize((N,N),Image.BICUBIC),float)/255
    road = _ss(5,13,-y+3*(sa-.5))*loading; w = .16*(_dust(y*.19,7.3+0*y)-.5); rut = 1-_ss(.44,.62,np.abs(np.abs(x+w)-2.33)+.16*(sa-.5)); gx, gy, _, _ = _seams(x,y,loading); joint = np.maximum(1-_ss(.02,.16,gx),1-_ss(.02,.16,gy))
    pool = _ss(.45,.72,.48*f+.38*sa+.21*(1-c)+.20*road*rut+.05*joint); d = _ss(.42,1.,pool); Image.fromarray((d*255).astype('uint8')).resize((512,512),Image.BOX).save(path+'/water.png'); print('water', (d > .05).mean().round(3), d.mean().round(3))

@whole
def ground(s, loading, seed, reach=12.5):
    """What the painted slabs lack in shape: lips and broken edges along the joints, loose chips."""
    g = np.random.default_rng(seed); c0 = np.array([.43,.42,.40]); n = 0
    u = np.linspace(-reach,reach,int(reach*2/.05)); X, Z = np.meshgrid(u,u); gx, gy, a, b = _seams(X,Z,loading); lx = 1. if loading else 1/1.31; ly = 1. if loading else 1/1.19
    for d, along_x, sc in ((gx,not loading,lx),(gy,loading,ly)):
        k = np.where((d < .025)&(np.hypot(X,Z) < reach)); keep = _dust(X[k]*1.3+seed,Z[k]*1.3+4.) > .60
        for x, z in zip(X[k][keep],Z[k][keep]):
            if g.random() > .30: continue
            t = np.array([1.,0,0]) if along_x else np.array([0,0,1.]); q = np.array([0,0,1.]) if along_x else np.array([1.,0,0]); sd = g.choice([-1,1]); l, w, h = g.uniform(.05,.16), g.uniform(.018,.06), g.uniform(.004,.0095); c = np.array([x,FLOOR,z-5.])+q*sd*(.028*sc+w/2)
            p = [c-t*l+q*sd*w*g.uniform(-.6,-.3),c+t*l*g.uniform(.6,1.)-q*sd*w*.5,c+t*l*g.uniform(.3,.8)+q*sd*w*g.uniform(.3,.6),c-t*l*g.uniform(.2,.7)+q*sd*w*g.uniform(.2,.5)]; m = c+np.array([0,h,0])-q*sd*w*.2; cc = tuple(c0*g.uniform(1.15,1.45)); T = np.array([[p[i],p[(i+1)%4],m] for i in range(4)]); f = np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); T[f[:,1] < 0] = T[f[:,1] < 0][:,::-1]; s.tris(T,cc); n += 1
    for _ in range(420):                                        # chips and pebbles, thicker toward the rim
        r = reach*math.sqrt(g.uniform(.05,1.)); th = g.uniform(0,math.tau); x, z = r*math.cos(th), r*math.sin(th)
        if _dust(np.array(x*.9+9),np.array(z*.9)) < .52: continue
        k = g.uniform(.010,.030); c = np.array([x,FLOOR,z-5.]); a = g.uniform(0,math.tau); p = [c+np.array([math.cos(a+i*math.tau/4)*k*g.uniform(.6,1.2),-.002,math.sin(a+i*math.tau/4)*k*g.uniform(.6,1.2)]) for i in range(4)]; m = c+np.array([g.uniform(-.3,.3)*k,k*g.uniform(.35,.7),g.uniform(-.3,.3)*k]); T = np.array([[p[i],m,p[(i+1)%4]] for i in range(4)]); s.tris(T,tuple(c0*g.uniform(.6,1.05)))

@whole
def drain(s, a, b, w=.30):
    """A line drain let into the slabs: dark bed, two angles, cross bars. Stands 7 mm proud."""
    a, b = [np.array([p[0],FLOOR,p[1]]) for p in (a,b)]; d = b-a; L = np.linalg.norm(d); d /= L; q = np.array([d[2],0,-d[0]]); up = np.array([0,1.,0]); at = lambda t,x,h: a+d*t+q*x+up*h
    def flat(p, c): p = np.array(p); s.poly(p if np.cross(p[1]-p[0],p[2]-p[0])[1] > 0 else p[::-1],c)
    flat([at(0,-w/2,.0025),at(L,-w/2,.0025),at(L,w/2,.0025),at(0,w/2,.0025)],tone('ink',.6))
    m = int(L/1.0)
    for i in range(m):                                         # one-metre grates, a few rusted
        t0, t1 = L*i/m+.006, L*(i+1)/m-.006; c = tone('st4' if (i*7)%5 else 'rustM',.85+.04*((i*3)%5))
        for x in (-w/2-.018,w/2+.018): s.beam(at(t0,x,.0025),at(t1,x,.0025),.036,.009,wear(c,.2),up=up,kind='bar')
        for k in range(15): t = t0+(t1-t0)*(k+.5)/15; s.beam(at(t,-w/2,.003),at(t,w/2,.003),.022,.007,c,up=up,kind='bar')

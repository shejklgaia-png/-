"""Flat-shaded, vertex-painted scenery: metres, Y up. One Sector per draw."""
import math, random
import numpy as np

C = dict(ink=(.086,.125,.149), st1=(.129,.157,.180), st2=(.184,.224,.259), st3=(.239,.267,.290), st4=(.294,.318,.329),
    st5=(.341,.376,.412), st6=(.42,.451,.467), teal=(.180,.267,.278), tealL=(.262,.372,.380), rustD=(.282,.184,.161), rustM=(.361,.231,.192),
    rustL=(.510,.329,.275), sand=(.388,.341,.306), sandL=(.549,.482,.431), haz=(.560,.430,.170), white=(.560,.548,.512),
    red=(.400,.170,.128), mud=(.255,.222,.194), far1=(.325,.404,.447), far2=(.412,.478,.514), far3=(.290,.337,.361))

def rot(rx=0., ry=0., rz=0.):
    cx,sx,cy,sy,cz,sz = math.cos(rx),math.sin(rx),math.cos(ry),math.sin(ry),math.cos(rz),math.sin(rz)
    X = np.array([[1,0,0],[0,cx,-sx],[0,sx,cx]]); Y = np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]]); Z = np.array([[cz,-sz,0],[sz,cz,0],[0,0,1]])
    return Y@X@Z

def along(p, q, up=(0,1,0)):
    """Rotation whose Z runs from p to q."""
    z = np.subtract(q, p).astype(float); L = np.linalg.norm(z); z /= L
    y = np.array(up, float); y -= z*y.dot(z)
    if np.linalg.norm(y) < 1e-4: y = np.array([1.,0,0]); y -= z*y.dot(z)
    y /= np.linalg.norm(y); x = np.cross(y, z)
    return np.stack([x, y, z], 1), L

class Sector:
    def __init__(self, name): self.name = name; self.v = []; self.c = []; self.stack = [(np.eye(3), np.zeros(3))]; self.tint = 1.
    # frames
    def push(self, at, r=(0,0,0)):
        R, o = self.stack[-1]; self.stack.append((R@rot(*r), o+R@np.array(at, float))); return self
    def __enter__(self): return self
    def __exit__(self, *a): self.stack.pop()
    def tris(self, t, col):
        """t: (n,3,3) in the current frame."""
        R, o = self.stack[-1]; t = np.asarray(t, float).reshape(-1, 3, 3)
        self.v.append(t@R.T+o); col = np.array(C[col] if isinstance(col, str) else col, float)*self.tint
        self.c.append(np.broadcast_to(col, (len(t), 3)).copy())
    def quad(self, a, b, c, d, col): self.tris([[a,b,c],[a,c,d]], col)
    def poly(self, pts, col): self.tris([[pts[0], pts[i], pts[i+1]] for i in range(1, len(pts)-1)], col)
    def hull(self, rings, col, cap=True, close=True):
        """Loft matching closed rings, counter-clockwise seen from the far end."""
        rings = [np.asarray(r, float) for r in rings]; n = len(rings[0]); t = []
        for a, b in zip(rings[:-1], rings[1:]):
            for i in range(n if close else n-1):
                j = (i+1) % n; t += [[a[i], a[j], b[j]], [a[i], b[j], b[i]]]
        if cap:
            for i in range(1, n-1): t += [[rings[0][0], rings[0][i+1], rings[0][i]], [rings[-1][0], rings[-1][i], rings[-1][i+1]]]
        self.tris(t, col)
    def box(self, c, s, col, r=(0,0,0), ch=0., taper=1., shear=0.):
        """ch: chamfer; taper: scale of the top; shear: the top's x offset."""
        x, y, z = [k/2 for k in s]; R = rot(*r); c = np.array(c, float)
        def ring(yy, inset):
            k = taper if yy > 0 else 1.; sh = shear if yy > 0 else 0.
            a, b = x*k-inset, z*k-inset; e = max(ch*(1 if inset == 0 else .35), 0)
            if ch <= 0: p = [(-a,b),(a,b),(a,-b),(-a,-b)]
            else: p = [(-a+e,b),(a-e,b),(a,b-e),(a,-b+e),(a-e,-b),(-a+e,-b),(-a,-b+e),(-a,b-e)]
            return np.array([(u+sh, yy, w) for u, w in p])
        rings = [ring(-y, 0), ring(y, 0)] if ch <= 0 else [ring(-y, ch), ring(-y+ch, 0), ring(y-ch, 0), ring(y, ch)]
        self.hull([q@R.T+c for q in rings], col)
    def beam(self, p, q, w, h, col, up=(0,1,0), ch=0.):
        R, L = along(p, q, up); m = (np.array(p, float)+np.array(q, float))/2
        x, y = w/2, h/2
        sec = [(-x,-y),(x,-y),(x,y),(-x,y)] if ch <= 0 else [(-x+ch,-y),(x-ch,-y),(x,-y+ch),(x,y-ch),(x-ch,y),(-x+ch,y),(-x,y-ch),(-x,-y+ch)]
        self.hull([np.array([(u,w2,k) for u,w2 in sec])@R.T+m for k in (-L/2, L/2)], col)
    def ibeam(self, p, q, w, h, col, up=(0,1,0), t=.12):
        R, L = along(p, q, up); m = (np.array(p, float)+np.array(q, float))/2; u = R[:,1]
        for s in (-1,1): self.beam(np.array(p)+u*s*h*(.5-t/2), np.array(q)+u*s*h*(.5-t/2), w, h*t, col, up)
        self.beam(p, q, w*t*1.2, h*(1-2*t), tuple(np.array(C[col] if isinstance(col,str) else col)*.82), up)
    def cyl(self, p, q, r0, r1=None, n=12, col='st3', cap=True, bands=(), phase=0.):
        """bands: [(t0,t1,scale,colour)] raised hoops."""
        r1 = r0 if r1 is None else r1; R, L = along(p, q); p = np.array(p, float)
        def ring(t, r): return np.array([(r*math.cos(phase+math.tau*i/n), r*math.sin(phase+math.tau*i/n), t*L) for i in range(n)])@R.T+p
        self.hull([ring(0, r0), ring(1, r1)], col, cap)
        for a, b, k, cc in bands:
            ra, rb = (r0+(r1-r0)*a)*k, (r0+(r1-r0)*b)*k; self.hull([ring(a, ra), ring(b, rb)], cc)
    def pipe(self, pts, r, n=8, col='rustM'):
        pts = [np.array(p, float) for p in pts]; rings = []; side = None
        for i, p in enumerate(pts):
            d = pts[min(i+1, len(pts)-1)]-pts[max(i-1, 0)]; d /= np.linalg.norm(d)
            if side is None: side = np.cross(d, (0,1,0)) if abs(d[1]) < .9 else np.array([1.,0,0])
            side = side-d*side.dot(d); side /= np.linalg.norm(side); o = np.cross(d, side)
            rings.append(np.array([p+r*(math.cos(math.tau*k/n)*side+math.sin(math.tau*k/n)*o) for k in range(n)]))
        self.hull(rings, col)
    def cable(self, p, q, sag, r=.035, col='ink', n=9):
        p, q = np.array(p, float), np.array(q, float)
        self.pipe([p+(q-p)*t-np.array([0,sag*4*t*(1-t),0]) for t in np.linspace(0,1,n)], r, 4, col)
    def slab(self, outline, y0, y1, col, r=(0,0,0), at=(0,0,0)):
        """A plate cut to an outline of (x,z), y0..y1 thick."""
        R = rot(*r); o = np.array(at, float); pts = outline
        area = sum(pts[i][0]*pts[(i+1)%len(pts)][1]-pts[(i+1)%len(pts)][0]*pts[i][1] for i in range(len(pts)))
        if area > 0: pts = pts[::-1]
        self.hull([np.array([(x,y,z) for x,z in pts])@R.T+o for y in (y0, y1)], col)
    # finish
    def arrays(self, ao=.0, seed=1):
        v = np.concatenate(self.v); c = np.concatenate(self.c)
        n = np.cross(v[:,1]-v[:,0], v[:,2]-v[:,0]); L = np.linalg.norm(n, axis=1); k = L > 1e-9
        v, c, n = v[k], c[k], n[k]/L[k,None]
        return v, np.repeat(n[:,None], 3, 1), np.repeat(c[:,None], 3, 1)

# --- things that lie about ------------------------------------------------------
def pick(rng, *names): return rng.choice(names)
def tone(col, k): return tuple(min(1., x*k) for x in (C[col] if isinstance(col, str) else col))

def corrugated(s, a, b, h, n, d, col, col2=None, lean=(0,0,0), bites=()):
    """A ribbed wall from a to b (x,z on the ground), h tall. Both faces."""
    a, b = np.array([a[0],a[1] if len(a)>2 else 0,a[-1]], float), np.array([b[0],b[1] if len(b)>2 else 0,b[-1]], float)
    u = (b-a); L = np.linalg.norm(u); u /= L; out = np.cross(u, (0,1,0)); col2 = col2 or tone(col, .78); pr = []
    for i in range(n):
        for t, o in ((i+.08,0),(i+.36,1),(i+.64,1),(i+.92,0)): pr.append((t/n*L, o*d))
    pr = [(0,0)]+pr+[(L,0)]
    for (x0,o0),(x1,o1) in zip(pr[:-1], pr[1:]):
        p, q = a+u*x0+out*o0, a+u*x1+out*o1; up = np.array(lean, float)+np.array([0,h,0]); cc = col if o0 == o1 and o0 else (col2 if o0 == o1 else tone(col, .9))
        s.quad(p, q, q+up, p+up, cc)

def container(s, at, yaw, L=6.06, col='rustM', door=None, detail=True, roll=0., pitch=0., frame=None):
    """2.44 wide, 2.59 tall; local Z runs along it, the doors look at -Z."""
    W, H = 2.44, 2.59; frame = frame or tone(col, .72); hi = tone(col, 1.12)
    with s.push(at, (pitch, yaw, roll)):
        for x in (-1,1):
            for z in (-1,1): s.box((x*(W/2-.08), H/2, z*(L/2-.08)), (.17, H, .17), frame)
            for y in (.09, H-.07): s.box((x*(W/2-.06), y, 0), (.13, .17 if y < 1 else .14, L-.3), frame)
        for z in (-1,1):
            for y in (.09, H-.07): s.box((0, y, z*(L/2-.06)), (W-.3, .17, .13), frame)
        n = max(5, int(L/.42)) if detail else 5
        corrugated(s, (-(W/2-.10), .16, L/2-.16), (-(W/2-.10), .16, -L/2+.16), H-.30, n, .055, col)
        corrugated(s, ((W/2-.10), .16, -L/2+.16), ((W/2-.10), .16, L/2-.16), H-.30, n, .055, col)
        corrugated(s, (W/2-.16, .16, L/2-.10), (-W/2+.16, .16, L/2-.10), H-.30, 5, .045, col) if detail else s.box((0,H/2,L/2-.1),(W-.3,H-.3,.05),col)
        s.box((0, H-.05, 0), (W-.2, .06, L-.2), hi)
        if door is None:
            for x in (-1,1):
                s.box((x*.555, H/2, -L/2+.10), (1.06, H-.34, .06), hi)
                if detail:
                    for y in (.62, 1.30, 1.98): s.box((x*.555, y, -L/2+.055), (.98, .10, .04), frame)
                    for k in (.32, .80): s.cyl((x*k, .15, -L/2+.02), (x*k, H-.15, -L/2+.02), .024, n=5, col='st4')
                    s.box((x*.56, 1.05, -L/2-.0), (.40, .05, .05), 'st4')
        else:
            s.quad((W/2-.2,.2,L/2-.3), (-W/2+.2,.2,L/2-.3), (-W/2+.2,H-.2,L/2-.3), (W/2-.2,H-.2,L/2-.3), 'ink')
            s.quad((-W/2+.2,.18,-L/2+.2), (-W/2+.2,.18,L/2-.3), (W/2-.2,.18,L/2-.3), (W/2-.2,.18,-L/2+.2), 'ink')
            for x in (-1,1):
                s.quad((x*(W/2-.17),.2,x*(L/2-.3)), (x*(W/2-.17),.2,-x*(L/2-.3)), (x*(W/2-.17),H-.2,-x*(L/2-.3)), (x*(W/2-.17),H-.2,x*(L/2-.3)), 'ink')
                a = door*x
                with s.push((x*(W/2-.04), 0, -L/2+.03), (0, a, 0)):
                    s.box((-x*.55, H/2, 0), (1.06, H-.34, .06), hi)
                    for y in (.62, 1.98): s.box((-x*.55, y, -.05), (.98, .10, .04), frame)

def bale(s, rng, at, size, yaw=0., col=None, detail=True):
    """A press-block of scrap: creased, strapped, with torn edges standing out."""
    col = col or pick(rng, 'st2','st3','rustD','rustM','teal','st4','sand'); w, h, d = size
    with s.push(at, (rng.uniform(-.03,.03), yaw, rng.uniform(-.03,.03))):
        s.box((0,h/2,0), (w,h,d), tone(col, .72), ch=min(w,h,d)*.09)
        if not detail: return
        for side in (-1,1):
            for k in range(3):          # crumpled skins on both long faces
                x = (k-1)*w*.31+rng.uniform(-.05,.05); a = rng.uniform(.18,.30)*w; b = rng.uniform(.25,.44)*h
                y = h*.5+rng.uniform(-.16,.16)*h; cc = tone(pick(rng, col, col, 'rustM', 'st4', 'teal', 'sand', 'red'), rng.uniform(.85,1.15))
                p = [(x-a/2*rng.uniform(.7,1.), y-b), (x+a/2, y-b*rng.uniform(.7,1.)), (x+a/2*rng.uniform(.6,1.), y+b), (x-a/2, y+b*rng.uniform(.6,1.))]
                o = d/2+.012; bulge = o+rng.uniform(.03,.10); mid = (x+rng.uniform(-.1,.1)*a, y+rng.uniform(-.2,.2)*b)
                q = p if side > 0 else p[::-1]
                for i in range(4):
                    m, n = q[i], q[(i+1)%4]; s.tris([[(m[0],m[1],o*side),(n[0],n[1],o*side),(mid[0],mid[1],bulge*side)]], cc)
        for x in (-w*.27, w*.27): s.box((x, h/2, 0), (.05, h+.03, d+.05), 'ink')

def wreck_car(s, rng, at, yaw, col=None, squash=1.):
    """A gutted car body, no wheels, roof pressed down."""
    col = col or pick(rng, 'rustM','teal','white','red','st4','sand'); hi = tone(col, 1.1); lo = tone(col, .75)
    with s.push(at, (rng.uniform(-.08,.08), yaw, rng.uniform(-.10,.10))):
        pr = [(-1.95,.25),(-2.05,.55),(-1.95,.80),(-1.05,.88),(-.55,.88+.50*squash),(.62,.88+.48*squash),(1.18,.90),(1.92,.84),(2.05,.52),(1.95,.25)]
        W = .82
        L = [(-W*(.80 if y > 1 else 1), y, z) for z, y in pr]; R = [(W*(.80 if y > 1 else 1), y, z) for z, y in pr]; n = len(pr)
        for i in range(n-1):
            glass = i in (3,5); s.quad(L[i], R[i], R[i+1], L[i+1], 'ink' if glass else hi)
        s.poly(L[:4]+L[6:], lo); s.poly((R[:4]+R[6:])[::-1], lo)
        s.poly(L[3:7], 'ink'); s.poly(R[3:7][::-1], 'ink')
        for x in (-1,1):
            for z in (-.55, .05, .62): s.beam((x*W, .88, z*1.6), (x*W*.8, .88+.48*squash, z), .07, .07, lo)
            for z in (-1.25, 1.25):
                a = [(x*(W+.006), .27+.34*math.sin(math.pi*k/8), z+.40*math.cos(math.pi*k/8)) for k in range(9)]
                s.poly(a if x < 0 else a[::-1], 'ink')
            s.box((x*.55, .62, 2.0), (.30,.13,.06), 'st6')

def scrap(s, rng, at, k=1.):
    """One loose piece on a heap."""
    kind = rng.random(); r = (rng.uniform(-.6,.6), rng.uniform(0,6.28), rng.uniform(-.6,.6)); x, y, z = at
    col = pick(rng, 'rustD','rustM','rustL','st2','st3','st4','teal','sand','red','st1')
    if kind < .30: s.box(at, (rng.uniform(.5,1.6)*k, rng.uniform(.05,.14)*k, rng.uniform(.5,1.4)*k), col, r)
    elif kind < .50:
        d = np.array([math.cos(r[1])*rng.uniform(.6,1), rng.uniform(.05,.9), math.sin(r[1])]); s.beam(np.array(at)-d*.5*k, np.array(at)+d*1.3*k, .13*k, .20*k, col)
    elif kind < .66:
        d = np.array([math.cos(r[1]), rng.uniform(-.1,.5), math.sin(r[1])]); q = rng.uniform(.10,.26)*k; s.cyl(np.array(at)-d*k, np.array(at)+d*k, q, n=8, col=col)
        s.cyl(np.array(at)+d*k*.9, np.array(at)+d*k*1.02, q*1.25, n=8, col=tone(col,1.15))
    elif kind < .82: s.box(at, (rng.uniform(.4,.9)*k, rng.uniform(.3,.8)*k, rng.uniform(.4,1.0)*k), col, r, ch=.05*k)
    else:
        o = [(-.6*k,-.4*k),(.1*k,-.55*k),(.6*k,-.2*k),(.45*k,.45*k),(-.3*k,.5*k)]; s.slab(o, -.03*k, .03*k, col, r, at)

def bank(s, rng, pts, height, depth, pieces=30, steps=7, col=('mud','rustD','st1'), k=1., ref=None):
    """A long debris slope: a faceted mound along a line, loose pieces on its face. pts: (x,z)."""
    pts = [np.array(p, float) for p in pts]; seg = [np.linalg.norm(b-a) for a, b in zip(pts[:-1], pts[1:])]; T = sum(seg)
    def at(t):
        d = t*T
        for a, b, L in zip(pts[:-1], pts[1:], seg):
            if d <= L or b is pts[-1]: return a+(b-a)*min(d/L, 1), (b-a)/L
            d -= L
    prof = [(0,0),(.16,.24),(.34,.56),(.55,.86),(.78,1.),(1.,.72)]; grid = []
    for i in range(steps+1):
        p, d = at(i/steps); n = np.array([-d[1], d[0]]); away = p-np.array(ref(p) if ref else (0.,-5.)); n = n if n.dot(away) > 0 else -n; f = math.sin(math.pi*min(1, max(0, (i+.35)/(steps+.7))))**.35; row = []
        for j, (o, h) in enumerate(prof):
            jo = 0 if j == 0 else rng.uniform(-.05,.05); jh = 0 if j == 0 else rng.uniform(-.13,.13)
            q = p+n*(o+jo)*depth+d*rng.uniform(-.25,.25)*(T/steps)*(j > 0); row.append(np.array([q[0], max(0,(h+jh)*height*f)-.03, q[1]]))
        grid.append(row)
    for i in range(steps):
        for j in range(len(prof)-1):
            a, b, c, d = grid[i][j], grid[i+1][j], grid[i+1][j+1], grid[i][j+1]; cc = tone(pick(rng, *col), rng.uniform(.82,1.12))
            t = [[a,b,c],[a,c,d]] if (i+j) % 2 else [[a,b,d],[b,c,d]]
            nrm = np.cross(np.subtract(t[0][1],t[0][0]), np.subtract(t[0][2],t[0][0]))
            if nrm[1] < 0: t = [u[::-1] for u in t]
            s.tris(t, cc)
    for _ in range(pieces):
        i = rng.randrange(steps); j = rng.choice([0,1,1,2,2,3,3,4]); u, v = rng.random(), rng.random()
        p = (grid[i][j]*(1-u)+grid[i+1][j]*u)*(1-v)+(grid[i][min(j+1,5)]*(1-u)+grid[i+1][min(j+1,5)]*u)*v
        scrap(s, rng, p+np.array([0,.10*k,0]), rng.uniform(.7,1.5)*k)
    return grid

def lamp_post(s, at, h, yaw, lean=(0,0), arm=1.6, lit=False):
    with s.push(at, (lean[0], yaw, lean[1])):
        s.box((0,.24,0), (.62,.48,.62), 'sand', ch=.05); s.cyl((0,.4,0), (0,h,0), .12, .075, 8, 'st3', bands=[(.0,.05,1.5,'st4'),(.32,.335,1.3,'st4')])
        s.beam((0,h-.1,0), (0,h+.18,-arm), .08, .10, 'st3'); s.box((0,h+.14,-arm-.25), (.26,.12,.62), 'st4', ch=.03)
        s.box((0,h+.07,-arm-.25), (.19,.03,.50), 'white')
        s.box((.0,1.35,-.15), (.24,.40,.16), 'haz')

def barrier(s, at, yaw, L=2., col='sand', stripes=True):
    with s.push(at, (0,yaw,0)):
        sec = [(-.30,0),(-.30,.10),(-.13,.34),(-.09,.80),(.09,.80),(.13,.34),(.30,.10),(.30,0)]
        s.hull([[(x,y,z) for x,y in sec] for z in (L/2,-L/2)], col)
        if stripes:
            for i in range(4):
                z = -L/2+.25+i*L/4
                for x in (-1,1):
                    a = [(x*.128,.40,z),(x*.128,.40,z+.24),(x*.096,.74,z+.36),(x*.096,.74,z+.12)]; s.poly(a if x < 0 else a[::-1], 'haz')

def drum(s, at, col, r=(0,0,0), k=1.):
    with s.push(at, r):
        s.cyl((0,0,0), (0,.88*k,0), .29*k, n=10, col=col, bands=[(.0,.04,1.05,tone(col,1.2)),(.32,.36,1.05,tone(col,1.2)),(.64,.68,1.05,tone(col,1.2)),(.96,1.,1.05,tone(col,1.2))])

def tyre(s, at, R, w, r=(0,0,0)):
    with s.push(at, r):
        n = 12; rings = []
        for rr, y in ((R*.55,w*.42),(R*.86,w*.5),(R,w*.30),(R,-w*.30),(R*.86,-w*.5),(R*.55,-w*.42),(R*.55,w*.42)):
            rings.append([(rr*math.cos(math.tau*i/n), y, rr*math.sin(math.tau*i/n)) for i in range(n)])
        s.hull([np.array(q) for q in rings], 'st1', cap=False)

def pallet(s, at, yaw, pile=None):
    with s.push(at, (0,yaw,0)):
        for x in (-.5,0,.5): s.box((x,.05,0), (.12,.10,1.2), 'rustD')
        for z in np.linspace(-.52,.52,5): s.box((0,.12,z), (1.2,.035,.16), 'sand')
        if pile: pile()

def write_raw(path, sectors):
    import json, os
    os.makedirs(path, exist_ok=True); meta = []
    for s in sectors:
        v, n, c = s.arrays(); m = len(v)
        # weld corners that share place, facing and paint
        key = np.concatenate([np.round(v.reshape(-1,3),3), np.round(n.reshape(-1,3),2), np.round(c.reshape(-1,3),3)], 1)
        u, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel()
        idx = inv.reshape(-1,3)[:, ::-1].astype('<i4')    # the engine wants clockwise fronts
        v.reshape(-1,3)[first].astype('<f4').tofile(f'{path}/{s.name}_v.bin'); n.reshape(-1,3)[first].astype('<f4').tofile(f'{path}/{s.name}_n.bin')
        cc = np.concatenate([c.reshape(-1,3)[first], np.ones((len(first),1))], 1).astype('<f4'); cc.tofile(f'{path}/{s.name}_c.bin'); idx.tofile(f'{path}/{s.name}_i.bin')
        # Which loose piece a corner belongs to, as that piece's ball (x, z / y,
        # radius). The fight's camera leaves out whole pieces that stand before it.
        from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
        pos = v.reshape(-1,3)[first]; _, at = np.unique(np.round(pos,3), axis=0, return_inverse=True); at = at.ravel(); q = at[inv.reshape(-1,3)]
        k = at.max()+1; g = coo_matrix((np.ones(2*len(q)), (np.r_[q[:,0],q[:,1]], np.r_[q[:,1],q[:,2]])), shape=(k,k)); _, lab = connected_components(g, directed=False); lab = lab[at]
        lo = np.full((lab.max()+1,3), 1e9); hi = -lo; np.minimum.at(lo, lab, pos); np.maximum.at(hi, lab, pos); mid = (lo+hi)/2; R = np.linalg.norm(hi-lo, axis=1)/2
        mid[lab][:, [0,2]].astype('<f4').tofile(f'{path}/{s.name}_u.bin'); np.stack([mid[lab][:,1], R[lab]], 1).astype('<f4').tofile(f'{path}/{s.name}_w.bin')
        meta.append(dict(name=s.name, verts=int(len(first)), tris=int(m)))
    json.dump(meta, open(f'{path}/index.json','w')); return meta

"""The loading yard for the high-model mode: the layout of road_yard.py, made
with yardkit_hi.py, with a finer tank farm, gallery, crane and skyline.
Usage: road_yard_hi.py OUTDIR [CAMERA_TRACK]"""
import sys, os, random, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import yardkit_hi as H
from yardkit import *
import road_yard as P
from yardkit_hi import wear, whole, ribbed

@whole
def tank(s, g, at, R, Hh, col, lean=(0,0), cave=None, hoops=5, n=28):
    d = random.Random(H.dice(at,R)); n = 40; K = hoops
    with s.push(at,(lean[0],0,lean[1])):
        def rad(a,y): return 1-(cave[1]*math.exp(-((a-cave[0]+math.pi)%math.tau-math.pi)**2*3)*math.sin(math.pi*min(1,max(0,y/Hh))) if cave else 0)
        ring = lambda y,k=1.,m=n: [(R*k*math.cos(math.tau*i/m)*rad(math.tau*i/m,y),y,-R*k*math.sin(math.tau*i/m)*rad(math.tau*i/m,y)) for i in range(m)]
        ys = []
        for j in range(K): a, b = Hh*j/K, Hh*(j+1)/K; ys += [a, a+(b-a)*.5]
        ys.append(Hh)
        # shell plates: each its own shade, laid in courses with staggered seams
        shade = {}; pl = 5
        for j in range(len(ys)-1):
            a, b = np.array(ring(ys[j])), np.array(ring(ys[j+1])); A, B = np.roll(a,-1,0), np.roll(b,-1,0); na = a*[1,0,1]; na /= np.linalg.norm(na,axis=1,keepdims=True); NA = np.roll(na,-1,0); cj = j//2
            for i in range(n):
                q = ((i+cj*2)//pl, cj); cc = shade.setdefault(q, tone(col,d.uniform(.88,1.10)) if d.random() > .12 else tone(H.rust(col,.6),d.uniform(.9,1.1)))
                s.tris([[a[i],A[i],B[i]],[a[i],B[i],b[i]]],cc,[[na[i],NA[i],NA[i]],[na[i],NA[i],na[i]]])
        for j in range(1,K):                                   # wind girders on brackets
            y = Hh*j/K; r0, r1, r2, r3 = [np.array(ring(y+q,k)) for q,k in ((-.05,1.),(-.05,1.022),(.05,1.022),(.05,1.))]
            for u,v,c in ((r0,r1,tone(col,.6)),(r1,r2,wear(col,.15)),(r2,r3,tone(col,1.05))): U,V = np.roll(u,-1,0),np.roll(v,-1,0); s.tris(np.concatenate([np.stack([u,U,V],1),np.stack([u,V,v],1)]),c)
        for q in range(0,n,pl):                                # upright laps
            for cj in range(K):
                i = (q-cj*2)%n; a = math.tau*i/n; y0, y1 = Hh*cj/K+.06, Hh*(cj+1)/K-.06; k = 1.004; c = (math.cos(a),0,-math.sin(a)); s.quad(*[(R*k*rad(a+e/R,y)*math.cos(a+e/R),y,-R*k*rad(a+e/R,y)*math.sin(a+e/R)) for e,y in ((-.035,y0),(.035,y0),(.035,y1),(-.035,y1))],tone(col,.72))
        s.hull([np.array(ring(Hh-.05,1.03)),np.array(ring(Hh+.14,1.03))],wear(col,.12)); s.loft([ring(Hh+.14,1.02),ring(Hh+.55,.62),ring(Hh+.85,.12)],[(0,Hh+.14,0),(0,Hh+.55,0),(0,Hh+.85,0)],tone(col,.95),(False,True))
        for i in range(0,n,4): a = math.tau*i/n; s.beam((R*.98*math.cos(a),Hh+.17,-R*.98*math.sin(a)),(R*.14*math.cos(a),Hh+.86,-R*.14*math.sin(a)),.07,.05,tone(col,.75),kind='bar')
        s.cyl((0,Hh+.8,0),(0,Hh+1.35,0),.42,col='st4'); s.cyl((0,Hh+1.4,0),(0,Hh+1.5,0),.62,.3,col='st5')
        top = [(R*1.0*math.cos(a),Hh+.14,-R*1.0*math.sin(a)) for a in np.linspace(0,math.tau,25)]
        for a,b in zip(top[:-1],top[1:]): s.pipe([a,np.add(a,(0,1.0,0))],.024,6,'haz'); s.pipe([np.add(a,(0,1.0,0)),np.add(b,(0,1.0,0))],.024,6,'haz'); s.pipe([np.add(a,(0,.52,0)),np.add(b,(0,.52,0))],.017,6,'haz')
        # stair: open treads between two stringers
        t0 = -.5; m = int(Hh/.24); th = lambda i: t0-i*.24/R*1.25; yy = lambda i: .2+i*(Hh-.05)/m; pt = lambda i,k,dy=0: ((R+k)*math.cos(th(i)),yy(i)+dy,-(R+k)*math.sin(th(i)))
        for i in range(m): a, b = np.array(pt(i,.10)), np.array(pt(i,.86)); s.beam(a,b,.24,.045,'st4',kind='bar') if i%1 == 0 else None
        for k in (.09,.87):
            for i in range(0,m-2,2): s.beam(pt(i,k,-.03),pt(i+2,k,-.03),.03,.20,tone('st4',.85),kind='bar')
        for i in range(0,m,4): s.pipe([pt(i,.87),pt(i,.87,1.0)],.022,6,'haz')
        for dy,r_ in ((1.0,.024),(.52,.017)): s.pipe([pt(i,.87,dy) for i in range(0,m,2)],r_,6,'haz')
        # manhole and nozzles low down, facing the yard
        for a,y,r_ in ((.35,1.0,.36),(-.05,.55,.16),(.75,.7,.12)):
            c = np.array([math.cos(a),0,-math.sin(a)]); p = c*R*rad(a,y)+(0,y,0); s.cyl(p-c*.1,p+c*.22,r_,col=tone(col,.9)); s.cyl(p+c*.20,p+c*.27,r_*1.32,col='st4'); R_,_ = along((0,0,0),c); s.bolts([p+c*.27+R_@np.array([r_*1.14*math.cos(math.tau*q/12),r_*1.14*math.sin(math.tau*q/12),0]) for q in range(12)],c,.022,.02)
        s.box((0,.02,0),(R*2.2,.2,R*2.2),'sand',ch=.04) if lean == (0,0) else None
P.tank = tank

# --- far things: built, not blocked in --------------------------------------------------
@whole
def works(s, g, x, z, w, h, d, yaw, c, lean, taper):
    """A works block on the plan of the plain one: a framed hall and a taller house in it."""
    hi, lo = wear(c,.10), tone(c,.78); kind = g.choice(['frame','hall','silo','frame'])
    with s.push((x,-1,z),(0,yaw,lean)):
        H1 = h*.76
        if kind == 'silo':
            n = max(2,int(w/3.4)); r = w/n/2*.98
            for i in range(n):
                cx = -w/2+(i+.5)*w/n
                for cz in (-1,1):
                    s.loft([[(cx+r*k*math.cos(math.tau*q/20),y,cz*r-r*k*math.sin(math.tau*q/20)) for q in range(20)] for y,k in ((0,1),(H1*.93,1),(H1,.35))],[(cx,y,cz*r) for y in (0,H1*.93,H1)],[tone(c,g.uniform(.94,1.05)),hi],(False,True))
                    for y in np.arange(1.6,H1*.93,1.7): s.loft([[(cx+r*1.012*math.cos(math.tau*q/20),yy,cz*r-r*1.012*math.sin(math.tau*q/20)) for q in range(20)] for yy in (y,y+.10)],[(cx,y,cz*r),(cx,y+.1,cz*r)],lo,(False,False))
            s.box((0,H1+.9,0),(w*.98,1.9,1.9),tone(c,.96),ch=.05); s.panel((-w*.49,H1+.35,.97),(w*.49,H1+.35,.97),1.1,max(3,int(w/1.4)),1,c,deep=.06,pier=.18,sill=.16)
            s.rail([(-w*.49,H1+1.86,1.),(w*.49,H1+1.86,1.)],post=2.4,col=lo)
        else:
            t = taper; D = w*.8; nx, ny = max(3,round(w/2.1)), max(2,round(H1/2.6)); X, Z = w/2, D/2
            s.box((0,H1/2,0),(w-.5,H1-.05,D-.5),tone(c,.8))
            for a,b in (((-X,0,Z),(X,0,Z)),((X,0,Z),(X,0,-Z)),((X,0,-Z),(-X,0,-Z)),((-X,0,-Z),(-X,0,Z))):
                L = math.dist(a,b); s.panel(a,b,H1,max(2,round(L/2.1)),ny,tone(c,g.uniform(.96,1.04)),back=tone('st1',1.35),deep=.24,pier=.34,sill=.62,g=g,dead=.30)
            if kind == 'hall':                                  # north-light roof
                k = max(3,int(w/3.2))
                for i in range(k):
                    x0, x1 = -X+w*i/k, -X+w*(i+1)/k; a = [(x0,H1,Z),(x1,H1,Z),(x0+.25,H1+1.7,Z)]; b = [(p,q,-Z) for p,q,_ in a]; s.poly(a,c); s.poly(b[::-1],c); s.quad(a[1],b[1],b[2],a[2],hi); s.quad(b[0],a[0],a[2],b[2],tone('st1',1.4))
                    for q in range(5): zz = -Z+D*(q+.5)/5; s.beam((x0+.0,H1,zz),(x0+.24,H1+1.7,zz),.10,.08,lo,kind='bar')
            else:
                s.box((0,H1+.12,0),(w+.35,.30,D+.35),hi,ch=.04)
                for a,b in (((-X,H1+.25,Z),(X,H1+.25,Z)),((-X,H1+.25,-Z),(-X,H1+.25,Z)),((X,H1+.25,Z),(X,H1+.25,-Z))):
                    if g.random() < .75: s.rail([a,b],post=2.2,col=lo)
                for _ in range(g.randint(2,4)):
                    a = (g.uniform(-X*.7,X*.7),H1+.7,g.uniform(-Z*.6,Z*.6)); s.box(a,(g.uniform(1,2.4),g.uniform(.9,1.6),g.uniform(1,2)),tone(c,g.uniform(.85,1.05)),ch=.05); s.cyl(np.add(a,(.2,.5,0)),np.add(a,(.2,1.5,0)),.32,col=lo)
        # the taller house, its floors told by ledges, and a duct down one side
        a, b = w*.42, w*.40; ox, oz = g.uniform(-1.5,1.5), 0; y0 = H1*.55; hh = h-y0; nn = max(2,round(hh/2.7)); T = taper
        for q in range(nn):
            u0, u1 = 1-(1-T)*q/nn, 1-(1-T)*(q+1)/nn; u = (u0+u1)/2; ya = y0+hh*q/nn; ax, az = a*u/2, b*u/2
            s.box((ox,ya+hh/nn/2,oz),(ax*2-.3,hh/nn,az*2-.3),tone(c,.80))
            for p1,p2 in (((-ax,ya,az),(ax,ya,az)),((ax,ya,az),(ax,ya,-az)),((-ax,ya,-az),(-ax,ya,az)),((ax,ya,-az),(-ax,ya,-az))): s.panel(np.add(p1,(ox,0,oz)),np.add(p2,(ox,0,oz)),hh/nn,max(2,round(math.dist(p1,p2)/1.7)),1,tone(c,g.uniform(.94,1.05)),back=tone('st1',1.4),deep=.18,pier=.30,sill=.5,g=g,dead=.4)
            s.box((ox,ya+hh/nn,oz),(ax*2+.4,.16,az*2+.4),hi,ch=.03)
        s.rail([(ox-a*T/2,h+.05,oz+b*T/2),(ox+a*T/2,h+.05,oz+b*T/2)],post=1.8,col=lo)
        px = ox+a/2+.5; s.pipe([(px,0,Z_:=b/2+.4),(px,h*.88,Z_),(px-.3,h*.97,Z_-.9),(ox+a*.2,h*1.0,oz)],.34,10,tone(c,.9))
        for y in np.arange(2,h*.85,3.): s.cyl((px,y,Z_),(px,y+.22,Z_),.42,col=lo)
        for i in range(2): s.pipe([(ox-a/2-.3-.28*i,0,b/2+.25),(ox-a/2-.3-.28*i,h*.82,b/2+.25),(ox-a/2+.3,h*.82+.5,b/2-.3)],.10,8,lo)

@whole
def bridge(s, g, p, q, c):
    """An inclined conveyor bridge between works."""
    p, q = np.array(p,float), np.array(q,float); R, L = along(p,q); k = max(4,int(L/2.2)); W, Hh = .75, .95; hi = wear(c,.1)
    A = lambda t,x,y: p+(q-p)*t+R[:,0]*x+R[:,1]*y
    for x in (-W,W):
        for y in (-Hh,Hh): s.beam(A(0,x,y),A(1,x,y),.12,.14,c,kind='bar')
        for i in range(k): s.beam(A(i/k,x,-Hh),A(i/k,x,Hh),.09,.09,c,kind='bar'); s.beam(A(i/k,x,-Hh if i%2 else Hh),A((i+1)/k,x,Hh if i%2 else -Hh),.08,.08,c,kind='bar')
        for i in range(k):
            if g.random() < .6: f = [A((i+.06)/k,x*.94,-Hh*.8),A((i+.94)/k,x*.94,-Hh*.8),A((i+.94)/k,x*.94,Hh*.55),A((i+.06)/k,x*.94,Hh*.55)]; cc = tone(c,g.uniform(.82,.98)); s.quad(*f,cc); s.quad(*f[::-1],cc)
    for t in (.55,.97):                                        # trestles
        for x in (-W,W): f = A(t,x,-Hh); s.beam((f[0]+x*.9,-1,f[2]),f,.16,.16,c,kind='bar')
        for y in np.arange(.2,.9,.22): u = [A(t,x,-Hh) for x in (-W,W)]; lo = [np.array([k[0]+x*.9*(1-y),-1+(k[1]+1)*y,k[2]]) for k,x in zip(u,(-W,W))]; s.beam(lo[0],lo[1],.09,.09,c,kind='bar')
    s.quad(A(0,-W,Hh),A(0,W,Hh),A(1,W,Hh),A(1,-W,Hh),hi); s.quad(A(0,W,-Hh*.8),A(0,-W,-Hh*.8),A(1,-W,-Hh*.8),A(1,W,-Hh*.8),tone(c,.6)); s.quad(A(1,-W,Hh-.05),A(1,W,Hh-.05),A(0,W,Hh-.05),A(0,-W,Hh-.05),tone(c,.6))

@whole
def chimney(s, g, x, z, h, dx):
    c = lambda t: (x+dx*t,-1+(h+1)*t,z); r = lambda t: 1.7+(1.05-1.7)*t; s.cyl(c(0),c(1),1.7,1.05,col='far1')
    R, L = along(c(0),c(1))
    for t, cc in ((.72,'far3'),(.84,'far2'),(.94,'far2')):       # gallery rings with rails
        rr = r(t); o = np.array(c(t)); s.cyl(o,o+(0,.14,0),rr+.75,col=cc); m = 16
        for i in range(m):
            a, b = math.tau*i/m, math.tau*(i+1)/m; p, q = [o+np.array([(rr+.7)*math.cos(k),.14,(rr+.7)*math.sin(k)]) for k in (a,b)]; s.pipe([p,p+(0,1.05,0)],.035,4,cc)
            for y in (1.05,.55): s.pipe([p+(0,y,0),q+(0,y,0)],.035,4,cc)
            if i%2 == 0: s.beam(o+np.array([rr*math.cos(a),-.7,rr*math.sin(a)]),o+np.array([(rr+.65)*math.cos(a),0,(rr+.65)*math.sin(a)]),.08,.08,'far3',kind='bar')
    for t in np.arange(.08,.70,.075): o = np.array(c(t)); s.cyl(o,o+(0,.12,0),r(t)*1.035,col='far3')
    s.cyl(np.subtract(c(1),(0,.5,0)),np.add(c(1),(0,.1,0)),1.18,col='far2'); s.cyl(np.add(c(1),(0,.02,0)),np.add(c(1),(0,.13,0)),.86,col='st1')
    side = 1 if x < 0 else -1; a0 = math.atan2(-z,-x)            # caged ladder on the side we see
    for e in (-.09,.09): s.pipe([np.array(c(t))+np.array([(r(t)+.12)*math.cos(a0+e/r(t)*1.7),0,(r(t)+.12)*math.sin(a0+e/r(t)*1.7)]) for t in (.05,.4,.8,.97)],.04,4,'far3')
    for t in np.arange(.06,.97,1.1/h): o = np.array(c(t)); rr = r(t); s.pipe([o+np.array([(rr+k)*math.cos(a0+e/rr),0,(rr+k)*math.sin(a0+e/rr)]) for k,e in ((.08,-.36),(.62,-.30),(.80,0),(.62,.30),(.08,.36))],.03,4,'far3')

@whole
def pylon(s, x, z, Hh=14.5):
    leg = lambda a,b,y: (x+a*(1.5+(.25-1.5)*y/Hh),y,z+b*(1.0+(.2-1.0)*y/Hh)); k = 7; ys = [Hh*(1-(1-i/k)**1.25) for i in range(k+1)]
    for a in (-1,1):
        for b in (-1,1):
            s.beam(leg(a,b,0),leg(a,b,Hh),.16,.16,'far3',kind='bar'); s.box((x+a*1.5,.1,z+b*1.0),(.7,.5,.7),'far3')
    for i in range(k):
        y0,y1 = ys[i],ys[i+1]
        for b in (-1,1): s.beam(leg(-1,b,y0),leg(1,b,y1),.075,.075,'far3',kind='bar'); s.beam(leg(1,b,y0),leg(-1,b,y1),.075,.075,'far3',kind='bar'); s.beam(leg(-1,b,y1),leg(1,b,y1),.07,.07,'far3',kind='bar')
        for a in (-1,1): s.beam(leg(a,-1,y0),leg(a,1,y1),.07,.07,'far3',kind='bar')
    for y,w in ((11.2,3.2),(13.6,2.2)):
        for b in (-1,1): s.beam((x-w,y,z),(x,y+.0,z+b*.28),.10,.10,'far3',kind='bar'); s.beam((x+w,y,z),(x,y,z+b*.28),.10,.10,'far3',kind='bar'); s.beam((x+b*w,y,z),(x,y+.75,z),.09,.09,'far3',kind='bar')
        for e in (-1,1):
            for j in range(4): s.cyl((x+e*(w-.05),y-.16-j*.13,z),(x+e*(w-.05),y-.09-j*.13,z),.10,col='far2')

def skyline():
    s = Sector('Skyline'); g = random.Random(21)
    def at(deg, r): return math.sin(math.radians(deg))*r, -math.cos(math.radians(deg))*r-5
    for deg, r, h, w in ((-21,66,13,7),(-29,62,19,8),(-41,60,15,10),(-58,56,22,9),(24,66,12,8),(33,63,17,9),(47,58,24,8),(66,54,14,12),(88,52,20,9),(107,50,13,12),(-79,54,16,11),(-101,52,23,9),(-126,52,15,11),(128,52,19,9),(151,54,14,13),(176,56,20,11),(-154,54,18,12)):
        x, z = at(deg,r); c = g.choice(['far1','far3','far1','far2']); a, b, t = g.uniform(-.2,.2), g.uniform(-.03,.03), g.uniform(.72,1.); g.uniform(-1.5,1.5), g.uniform(-.05,.05), g.uniform(.5,.95)
        works(s, random.Random(H.dice(deg,h)), x, z, w, h, w*.8, math.radians(-deg)+a, C[c], b*.4, .86)
        if g.random() < .6: bridge(s, random.Random(H.dice(deg)), (x-w*.4,h*.7,z), (x+w*.9,h*.45,z+3), tone(c,.9))
    for deg, r, h in ((-35,70,27),(-50,66,24),(38,69,29),(43,71,22),(98,60,26),(-92,62,28),(-112,60,22),(140,60,27),(-166,62,25)):
        x, z = at(deg,r); chimney(s, g, x, z, h, g.uniform(-.8,.8))
    for side in (-1,1):
        q = None
        for i, (x, z) in enumerate(((side*30,-40),(side*25,-55),(side*21.5,-70))):
            pylon(s, x, z); tip = [(x-3.2,10.6,z),(x+3.2,10.6,z),(x,14.5,z)]
            if q: [s.cable(u,v,1.5,.03,'far3',9) for u,v in zip(q,tip)]
            q = tip
    return s
P.skyline = skyline

def more_east(s):
    """Belt, idlers and a walkway for the gallery; feet and gussets for its trestles."""
    a, b = np.array([19.5,13.4,-46.]), np.array([16.6,4.3,9.5]); at = lambda t: a+(b-a)*t; bays = 11; g = random.Random(77)
    for i in range(bays):
        if i in (6,7): continue
        p, q = at(i/bays), at((i+1)/bays); R, L = along(p,q); m = 5
        for k in range(m):
            c = p+(q-p)*(k+.5)/m-R[:,1]*.58
            for e in (-1,1): s.cyl(c+R[:,0]*e*.30,c+R[:,0]*e*.68+R[:,1]*.16,.075,col='rustM')
            s.beam(c-R[:,0]*.75-R[:,1]*.12,c+R[:,0]*.75-R[:,1]*.12,.06,.06,'st4',kind='bar')
        for x in (-1,1):
            s.beam(p+R[:,0]*x*1.15+R[:,1]*.12,q+R[:,0]*x*1.15+R[:,1]*.12,.07,.07,'st4',kind='bar')
            for y in (-.95,1.15): H.S.gusset(s,p+R[:,0]*x*1.24+R[:,1]*y,R[:,2],R[:,1]*(-1 if y > 0 else 1),.42,'st4',.012)
        if i not in (3,8): s.rail([p-R[:,0]*1.95-R[:,1]*.95,q-R[:,0]*1.95-R[:,1]*.95],1.0,'haz',1.6)
        s.beam(p-R[:,0]*1.6-R[:,1]*.98,q-R[:,0]*1.6-R[:,1]*.98,.75,.05,'st3',kind='bar')
        for k in range(3): c = p+(q-p)*(k+.5)/3-R[:,1]*1.05; s.beam(c-R[:,0]*1.95,c-R[:,0]*1.1,.06,.10,'st4',kind='bar')
    for t in (.10,.27,.455,.545,.90,.99):
        m = at(t); h = m[1]-1.
        for x in (-1,1): c = np.array([m[0]+x*(1.1+h*.10),.5,m[2]]); s.box(c+(0,.02,0),(.55,.04,.55),'st4',ch=.008); s.bolts([c+(u*.2,.04,v*.2) for u in (-1,1) for v in (-1,1)],(0,1,0),.028,.05)

def more_south(s):
    """What makes a yard crane one: rails and walkway on the girders, ladders, a wheel bogie, reeving."""
    for z,e in ((23.5,-1),(26.1,1)):
        s.rail([(-16.2,12.95,z+e*.55),(17.8,12.95,z+e*.55)],1.05,'haz',1.7); s.beam((-16.2,12.9,z+e*.40),(17.8,12.9,z+e*.40),.6,.05,'st3',kind='bar'); s.beam((-16.2,12.97,z),(17.8,12.97,z),.08,.09,'st5',kind='bar')
        for i in range(22): x = -15.4+i*1.55; s.bolts([(x+u,12.3+v,z+e*.255) for u in (-.12,.12) for v in (-.5,.5)],(0,0,e),.022,.018)
    for x in (-13.4,13.6):
        for z in (22.2,27.4):
            for k in (-.45,.45): s.cyl((x-.2,.30,z+k),(x+.2,.30,z+k),.29,col='st3'); s.cyl((x-.24,.30,z+k),(x+.24,.30,z+k),.10,col='st5')
        s.beam((x,.02,20.),(x,.02,30.),.12,.10,'st4',kind='bar')
        for e in (-.22,.22): s.pipe([(x+.45,.8,22.2+e),(x*.985+.40,11.6,23.24+e)],.026,6,'haz')
        for y in np.arange(1.1,11.4,.36): t = (y-.8)/10.8; s.pipe([(x+.45+(x*.985-x-.05)*t,y,22.2+1.04*t-.22),(x+.45+(x*.985-x-.05)*t,y,22.2+1.04*t+.22)],.015,6,'haz')
        for z,d in ((22.4,1),(27.2,-1)): H.S.gusset(s,(x,1.55,z),(0,1,0),(0,0,d),.7,'st4',.015)
    for x in (4.4,6.0): s.cyl((x-.1,13.95,24.8),(x+.1,13.95,24.8),.34,col='st3'); s.cyl((x-.14,13.95,24.8),(x+.14,13.95,24.8),.09,col='st5')
    s.rail([(4.1,13.78,23.4),(6.3,13.78,23.4)],.9,'haz',1.1)
    for x in (4.25,6.45): s.box((x,9.42,24.8),(.18,.30,1.6),'st4',ch=.02)

if __name__ == '__main__':
    out = sys.argv[1]; H.CAMS = (sys.argv[2],'loading') if len(sys.argv) > 2 else None; secs = [P.north(), P.east(), P.south(), P.west(), P.skyline(), P.edge()]; more_east(secs[1]); more_south(secs[2]); H.ground(secs[5],True,3)
    m = H.write_raw(out, secs); print(sum(k['tris'] for k in m), sum(k['verts'] for k in m))
    H.water(out, os.path.join(out,'contact.png'), True)

"""The loading yard the second half plays in. -Z: the haul road the reclaimer
drives in by, open to the horizon. +Z: the container rows they run to; the one
she hides in is a film prop at (0.45, 18.13). East: a broken conveyor gallery.
West: the tank farm. Usage: road_yard.py OUTDIR"""
import sys, os, random, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from yardkit import *

HUT = (.45, 18.13)

def north():
    s = Sector('North'); g = random.Random(71)
    # Press-blocks racked along both sides of the road, slumping with distance.
    for side in (-1, 1):
        z = -19.4
        while z > -62:
            far = z < -40; w = g.uniform(2.3, 2.9); x = side*(8.1+.35*math.sin(z*.31+side)+max(0,(-z-44)*.05)); n = g.choice([2,3,3,3,4]) if z > -52 else g.choice([1,2,2,3]); y = 0.
            if g.random() < .13: n = 1
            for k in range(n):
                h = g.uniform(.92, 1.2)
                bale(s, g, (x+side*(k*.22+g.uniform(-.14,.14)), y, z+g.uniform(-.12,.12)), (g.uniform(1.25,1.6), h, w*.97), yaw=g.uniform(-.06,.06), detail=False)
                # skins only on the face that looks at the road
                if not far:
                    xx = x+side*(k*.22)-side*.80
                    for _ in range(4):
                        a, b = g.uniform(.3,.75), g.uniform(.18,.40); yy = y+h*g.uniform(.3,.7); zz = z+g.uniform(-.8,.8); cc = tone(g.choice(['rustM','st4','teal','sand','red','rustL','st3']), g.uniform(.8,1.1))
                        q = [(xx,yy-b,zz-a*g.uniform(.6,1)),(xx,yy-b*g.uniform(.5,1),zz+a),(xx,yy+b,zz+a*g.uniform(.5,1)),(xx,yy+b*g.uniform(.6,1),zz-a)]; m = (xx-side*g.uniform(.05,.14),yy,zz)
                        for i in range(4):
                            t = [q[i], q[(i+1)%4], m]; s.tris([t if side > 0 else t[::-1]], cc)
                y += h
            if g.random() < .5 and not far: wreck_car(s, g, (x+side*.3, y-.05, z), g.uniform(-.5,.5)+(1.57 if g.random()<.3 else 0), squash=g.uniform(.5,1.))
            z -= w+g.uniform(.05,.25)
        # the heap those were pressed from
        bank(s, g, [(side*9.4,-18.5),(side*10.4,-34),(side*11.4,-50),(side*13,-66)][::(1 if side < 0 else -1)], 5.6, 12., pieces=46, steps=11, ref=lambda p: (0.,p[1]))
        for i, z in enumerate((-22.5,-31.5,-41.5,-52.5,-64.)):
            if i % 2 == (side > 0): lamp_post(s, (side*6.35,0,z), 7.4, math.pi*.5*side, lean=(g.uniform(-.05,.05), side*g.uniform(-.02,.09)))
        # low spoil thrown up along the wheelings
        for z in np.arange(-17.5,-60,-2.1):
            w = g.uniform(.5,1.1); h = g.uniform(.08,.26); x = side*(5.6+g.uniform(-.35,.35)); L = g.uniform(1.5,2.6)
            a = [(x-w,-.03,z+L/2),(x+w,-.03,z+L/2),(x+w*.8,-.03,z-L/2),(x-w*.8,-.03,z-L/2)]; top = (x+g.uniform(-.2,.2),h,z+g.uniform(-.3,.3)); cc = tone('mud', g.uniform(.8,1.15))
            for i in range(4): s.tris([[a[i], a[(i+1)%4], top]], tone(cc, 1+.1*(i%2)))
        for i in range(3): barrier(s, (side*(6.5+.25*i),0,-16.4-i*2.25), side*g.uniform(.03,.12), L=2.1, stripes=True)
        s.cable((side*6.5,7.2,-22.5+(-9 if side > 0 else 0)), (side*6.6,7.3,-41.5+(-11 if side > 0 else 0)), 1.3)
    # The gate-house of the weighbridge at the mouth of the road, on the west.
    with s.push((-9.6,0,-16.2), (0,.18,0)):
        s.box((0,.22,0), (3.1,.44,2.7), 'sand', ch=.06); s.box((0,1.62,0), (2.7,2.4,2.3), 'teal', ch=.05); s.box((0,2.92,0), (3.2,.18,2.8), 'st2', r=(.05,0,.02))
        s.box((1.36,1.85,.1), (.06,.95,1.5), 'ink'); s.box((.2,1.85,1.17), (1.5,.95,.06), 'ink')
        for z in (-.62,.1,.82): s.box((1.40,1.85,z), (.05,.98,.06), 'st4')
        for x in (-.55,.2,.95): s.box((x,1.85,1.21), (.06,.98,.05), 'st4')
        s.box((-.98,1.45,1.18), (.72,1.95,.06), 'rustM'); s.cyl((.9,2.98,-.6),(.9,4.6,-.6),.05,n=6,col='st4'); s.box((.9,4.4,-.3),(.05,.3,.9),'haz')
        s.box((1.6,.7,-1.2), (.35,1.4,.35), 'haz', ch=.03)
    # Two stubs of a boom gate; the arm lies flat beside the road.
    for x in (-6.6, 6.5): s.box((x,.55,-15.2), (.42,1.1,.42), 'st3', ch=.05); s.box((x,1.14,-15.2), (.50,.10,.50), 'haz')
    for i in range(6): s.box((7.6+.05*i,.09,-13.6-i*.78), (.12,.12,.78), 'white' if i%2 else 'red', r=(0,.06,0))
    # Far down the road nothing but two leaning masts, either side of it.
    for side in (-1,1):
        x = side*14.5; z = -69.
        for a in (-1,1): s.beam((x+a*1.1,0,z), (x+side*1.0+a*.25,17.5,z), .22,.22,'st4')
        for k in range(6): y = 1.5+k*2.8; w = 1.1*(1-k/7.); s.beam((x-w+side*k*.15,y,z),(x+w+side*(k+1)*.15,y+2.6,z),.10,.10,'st4')
    return s

def south():
    s = Sector('South'); g = random.Random(12)
    det = dict(detail=True)
    container(s, (-3.05,0,21.35), .015, col='teal', **det); container(s, (-3.16,2.6,21.2), -.03, col='rustM', **det)
    container(s, (-6.25,0,20.35), .05, col='rustD', door=2.2, **det); container(s, (-6.05,2.6,21.0), .02, col='st4', **det); container(s, (-6.35,5.2,21.3), .09, col='sand', detail=False)
    container(s, (3.92,0,21.55), -.02, col='st4', **det); container(s, (4.05,2.6,21.25), .05, col='rustL', **det); container(s, (3.9,5.2,21.9), -.07, col='teal', detail=False)
    container(s, (7.15,0,20.2), -.05, col='tealL', door=1.5, **det); container(s, (7.05,2.6,20.75), -.10, col='rustD', **det)
    # one has slid off its stack and hangs with a corner in the ground
    container(s, (11.6,.86,17.6), .72, col='rustM', roll=.42, pitch=-.13)
    container(s, (-11.2,0,17.3), -.62, col='sand', **det); container(s, (-11.0,2.62,17.9), -.80, col='teal', pitch=.05)
    container(s, (-14.6,0,12.6), 1.32, col='st3', L=12.1, detail=True)
    container(s, (15.4,0,12.0), -1.25, col='rustD', L=12.1); container(s, (15.9,2.6,12.6), -1.31, col='st4')
    # second and third row: plain stacks closing the view
    cols = ['rustM','teal','st4','rustD','sand','tealL','rustL','st3']
    for r, z in enumerate((28.6, 36.)):
        for i in range(-6,7):
            x = i*2.75+g.uniform(-.12,.12)+(1.2 if r else 0); n = g.choice([1,2,2,3,3,4] if r else [1,2,2,3]);
            if g.random() < .10: continue
            for k in range(n): container(s, (x+g.uniform(-.08,.08), k*2.6, z+g.uniform(-.4,.4)), g.uniform(-.03,.03), col=g.choice(cols), detail=False)
    # yard crane over the first row, a box still hanging from it
    for x in (-13.4, 13.6):
        for z in (22.2, 27.4): s.beam((x,0,z),(x*.985,11.6,z*.6+24.8*.4),.52,.62,'st3',ch=.06); s.box((x,.42,z),(.9,.84,1.5),'haz',ch=.06)
        s.beam((x,1.3,22.2),(x,1.3,27.4),.36,.46,'st2'); s.beam((x*.99,7.6,23.0),(x*.99,3.2,26.7),.2,.2,'st4'); s.beam((x*.99,3.2,23.0),(x*.99,7.6,26.7),.2,.2,'st4')
    for z in (23.5,26.1):
        s.beam((-16.2,12.3,z),(17.8,12.3,z),.5,1.25,'rustM',ch=.05)
        for i in range(11): s.box((-15+i*3.15,12.3,z+(-.27 if z<24 else .27)),(.13,1.2,.06),'rustD')
    for x in (-16.,-5.,17.5): s.beam((x,12.3,23.5),(x,12.3,26.1),.4,.8,'st3')
    s.box((5.2,13.3,24.8),(2.3,.95,2.9),'st4',ch=.08); s.box((3.0,11.1,22.9),(1.5,1.6,1.4),'haz',ch=.08); s.box((3.0,11.3,22.15),(1.2,.8,.06),'ink')
    for x in (4.1,6.3):
        for z in (24.,25.6): s.pipe([(x,12.9,z),(x+.15,9.3,z)],.035,5,'ink')
    s.box((5.35,9.15,24.8),(2.7,.3,2.0),'haz',ch=.04); container(s,(5.45,6.35,24.8),.16,col='red',pitch=.05,roll=-.07)
    for z in (22.,27.): s.cable((-13.2,11.2,z),(-24,5.4,z+3),1.6)
    bank(s, g, [(28,10),(21,16),(18.5,26),(20,38)], 4.6, 9., pieces=24, steps=6); bank(s, g, [(-20,38),(-18.6,26),(-20.5,16.5),(-28,11)], 5.2, 9., pieces=24, steps=6)
    # what has fallen out of them
    for _ in range(26):
        x = g.uniform(-13,13); z = g.uniform(14.2,17.6)
        if abs(x-.3) < 2.6: continue
        scrap(s, g, (x,.09,z), g.uniform(.35,.7))
    for x,z,c in ((-3.4,16.9,'rustM'),(-3.95,16.6,'tealL'),(-3.6,16.2,'st4'),(4.4,17.1,'haz'),(5.0,16.7,'rustL')): drum(s,(x,0,z),c)
    drum(s,(5.6,.29,15.9),'st4',(0,.5,1.571))
    return s

def east():
    s = Sector('East'); g = random.Random(5)
    # The gallery: a ribbed box on trestles, coming down from the north; two
    # bays have dropped out and one hangs by its rail.
    a, b = np.array([19.5,13.4,-46.]), np.array([16.6,4.3,9.5]); d = b-a
    P = lambda t: a+d*t
    bays = 11
    for i in range(bays):
        if i in (6,7): continue
        p, q = P(i/bays), P((i+1)/bays); R, L = along(p, q)
        for x in (-1.15,1.15):
            for y in (-.95,1.15): s.beam(p+R[:,0]*x+R[:,1]*y, q+R[:,0]*x+R[:,1]*y, .16,.18,'st3')
            s.beam(p+R[:,0]*x-R[:,1]*.95, q+R[:,0]*x+R[:,1]*1.15, .09,.09,'st4'); s.beam(p+R[:,0]*x-R[:,1]*.95, p+R[:,0]*x+R[:,1]*1.15, .13,.13,'st4')
            if i not in (3,8) or x > 0:
                cc = tone(['teal','st4','teal','rustM','st4','teal','sand','teal','rustM','teal','st4'][i], .95); m = 7
                for k in range(m):
                    u, v = k/m, (k+.86)/m; o = R[:,0]*(x*1.04); f = p+d/bays*u, p+d/bays*v
                    c0, c1 = f[0]+o-R[:,1]*.80, f[1]+o-R[:,1]*.80; e0, e1 = f[0]+o+R[:,1]*1.0, f[1]+o+R[:,1]*1.0
                    ax = R[:,0]*(.05*np.sign(x)*(k%2)); s.quad(c0+ax,c1+ax,e1+ax,e0+ax,tone(cc,1-.12*(k%2))); s.quad(e0+ax,e1+ax,c1+ax,c0+ax,tone(cc,.6))
        s.beam(p-R[:,1]*.85, q-R[:,1]*.85, 1.5,.10,'st1'); s.beam(p+R[:,1]*1.28, q+R[:,1]*1.28, 2.75,.09,'st2')
        for k in (.25,.75): m = p+(q-p)*k-R[:,1]*.62; s.cyl(m-R[:,0]*.7, m+R[:,0]*.7, .13, n=7, col='rustM')
    p = P(6/bays); s.beam(p+(1.15,-.95,0),p+(1.5,-5.2,3.3),.16,.18,'st3'); s.beam(p+(-1.15,-.95,0),p+(-1.7,-4.1,3.7),.16,.18,'st3'); s.beam(p+(0,-.8,.1),p+(-.2,-4.9,3.0),1.4,.09,'st1')
    for k in range(4): m = p+np.array([0,-.95-k*1.05,.3+k*.85]); s.beam(m-(1.2,0,0),m+(1.25,.1,0),.10,.10,'st4')
    for t in (.10,.27,.455,.545,.73,.90,.99):
        if t == .73: continue
        m = P(t); h = m[1]-1.0
        for x in (-1,1): s.beam((m[0]+x*(1.1+h*.10),0,m[2]),(m[0]+x*1.05,h,m[2]),.28,.30,'st3',ch=.03); s.box((m[0]+x*(1.1+h*.10),.25,m[2]),(.8,.5,.8),'sand',ch=.06)
        k = 2 if h < 7 else 3
        for j in range(k):
            y0, y1 = h*j/k+.4, h*(j+1)/k-.2; w0, w1 = 1.1+(h-y0)*.10, 1.1+(h-y1)*.10
            s.beam((m[0]-w0,y0,m[2]),(m[0]+w1,y1,m[2]),.12,.12,'st4'); s.beam((m[0]+w0,y0,m[2]),(m[0]-w1,y1,m[2]),.12,.12,'st4'); s.beam((m[0]-w1,y1,m[2]),(m[0]+w1,y1,m[2]),.16,.16,'st3')
    # the two lost bays on the ground below, on their side
    with s.push((15.2,.95,-9.4),(.05,.28,1.42)):
        for x in (-1.1,1.1):
            for y in (-.95,1.1): s.beam((x,y,-3.6),(x,y,3.2),.16,.18,'st3')
            for k in range(6): s.beam((x,-.95,-3.4+k*1.3),(x,1.1,-3.4+k*1.3),.10,.10,'st4')
            for k in range(9): s.box((x*1.05,.1,-3.1+k*.72),(.05,1.75,.60),tone('teal',.9+.1*(k%2)))
        s.box((0,1.16,-.2),(2.5,.06,6.2),'rustM')
    # hopper it used to feed
    with s.push((17.4,0,14.5),(0,.2,0)):
        for x in (-1.7,1.7):
            for z in (-1.7,1.7): s.beam((x,0,z),(x*.94,3.4,z*.94),.30,.30,'st3',ch=.03)
        s.hull([np.array([(x*k,y,z*k) for x,z in ((-1,1),(1,1),(1,-1),(-1,-1))]) for y,k in ((2.3,.55),(3.9,1.95),(6.2,2.1),(6.35,2.2),(6.5,2.2))], 'rustM')
        for x in (-2.16,2.16): s.box((x,5.0,0),(.12,2.1,.18),'rustD')
        for z in (-2.16,2.16): s.box((0,5.0,z),(.18,2.1,.12),'rustD')
    bank(s, g, [(20.5,13),(18.8,4),(19.6,-6),(21.5,-18),(24,-34),(25,-48)][::-1], 4.4, 11., pieces=60, steps=12)
    for i,(x,z) in enumerate(((13.6,1.9),(14.3,-3.4),(13.2,-15.5))): wreck_car(s,g,(x,.0,z),[.3,1.9,-.6][i],['rustM','white','teal'][i],[1.,.6,.9][i])
    return s

def tank(s, g, at, R, H, col, lean=(0,0), cave=None, hoops=5, n=28):
    with s.push(at,(lean[0],0,lean[1])):
        ring = lambda y,k=1.: [(R*k*math.cos(math.tau*i/n)*(1-(cave[1]*math.exp(-((math.tau*i/n-cave[0]+math.pi)%math.tau-math.pi)**2*3)*math.sin(math.pi*min(1,y/H)) if cave else 0)), y, -R*k*math.sin(math.tau*i/n)*(1-(cave[1]*math.exp(-((math.tau*i/n-cave[0]+math.pi)%math.tau-math.pi)**2*3)*math.sin(math.pi*min(1,y/H)) if cave else 0))) for i in range(n)]
        ys = np.linspace(0,H,hoops+1)
        for j in range(hoops):
            a, b = np.array(ring(ys[j])), np.array(ring(ys[j+1]-.0))
            for i in range(n):
                k = (i+1)%n; cc = tone(col, 1+.10*math.sin(i*2.7+j*1.9)+.05*((i//4+j)%2)); s.tris([[a[i],a[k],b[k]],[a[i],b[k],b[i]]], cc)
            if j: s.hull([np.array(ring(ys[j]-.07,1.015)),np.array(ring(ys[j]+.07,1.015))], tone(col,.72), cap=True)
        s.hull([np.array(ring(H-.05,1.03)),np.array(ring(H+.18,1.03))], tone(col,.8)); s.hull([np.array(ring(H+.15,1.0)),np.array(ring(H+.85,.45)),np.array(ring(H+1.0,.12))], tone(col,.9))
        # spiral stair and rail
        t0 = -.5; m = int(H/.42)
        for i in range(m):
            th = t0-i*.42/R*1.25; y = .3+i*(H-.3)/m; c, z = math.cos(th), -math.sin(th)
            s.beam((R*1.0*c,y,R*1.0*z),((R+.85)*c,y,(R+.85)*z),.34,.05,'st4')
            if i%3 == 0: s.beam(((R+.85)*c,y,(R+.85)*z),((R+.85)*c,y+1.0,(R+.85)*z),.045,.045,'haz')
        s.pipe([((R+.85)*math.cos(t0-i*.42/R*1.25), 1.3+i*(H-.3)/m, -(R+.85)*math.sin(t0-i*.42/R*1.25)) for i in range(0,m,2)], .035, 4, 'haz')

def west():
    s = Sector('West'); g = random.Random(33)
    tank(s, g, (-23.5,0,-26.), 5.6, 9.6, 'st5'); tank(s, g, (-25.0,0,-11.4), 6.0, 8.2, 'rustM', cave=(-.1,.26)); tank(s, g, (-22.0,-.5,3.2), 4.7, 11.0, 'tealL', lean=(.02,.085))
    tank(s, g, (-34.,0,-2.), 6.2, 12.5, 'st4', n=20)
    # pipe rack along the front of them, a run of it torn down
    for z in (-31,-24.5,-18,-11.5,-5,1.5,8):
        for x in (-16.0,-14.0): s.beam((x,0,z),(x,3.9,z),.22,.22,'st3',ch=.02); s.box((x,.18,z),(.6,.36,.6),'sand',ch=.05)
        s.beam((-16.3,3.95,z),(-13.7,3.95,z),.24,.26,'st3'); s.beam((-16.,2.7,z),(-14.,3.8,z),.10,.10,'st4')
    for k,(x,r,c) in enumerate(((-15.75,.24,'rustM'),(-15.1,.17,'teal'),(-14.6,.12,'sand'),(-14.2,.17,'st5'))):
        y = 4.1+r; s.pipe([(x,y,-34),(x,y,-12 if k%2 else -5)] if k < 3 else [(x,y,-34),(x,y,10)], r, 10, c)
        if k < 3: e = -12 if k%2 else -5; s.pipe([(x,y,e),(x+.1,y-.3,e+.7),(x+.6*(k+1),y-2.4,e+2.2),(x+1.1*(k+1),.24,e+4.4)], r, 10, c); s.pipe([(x+.5,y,1.6),(x,y,10)], r, 10, c)
        for z in range(-33,-6,7): s.cyl((x,y,z),(x,y,z+.22),r*1.45,n=10,col=tone(c,1.15))
    for z in (-15.,-2.): s.pipe([(-14.6,4.2,z),(-14.6,1.3,z),(-14.2,.9,z),(-13.2,.9,z)],.12,8,'rustL'); s.cyl((-13.5,.9,z),(-13.38,.9,z),.34,n=12,col='red')
    s.cyl((-17.2,3.2,-24.),(-13.4,1.0,-19.),.35,n=10,col='rustM')
    bank(s, g, [(-19,16),(-17.2,6),(-17.4,-5),(-17.6,-18),(-18,-32),(-20,-48)], 3.0, 6., pieces=54, steps=12)
    # bund wall
    for z in np.arange(-34,10,3.1): s.box((-17.1,.42,z),(.35,.95,3.0),'sand',r=(0,g.uniform(-.03,.03),g.uniform(-.05,.05)))
    return s

def edge():
    """Low things round the turntable. Nothing on the road, nothing on the way to the containers."""
    s = Sector('ApronEdge'); g = random.Random(8)
    at = lambda deg, r: (math.sin(math.radians(deg))*r, 0., -5.-math.cos(math.radians(deg))*r)    # deg 0 = up the road, clockwise from above
    for i in range(3):
        for k in range(3-i): tyre(s, (at(52,14.0)[0]+(k+i*.5)*1.02, .17+i*.33, at(52,14.)[2]), .52, .34, (0,g.uniform(0,6),0))
    x,_,z = at(66,13.7); tyre(s,(x,.62,z+.6),.64,.36,(0,.3,1.38))
    for deg, r, y in ((88,13.6,.1),(95,13.9,-.25),(-83,13.3,.2),(-92,13.4,-.1),(-99,13.8,.3),(131,14.2,.8),(-128,14.,-.9)): barrier(s, at(deg,r), y, L=1.9)
    for deg, r in ((41,14.5),(-47,14.1),(110,13.8),(-113,14.3)):
        p = at(deg,r)
        def pile(k=g.randrange(3)):
            for j in range(2+k%2): bale(s, g, (0,.14+j*.62,0), (1.05,.6,1.0), yaw=g.uniform(-.1,.1))
        pallet(s, p, g.uniform(0,3), pile)
    for deg, r, c in ((62,14.6,'tealL'),(63.8,15.0,'rustM'),(65.5,14.4,'haz'),(-61,14.4,'rustL'),(-63,14.9,'st4'),(144,14.6,'st4'),(-142,14.2,'rustM'),(-140,14.7,'tealL')): drum(s, at(deg,r), c)
    p = at(-68,13.9); drum(s,(p[0],.29,p[2]),'haz',(0,.9,1.571)); 
    # a cable reel and a coil of strip
    x,_,z = at(-36,14.3)
    with s.push((x,0,z),(0,.5,0)):
        for k in (-.42,.42): s.cyl((k-.05,.86,0),(k+.05,.86,0),.86,n=18,col='sand')
        s.cyl((-.40,.86,0),(.40,.86,0),.52,n=14,col='ink'); s.cyl((-.55,.86,0),(.55,.86,0),.09,n=8,col='st4')
    x,_,z = at(77,14.3)
    with s.push((x,0,z),(0,-.4,0)):
        for k,(r0,c) in enumerate(((.60,'st4'),(.54,'st2'),(.48,'st4'))): s.cyl((-.45-.01*k,.60,0),(.45+.01*k,.60,0),r0,n=18,col=c)
        s.cyl((-.49,.60,0),(.49,.60,0),.24,n=12,col='ink')
    for _ in range(58):
        deg = g.uniform(-160,160)
        if abs(deg) < 27: continue
        scrap(s, g, tuple(np.array(at(deg, g.uniform(12.6,15.6)))+(0,.06,0)), g.uniform(.25,.62))
    # girders dropped in a fan on the north-east
    for i in range(5): a = np.array(at(33+i*2.2,13.4+.3*i)); s.ibeam(a+(0,.13+.26*(i%2),0), a+np.array([2.6,.05*i,-2.0+.5*i]), .22,.26,['rustM','rustL','st4','rustD','rustM'][i])
    return s

def skyline():
    s = Sector('Skyline'); g = random.Random(21)
    def at(deg, r): return math.sin(math.radians(deg))*r, -math.cos(math.radians(deg))*r-5
    # nothing stands within thirteen degrees of the road's axis
    for deg, r, h, w in ((-21,66,13,7),(-29,62,19,8),(-41,60,15,10),(-58,56,22,9),(24,66,12,8),(33,63,17,9),(47,58,24,8),(66,54,14,12),(88,52,20,9),(107,50,13,12),(-79,54,16,11),(-101,52,23,9),(-126,52,15,11),(128,52,19,9),(151,54,14,13),(176,56,20,11),(-154,54,18,12)):
        x, z = at(deg,r); c = g.choice(['far1','far3','far1','far2'])
        s.box((x,h*.38-1,z),(w,h*.76,w*.8),c,r=(0,math.radians(-deg)+g.uniform(-.2,.2),g.uniform(-.03,.03)),taper=g.uniform(.72,1.))
        s.box((x+g.uniform(-1.5,1.5),h*.5,z),(w*.42,h,w*.4),tone(c,.93),r=(0,math.radians(-deg),g.uniform(-.05,.05)),taper=g.uniform(.5,.95))
        if g.random() < .6: s.beam((x-w*.4,h*.7,z),(x+w*.9,h*.45,z+3),.5,.7,tone(c,.9))
    for deg, r, h in ((-35,70,27),(-50,66,24),(38,69,29),(43,71,22),(98,60,26),(-92,62,28),(-112,60,22),(140,60,27),(-166,62,25)):
        x, z = at(deg,r); s.cyl((x,-1,z),(x+g.uniform(-.8,.8),h,z),1.7,1.05,10,'far1',bands=[(.94,.97,1.12,'far2'),(.72,.74,1.10,'far3')])
    # pylons walking off either side
    for side in (-1,1):
        q = None
        for i, (x, z) in enumerate(((side*30,-40),(side*25,-55),(side*21.5,-70))):
            for a in (-1,1): s.beam((x+a*1.5,0,z),(x+a*.25,14.5,z),.22,.22,'far3')
            for k in range(4): w = 1.5*(1-k/5.); y = k*3.2; s.beam((x-w,y,z),(x+w*.8,y+3.1,z),.11,.11,'far3'); s.beam((x+w,y,z),(x-w*.8,y+3.1,z),.11,.11,'far3')
            for y, w in ((11.2,3.2),(13.6,2.2)): s.beam((x-w,y,z),(x+w,y,z),.18,.22,'far3')
            tip = [(x-3.2,11.1,z),(x+3.2,11.1,z),(x,14.5,z)]
            if q: [s.cable(u,v,1.5,.05,'far3',7) for u,v in zip(q,tip)]
            q = tip
    return s

if __name__ == '__main__':
    out = sys.argv[1]; secs = [north(), east(), south(), west(), skyline(), edge()]
    m = write_raw(out, secs); print(m, sum(k['tris'] for k in m))
    # where things stand on the floor, for the contact shade: 512 px over 64 m, centred on the turntable
    from PIL import Image, ImageDraw, ImageFilter
    N = 1024; im = Image.new('L', (N,N), 0); d = ImageDraw.Draw(im)
    for s in secs:
        if s.name == 'Skyline': continue
        v = np.concatenate(s.v); low = v[v[:,:,1].min(1) < .55]
        for t in low: d.polygon([((p[0]/64+.5)*N, ((p[2]+5)/64+.5)*N) for p in t], fill=255)
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(7)), float)/255; b = np.asarray(im.filter(ImageFilter.GaussianBlur(20)), float)/255
    k = 1-np.clip(a*.62+b*.42, 0, .72); Image.fromarray((k*255).astype('uint8')).resize((512,512), Image.LANCZOS).save(out+'/contact.png')

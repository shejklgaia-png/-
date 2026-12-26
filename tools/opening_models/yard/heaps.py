"""The place of the first half: the heaps. Starts from the old yard's own
pieces, takes out the second great wheel (two alike at either end made it
impossible to say which way a shot was looking), lays a burnt-out kiln there
instead, and sets a gutted ore carrier beside the spot where she is mended.
Usage: heaps.py OUTDIR"""
import sys, os, random, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from yardkit import *
from comps import comps, load

def keep(name, drop):
    s = Sector(name); p, n, c, i, parts = comps(name); gone = 0
    for a, b, k, m in parts:
        if drop(a, b, k): gone += k; continue
        t = p[i[m]][:, ::-1].astype(float); s.v.append(t); s.c.append(c[i[m]][:, ::-1, :3].mean(1).astype(float))
    print(name, 'tris taken out', gone); return s

def kiln(s, g):
    a, b = np.array([-3.2,2.7,25.2]), np.array([15.8,4.4,21.4]); R, L = along(a, b); r = 3.25; n = 22
    cut = lambda t, i: 1.
    ys = [0,.09,.2,.31,.42,.53,.64,.75,.86,1.]
    def ring(t, k=1., ragged=0.):
        return np.array([a+(b-a)*(t+ragged*(math.sin(i*2.1)+math.sin(i*5.3))*.5)+R[:,0]*r*k*math.cos(math.tau*i/n)+R[:,1]*r*k*math.sin(math.tau*i/n) for i in range(n)])
    for j in range(len(ys)-1):
        p, q = ring(ys[j], ragged=.022 if j == 0 else 0), ring(ys[j+1])
        for i in range(n):
            k = (i+1) % n
            if (j, i) in ((5,6),(5,7),(6,7),(6,8),(2,4),(7,5)): continue          # plates burnt through
            cc = tone(g.choice(['rustD','rustM','st3','rustM','st2']), g.uniform(.85,1.12)); s.tris([[p[i],p[k],q[k]],[p[i],q[k],q[i]]], cc); s.tris([[p[i],q[k],p[k]],[p[i],q[i],q[k]]], 'ink')
    for t, w in ((.16,.030),(.50,.034),(.90,.028)):
        s.hull([ring(t-w/2,1.0),ring(t-w/2,1.09),ring(t+w/2,1.09),ring(t+w/2,1.0)], 'st4', cap=False)
        m = a+(b-a)*t
        for x in (-1.9,1.9):          # the rollers it has jumped off
            s.box((m[0]+.4*x,.55,m[2]+x*1.25),(1.5,1.1,1.6),'sand',ch=.1); s.cyl((m[0]+.4*x-.8,1.45,m[2]+x*1.2),(m[0]+.4*x+.8,1.45,m[2]+x*1.2),.55,n=12,col='st3')
    q = a+(b-a)*.985; s.hull([ring(1.,1.),ring(1.02,.55)], 'st2'); s.cyl(q, q+(b-a)/L*2.6, .8, n=12, col='rustD')
    for t in np.linspace(.05,.95,14): m = a+(b-a)*t+R[:,1]*(r+.02); s.box(m, (.10,.05,.8), 'st4')
    s.cyl((-6.8,0,27.5),(-7.6,17.5,28.4),1.25,.95,12,'rustM',bands=[(.3,.32,1.12,'st4'),(.62,.64,1.12,'st4'),(.965,1.,1.15,'st3')])   # its stack still stands

def carrier(s, g):
    """A dump truck burst open: tub on its side, axle and wheels, cab pressed flat."""
    with s.push((-10.1,0,-15.9),(0,.34,0)):
        tub = [(-3.9,.05),(-4.25,3.6),(-3.7,4.35),(1.2,4.1),(3.6,2.2),(3.9,.1)]      # (x,y) of the tub seen from the south
        L = [(x,y,1.75+.10*y) for x,y in tub]; B = [(x*.96,y*.97,-1.9) for x,y in tub]
        s.poly(L, tone('rustM',.80)); s.poly(B[::-1], 'rustD')
        for i in range(len(tub)): j=(i+1)%len(tub); s.quad(L[i],B[i],B[j],L[j],tone('rustM',.95+.06*(i%2)))
        for x in (-3.3,-2.0,-.7,.6,1.9): h = 4.15 if x < 1 else 4.1-(x-1.2)*.79; s.box((x,h*.5,1.9+.05*h),(.24,h-.15,.34),'rustL',ch=.03,r=(.05,0,0))
        for y in (.55,2.15): s.box((-.3,y,1.95+.10*y),(7.4 if y<1 else 6.6,.30,.26),'rustM',ch=.03)
        s.box((-.5,3.95,2.24),(6.6,.32,.42),'haz',ch=.04,r=(0,0,-.03))
        o = [(-1.0,.95),(-.2,.7),(.75,1.05),(.55,1.75),(-.35,1.95),(-.95,1.6)]; s.poly([(x-1.3,y,2.03+.10*y) for x,y in o],'ink')    # torn hole
        for (x,y),(u,v) in zip(o, o[1:]+o[:1]): s.tris([[(x-1.3,y,2.03+.10*y),(u-1.3,v,2.03+.10*v),((x+u)/2*1.35-1.3,(y+v)/2*1.1-.12,2.42)],[(u-1.3,v,2.03+.10*v),(x-1.3,y,2.03+.10*y),((x+u)/2*1.35-1.3,(y+v)/2*1.1-.12,2.42)]],'rustL')
        for x, z in ((4.9,1.0),(4.7,-1.5)):
            tyre(s,(x,1.12,z),1.16,.86,(1.35,.12*z,0)); s.cyl((x,1.12,z-.2),(x+.05,1.2,z+.52),.52,n=12,col='haz' if z>0 else 'st4')
        s.cyl((4.8,1.1,-1.6),(4.8,1.15,1.2),.24,n=10,col='st3')
        with s.push((5.9,.0,2.6),(.06,-.75,.10)):
            s.box((0,.75,0),(2.0,1.5,1.7),'st4',ch=.10,taper=.86); s.box((0,1.05,.80),(1.5,.55,.10),'ink'); s.box((-1.0,.95,0),(.08,.7,1.1),'ink'); s.box((0,1.55,0),(1.9,.12,1.6),'st5',r=(.06,0,-.05)); s.box((0,.28,.93),(2.2,.34,.26),'haz',ch=.04)
        s.beam((3.4,.35,-.6),(7.4,.75,-.2),.55,.42,'st2',ch=.04); s.beam((3.4,.35,.5),(7.6,.55,.9),.55,.42,'st2',ch=.04)
    for _ in range(16): scrap(s, g, (g.uniform(-12.5,-4.6),.08,g.uniform(-13.6,-12.2)), g.uniform(.3,.6))
    # opposite: three engine blocks and a rack of drums
    for x,z,y,c in ((5.6,-13.4,.2,'teal'),(7.5,-14.6,-.3,'rustD'),(6.2,-16.2,.5,'st3')):
        with s.push((x,0,z),(0,y,0)):
            s.box((0,.42,0),(1.5,.84,2.3),c,ch=.07); s.box((0,1.02,0),(1.15,.42,2.0),tone(c,1.25),ch=.05)
            for k in range(4): s.cyl((-.55,.95,-.75+k*.5),(-.95,1.22,-.75+k*.5),.13,n=8,col='rustM'); s.box((.30,1.30,-.75+k*.5),(.34,.18,.34),'st4',ch=.03)
            s.cyl((0,.45,1.12),(0,.45,1.32),.40,n=14,col='rustL')
    for x,z,c in ((4.6,-15.2,'rustM'),(4.2,-15.8,'tealL'),(4.9,-15.9,'st4')): drum(s,(x,0,z),c)
    drum(s,(3.9,.29,-14.3),'rustL',(0,.8,1.571))

if __name__ == '__main__':
    out = sys.argv[1]; g = random.Random(4); no = lambda a, b, k: False
    wheel = lambda a, b, k: a[2] > 17.5 and b[0] < 18.6 and a[0] > .5
    secs = [keep('North', no), keep('East', no), keep('South', wheel), keep('West', no), keep('Skyline', no), keep('ApronEdge', lambda a, b, k: a[0] > 2 and b[0] < 9 and b[2] < -11 and a[2] > -18), Sector('Wrecks')]
    kiln(secs[2], g); bank(secs[2], g, [(-1,18.6),(8,17.6),(17,16.4)], 2.4, 5., pieces=26, steps=7); carrier(secs[6], g)
    p, n, c, i = load('Apron'); a = Sector('Apron'); a.v.append(p[i][:, ::-1].astype(float)); a.c.append(c[i][:, ::-1, :3].mean(1).astype(float)); secs.append(a)
    m = write_raw(out, secs); print(m, sum(k['tris'] for k in m))
    from PIL import Image, ImageDraw, ImageFilter
    N = 1024; im = Image.new('L', (N,N), 0); d = ImageDraw.Draw(im)
    for s in secs:
        if s.name in ('Skyline','Apron'): continue
        v = np.concatenate(s.v)
        for t in v[v[:,:,1].min(1) < .55]: d.polygon([((q[0]/64+.5)*N, ((q[2]+5)/64+.5)*N) for q in t], fill=255)
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(7)), float)/255; b = np.asarray(im.filter(ImageFilter.GaussianBlur(20)), float)/255
    k = 1-np.clip(a*.62+b*.42, 0, .72); Image.fromarray((k*255).astype('uint8')).resize((512,512), Image.LANCZOS).save(out+'/contact.png')

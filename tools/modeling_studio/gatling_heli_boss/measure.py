"""部品の投影輪郭を測り、設計票の検証点と比べる。造形の入力には使わない。"""
import json,sys,numpy as np
from PIL import Image,ImageDraw
import generate as g
from quadlib import *
def world(bone):
    R=lambda n:n.replace('_R','_L') if ('_R' in n and n.replace('_R','_L') in g.PV) else n
    ch=[];n=R(bone)
    while n not in('Body','Root'): ch.append(g.PV[n]); n=g.PV[n][0]
    s=-1 if R(bone)!=bone else 1
    def f(p):
        p=[p[0]*s,p[1],p[2]]
        for _,o,r in ch:
            p=add(g.rotm(Mesh([p],[]),r).v[0],o)
        return [p[0]*s,p[1],p[2]]
    return f
V=[(b,n,m.map(world(b))) for b,n,_,m in g.P]
Q=200;W_=1400
def ras(axis,keep):                             # axis x: 横z縦y / y: 横z縦x / z: 横x縦y
    I=Image.new('1',(W_,W_));d=ImageDraw.Draw(I);a={'x':(2,1),'y':(2,0),'z':(0,1)}[axis]
    for b,n,m in V:
        if keep(b,n):
            for q in m.f: d.polygon([(W_*.6+m.v[i][a[0]]*Q if axis!='z' else W_/2+m.v[i][0]*Q,W_/2-m.v[i][a[1]]*Q) for i in q],fill=1)
    return np.array(I)
body=lambda b,n: b=='Body' and 'motor' not in n and not n.startswith('stab') and 'cowl' not in n
def col(M,z,base=.6):
    y=np.where(M[:,int(W_*base+z*Q)])[0]; return ((W_/2-y.min())/Q,(W_/2-y.max())/Q) if len(y) else None
if __name__=='__main__':
    B=ras('x',body);arm=ras('x',lambda b,n:b=='Gun_L');rows=[]
    allv=lambda k:[p for b,n,m in V if k(b,n) for p in m.v]
    ver=g.D['verification'];val={'canopy_top_z0.7':col(B,.7)[0],'canopy_top_z1.15':col(B,1.15)[0],'tail_top_z-1.7':col(B,-1.7)[0],
     'tail_bottom_z-1.7':col(ras('x',lambda b,n:body(b,n) and 'lug' not in n),-1.7)[1],'ammo_outer_x':max(p[0] for p in allv(lambda b,n:b=='Gun_L')),'engine_outer_x':max(p[0] for p in allv(lambda b,n:n.startswith('engine'))),
     'tail_rotor_mean_radius':max(math.hypot(p[1]-g.W['TailRotor'][1],p[2]-g.W['TailRotor'][2]) for p in allv(lambda b,n:b=='TailRotor'))}
    for t in ver['independent']:
        v=val[t['id']];rows.append((t['id'],round(v,3),t['value'],t['tol'],'OK' if abs(v-t['value'])<=t['tol'] else 'NG'))
    tip=[p for p in allv(lambda b,n:b=='Barrel_L')];mz=max(p[2] for p in tip);print('muzzle front z',round(mz,3),'(1.69)','y',round(np.mean([p[1] for p in tip if p[2]>mz-.12]),3),'(-1.47)')
    h=allv(lambda b,n:b.startswith('Hose_L'));print('hose rear z',round(min(p[2] for p in h),3),'(-.87) outer x',round(max(p[0] for p in h),3)); print('gun rear lower z-.28',round(col(arm,-.28)[1],3),'(-1.38)')
    a=allv(lambda b,n:b=='Body');L=(max(p[2] for p in a)-min(p[2] for p in a))*g.K;print('length m',round(L,3),'z',round(min(p[2] for p in a),3),round(max(p[2] for p in a),3))
    a=allv(lambda b,n:1);print('bbox m',[round((max(p[i] for p in a)-min(p[i] for p in a))*g.K,2) for i in range(3)])
    for r in rows: print(*r)
    # 原画シルエットとの重なり(左側面図。ローター以外の胴と腕)
    if len(sys.argv)<2: raise SystemExit('設定画のパスを渡すと側面の重なりも測る(画像は非公開)')
    ref=Image.open(sys.argv[1]).convert('L');r=np.array(ref)[555:890,565:1100]<150
    from collections import deque
    A=ras('x',lambda b,n:not b.endswith('_R') and '_R_' not in b)
    H_,Wd=r.shape;M=np.array([[A[int(W_/2-(705-(555+y))/100*Q),int(W_*.6+((565+x)-880)/100*Q)] for x in range(Wd)] for y in range(H_)])
    out=np.zeros_like(r);dq=deque([(0,0)]);out[0,0]=1
    while dq:
        y,x=dq.popleft()
        for a,b in ((y+1,x),(y-1,x),(y,x+1),(y,x-1)):
            if 0<=a<H_ and 0<=b<Wd and not out[a,b] and not r[a,b]: out[a,b]=1;dq.append((a,b))
    F=~out;print('side IoU',round((F&M).sum()/(F|M).sum(),3))
    im=np.full((H_,Wd,3),255,np.uint8);im[F&M]=(120,120,120);im[F&~M]=(220,60,60);im[M&~F]=(60,90,220);Image.fromarray(im).resize((Wd*3,H_*3),0).save('overlay.png')

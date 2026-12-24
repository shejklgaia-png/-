"""ガトリングヘリの動作の設計。角度は度、距離はm。姿勢の値は静止姿勢(原本の形)からの差。
砲の下端は車輪より約1m低く、車輪で着地できる姿勢は可動域の端にしかないため、車輪の出し入れは空中で行う。
pitch +で機首下げ / yaw +で左向き / roll +で右へ傾く / bx +左 by +上 bz +前
sz 肩の外開き / sx 腕の前後振り(-で前へ) / ex 肘(0以上) / gx 砲の上下(-で上) / gy 砲の左右(+で外) / spin 銃身 / g 主輪 d 扉 gt dt 尾輪と扉(1=格納)
ローターは毎秒4回転、尾部は6回転。どの動作も長さを0.5秒の倍数にし、始めと終わりで羽根の位置をそろえる。"""
import math,numpy as np
from bake import qv,qm,eul,rotv
HOV=.95                                                    # 浮遊の高さ(胴の上がり)
sin=lambda t,T,p=0: math.sin(2*math.pi*(t/T-p))
def curve(K):                                               # 行き過ぎない滑らかな補間(山と谷で速さ0)
    t=np.array([k[0] for k in K],float);v=np.array([k[1] for k in K],float);h=np.diff(t);s=np.diff(v)/h;m=np.zeros(len(v))
    for i in range(1,len(v)-1):
        if s[i-1]*s[i]>0: a,b=2*h[i]+h[i-1],h[i]+2*h[i-1];m[i]=(a+b)/(a/s[i-1]+b/s[i])
    def f(x):
        if x<=t[0]: return v[0]
        if x>=t[-1]: return v[-1]
        i=np.searchsorted(t,x,'right')-1;u=(x-t[i])/h[i];return (2*u**3-3*u*u+1)*v[i]+(u**3-2*u*u+u)*h[i]*m[i]+(3*u*u-2*u**3)*v[i+1]+(u**3-u*u)*h[i]*m[i+1]
    return f
def rotors(t): return {'main':1440*t%360,'tail':2160*t%360}
STOW={'gL':1,'gR':1,'gt':1,'dL':1,'dR':1,'dt':1}
# ---- 浮遊。揺れは胴→肩→肘→砲の順に遅れて伝わる ----
def hover(t):
    T=4.0;c=dict(rotors(t),**STOW)
    c.update(by=HOV+.075*sin(t,T)+.018*sin(t,T/2,.1),bx=.07*sin(t,T,.25),bz=.045*sin(t,T/2,.15),
             roll=1.7*sin(t,T,.0),pitch=4.5+.9*sin(t,T/2,.02),yaw=1.3*sin(t,T,.38))
    for k,p in(('L',0),('R',.09)):                          # 左右の腕は少しずらす
        c.update({'sx'+k:-9+1.8*sin(t,T,.12+p),'sz'+k:5+1.3*sin(t,T,.10+p),'ex'+k:8+2.0*sin(t,T,.19+p),'gx'+k:-7+2.2*sin(t,T,.27+p),'gy'+k:-3+1.2*sin(t,T,.30+p)})
    s=curve([(0,0),(.5,0),(.8,16),(1.7,16),(1.95,-5),(2.3,-20),(3.2,-20),(3.55,0),(4,0)]);c.update(chy=s(t),chx=4+3*sin(t,T/2))   # 顎のセンサーは止めて見る
    return c
H0=hover(0)
# ---- 掃射 ----
S0,S1=1.35,3.95                                             # 撃ち始めと撃ち終わり
def omega(): 
    w=lambda t: 1440*min(1,max(0,(t-.15)/.95))**1.6 if t<4.0 else 1440*max(0,1-(t-4.0)/W2)**1.5
    return w
def spin():
    global W2; best=None
    for i in range(400):                                    # 止まる長さを微調整し、銃身を元の並び(60度刻み)で止める
        W2=1.15+i*.001;w=omega();n=6000;x=np.linspace(0,6,n+1);y=np.array([w(a) for a in x]);A=np.concatenate([[0],np.cumsum((y[1:]+y[:-1])/2*6/n)]);e=abs((A[-1]+30)%60-30)
        if best is None or e<best[0]: best=(e,W2,A)
    W2=best[1];return lambda t:float(np.interp(t,np.linspace(0,6,6001),best[2]))
SP=spin()
K=dict(
 #        待機      素早く引いて構える     ため          突き出し       撃ちながら右へなぐ              行き過ぎて止まる        戻る
 yaw =[(0,0),(.12,-3),(.55,31),(1.10,34),(1.35,33),(1.75,24),(3.45,-27),(3.95,-34),(4.20,-36),(4.60,-32),(5.45,2),(6,0)],
 pitch=[(0,0),(.40,-9),(1.05,-10),(1.32,5),(1.50,3.5),(3.9,3),(4.15,-3),(4.7,2.0),(5.3,-.8),(6,0)],
 roll =[(0,0),(.30,-7),(.75,-2),(1.2,-3),(1.7,5),(2.7,7),(3.6,5),(4.1,-6),(4.7,-2.5),(5.3,1.5),(6,0)],
 bx  =[(0,0),(.55,.22),(1.2,.30),(2.6,0),(3.9,-.34),(4.3,-.38),(5.5,.02),(6,0)],
 by  =[(0,0),(.35,-.16),(1.1,-.10),(1.35,.05),(2.6,.10),(3.95,.02),(4.25,-.10),(5.0,.05),(6,0)],
 bz  =[(0,0),(.45,-.38),(1.15,-.44),(1.36,.05),(1.55,-.10),(3.9,-.16),(4.2,.06),(5.2,.02),(6,0)],
 chy =[(0,0),(.30,-14),(.6,-30),(1.35,-32),(1.75,-22),(3.45,28),(3.95,33),(4.6,30),(5.5,-2),(6,0)],
 sx  =[(0,0),(.42,17),(1.05,20),(1.33,-10),(1.48,-7),(3.95,-8),(4.25,-15),(4.9,4),(5.5,-1.5),(6,0)],
 sz  =[(0,0),(.40,9),(1.05,11),(1.35,4),(3.95,4),(4.35,7),(5.2,-1),(6,0)],
 ex  =[(0,0),(.48,13),(1.08,15),(1.36,-6),(1.52,-4),(3.95,-4),(4.30,-7),(5.0,4),(5.6,-1),(6,0)],
 gx  =[(0,0),(.52,-13),(1.10,-15),(1.38,-3),(3.95,-3),(4.12,-11),(4.6,-4),(5.1,4),(5.7,-1),(6,0)],
 lead=[(0,0),(.6,4),(1.3,3),(1.75,-7),(3.4,-9),(3.95,-3),(4.35,4),(5.0,-1),(6,0)])                     # 砲が体より先に向く
C={k:curve(v) for k,v in K.items()}
RANGE,AIMY=14.0,.95                                          # 狙う円弧の半径と高さ(m)。ここに合わせて両方の砲口を向ける
AIM=curve([(1.0,34),(1.35,33),(1.60,28),(3.60,-28),(3.95,-33),(4.4,-34)]);AW=curve([(1.02,0),(1.33,1),(3.97,1),(4.40,0)])
RIG=None
PTS=None
def prepare(rig,d=None):
    global RIG,PTS;RIG=rig;PTS=rig.points(d) if d is not None else None
def muzzle(c,k):
    m=1 if k=='L' else -1;t=np.zeros(3);q=np.array([0,0,0,1.]);R=RIG
    for n,e in(('Body',(c['pitch'],c['yaw'],c['roll'])),('Shoulder_'+k,(0,0,c['sz'+k]*m)),('ShoulderPitch_'+k,(c['sx'+k],0,0)),('Elbow_'+k,(c['ex'+k],0,0)),('Gun_'+k,(c['gx'+k],c['gy'+k]*m,0)),('Barrel_'+k,(0,0,0)),('Muzzle_'+k,(0,0,0))):
        p=R.T[n]+(np.array([c['bx'],c['by'],c['bz']]) if n=='Body' else 0);t=t+qv(q,p);q=qm(q,qm(R.Q[n],eul(*e)))
    return t,qv(q,np.array([0,0,1.]))
def aim(c,k,psi):                                           # 砲の上下・左右を解く
    G=np.array([RANGE*math.sin(math.radians(psi)),AIMY,RANGE*math.cos(math.radians(psi))]);x=np.array([c['gx'+k],c['gy'+k]]);c=dict(c)
    def err(x):
        c['gx'+k],c['gy'+k]=x;t,v=muzzle(c,k);u=G-t;u=u/np.linalg.norm(u);return np.degrees(np.array([math.asin(v[1])-math.asin(u[1]),math.atan2(v[0],v[2])-math.atan2(u[0],u[2])]))
    for _ in range(5):
        e=err(x);J=np.stack([(err(x+h)-e)/.5 for h in(np.array([.5,0]),np.array([0,.5]))],1);x=x-np.linalg.solve(J,e)
    return np.clip(x,(-28,-14),(30,21))
def sweep(t):
    a,b=hover(t),hover(t-6);w=curve([(0,0),(6,1)])(t);q=curve([(0,1),(.4,.25),(4.6,.25),(6,1)])(t);c={}
    for k in a:
        c[k]=a[k] if k in('main','tail') or k in STOW else H0[k]+((a[k]-H0[k])*(1-w)+(b[k]-H0[k])*w)*q     # 浮遊の揺れを弱めて残す
    for k in('yaw','pitch','roll','bx','by','bz','chy'): c[k]+=C[k](t)
    fire=min(1,max(0,(t-S0)/.08))*min(1,max(0,(S1-t)/.08));z=(-1)**round(t*30)*fire;g=AW(t)
    for k,m,l in(('L',1,0),('R',-1,.05)):
        u=max(0,t-l*min(1,(6-t)/.5))                        # 右腕はわずかに遅れる
        for n in('sx','sz','ex','gx'): c[n+k]+=C[n](u)
        c['ex'+k]=max(0,c['ex'+k]);c['gy'+k]=min(21,max(-14,c['gy'+k]+m*C['lead'](u)))
        if g>0: x=aim(c,k,AIM(t));c['gx'+k]+=(x[0]-c['gx'+k])*g;c['gy'+k]+=(x[1]-c['gy'+k])*g
        c['ex'+k]=max(0,c['ex'+k]+z*m*.35);c['gx'+k]-=z*.45;c['spin'+k]=(m*SP(t))%360        # 発射の細かな反動
    c['bz']+=z*.006;c['pitch']+=z*.10;return c
# ---- 車輪(空中)。扉が開ききってから脚、脚が収まってから扉。重い脚が振れた反動を胴と腕が受ける ----
def gear(t,T,J,E):
    a,b=hover(t),hover(t-T);w=curve([(0,0),(T,1)])(t);c={k:a[k] if k in('main','tail') else a[k]*(1-w)+b[k]*w for k in a}
    for k in STOW: c[k]=J[k](t)
    for k in('pitch','by','bz','roll'): c[k]+=J[k](t)
    for k,l in(('L',0),('R',.06)):
        u=max(0,t-l*min(1,(T-t)/.4));c['sz'+k]+=J['open'](u);c['sx'+k]+=J['arm'](u);c['gx'+k]+=J['arm'](max(0,u-.10*min(1,(T-t)/.4)))*.9
    c['roll']+=sum(s*math.exp(-(t-e)*13)*math.sin((t-e)*55)*(t>e) for e,s in E)*.45*min(1,(T-t)/.3);return c
GU=dict(gt=curve([(.20,0),(.95,1)]),gL=curve([(.40,0),(1.40,1)]),gR=curve([(.56,0),(1.56,1)]),dt=curve([(1.02,0),(1.24,1)]),dL=curve([(1.50,0),(1.76,1)]),dR=curve([(1.66,0),(1.92,1)]),
        pitch=curve([(0,0),(.35,-2.6),(1.0,2.2),(1.6,-1.2),(2.1,.4),(2.5,0)]),by=curve([(0,0),(.35,-.06),(1.0,.07),(1.7,.02),(2.5,0)]),bz=curve([(0,0),(.6,-.05),(1.4,.04),(2.5,0)]),roll=curve([(0,0),(.7,-1.0),(1.4,.9),(2.0,-.2),(2.5,0)]),
        open=curve([(0,0),(.35,5),(1.6,5),(2.3,0),(2.5,0)]),arm=curve([(0,0),(.45,3.5),(1.1,-3),(1.75,1.2),(2.5,0)]))
GD=dict(dt=curve([(.12,1),(.32,0)]),dL=curve([(.15,1),(.38,0)]),dR=curve([(.29,1),(.52,0)]),gt=curve([(.42,1),(.95,0),(1.07,.035),(1.22,0)]),gL=curve([(.48,1),(1.22,0),(1.36,.045),(1.52,0)]),gR=curve([(.62,1),(1.36,0),(1.50,.045),(1.66,0)]),
        pitch=curve([(0,0),(.35,1.2),(.95,-3.4),(1.45,1.0),(2.0,-.3),(2.5,0)]),by=curve([(0,0),(.4,.04),(1.3,-.10),(1.8,-.02),(2.5,0)]),bz=curve([(0,0),(.9,-.08),(1.7,.02),(2.5,0)]),roll=curve([(0,0),(.8,.9),(1.35,-1.0),(1.9,.2),(2.5,0)]),
        open=curve([(0,0),(.30,5),(1.5,5),(2.2,0),(2.5,0)]),arm=curve([(0,0),(.5,-2.5),(1.25,4),(1.8,-1.2),(2.5,0)]))
# ---- 撃破。揚力を失って回りながら落ち、両腕の砲で床に突っ込んで沈む。車輪は出ない ----
DT,HIT=3.0,1.50                                             # 長さと、砲が床へ着く時刻
D={k:curve(v) for k,v in dict(
 pitch=[(0,0),(.18,-11),(.60,-4),(1.10,3),(1.48,9),(1.62,3),(1.95,7.5),(2.5,6.5),(3,6.5)],
 roll =[(0,0),(.20,9),(.70,-11),(1.25,8),(1.50,5),(1.66,-3),(2.05,-5.5),(2.5,-5),(3,-5)],
 yaw  =[(0,0),(.25,10),(1.10,42),(1.50,58),(1.80,62),(2.3,63),(3,63)],
 bx   =[(0,0),(.8,-.20),(1.5,-.34),(2.0,-.40),(3,-.40)],
 bz   =[(0,0),(.2,-.25),(1.0,-.12),(1.5,.10),(2.0,.16),(3,.16)],
 fall =[(0,HOV),(.22,HOV+.10),(.70,HOV-.16),(1.0,HOV-.10),(1.22,HOV-.42),(1.50,-.60),(1.6,-1.6),(3,-1.6)],      # 落ちようとする高さ。床で止まる
 hop  =[(0,0),(1.50,0),(1.64,.13),(1.80,0),(1.90,.03),(2.0,0),(3,0)],
 sx   =[(0,0),(.25,11),(.9,-2),(1.45,-6),(1.60,4),(2.0,7),(3,7)],
 sz   =[(0,0),(.30,9),(.9,3),(1.48,8),(1.62,17),(2.1,20),(3,20)],
 ex   =[(0,0),(.35,8),(1.0,-2),(1.48,2),(1.62,10),(2.1,12),(3,12)],
 gx   =[(0,0),(.40,-10),(1.0,8),(1.48,-2),(1.64,-14),(2.1,-16),(3,-16)],
 gy   =[(0,0),(1.4,3),(1.7,9),(2.2,7),(3,7)],
 rot  =[(0,1),(.35,.92),(1.5,.42),(2.3,.10),(2.85,0),(3,0)]).items()}
_x=np.linspace(0,DT,1801);_r=np.array([D['rot'](a) for a in _x]);ROT=np.concatenate([[0],np.cumsum((_r[1:]+_r[:-1])/2*DT/1800)])
def lowest(c):
    W=RIG.world(RIG.frame(c));return min((rotv(W[i][1],P)[:,1].min()+W[i][0][1]) for i,P in PTS.items())
def down(t):
    a=hover(t);q=curve([(0,1),(1.2,0),(DT,0)])(t);c={k:a[k] if k in STOW else H0[k]+(a[k]-H0[k])*q for k in a};r=float(np.interp(t,_x,ROT));c['main'],c['tail']=1440*r%360,2160*r%360
    for k in('pitch','roll','yaw','bx','bz'): c[k]+=D[k](t)
    for k,l,g in(('L',0,1),('R',.05,.88)):
        u=max(0,t-l)
        for n in('sx','sz','ex','gx','gy'): c[n+k]+=D[n](u)*g
        c['ex'+k]=max(0,c['ex'+k])
    c['chy']=0;c['chx']=4+16*curve([(0,0),(1.5,0),(1.9,1),(3,1)])(t);c['by']=D['fall'](t)
    if t>1.0: c['by']=max(c['by'],c['by']-lowest(c)+.004+D['hop'](t))
    return c
CLIPS=[dict(name='Hover-loop',label='浮遊',T=4.0,at=hover,thumb=[1,40,8,1,0,0],note='機首を少し下げた戦闘姿勢の浮遊。胴の揺れが肩、肘、砲へ遅れて伝わる。顎のセンサーが左右を見る'),
 dict(name='Gatling_Sweep',label='ガトリング掃射',T=6.0,at=sweep,thumb=[1.0,40,8,1,0,0],note='左へ向いて腕を引き、銃身を回してため、突き出して左から右へなぎ払う',events={'spin_start':.15,'fire_start':S0,'fire_end':S1}),
 dict(name='Gear_Up',label='車輪の格納',T=2.5,at=lambda t:gear(t,2.5,GU,((1.40,1),(1.56,-1),(1.76,1),(1.92,-1))),thumb=[1.0,40,-8,1,0,0],note='空中で尾輪、左の主輪、右の主輪の順にしまい、収まってから扉を閉じる',events={'leg_up':1.56,'doors_closed':1.92}),
 dict(name='Gear_Down',label='車輪の展開',T=2.5,at=lambda t:gear(t,2.5,GD,((1.22,1),(1.36,-1))),thumb=[.8,40,-8,1,0,0],note='扉を開ききってから脚を下ろし、止まるときに小さくはねる',events={'doors_open':.52,'leg_locked':1.66}),
 dict(name='Down',label='撃破',T=DT,at=down,thumb=[1.2,40,8,1,0,0],note='揚力を失って傾き、回りながら落ちて、両腕の砲で床に突っ込んで沈む',events={'impact':HIT})]

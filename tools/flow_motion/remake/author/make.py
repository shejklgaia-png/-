from scipy.ndimage import maximum_filter1d as MF
from rig import *
from scipy.interpolate import PchipInterpolator as PC
from scipy.ndimage import gaussian_filter1d as GF
import sys
def V(az,el): a,e=np.radians([az,el]); return np.array([np.sin(a)*np.cos(e),np.sin(e),-np.cos(a)*np.cos(e)])
E3=lambda y,p,r: R.from_euler('YXZ',[y,p,r],degrees=True)
SEAT=R.from_quat([0,-6106,0,31412]); RL=.505-.006; ELR=(.2434,.269089); ELL=(.2402,.269089)
import os
HEAD=float(os.environ.get('HEAD','.27')); NEAR=float(os.environ.get('NEAR','.28')); RATE=float(os.environ.get('RATE','2'))
FREE=np.array([-.52,-.12,.16]); FREER=np.array([.52,-.12,.16]); SGN=-1; MID=dict(R=15,L=40) # ひねりの真ん中（親指が上を向く握り）
AIR_R=((-.04,-.42,-.52),(.12,-.42,.64)); AIR_L=((-.46,-.52,-.10),(.44,-.47,.62))
RLL=.507; OFF=np.zeros(3)   # 左手だけで持つ時の、左の肩から手首まで / 右腕の向きを刃からずらす量
RLR=.5124   # 当たる瞬間の、右の肩から手首まで。ひじの曲がり約3度(2026-12-28 ユーザー指示: 当たる瞬間、右腕のひじはまっすぐ)
STIFF=float(os.environ.get('STIFF','.0002'))
LOWAT={}; FLOOR=.12; HIGH=float(os.environ.get('HIGH','.42')); HARD=float(os.environ.get('HARD','.002')); LEAN=float(os.environ.get('LEAN','.12')); PINW=float(os.environ.get('PINW','.04')); CLEAR=float(os.environ.get('CLEAR','.02')); SOLID=os.environ.get('SOLID','1')=='1'
import json as _js
_sh=_js.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'shape.json')))   # 標準機と両手剣の、実際の形（shape.py が作る）
HULL=[(b,np.array(e)[:,:3],np.array(e)[:,3],np.array(c),r) for b,e,c,r in _sh['body']]; SWORD=np.array(_sh['sword'])-GR;_ax=SEAT.apply([0,0,1.]); _u=SEAT.apply([1.,0,0]); _v=SEAT.apply([0,1.,0]); SWORD=np.concatenate([SWORD]+[[_ax*t+_u*r*np.cos(q)+_v*r*np.sin(q) for q in np.arange(0,6.2,1.05)] for t,r in ((.50,.05),(.55,.05),(.60,.04))]); SWR=np.linalg.norm(SWORD,axis=1)
import numba as nb, scipy.sparse as sp
from scipy.sparse.linalg import spsolve
HB=sorted({h[0] for h in HULL}); H_b=np.array([HB.index(h[0]) for h in HULL]); H_s=np.r_[0,np.cumsum([len(h[1]) for h in HULL])]; H_n=np.concatenate([h[1] for h in HULL]); H_o=np.concatenate([h[2] for h in HULL]); H_c=np.array([h[3] for h in HULL]); H_r=np.array([h[4] for h in HULL])
@nb.njit(cache=True,fastmath=True)
def _touch(SW,G,Rm,M,t,skip,Hb,Hs,Hn,Ho,Hc,Hr,cl):
    out=[]; m=len(SW); X=np.empty((m,3))
    for i in range(len(G)):
        if skip[i]: continue
        for k in range(m):
            for a in range(3): X[k,a]=Rm[i,a,0]*SW[k,0]+Rm[i,a,1]*SW[k,1]+Rm[i,a,2]*SW[k,2]
        for h in range(len(Hb)):
            b=Hb[h]; best=-cl; bk=-1; bp=0; r=Hr[h]+cl; r2=r*r
            for k in range(m):
                x=X[k,0]+G[i,0]-t[i,b,0]; y=X[k,1]+G[i,1]-t[i,b,1]; z=X[k,2]+G[i,2]-t[i,b,2]
                u=x*M[i,b,0,0]+y*M[i,b,1,0]+z*M[i,b,2,0]; v=x*M[i,b,0,1]+y*M[i,b,1,1]+z*M[i,b,2,1]; w=x*M[i,b,0,2]+y*M[i,b,1,2]+z*M[i,b,2,2]
                if (u-Hc[h,0])**2+(v-Hc[h,1])**2+(w-Hc[h,2])**2>r2: continue
                d=1e9; q=0
                for f in range(Hs[h],Hs[h+1]):
                    e=-(Hn[f,0]*u+Hn[f,1]*v+Hn[f,2]*w+Ho[f])
                    if e<d:
                        d=e; q=f
                        if d<=best: break
                if d>best: best=d; bk=k; bp=q
            if bk>=0:
                n0=Hn[bp,0]; n1=Hn[bp,1]; n2=Hn[bp,2]
                out.append((float(i),best,M[i,b,0,0]*n0+M[i,b,0,1]*n1+M[i,b,0,2]*n2,M[i,b,1,0]*n0+M[i,b,1,1]*n1+M[i,b,1,2]*n2,M[i,b,2,0]*n0+M[i,b,2,1]*n1+M[i,b,2,2]*n2,X[bk,0],X[bk,1],X[bk,2],float(b)))
    return out
def legs(c,i,W,Pw,s):
    hip=Pw+W.apply(POS['Thigh_'+s]); a=Pw+c[s][i]; v=a-hip; D=np.linalg.norm(v); kn=np.array(POS['LowerLeg_'+s]); an=np.array(POS['Foot_'+s]); lo,hi=.06,2.35
    dd=min(D,.885); from math import cos,sin,sqrt
    for _ in range(24):
        m=(lo+hi)/2; cm,sm=cos(m),sin(m)
        if sqrt((kn[0]+an[0])**2+(kn[1]+cm*an[1]+sm*an[2])**2+(kn[2]-sm*an[1]+cm*an[2])**2)>dd: lo=m
        else: hi=m
    shin=R.from_euler('x',-lo); frm=kn+shin.apply(an); y=-unit(v); x=R.from_euler('y',np.radians(c['W'][i][0])*.5).apply([1,0,(.3 if s=='R' else -.3)]); x=unit(x-y*(x@y)); z=np.cross(x,y)
    fy=-unit(frm); px=np.array([1.,0,0]); fx=unit(px-fy*(px@fy)); Fm=np.c_[fx,fy,np.cross(fx,fy)]
    return hip,R.from_matrix(np.c_[x,y,z]@Fm.T),shin
LEVEL=float(os.environ.get('LEVEL','.75')); NECK=float(os.environ.get('NECK','100')); HTURN=float(os.environ.get('HTURN','108'))
def easepin(x,sg,pins=(),wd=2.):
    """時間方向にならす。pins のコマの値だけは保つ"""
    x=np.asarray(x,float); n=len(x)
    if n<12: return x
    m=min(n-1,int(4*sg)+2); pad=np.concatenate([2*x[:1]-x[m:0:-1],x,2*x[-1:]-x[-2:-m-2:-1]]); y=GF(pad,sg,axis=0,mode='nearest')[m:m+n]; f=np.arange(n)
    pins=[k for k in dict.fromkeys(list(pins)+[0,n-1]) if 0<=k<n]
    B=np.array([np.exp(-((f-k)/(sg*wd))**2) for k in pins]).T; w=np.linalg.solve(B[pins],(x-y)[pins]); return y+B@w
SHY,SHZ=30.,32.
def shoulder(u,k):
    """上腕の向き(胸から見た単位ベクトル)に、肩の部品がついて回る。前後と上下"""
    return R.from_euler('YXZ',[k*SHY*np.clip(-u[2],-1,1),0,k*SHZ*np.clip(u[1],-1,1)],degrees=True)
def heads(c):
    """頭の向き: 敵を見続け、体が傾いても水平近くを保つ。回る間は体に少しだけ先んじて回る"""
    n=len(c['C']); g=np.zeros(n); S=c['S'] if 'S' in c else np.zeros(n)
    for i in range(n):
        if 'S' in c: y=(-c['C'][i][0]-S[i]+180)%360-180; g[i]=np.sign(y)*min(abs(y),75,(180-abs(y))*.8)
        else: g[i]=np.clip((-c['C'][i][0]+180)%360-180,-HTURN,HTURN)
    pins=c.get('PINS',()); g=easepin(g,3.5 if 'S' in c else 2.,pins); o=[]
    for i in range(n):
        C=R.from_euler('YXZ',c['C'][i],degrees=True); hq=R.from_euler('YXZ',[g[i]*.9,np.clip(-c['C'][i][1]*.75-6,-20,34),-c['C'][i][2]*.5],degrees=True)
        L=lambda f: C.inv()*R.from_euler('YXZ',[c['C'][i][0]+g[i]*.9*f,-6,0],degrees=True); a=lambda q:np.degrees(np.linalg.norm(q.as_rotvec())); lv=L(1.)
        if a(lv)>NECK:
            lo,hi=0.,1.
            for _ in range(14):
                m=(lo+hi)/2
                if a(L(m))>NECK: hi=m
                else: lo=m
            lv=L(lo)
        o.append((hq*R.from_rotvec((hq.inv()*lv).as_rotvec()*LEVEL)).as_rotvec())
    return easepin(np.array(o),2.,pins)
def headrot(c,i):
    if 'HD' not in c or len(c['HD'])!=len(c['C']): c['HD']=heads(c)
    return R.from_rotvec(c['HD'][i]*.5)
# 1つの鍵: コマ, 腰(向き,前傾,傾き), 腰の移動(上,前後), 胸(向き,前傾,傾き), 握り(胸から見た), 刃先(方位,仰角), 足(左,右)
def K(t,W,w,C,g,d,feet): return dict(t=t,W=W,w=w,C=C,g=g,d=d,L=feet[0],R=feet[1])
LAG0=dict(W=-2.,w=-1.,C=-1.,g=0.,L=2.,R=3.); LAG=dict(LAG0)
SMO=float(os.environ.get('SMO','1.4')); SMB=float(os.environ.get('SMB','1.7')); SMD=float(os.environ.get('SMD','1.2')); HITS=[]
def channel(keys,name,f,lag):
    t=np.array([k['t'] for k in keys],float); s=t+lag; s[0]=t[0]; s[-1]=t[-1]
    for i in range(1,len(s)): s[i]=max(s[i],s[i-1]+.8)
    y=PC(s,np.array([k[name] for k in keys],float))(np.clip(f,s[0],s[-1])); return easepin(y,SMB,HITS) if len(f)>12 and np.allclose(np.diff(f),1) else y
import os
TWK=1.; RATE=.55
HOLDPHI=None; RETPHI=None; LEFTP=None   # LEFTP=(左手だけで持つ重み, 左手の握りの向き, 左手の間隔): 左手だけで持つ間は、左手首が楽な向きに刃を決める
LPOM=0.; FOREL=None   # FOREL: 前の計算で分かった左の前腕の向き
POMR=None   # 右手だけで持つ重み(コマごと): 柄の端が右の前腕に重ならない向きに刃を決める
PHIFIX=[]   # PHIFIX=[(始め,終わり,コマ,刃の向き)]: その間は、指定したコマの刃の向きを軌道に沿って運ぶだけにする
LOCK=None   # [(始め,終わり),..]: 左手の中で柄を回さない区間
def build(keys,n,edge0=None,edge1=None,cuts=(),fore=None,tail=None):
    """n+1 コマ。cuts=[(始め,終わり)] は刃を進む向きへ向ける区間"""
    f=np.arange(n+1.); c={k:channel(keys,k,f,LAG[k]) for k in LAG}
    # 腰→腹→胸の順に回す: stage=(次へつなぐコマ, 腰の先行, 腹の先行)。つなぎ目では0に戻す
    sg=keys[0].get('stage'); half=lambda W,C:(lambda a,b:(a*R.from_rotvec((a.inv()*b).as_rotvec()*.5)).as_matrix())(R.from_euler('YXZ',W,degrees=True),R.from_euler('YXZ',C,degrees=True))
    if sg:
        e,aw,ab=sg[:3]; q=lambda x:(lambda u:u*u*(3-2*u))(np.clip(x,0,1)); win=q(f/6)*q((e-f)/10); win=win*(1-q((f-sg[3]+5)/5)*q((sg[4]+4-f)/5)) if len(sg)>3 else win; W0=channel(keys,'W',f+ab*win,LAG['W']); C0=channel(keys,'C',f+ab*win,LAG['C']); c['T']=half(W0,C0); c['W']=channel(keys,'W',f+aw*win,LAG['W'])
    else: c['T']=half(c['W'],c['C'])
    c['w']=np.c_[np.zeros(n+1),c['w']]
    D=[V(*k['d']) for k in keys]; T=[k['t'] for k in keys]; seg=[np.arccos(np.clip(a@b,-1,1)) for a,b in zip(D,D[1:])]
    S=np.r_[0,np.cumsum(seg)]; s=PC(T,S)(np.clip(f,T[0],T[-1])); d=[]
    for x in s:
        i=min(max(np.searchsorted(S,x,side='right')-1,0),len(seg)-1); 
        while i<len(seg)-1 and seg[i]<1e-6: i+=1
        u=0 if seg[i]<1e-6 else np.clip((x-S[i])/seg[i],0,1)
        d.append(D[i] if seg[i]<1e-6 else (np.sin((1-u)*seg[i])*D[i]+np.sin(u*seg[i])*D[i+1])/np.sin(seg[i]))
    d=np.array(d); sm=easepin(d,SMD,[k for k in HITS if k<=n]); d=sm/np.linalg.norm(sm,axis=1)[:,None]
    # 刃の回り: 刃先に沿って平行移動した枠から見た角度 phi
    ref=np.zeros((n+1,3)); e=np.array([0,1.,0])-d[0]*d[0][1]
    if edge0 is not None: e=edge0-d[0]*(edge0@d[0])
    ref[0]=e/np.linalg.norm(e)
    for i in range(1,n+1):
        ax=np.cross(d[i-1],d[i]); m=np.linalg.norm(ax); r=ref[i-1] if m<1e-9 else R.from_rotvec(ax/m*np.arcsin(min(1,m))).apply(ref[i-1])
        r=r-d[i]*(r@d[i]); ref[i]=r/np.linalg.norm(r)
    v=np.gradient(d,axis=0); step=np.r_[0,np.linalg.norm(np.diff(d,axis=0),axis=1)]
    ang=lambda i,x: np.arctan2(np.cross(ref[i],x)@d[i],ref[i]@x)
    phi=np.full(n+1,np.nan); 
    if edge0 is not None: phi[0]=0.
    for a,b in cuts:
        for i in range(a,b+1): phi[i]=ang(i,v[i])
        q=np.unwrap(phi[a:b+1]); phi[a:b+1]=GF(q,1.2,mode='nearest')
    for a_,b_,k_,e_ in PHIFIX:
        if b_<=n: phi[a_:b_+1]=ang(k_,e_)
    if HOLDPHI is not None and HOLDPHI[1]<=n: phi[HOLDPHI[0]:HOLDPHI[1]+1]=phi[HOLDPHI[0]]   # 振り抜き: 刃の面を軌道に沿って運ぶだけにして、剣を軸のまわりに回さない
    if RETPHI is not None and RETPHI[1]<=n:   # 構えへの戻り: 終わりの刃の面から構えの面まで、近い方へ少しずつだけ変える
        a_,b_,x_=RETPHI; u=np.arange(b_-a_+1)/(b_-a_); q=(ang(b_,x_)-phi[a_]+np.pi)%(2*np.pi)-np.pi; phi[a_:b_+1]=phi[a_]+q*u*u*(3-2*u)
    if edge1 is not None: phi[n]=ang(n,edge1)
    if tail is not None: phi[tail[1]]=phi[tail[0]]+np.radians(tail[2]) if np.ndim(tail[2])==0 else ang(tail[1],tail[2])
    if edge0 is None: phi[0]=0. if len(cuts)==0 else phi[0]
    side=np.cross(d,ref); Cq=R.from_euler('YXZ',c['C'],degrees=True); h=Cq.apply(c['g'])-Cq.apply(np.tile([.40,.06,.02],(n+1,1))); h/=np.linalg.norm(h,axis=1)[:,None]
    if fore is not None: h=fore[0]
    M_=72; an=np.arange(M_)*2*np.pi/M_-np.pi; cs,sn=np.cos(np.radians(22)),np.sin(np.radians(22))
    ed=ref[:,None]*np.cos(an)[None,:,None]+side[:,None]*np.sin(an)[None,:,None]; hx=ed*cs+(-d[:,None])*sn*SGN
    wa=np.degrees(np.arccos(np.clip((hx*h[:,None]).sum(-1),-1,1))); pen=(np.maximum(0,wa-62)/22.)**2
    # 前腕に対する手のひねり。真ん中から離れるほど嫌う
    for i in range(n+1):
        p=natural(Cq[i],h[i],1); y=np.cross(p,h[i]); y/=np.linalg.norm(y)
        if fore is not None: y=fore[1][i]
        z=np.cross(h[i],y)
        hy=np.cross(-d[i],ed[i]); hz=-d[i]*cs+ed[i]*sn       # 手の Y と Z
        tr=hx[i]@h[i]+hy@y+hz@z; tw=np.degrees(2*np.arctan2(hy@z-hz@y,1+tr)); tw=(tw-MID['R']+180)%360-180
        pen[i]+=TWK*(np.maximum(0,np.abs(tw)-75)/22)**2
    if POMR is not None and len(POMR)==n+1 and POMR.max()>0:
        q0=SEAT.inv().apply(GR); by=np.cross(-d[:,None],ed); wr=-(ed*q0[0]+by*q0[1]-d[:,None]*q0[2]); best=np.full(pen.shape,9.)
        for u in np.linspace(.04,.24,6):
            for s_ in np.linspace(.12,.50,9): best=np.minimum(best,np.linalg.norm(wr-h[:,None]*u+d[:,None]*s_,axis=2))
        pen=pen+4*POMR[:,None]*(np.maximum(0,.125-best)/.02)**2
    if LEFTP is not None and len(LEFTP[0])==n+1:
        lw,la,lg=LEFTP; sL=np.array(POS['Shoulder_L']); hl=Cq.apply(c['g'])-d*(np.asarray(lg)[:,None])-Cq.apply(np.tile(sL,(n+1,1))); hl/=np.linalg.norm(hl,axis=1)[:,None]
        if FOREL is not None and len(FOREL)==n+1: hl=FOREL
        by=np.cross(-d[:,None],ed); xl=-(ed*np.cos(la)[:,None,None]+by*np.sin(la)[:,None,None])*cs+d[:,None]*sn; wl_=np.degrees(np.arccos(np.clip((xl*hl[:,None]).sum(-1),-1,1))); pl=(np.maximum(0,wl_-40)/18.)**2
        if LPOM:   # 左手だけで持つ間も、柄の端が左の前腕に重ならない向きにする
            q1=SEAT.apply(GL); ca,sa=np.cos(la)[:,None,None],np.sin(la)[:,None,None]; hxx,hyy=ed*ca+by*sa,-ed*sa+by*ca; wl0=-d[:,None]*(np.asarray(lg)[:,None,None])-(hxx*q1[0]+hyy*q1[1]-d[:,None]*q1[2]); bs=np.full(pen.shape,9.)
            for u in np.linspace(.04,.24,6):
                for s_ in np.linspace(.12,.50,9): bs=np.minimum(bs,np.linalg.norm(wl0-hl[:,None]*u+d[:,None]*s_,axis=2))
            pl=pl+LPOM*(np.maximum(0,.125-bs)/.02)**2
        pen=pen*(1-lw)[:,None]+pl*lw[:,None]
    for i in np.where(~np.isnan(phi))[0]:
        q=np.abs((an-phi[i]+np.pi)%(2*np.pi)-np.pi); pen[i]=np.where(q<=q.min()+1e-9,0,1e6)
    dl=(an[:,None]-an[None]+np.pi)%(2*np.pi)-np.pi; acc=pen[0].copy(); back=[]
    for i in range(1,n+1):
        z=acc[:,None]+(dl/(np.radians(1.3)+RATE*step[i]))**2*.6; j=z.argmin(0); back.append(j); acc=z[j,np.arange(M_)]+pen[i]
    p=[acc.argmin()]
    for q in back[::-1]: p.append(q[p[-1]])
    path=np.unwrap(an[np.array(p[::-1])]); fixed=~np.isnan(phi); base=path.copy(); base[fixed]=path[fixed]+((phi[fixed]-path[fixed]+np.pi)%(2*np.pi)-np.pi)
    sm2=GF(base,2.2,mode='nearest'); w=GF(fixed.astype(float),1.2); w[fixed]=1; phi=base*w+sm2*(1-w)
    p2=GF(phi,.7,mode='nearest'); p2[0]=phi[0]; p2[-1]=phi[-1]; phi=p2
    edge=ref*np.cos(phi)[:,None]+np.cross(d,ref)*np.sin(phi)[:,None]
    c['d']=d; c['e']=edge; c['phi']=phi; c['step']=step; return c
def unit(x): return x/np.linalg.norm(x,axis=-1,keepdims=True)
def arm(sh,hd,l1,l2,sw,down):
    v=hd-sh; D=np.linalg.norm(v); u=v/D; D=min(D,l1+l2-1e-4); a=(l1*l1-l2*l2+D*D)/(2*D); h=np.sqrt(max(l1*l1-a*a,0))
    n=down-u*(down@u); n/=np.linalg.norm(n); m=np.cross(u,n)
    return sh+u*a+(np.outer(np.cos(sw),n)+np.outer(np.sin(sw),m))*h
def natural(Cc,u,k):
    # 腕の向きごとの、ひじの自然な向き。前なら下、上なら前、下なら後ろ（胸から見て。少し外へ開く）
    uc=Cc.inv().apply(u); a=np.array([0,0,-1.]); ax=np.cross(a,uc); m=np.linalg.norm(ax); p=np.array([k*.45,-1,0.])
    if m>1e-6: p=R.from_rotvec(ax/m*np.arctan2(m,a@uc)).apply(p)
    return Cc.apply(p)
def q0az(B,Q):
    e=(B.inv()*Q*SEAT.inv()).as_matrix(); return np.arctan2(e[1,0],e[0,0])
def solve(c,line=None,PIN=(),light=False):
    n=len(c['W']); out=np.zeros((n,96),'<i2'); info=[]
    Wq=E3(*c['W'].T) if False else R.from_euler('YXZ',c['W'],degrees=True); Cq=R.from_euler('YXZ',c['C'],degrees=True)
    OFFV=np.repeat(OFF[None],n,0)   # 右腕の向きを刃からずらす量。c['OFA']=(刃の面の中の向き, 度) なら、刃に付けて全部のコマで同じだけずらす
    if 'OFA' in c: a_,b_=[np.broadcast_to(x_,(n,))[:,None] for x_ in np.radians(np.asarray(c['OFA'],float))]; OFFV=(c['e']*np.cos(a_)+np.cross(-c['d'],c['e'])*np.sin(a_))*1.88*np.tan(b_)
    sw=np.radians(np.arange(-75,76,7.5)); line=np.zeros(n) if line is None else line; SL=np.asarray(c.get('SL',np.zeros(n)),float); LG=np.asarray(c['LG'],float) if 'LG' in c else .25-.07*SL/.20; down0=np.array([0,-1.,0]); st=[]
    for i in range(n):
        rel=Wq[i].inv()*Cq[i]; half=R.from_rotvec(rel.as_rotvec()*.5); P={}; Q={}
        P['Waist']=np.array(POS['Waist'])+c['w'][i]; Q['Waist']=Wq[i]
        Tq=R.from_matrix(c['T'][i]); Q['Torso']=Tq; P['Torso']=P['Waist']+Wq[i].apply(POS['Torso']); P['Chest']=P['Torso']+Q['Torso'].apply(POS['Chest']); Q['Chest']=Cq[i]
        d,e=c['d'][i],c['e'][i]; B=R.from_matrix(np.c_[e,np.cross(-d,e),-d]); QR=B*SEAT.inv()
        g=P['Chest']+Cq[i].apply(c['g'][i]); sR=P['Chest']+Cq[i].apply(POS['Shoulder_R']); sL=P['Chest']+Cq[i].apply(POS['Shoulder_L']); g0=g
        def left(g,elb):
            s=g-d*LG[i]; x=s-elb; x=unit(x-d*(x@d)); # 手の甲の向き: 前腕を柄に直角な面へ写す
            # hand -X axis azimuth = x  → B*Rz(a) の -X が x
            a=np.arctan2(-(x@B.apply([0,1,0])),-(x@B.apply([1,0,0]))); QL=B*R.from_euler('z',a)*SEAT; return QL,s-QL.apply(GL)
        elb=sL+np.array([0,-.05,0])
        if line[i]>0:   # 当たる時は、肩・手首・剣先を1本の線にする
            o=QR.apply(GR); g=g*(1-line[i])+(sR+RLR*unit(o+(1.88+SL[i])*d+OFFV[i])+o)*line[i]
        QL0,_=left(g0,elb); a0=q0az(B,QL0); gl=(sR+RLR*unit(QR.apply(GR)+(1.88+SL[i])*d+OFFV[i])+QR.apply(GR)); g=g0
        st.append(dict(P=P,Q=Q,half=half,rel=rel,B=B,g=g,QR=QR,sR=sR,sL=sL,left=left,az0=a0,gl=gl,d=d))
    # 握りの位置を、動き全体で決める: 両腕の曲げ伸ばしが行き来しないように
    CI=[q['Q']['Chest'].inv() for q in st]; G0=np.array([CI[i].apply(q['g']-q['P']['Chest']) for i,q in enumerate(st)])
    aR=np.array([CI[i].apply(-q['QR'].apply(GR)) for i,q in enumerate(st)])-POS['Shoulder_R']; az=np.array([q['az0'] for q in st])
    def offL(az): return np.array([CI[i].apply(-q['d']*LG[i]-(q['B']*R.from_euler('z',az[i])*SEAT).apply(GL)) for i,q in enumerate(st)])-POS['Shoulder_L']
    GLn=np.array([CI[i].apply(q['gl']-q['P']['Chest']) for i,q in enumerate(st)])
    limR=RL+(RLR-RL+2e-4)*line
    D2=np.zeros((n-2,n)); D1=np.zeros((n-1,n))
    for i in range(n-2): D2[i,i:i+3]=[1,-2,1]
    for i in range(n-1): D1[i,i:i+2]=[-1,1]
    pinw=np.ones(n)/PINW*np.asarray(c.get('PWM',np.ones(n)),float)   # PWM: 決めた握りの位置を守る強さ(コマごと)
    HC=np.array(POS['Neck'])+np.array(POS['Head'])+[0,.13,0]; dC=np.array([CI[i].apply(q['d']) for i,q in enumerate(st)]) # 頭の真ん中と、胸から見た刃先の向き
    def headgap(G):
        t=np.clip(((HC-G)*dC).sum(1),-.38,.45); v=G+dC*t[:,None]-HC; D=np.linalg.norm(v,axis=1); return D,v/np.maximum(D,1e-6)[:,None]
    for k in PIN: 
        if 0<=k<n: pinw[k]=1/.004
    # 体の各部品の、胸から見た置き場所
    SD=dict(R=G0+aR,L=G0+offL(az)); BP=[]; quick=light and n<=4
    for i,q in enumerate(st if not quick else []):
        P,Q=q['P'],q['Q']; Ci=CI[i]; o={'Chest':(np.eye(3),np.zeros(3))}; hh=headrot(c,i); pn=np.array(POS['Neck']); o['Neck']=(hh.as_matrix(),pn); o['Head']=((hh*hh).as_matrix(),pn+hh.apply(POS['Head']))
        for s_,k_ in (('R',1),('L',-1)):
            o['Shoulder_'+s_]=(shoulder(unit(SD[s_][i]),k_).as_matrix(),np.array(POS['Shoulder_'+s_])); hip,qt,sh=legs(c,i,Q['Waist'],P['Waist'],s_); o['Thigh_'+s_]=((Ci*qt).as_matrix(),Ci.apply(hip-P['Chest'])); o['LowerLeg_'+s_]=((Ci*qt*sh).as_matrix(),Ci.apply(hip+qt.apply(POS['LowerLeg_'+s_])-P['Chest']))
        for b in ('Torso','Waist'): o[b]=((Ci*Q[b]).as_matrix(),Ci.apply(P[b]-P['Chest']))
        BP.append(o)
    B0=R.concatenate([CI[i]*q['B'] for i,q in enumerate(st)])
    if not quick: BM=np.array([[o[b][0] for b in HB] for o in BP]); BT=np.array([[o[b][1] for b in HB] for o in BP]); skip=line>.97
    CM=np.array([q['Q']['Chest'].as_matrix() for q in st]); CY=np.array([q['P']['Chest'][1] for q in st])
    # 攻撃中はゲーム側で体が沈むので、つなぎ目から離れたコマほど剣先の下限を上げる
    LOW=np.full(n,FLOOR) if n<=8 else np.maximum(FLOOR,np.minimum.reduce([np.full(n,HIGH)]+[FLOOR+(HIGH-FLOOR)*np.clip(np.abs(np.arange(n)-k)/14.,0,1) for k in PIN if 0<=k<n]))
    for k,v in LOWAT.items():
        if k<n: LOW[k]=max(LOW[k],v)   # 低い相手へ体を下げた後の戻り途中は、床から離しておく
    def touch(G,Rm):
        DS=np.einsum('nij,j->ni',Rm,_ax)*-SL[:,None]
        o=[(int(q[0]),q[1]+CLEAR,np.array(q[2:5]),np.array(q[5:8])+DS[int(q[0])]) for q in _touch(SWORD,G+DS,Rm,BM,BT,skip,H_b,H_s,H_n,H_o,H_c,H_r,CLEAR)]
        up=CM[:,1]; ph=np.einsum('ni,nij->nj',up,Rm)@SWORD.T; k=ph.argmin(1); y=ph[np.arange(n),k]+CY+(up*(G+DS)).sum(1)   # 床
        return o+[(i,LOW[i]-y[i],up[i],Rm[i]@SWORD[k[i]]+DS[i]) for i in np.where(y<LOW)[0]]
    def grip(az,G):
        """握りの位置(3)と剣の傾き(3)を全部のコマまとめて決める。腕の届く長さ・ひじの開き・体に刺さらない事を守り、なめらかに動かす"""
        om=OM[0]; N6=6*n; SI=SEAT.inv(); pw0,hw0=pinw,np.where(pinw>50,1/.002,0)+line*200+1/LEAN; KP=np.asarray(c['KEEP'],float)/.05 if 'KEEP' in c else np.zeros(n); ease=np.ones(n)   # ease: 刺さる所の前後だけ、元の姿勢への縛りを緩める
        S2=D2/float(os.environ.get('SG','.006'))/np.asarray(c.get('SGM',np.ones(n)),float)[1:-1,None]; O2=D2/float(os.environ.get('SO','.014')); sD2,sD1=sp.csr_matrix(D2),sp.csr_matrix(D1); fr=np.repeat(np.arange(n),6); co=np.arange(N6)
        b3=np.diag([1.,1,1,0,0,0]); o3=np.diag([0,0,0,1.,1,1]); wl=line*300
        def base():
            pw=np.where(pw0>50,pw0,pw0*ease); hardw=np.where(pw0>50,hw0,line*200+ease/LEAN+KP)
            H0=(sp.kron(S2.T@S2+np.diag(pw**2+wl**2),b3)+sp.kron(O2.T@O2+np.diag(hardw**2),o3)+sp.identity(N6)).tocsr(); return pw,hardw,H0
        pw,hardw,H0=base(); bad=np.zeros(n)
        RZ=R.from_rotvec(np.c_[np.zeros((n,2)),az])
        for it in range(40):
            Rq=R.from_rotvec(om)*B0; Rm=Rq.as_matrix(); QRm=(Rq*SI).as_matrix(); dC=-Rm[:,:,2]
            oR=-np.einsum('nij,j->ni',QRm,GR); oL=-dC*LG[:,None]-(Rq*RZ*SEAT).apply(GL)
            JJ=H0.copy(); rr=np.zeros(N6); gx=(S2.T@(S2@G))+pw[:,None]**2*(G-G0)+wl[:,None]**2*(G-GLn); ox=(O2.T@(O2@om))+hardw[:,None]**2*om
            for q_ in range(3): rr[q_::6]=gx[:,q_]; rr[3+q_::6]=ox[:,q_]
            for o_,sh_,lim,hw in ((oR,POS['Shoulder_R'],limR,HRg),(oL,POS['Shoulder_L'],np.full(n,RL),HOg)):
                v=G+o_-np.array(sh_); D=np.linalg.norm(v,axis=1); u=v/D[:,None]; j6=np.c_[u,np.cross(o_,u)]
                hi=np.maximum(0,D-lim+.0004); lo=np.minimum(0,D-NEAR); m1=(hi>0)*hw/.0012; m2=(lo<0)*hw/.02; st_=line/STIFF if lim is limR else np.asarray(c.get('LL',np.zeros(n)),float)/STIFF; tgt=RLR if lim is limR else RLL; h2_=np.minimum(np.minimum(hw[:-2],hw[1:-1]),hw[2:]); h1_=np.minimum(hw[:-1],hw[1:])
                A=sp.vstack([sp.diags(h2_)@sD2/.007,sp.diags(h1_)@sD1/.05,sp.diags(m1),sp.diags(m2),sp.diags(st_)]).tocsr(); r_=np.concatenate([h2_*(D2@D)/.007,h1_*(D1@D)/.05,m1*hi,m2*lo,st_*(D-tgt)]);   # 当たる瞬間は、右腕を伸ばし切る
                J_=A@sp.csr_matrix((j6.ravel(),(fr,co)),shape=(n,N6)); JJ=JJ+J_.T@J_; rr+=J_.T@r_
            if SOLID and it in (5,9,13,17,21,25) and bad.any():
                ease=np.maximum(.25,ease*(1-.45*np.clip(MF(bad,13,mode='nearest'),0,1))); ease=GF(ease,2.,mode='nearest'); pw,hardw,H0=base()
                JJ=JJ*0+H0; continue
            if SOLID:
                bad=np.zeros(n)
                rw,cl_,vl,dv=[],[],[],[]
                TT=touch(G,QRm)
                if os.environ.get('TRACE') and n>12 and it in (0,1,2,8,39): print('it',it,[(i,round(dp*100),nr.round(1).tolist()) for i,dp,nr,p in TT if 42<=i<=50],flush=True)
                for q_,(i,dp,nr,p) in enumerate(TT): rw+=[q_]*6; cl_+=range(6*i,6*i+6); vl+=list(-np.r_[nr,np.cross(p,nr)]/HARD); dv.append(dp/HARD); bad[i]=max(bad[i],float(dp>CLEAR*.6))
                if dv: J_=sp.csr_matrix((vl,(rw,cl_)),shape=(len(dv),N6)); JJ=JJ+J_.T@J_; rr+=J_.T@np.array(dv)
            dx=spsolve(JJ.tocsc(),-rr).reshape(n,6); k=min(1,.10/max(np.abs(dx[:,:3]).max(),1e-9),.35/max(np.abs(dx[:,3:]).max(),1e-9)); G=G+dx[:,:3]*k; om=om+dx[:,3:]*k
            if np.abs(dx).max()<6e-4: break
        smo=float(c.get('SMOV',SMO)); OM[0]=easepin(om,smo,PINA); G=easepin(G,smo,PINA)
        return G
    PINA=sorted({k for k in list(PIN)+list(np.where(line>.98)[0]) if 0<=k<n}); OM=[np.zeros((n,3))]; one=np.ones(n); HO=np.asarray(c['H'],float) if 'H' in c else one; HRW=np.asarray(c['HR'],float) if 'HR' in c else one; HOg,HRg=[(lambda u:u*u*(3-2*u))(np.clip((np.asarray(c.get(k_,w),float)-.45)/.55,0,1)) for k_,w in (('HG',HO),('HRG',HRW))]   # 左手・右手の握り具合(1=握る 0=離す)。離れ始めた手は、剣の動きを引き止めない
    def QR_SW(Rq): return np.array([(q*SEAT.inv()).as_matrix() for q in Rq])
    def put(G):
        for i,q in enumerate(st):
            if 'B0' not in q: q['B0']=q['B']
            Cq_=q['Q']['Chest']; q['B']=Cq_*R.from_rotvec(OM[0][i])*Cq_.inv()*q['B0']; q['QR']=q['B']*SEAT.inv(); q['d']=-q['B'].as_matrix()[:,2]
            q['g']=q['P']['Chest']+q['Q']['Chest'].apply(G[i]); q['hR']=q['g']-q['QR'].apply(GR); q['shift']=np.linalg.norm(G[i]-G0[i])
    AZ=np.arange(48)*2*np.pi/48-np.pi; SW=np.radians(np.arange(-60,61,10))
    def cost(q,s,k,l1,l2,Qh,h,sws):
        """ひじの候補ごとの悪さ: 手首の曲げ、ひねり、自然な向きからのずれ"""
        sh=q['s'+s]; Cc=q['Q']['Chest']; dn=natural(Cc,h-sh,k); E=arm(sh,h,l1,l2,sws,dn); u=E-sh; u/=np.linalg.norm(u,axis=1)[:,None]; f=h-E; f/=np.linalg.norm(f,axis=1)[:,None]
        M=Qh.as_matrix(); wa=np.degrees(np.arccos(np.clip(f@(M[:,0]*k),-1,1))); hg=np.cross(u,f)*k; m=np.linalg.norm(hg,axis=1); hg/=np.maximum(m,1e-6)[:,None]; X=f*k; Z=np.cross(X,hg)
        # 前腕の枠から見た手
        r00=X@M[:,0]; r11=hg@M[:,1]; r22=Z@M[:,2]; r21=Z@M[:,1]; r12=hg@M[:,2]; tw=np.degrees(2*np.arctan2(r21-r12,1+r00+r11+r22)); tw=(tw-MID[s]+180)%360-180
        return (np.maximum(0,wa-65)/16)**2+(sws/np.radians(40))**2+(np.maximum(0,np.abs(tw)-60)/18)**2*np.minimum(1,m/.15)
    def best(c_,tr,p0,p1):
        """滑らかさ込みで一番よい並び"""
        c_=c_.copy(); 
        acc=c_[0].copy(); back=[]
        for i in range(1,len(c_)):
            z=acc[:,None]+(tr(i) if callable(tr) else tr); j=z.argmin(0); back.append(j); acc=z[j,np.arange(len(acc))]+c_[i]
        p=[acc.argmin()]
        for b_ in back[::-1]: p.append(b_[p[-1]])
        return np.array(p[::-1])
    dS=np.abs(SW[:,None]-SW[None]); trS=(dS/np.radians(3.5))**2*.5; trR=trS*2.5
    dA=np.abs((AZ[:,None]-AZ[None]+np.pi)%(2*np.pi)-np.pi); trA=(dA/np.radians(7))**2*.4
    dph=np.r_[0,np.diff(c['phi'])] if 'phi' in c else np.zeros(n); SA=(AZ[None]-AZ[:,None]+np.pi)%(2*np.pi)-np.pi; W4=np.repeat(np.repeat(trS[None],1,0),1,0)
    def trL(i):   # 柄の上の回り込みと、手そのものの向きの、両方をなめらかに
        w=(SA+dph[i]+np.pi)%(2*np.pi)-np.pi; t=trA*.8+(w/np.radians(9))**2*.7
        if LOCK is not None and n>12 and any(a_<i<=b_ for a_,b_ in LOCK): t=np.where(np.eye(len(AZ))>0,0.,1e6)
        return (t[:,None,:,None]+trS[None,:,None,:]).reshape(len(AZ)*len(SW),-1)
    pinS={}
    def pin(c_): 
        for k in PIN:
            if 0<=k<n: c_[k]*=60   # つなぎ目は、その姿勢だけで一番よい形に決める
        return c_
    def smooth(x,sg,wd=None):   # つなぎ目の値を保ってならす
        y=GF(x,sg,mode='nearest'); f=np.arange(n)
        for k in PIN:
            if 0<=k<n: y=y+(x[k]-y[k])*np.exp(-((f-k)/(wd or sg*1.6))**2)
        return y
    def lock(x,sg,wd):
        if LOCK is None or n<=12: return smooth(x,sg,wd)
        y=smooth(x,sg,wd); f=np.arange(n); ed=[(k,x[k]-y[k]) for a,b in LOCK for k in (a,min(b,n-1))]; w=np.stack([np.exp(-((f-k)/wd)**2) for k,_ in ed]); y=y+(w*np.array([v for _,v in ed])[:,None]).sum(0)/np.maximum(1,w.sum(0))
        for a,b in LOCK: y[a:min(b,n-1)+1]=x[a]
        return y
    def unroll():
        """振り抜き: 出来上がった剣の道に沿って刃の面を運び、握りの傾きで入った軸まわりの回りを打ち消す"""
        if HOLDPHI is None or n<=12: return
        a,b=HOLDPHI; b=min(b,n-1); d=np.array([q['d'] for q in st]); ref=st[a]['B'].as_matrix()[:,0]; dl=np.zeros(n)
        for i in range(a+1,b+1):
            ax=np.cross(d[i-1],d[i]); m=np.linalg.norm(ax); ref=ref if m<1e-9 else R.from_rotvec(ax/m*np.arcsin(min(1,m))).apply(ref); ref=unit(ref-d[i]*(ref@d[i])); x=st[i]['B'].as_matrix()[:,0]; dl[i]=np.arctan2(np.cross(ref,x)@d[i],ref@x)
        dl[a:b+1]=np.unwrap(dl[a:b+1]); u=np.clip((np.arange(n)-b)/36.,0,1); dl=np.where(np.arange(n)>b,dl[b]*(1-u*u*(3-2*u)),dl); z=R.from_euler('z',dl[:,None])
        for i,q in enumerate(st): q['B0']=q['B0']*z[i]
        return R.concatenate([CI[i]*q['B0'] for i,q in enumerate(st)])
    AZV=np.asarray(c['AZV'],float) if 'AZV' in c else None; LLN=np.asarray(c.get('LL',np.zeros(n)),float)
    G=G0.copy(); pick={}
    for rnd in range(0 if light else 2):
        G=grip(az,G); put(G); B1=unroll(); B0=B0 if B1 is None else B1
        if B1 is not None: put(G)
        cL=np.array([[cost(q,'L',-1,*ELL,q['B']*R.from_euler('z',a_)*SEAT,q['g']-q['d']*LG[i]-(q['B']*R.from_euler('z',a_)*SEAT).apply(GL),SW) for a_ in AZ] for q in st]).reshape(n,-1)
        if AZV is not None:
            cc=cL.reshape(n,len(AZ),len(SW)); far=np.abs((AZ[None]-np.nan_to_num(AZV)[:,None]+np.pi)%(2*np.pi)-np.pi)>np.radians(3.8); cc[~np.isnan(AZV)[:,None]&far]+=1e7; cL=cc.reshape(n,-1)
        p=best(pin(cL*np.maximum(HO,.02)[:,None]*np.asarray(c.get('WL',np.ones(n)))[:,None]),trL,None,None); az=lock(np.unwrap(AZ[p//len(SW)]),3.6,11.); az=az if AZV is None else np.where(np.isnan(AZV),az,az+(AZV-az+np.pi)%(2*np.pi)-np.pi); pick['L']=smooth(SW[p%len(SW)],3.,9.)
    if not (light and n<=4): G=grip(az,G)
    put(G)
    if line.max()>0 and n>12:   # ならした後で、当たる瞬間の右腕の長さを、もう一度ぴったり合わせる(剣の向きは変えない)
        for _ in range(3):
            for i,q in enumerate(st):
                if line[i]>.5: v=q['hR']-q['sR']; D=np.linalg.norm(v); G[i]=G[i]+CI[i].apply(v/D)*(RLR-D)*min(1,(line[i]-.5)*2.2)
            put(G)
    cR=np.array([cost(q,'R',1,*ELR,q['QR'],q['hR'],SW) for q in st]); pick['R']=smooth(SW[best(pin(cR*np.maximum(HRW,.02)[:,None]),trR,None,None)],3.)
    if light:
        F=[];Y=[]
        for i,q in enumerate(st):
            el=arm(q['sR'],q['hR'],*ELR,pick['R'][i:i+1],natural(q['Q']['Chest'],q['hR']-q['sR'],1))[0]; u_=unit(el-q['sR']); f_=unit(q['hR']-el); F.append(f_); Y.append(unit(np.cross(u_,f_)))
        global FL_OUT; FL_OUT=[]
        for i,q in enumerate(st):
            hL_=q['g']-q['d']*LG[i]-(q['B']*R.from_euler('z',az[i])*SEAT).apply(GL); el=arm(q['sL'],hL_,*ELL,np.zeros(1),natural(q['Q']['Chest'],hL_-q['sL'],-1))[0]; FL_OUT.append(unit(hL_-el))
        FL_OUT=np.array(FL_OUT); return np.array(F),np.array(Y),cR
    HH,EE={},{}
    FP=np.asarray(c.get('FP',np.zeros(n)),float)   # 離した手が、振りの勢いで伸びている具合
    # 手とひじの通り道を先に全部決める(胸から見た位置)。離した手と、ひじの張り出す向きは、時間方向にならす
    for s,(l1,l2),k,H_ in (("R",ELR,1,HRW),("L",ELL,-1,HO)):
        T_=np.zeros((n,3)); V_=np.zeros((n,3)); a0_=np.array(POS['Shoulder_'+s])
        for i,q in enumerate(st):
            Cc=q['Q']['Chest']
            if s=='L': h=q['g']-q['d']*LG[i]-(q['B']*R.from_euler('z',az[i])*SEAT).apply(GL)
            else: h=q['hR']
            w=H_[i]; h=Cc.inv().apply(h-q['P']['Chest'])*w+((FREE if s=='L' else FREER)*(1-FP[i])+np.array([.54*k,.08,-.10])*FP[i])*(1-w)+np.array([.24*k,-.16,-.16])*4*w*(1-w); T_[i]=h
        m_=np.clip((H_-.9)/.1,0,1)[:,None]; T_=T_*m_+easepin(T_,1.8,PIN)*(1-m_) if n>12 else T_
        v_=T_-a0_; D_=np.linalg.norm(v_,axis=1)[:,None]; T_=a0_+v_*np.minimum(1,RL/np.maximum(D_,1e-6))*(H_[:,None]<1)+v_*(H_[:,None]>=1); I_=R.identity()
        for i in range(n):
            v=T_[i]-a0_; E_=arm(a0_,T_[i],l1,l2,pick[s][i:i+1]*H_[i],natural(I_,v,k))[0]; u=unit(v); e=E_-a0_; V_[i]=e-u*(e@u)
        U_=unit(V_+1e-9); W_=np.linalg.norm(V_,axis=1)[:,None]+.02; U_=easepin(U_*W_,2.2,PIN) if n>12 else U_
        EE[s]=np.zeros((n,3)); HH[s]=T_
        for i in range(n):
            v=T_[i]-a0_; D=np.linalg.norm(v); u=v/D; D=min(D,l1+l2-1e-4); a=(l1*l1-l2*l2+D*D)/(2*D); x=U_[i]-u*(U_[i]@u); EE[s][i]=a0_+u*a+unit(x)*np.sqrt(max(l1*l1-a*a,0))
    prevh={}
    for i,q in enumerate(st):
        P,Q=q['P'],q['Q']; Cc=Q['Chest']; rot={'Waist':Q['Waist'],'Torso':Q['Waist'].inv()*Q['Torso'],'Chest':Q['Torso'].inv()*Cc}
        spin=c['S'][i] if 'S' in c else 0.
        hh=headrot(c,i); rot['Neck']=hh; rot['Head']=hh
        wr={}
        for s,(l1,l2),k in (("R",ELR,1),("L",ELL,-1)):
            sh=q['s'+s]
            if s=="L":
                Qh=q['B']*R.from_euler('z',az[i])*SEAT; h=q['g']-q['d']*LG[i]-Qh.apply(GL)
            else: Qh=q['QR']; h=q['hR']
            wh=HO[i] if s=='L' else HRW[i]; h=q['P']['Chest']+Cc.apply(HH[s][i]); el=q['P']['Chest']+Cc.apply(EE[s][i])
            So=None
            u=unit(el-sh); f=unit(h-el); So=shoulder(Cc.inv().apply(u),k); rot['Shoulder_'+s]=So; hinge=np.cross(u,f)*k; m=np.linalg.norm(hinge)
            if m<.03 and s in prevh: hinge=prevh[s]-u*(prevh[s]@u)
            hinge=unit(hinge); prevh[s]=hinge
            def frame(x,y): x=x*k; z=np.cross(x,y); return R.from_matrix(np.c_[x,y,z])
            # 上腕の付け根から先への小さなずれ(z)を打ち消す
            off=np.array(POS['Forearm_'+s]); tilt=np.arctan2(off[2],off[0]*k)*k
            QU=frame(u,hinge)*R.from_euler('y',tilt)  # +X(k) が骨の向き
            QU=frame(u,hinge)*R.from_euler('y',np.arctan2(off[2]*k,abs(off[0])))
            if wh<1: rl=(frame(f,hinge)*R.from_euler('x',np.radians(MID[s]))).inv()*Qh; Qh=frame(f,hinge)*R.from_euler('x',np.radians(MID[s]))*R.from_rotvec(rl.as_rotvec()*wh)
            QF0=frame(f,hinge); hl=QF0.inv()*Qh; x,y,z,w=hl.as_quat(); tw=(2*np.arctan2(x,w)+np.pi)%(2*np.pi)-np.pi
            tw=prevt(prevh,s,tw); t=np.radians(62)*np.sin(tw-np.radians(MID[s])); QF=QF0*R.from_euler('x',t)
            rot['UpperArm_'+s]=(Cc*So).inv()*QU; rot['Forearm_'+s]=QU.inv()*QF; rot['Hand_'+s]=QF.inv()*Qh; wr[s]=np.degrees(np.arccos(np.clip(f@Qh.apply([k,0,0]),-1,1))); wr['t'+s]=np.degrees(tw)
        sole=9
        for s in "LR":
            hip=P['Waist']+Q['Waist'].apply(POS['Thigh_'+s]); a=P['Waist']+c[s][i]; v=a-hip; D=np.linalg.norm(v); kn=np.array(POS['LowerLeg_'+s]); an=np.array(POS['Foot_'+s]); mx=.885
            lo,hi=.06,2.35
            for _ in range(24):
                m=(lo+hi)/2
                if np.linalg.norm(kn+R.from_euler('x',-m).apply(an))>min(D,mx): lo=m
                else: hi=m
            shin=R.from_euler('x',-lo); frm=kn+shin.apply(an); 
            y=-unit(v); x=R.from_euler('y',np.radians(c['W'][i][0])*.5).apply([1,0,(.3 if s=='R' else -.3)]); x=unit(x-y*(x@y)); z=np.cross(x,y); T=np.c_[x,y,z]
            fy=-unit(frm); px=np.array([1.,0,0]); fx=unit(px-fy*(px@fy)); fz=np.cross(fx,fy); Fm=np.c_[fx,fy,fz]
            QT=R.from_matrix(T@Fm.T); rot['Thigh_'+s]=Q['Waist'].inv()*QT; rot['LowerLeg_'+s]=shin
            ft=c.get('foot'); toe=R.from_quat([-.208,0,0,.978]); rot['Foot_'+s]=toe
        if 'S' in c: rot['Waist']=R.from_euler('y',spin,degrees=True)*rot['Waist']
        r=np.zeros(96)
        for j,b in enumerate(J):
            x=rot[b].as_quat(); 
            if i and (x@out[i-1][j*4:j*4+4])<0: x=-x
            r[j*4:j*4+4]=x*32767
        r[76:79]=c['w'][i]*32767
        PP,QQ=fk(rot,c['w'][i]); sole=min((PP["Foot_"+s]+QQ["Foot_"+s].apply(v))[1] for s in "LR" for v in [(0,-.08,.1),(0,-.08,-.18)])
        r[79]=max(0,sole-.10)*1000; r[80:]=[0,-250,0,1000,1000,0,0,0,0,0,0,32000,0,-6106,0,31412]
        r[86]=(1-HRW[i])*1000; r[87]=(az[i]-2*np.pi*np.round(az[0]/2/np.pi))*1000
        r[83]=HO[i]*1000; r[80]=-SL[i]*1000; r[81]=-(SL[i]+LG[i])*1000
        out[i]=np.clip(np.round(r),-32768,32767).astype('<i2')
        tip=q['g']+q['d']*(1.88+SL[i])
        if 'S' in c: wp=q['P']['Waist']; tip=wp+R.from_euler('y',spin,degrees=True).apply(tip-wp)
        info.append(dict(d=q['d'],e=q['B'].as_matrix()[:,0],om=np.degrees(np.linalg.norm(OM[0][i])),sw=(np.degrees(pick['R'][i]),np.degrees(pick['L'][i])),tip=tip,g=q['g'],shift=q['shift'],wR=wr['R'],wL=wr['L'],tR=wr['tR'],tL=wr['tL'],sole=sole,head=PP['Head'],chest=PP['Chest'],sR=q['sR']))
    return out,info
def prevt(store,s,tw):
    k='tw'+s
    if k in store:
        while tw-store[k]>np.pi: tw-=2*np.pi
        while tw-store[k]<-np.pi: tw+=2*np.pi
    store[k]=tw; return tw

def swordpose(row,P,Q):
    """1コマの、剣の向きと握りの点。左手だけで持つ間は左手から決める(ゲームの sera_arms.gd と同じ式)"""
    if row[86]>0: B=Q['Hand_L']*SEAT.inv()*R.from_euler('z',-row[87]/1000); g=P['Hand_L']+Q['Hand_L'].apply(GL)-B.apply([0,0,(row[80]-row[81])/1000])
    else: B=Q['Hand_R']*SEAT; g=P['Hand_R']+Q['Hand_R'].apply(GR)
    return B,g
def swordpts(row,P,Q): B,g=swordpose(row,P,Q); return (B*SEAT.inv()).apply(SWORD)+g+B.apply([0,0,row[80]/1000])

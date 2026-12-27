from rig import *
from scipy.interpolate import PchipInterpolator as PC
from scipy.ndimage import gaussian_filter1d as GF
import sys
def V(az,el): a,e=np.radians([az,el]); return np.array([np.sin(a)*np.cos(e),np.sin(e),-np.cos(a)*np.cos(e)])
E3=lambda y,p,r: R.from_euler('YXZ',[y,p,r],degrees=True)
SEAT=R.from_quat([0,-6106,0,31412]); RL=.505-.006; ELR=(.2434,.269089); ELL=(.2402,.269089)
import os
NEAR=float(os.environ.get('NEAR','.28')); RATE=float(os.environ.get('RATE','2'))
SGN=-1; MID=dict(R=15,L=40) # ひねりの真ん中（親指が上を向く握り）
AIR_R=((-.04,-.42,-.52),(.12,-.42,.64)); AIR_L=((-.46,-.52,-.10),(.44,-.47,.62))
RLR=.5108
# 1つの鍵: コマ, 腰(向き,前傾,傾き), 腰の移動(上,前後), 胸(向き,前傾,傾き), 握り(胸から見た), 刃先(方位,仰角), 足(左,右)
def K(t,W,w,C,g,d,feet): return dict(t=t,W=W,w=w,C=C,g=g,d=d,L=feet[0],R=feet[1])
LAG=dict(W=-2.,w=-1.,C=-1.,g=0.,L=2.,R=3.)
def channel(keys,name,f,lag):
    t=np.array([k['t'] for k in keys],float); s=t+lag; s[0]=t[0]; s[-1]=t[-1]
    for i in range(1,len(s)): s[i]=max(s[i],s[i-1]+.8)
    return PC(s,np.array([k[name] for k in keys],float))(np.clip(f,s[0],s[-1]))
import os
TWK=1.; RATE=.55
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
    d=np.array(d); sm=GF(d,1.1,axis=0,mode='nearest'); sm[0]=d[0]; sm[-1]=d[-1]; d=sm/np.linalg.norm(sm,axis=1)[:,None]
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
    if edge1 is not None: phi[n]=ang(n,edge1)
    if tail is not None: phi[tail[1]]=phi[tail[0]]+np.radians(tail[2])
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
    sw=np.radians(np.arange(-75,76,7.5)); line=np.zeros(n) if line is None else line; down0=np.array([0,-1.,0]); st=[]
    for i in range(n):
        rel=Wq[i].inv()*Cq[i]; half=R.from_rotvec(rel.as_rotvec()*.5); P={}; Q={}
        P['Waist']=np.array(POS['Waist'])+c['w'][i]; Q['Waist']=Wq[i]
        Tq=R.from_matrix(c['T'][i]); Q['Torso']=Tq; P['Torso']=P['Waist']+Wq[i].apply(POS['Torso']); P['Chest']=P['Torso']+Q['Torso'].apply(POS['Chest']); Q['Chest']=Cq[i]
        d,e=c['d'][i],c['e'][i]; B=R.from_matrix(np.c_[e,np.cross(-d,e),-d]); QR=B*SEAT.inv()
        g=P['Chest']+Cq[i].apply(c['g'][i]); sR=P['Chest']+Cq[i].apply(POS['Shoulder_R']); sL=P['Chest']+Cq[i].apply(POS['Shoulder_L']); g0=g
        def left(g,elb):
            s=g-d*.25; x=s-elb; x=unit(x-d*(x@d)); # 手の甲の向き: 前腕を柄に直角な面へ写す
            # hand -X axis azimuth = x  → B*Rz(a) の -X が x
            a=np.arctan2(-(x@B.apply([0,1,0])),-(x@B.apply([1,0,0]))); QL=B*R.from_euler('z',a)*SEAT; return QL,s-QL.apply(GL)
        elb=sL+np.array([0,-.05,0])
        if line[i]>0:   # 当たる時は、肩・手首・剣先を1本の線にする
            o=QR.apply(GR); g=g*(1-line[i])+(sR+RLR*unit(o+1.88*d)+o)*line[i]
        QL0,_=left(g0,elb); a0=q0az(B,QL0); gl=(sR+RLR*unit(QR.apply(GR)+1.88*d)+QR.apply(GR)); g=g0
        st.append(dict(P=P,Q=Q,half=half,rel=rel,B=B,g=g,QR=QR,sR=sR,sL=sL,left=left,az0=a0,gl=gl,d=d))
    # 握りの位置を、動き全体で決める: 両腕の曲げ伸ばしが行き来しないように
    CI=[q['Q']['Chest'].inv() for q in st]; G0=np.array([CI[i].apply(q['g']-q['P']['Chest']) for i,q in enumerate(st)])
    aR=np.array([CI[i].apply(-q['QR'].apply(GR)) for i,q in enumerate(st)])-POS['Shoulder_R']; az=np.array([q['az0'] for q in st])
    def offL(az): return np.array([CI[i].apply(-q['d']*.25-(q['B']*R.from_euler('z',az[i])*SEAT).apply(GL)) for i,q in enumerate(st)])-POS['Shoulder_L']
    GLn=np.array([CI[i].apply(q['gl']-q['P']['Chest']) for i,q in enumerate(st)])
    limR=RL+(RLR-RL+2e-4)*line
    D2=np.zeros((n-2,n)); D1=np.zeros((n-1,n))
    for i in range(n-2): D2[i,i:i+3]=[1,-2,1]
    for i in range(n-1): D1[i,i:i+2]=[-1,1]
    pinw=np.ones(n)/.10
    for k in PIN: 
        if 0<=k<n: pinw[k]=1/.004
    def grip(az,G):
        aL=offL(az)
        for it in range(30):
            JJ=np.zeros((3*n,3*n)); rr=np.zeros(3*n)
            def add(A,r):   # A: m x n (軸ごとに同じ)
                H=A.T@A; gvec=A.T@r
                for c_ in range(3): JJ[c_::3,c_::3]+=H; rr[c_::3]+=gvec[:,c_]
            add(np.diag(pinw),pinw[:,None]*(G-G0)); add(D2/.012,D2@G/.012); w=line*300; add(np.diag(w),w[:,None]*(G-GLn))
            for a_,lim in ((aR,limR),(aL,np.full(n,RL))):
                v=G+a_; D=np.linalg.norm(v,axis=1); u=v/D[:,None]
                def addD(A,r):
                    J=(A[:,:,None]*u[None]).reshape(len(A),-1); JJ[:]+=J.T@J; rr[:]+=J.T@r
                addD(D2/.007,D2@D/.007); addD(D1/.05,D1@D/.05)
                hi=np.maximum(0,D-lim+.0004); lo=np.minimum(0,D-NEAR); m=hi>0; addD(np.diag(m/.0012),hi/.0012); m=lo<0; addD(np.diag(m/.01),lo/.01)
            dx=np.linalg.solve(JJ+np.eye(3*n)*1.,-rr).reshape(n,3); G=G+dx*min(1,.12/np.abs(dx).max())
            if np.abs(dx).max()<2e-4: break
        return G
    def put(G):
        for i,q in enumerate(st):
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
        w=(SA+dph[i]+np.pi)%(2*np.pi)-np.pi; t=trA*.5+(w/np.radians(9))**2*.4
        return (t[:,None,:,None]+trS[None,:,None,:]).reshape(len(AZ)*len(SW),-1)
    pinS={}
    def pin(c_): 
        for k in PIN:
            if 0<=k<n: c_[k]*=60   # つなぎ目は、その姿勢だけで一番よい形に決める
        return c_
    def smooth(x,sg):   # つなぎ目の値を保ってならす
        y=GF(x,sg,mode='nearest'); f=np.arange(n)
        for k in PIN:
            if 0<=k<n: y=y+(x[k]-y[k])*np.exp(-((f-k)/(sg*1.6))**2)
        return y
    G=G0.copy(); pick={}
    for rnd in range(0 if light else 2):
        G=grip(az,G); put(G)
        cL=np.array([[cost(q,'L',-1,*ELL,q['B']*R.from_euler('z',a_)*SEAT,q['g']-q['d']*.25-(q['B']*R.from_euler('z',a_)*SEAT).apply(GL),SW) for a_ in AZ] for q in st]).reshape(n,-1)
        p=best(pin(cL),trL,None,None); az=smooth(np.unwrap(AZ[p//len(SW)]),2.); pick['L']=smooth(SW[p%len(SW)],3.)
    G=grip(az,G); put(G)
    cR=np.array([cost(q,'R',1,*ELR,q['QR'],q['hR'],SW) for q in st]); pick['R']=smooth(SW[best(pin(cR),trR,None,None)],3.)
    if light:
        F=[];Y=[]
        for i,q in enumerate(st):
            el=arm(q['sR'],q['hR'],*ELR,pick['R'][i:i+1],natural(q['Q']['Chest'],q['hR']-q['sR'],1))[0]; u_=unit(el-q['sR']); f_=unit(q['hR']-el); F.append(f_); Y.append(unit(np.cross(u_,f_)))
        return np.array(F),np.array(Y),cR
    prevh={}
    for i,q in enumerate(st):
        P,Q=q['P'],q['Q']; Cc=Q['Chest']; rot={'Waist':Q['Waist'],'Torso':Q['Waist'].inv()*Q['Torso'],'Chest':Q['Torso'].inv()*Cc}
        spin=c['S'][i] if 'S' in c else 0.
        gaze=np.clip((-c['C'][i][0]+180)%360-180,-88,88)
        if 'S' in c:   # 回る間は、敵を見る→背中では体に合わせる→先に敵を見る
            y=(-c['C'][i][0]-spin+180)%360-180; gaze=np.sign(y)*min(abs(y),88,(180-abs(y))*1.1)
        gp=np.clip(-c['C'][i][1]*.75-6,-20,34)
        hq=R.from_euler('YXZ',[gaze*.9,gp,-c['C'][i][2]*.5],degrees=True); hh=R.from_rotvec(hq.as_rotvec()*.5); rot['Neck']=hh; rot['Head']=hh
        wr={}
        for s,(l1,l2),k in (("R",ELR,1),("L",ELL,-1)):
            sh=q['s'+s]
            if s=="L":
                Qh=q['B']*R.from_euler('z',az[i])*SEAT; h=q['g']-q['d']*.25-Qh.apply(GL)
            else: Qh=q['QR']; h=q['hR']
            el=arm(sh,h,l1,l2,pick[s][i:i+1],natural(Cc,h-sh,k))[0]
            So=R.from_euler('y',k*24,degrees=True); rot['Shoulder_'+s]=So
            u=unit(el-sh); f=unit(h-el); hinge=np.cross(u,f)*k; m=np.linalg.norm(hinge)
            if m<.03 and s in prevh: hinge=prevh[s]-u*(prevh[s]@u)
            hinge=unit(hinge); prevh[s]=hinge
            def frame(x,y): x=x*k; z=np.cross(x,y); return R.from_matrix(np.c_[x,y,z])
            # 上腕の付け根から先への小さなずれ(z)を打ち消す
            off=np.array(POS['Forearm_'+s]); tilt=np.arctan2(off[2],off[0]*k)*k
            QU=frame(u,hinge)*R.from_euler('y',tilt)  # +X(k) が骨の向き
            QU=frame(u,hinge)*R.from_euler('y',np.arctan2(off[2]*k,abs(off[0])))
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
        out[i]=np.clip(np.round(r),-32768,32767).astype('<i2')
        tip=q['g']+q['d']*1.88
        if 'S' in c: wp=q['P']['Waist']; tip=wp+R.from_euler('y',spin,degrees=True).apply(tip-wp)
        info.append(dict(sw=(np.degrees(pick['R'][i]),np.degrees(pick['L'][i])),tip=tip,g=q['g'],shift=q['shift'],wR=wr['R'],wL=wr['L'],tR=wr['tR'],tL=wr['tL'],sole=sole,head=PP['Head'],chest=PP['Chest'],sR=q['sR']))
    return out,info
def prevt(store,s,tw):
    k='tw'+s
    if k in store:
        while tw-store[k]>np.pi: tw-=2*np.pi
        while tw-store[k]<-np.pi: tw+=2*np.pi
    store[k]=tw; return tw

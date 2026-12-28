"""力の抜けた手足と頭。体の回りと動きに、ばねと重さで遅れてついてくる(1コマ=60分の1秒)"""
from anim2 import *
import spin
SH={s:np.array(POS['Shoulder_'+s]) for s in 'LR'}; TH={s:np.array(POS['Thigh_'+s]) for s in 'LR'}
L1,L2=.242,.269
def lag_points(f,anchor,rest,k,damp,lo,hi,g,floor,start=None,side=None,frame=None,sub=8):
    """anchor[i] 付け根(世界), rest[i] 力を抜いた時に落ち着く所(世界)。付け根から lo〜hi の長さに収める"""
    n=len(f)-1; x=rest[0].copy() if start is None else start.copy(); v=np.zeros(3); out=[x.copy()]
    for i in range(n):
        for j in range(sub):
            t=(j+1)/sub; a=anchor[i]*(1-t)+anchor[i+1]*t; r=rest[i]*(1-t)+rest[i+1]*t; kk=k[i]*(1-t)+k[i+1]*t; dt=1/sub
            rv=rest[i+1]-rest[i]; v+=(kk*(r-x)-damp[i]*(v-rv*min(1,kk*12))-[0,g,0])*dt; nx=x+v*dt
            d=nx-a; L=np.linalg.norm(d); d=d/max(L,1e-6)
            if side is not None: d=side(d,frame[i]*R.from_rotvec((frame[i].inv()*frame[i+1]).as_rotvec()*t))
            nx=a+d*np.clip(L,lo,hi)
            if nx[1]<floor[i]: nx[1]=floor[i]; nx[[0,2]]=x[[0,2]]+(nx-x)[[0,2]]*.7
            v=(nx-x)/dt; x=nx
        out.append(x.copy())
    return np.array(out)
def armside(s):
    k=1 if s=='R' else -1
    def g(d,C):
        c=C.inv().apply(d); c[0]=k*max(k*c[0],.42); c[2]=min(c[2],.15); return C.apply(U(c))
    return g
def legside(s):
    k=1 if s=='R' else -1
    def g(d,W):
        c=W.inv().apply(d); c[1]=min(c[1],-.35); c[0]=k*np.clip(k*c[0],-.12,.42); c[2]=np.clip(c[2],-.80,.42); return W.apply(U(c))
    return g
from scipy.ndimage import gaussian_filter1d as GF
def lag_turn(rest,k,damp,most):
    """頭。向きの遅れ"""
    q=rest[0]; w=np.zeros(3); out=[q]
    for i in range(len(rest)-1):
        for j in range(8):
            r=rest[i]*R.from_rotvec((rest[i].inv()*rest[i+1]).as_rotvec()*(j+1)/8); e=(r*q.inv()).as_rotvec(); rw=(rest[i+1]*rest[i].inv()).as_rotvec()
            w+=(k[i]*e-damp*(w-rw))/8; q=R.from_rotvec(w/8)*q; e=(q*r.inv()).as_rotvec(); m=np.linalg.norm(e); lim=np.radians(most)
            if m>lim: q=R.from_rotvec(e*lim/m)*r; w=w*.5+rw*.5
        out.append(q)
    return R.concatenate(out)
def turn_to_arm(p,s,d,L):
    """手の位置から、腕の向きとひじの曲げ"""
    q=p.copy(); q[:3]=d; c=np.clip((L*L-L1*L1-L2*L2)/(2*L1*L2),-.75,.995); q[3]=np.degrees(np.arccos(c)); return q
def clear_blade(arm,Pc,Cq,a,b,more=None,flat=None):
    """叩きつけの前後で、剣が床へ入らない腕の向きを探す。手首は回さず、腕と前腕で寝かせる"""
    out=arm.copy()
    def low(p,i):
        r=armq(p,'R'); Q=Cq[i]; P=Pc[i]
        for j in ('Shoulder','UpperArm','Forearm','Hand'): P=P+Q.apply(POS[j+'_R']); Q=Q*r[j+'_R']
        return np.array([(P+Q.apply(v))[1] for v in ((0,-.10,-1.39),(0,-.12,.29),(0,0,0))])
    mk=lambda x,p: np.r_[U(x[:3]),x[3]*60,x[4]*60,x[5]*60,p[6:]]
    for lo,hi in [(a,b)]+([more] if more else []):
        prev=None
        for i in range(lo,hi+1):
            p=arm[i]; x0=np.r_[p[:3],p[3]/60,p[4]/60,p[5]/60]
            def g(x):
                h=low(mk(x,p),i); e=[*(np.minimum(h-[.05 if flat is None or i<flat-3 or i>flat+4 else .42,.05,.07],0)*9)]; e+=[max(0,h[0]-.70)*(2.5 if flat is not None and i>=flat else 0)]
                e+=list((x-x0)*[.5,.5,.5,.35,.3,.3]); e+=[.1*(np.linalg.norm(x[:3])-1)]
                if prev is not None: e+=list((x-prev-(x0-p0))*1.1)
                return np.array(e)
            r=least_squares(g,x0 if prev is None else prev,bounds=([-1.5,-1.5,-1.5,.15,-2.2,-1.35],[1.5,1.5,1.5,2.1,2.2,1.35])); prev=r.x; p0=x0; out[i]=mk(r.x,p)
        out[lo:hi+1,:6]=GF(out[lo-3:hi+4,:6],.8,axis=0)[3:-3]
    return out
def slam(kind):
    B=kind=='B'
    HOLD=3 if not B else 4; SL=22 if not B else 23; X=1.9 if not B else 2.4; n=135; f=np.arange(n+1.); K=X-.25; slide=.34 if not B else .55
    travel=[(0,0),(HOLD,.07),(SL,K-slide),(SL+4,K-slide*.55),(SL+10,K-slide*.16),(SL+18,K),(98,K),(112,K+.08),(128,X),(n,X)]
    tr=curve([k[0] for k in travel],[k[1] for k in travel],f)
    H=[(0,.90,0),(HOLD,.82,0),(HOLD+5,1.04,0),(HOLD+9,1.10,0),(SL-5,.80,0),(SL,.27,0),(66,.24,0),(80,.42,0),(92,.50,0),(98,.50,0),(108,.60,0),(120,.83,0),(n,*WR['H'])]
    if B: H=H[:6]+[(48,.24,0),(58,.33,0),(65,.24,0),(70,.24,0)]+H[7:]
    h=curve([k[0] for k in H],[k[1:] for k in H],f)
    # 体の回り: 折れてから、床まで速さを保って回り、肩と胸から叩きつけられる
    S=look((-.02,1,-.10),(.05,-.05,-1)); PS=look((-.40,-.10,-.90),(.34,-.92,-.05)); P=look((0,.02,-1),(0,-1,0))
    T=SL-HOLD; q=spin.solve(T=T,near=9,beta=22,tws=(-1,),ww=.28,S=S,P=PS,ease=.2,last=.85)[0]
    W=[]
    for i in range(n+1):
        if i<HOLD: W.append(S)
        elif i<=SL: W.append(q[i-HOLD])
        else:
            e=(P.inv()*PS).as_rotvec(); t=i-SL; W.append(P*R.from_rotvec(e*np.exp(-t/4.)*np.cos(t*.22)))
    up=[(50,0,-88.9,0),(66,0,-88,0),(80,0,-58,0),(90,-4,-24,0),(98,-4,-8,0),(112,-10,-14,0),(124,-16,-6,0),(n,*WR['W'])]
    if B: up=[(44,0,-88.9,0),(48,0,-88,0),(58,3,-72,2),(65,0,-88,-3),(70,0,-88,0)]+up[2:]
    late=E3(curve([k[0] for k in up],[k[1:] for k in up],f)); t0=int(up[0][0]); Wq=R.concatenate([W[int(i)] if i<t0 else late[int(i)] for i in f])
    a=1.0 if not B else 1.15
    bend=[(0,(-6,6,0)),(HOLD-1,(-10,-46*a,-8)),(HOLD+2,(-12,-54*a,-10)),(HOLD+8,(-8,-18,-8)),(SL-5,(-4,14,2)),(SL,(-4,20,4)),(SL+3,(2,34*a,0)),(SL+9,(0,-3,0)),(SL+14,(0,3,0)),(66,(0,3,0)),(80,(0,10,0)),(90,(-3,-20,-3)),(98,(-6,-34,-3))]
    if B: bend=bend[:9]+[(48,(0,3,0)),(57,(-4,22,4)),(62,(2,-6,0)),(66,(0,3,0)),(70,(0,3,0))]+bend[10:]
    bend=curve([k[0] for k in bend],[k[1] for k in bend],np.minimum(f,98))
    CK=[(98,-10,-42,-3),(112,-16,-34,0),(124,-26,-20,2),(n,*WR['C'])]; cl=E3(curve([k[0] for k in CK],[k[1:] for k in CK],np.maximum(f,98)))
    Cq=R.concatenate([Wq[int(i)]*E3(bend[int(i)]) if i<98 else cl[int(i)] for i in f])
    # 付け根の位置
    Pw=np.c_[h[:,1],h[:,0],tr]; T2=Wq*R.from_rotvec((Wq.inv()*Cq).as_rotvec()*.5); Pt=Pw+Wq.apply(POS['Torso']); Pc=Pt+T2.apply(POS['Chest'])
    limp=lambda a,b,c: np.interp(f,[0,1,SL+5,SL+20,n],[a,a,b,c,c])
    # 頭
    hb=[(0,(-4,6,0)),(66,(14,4,0)),(80,(0,-14,0)),(90,(0,-20,0)),(98,(4,-14,0))]
    if B: hb=[(0,(-4,6,0)),(48,(14,4,0)),(58,(8,-30,0)),(66,(14,4,0)),(70,(14,4,0))]+hb[2:]
    hb=curve([k[0] for k in hb],[k[1] for k in hb],np.minimum(f,98)); HK=[(98,-6,-56,-4),(106,-2,-14,0),(n,*WR['Hd'])]; hl=E3(curve([k[0] for k in HK],[k[1:] for k in HK],np.maximum(f,98)))
    Hr=R.concatenate([Cq[int(i)]*E3(hb[int(i)]) if i<98 else hl[int(i)] for i in f]); Hs=lag_turn(Hr,limp(.035,.05,.5),.16,58)
    # 腕
    PR=A(PRONE['R'][0],*PRONE['R'][1:]); PL=A(PRONE['L'][0],*PRONE['L'][1:]); q1=SL+6
    aR=[(0,A((.72,-.35,-.60),40)),(SL-6,A((.80,.10,-.55),40)),(SL,A((.80,.42,-.10),*PRONE['R'][1:])),(SL+3,A((.74,.46,-.30),*PRONE['R'][1:])),(q1+1,PR),(66,PR),(80,A((.55,-.10,-.85),46,8,-10)),(90,A((.52,-.60,-.55),40)),(98,A((.50,-.80,-.25),35)),(113,A((.6,-.62,-.45),48)),(n,WA['R'])]
    aL=[(0,A((-.62,-.30,-.72),54)),(SL-6,A((-.72,.10,-.62),50)),(q1,PL),(66,PL),(80,A((-.50,-.10,-.86),46,8,14)),(90,A((-.42,-.50,-.72),52)),(98,A((-.38,-.62,-.68),55)),(114,A((-.4,-.45,-.75),75)),(n,WA['L'])]
    if B:
        aR=aR[:6]+[(48,PR),(58,A((.55,.12,-.82),58,14,-22)),(65,PR),(70,PR)]+aR[6:]; aL=aL[:4]+[(48,PL),(58,A((-.52,.12,-.84),56,16,34)),(65,PL),(70,PL)]+aL[4:]
        aR=sorted([k for i,k in enumerate(aR) if i!=5],key=lambda k:k[0]); aL=sorted([k for i,k in enumerate(aL) if i!=3],key=lambda k:k[0])
    arms={}; free=np.interp(f,[0,SL+14,SL+24],[1,1,0]) if not B else np.interp(f,[0,SL+14,47],[1,1,0])
    free={'L':free,'R':np.minimum(free,np.interp(f,[0,SL-6,SL],[1,1,0]))}
    for s,ks in (('R',aR),('L',aL)):
        key=curve([k[0] for k in ks],[k[1] for k in ks],f); sh=Pc+Cq.apply(SH[s]); L=np.sqrt(L1*L1+L2*L2+2*L1*L2*np.cos(np.radians(key[:,3]))); rest=sh+Cq.apply(key[:,:3]/np.linalg.norm(key[:,:3],axis=1)[:,None]*L[:,None])
        x=lag_points(f,sh,rest,limp(.010 if s=='L' else .014,.02,.25),limp(.03,.10,.45),.22,.50,.0042,np.interp(f,[0,SL,n],[.08,.07,.05]),side=armside(s),frame=Cq); out=key.copy()
        x=sh+Cq.apply(GF(Cq.inv().apply(x-sh),1.1,axis=0))
        for i in range(n+1):
            d=Cq[i].inv().apply(x[i]-sh[i]); l=np.linalg.norm(d); g=turn_to_arm(key[i],s,U(d),l); w=free[s][i]; out[i,:3]=U(U(g[:3])*w+key[i,:3]*(1-w)); out[i,3]=g[3]*w+key[i,3]*(1-w)
        if s=='R': out=clear_blade(out,Pc,Cq,SL-7,SL+16,(48,66) if B else None)
        arms[s]=out
    # 脚
    rz=K+.45+.117; b=K-.95
    GR=[toe(92,.20,rz,-6,-74),toe(98,.20,rz,-6,-74),(105,np.array([.20,.44,b+1.42]),(-12,-50,0)),foot(112,END['R'][0],X+END['R'][1],END['R'][2]),foot(n,END['R'][0],X+END['R'][1],END['R'][2])]
    GL=[foot(94,-.28,b+.31,6),foot(110,-.28,b+.31,6),foot(116,-.32,b+.62,-2,.09,-14),foot(122,END['L'][0],X+END['L'][1],END['L'][2]),foot(n,END['L'][0],X+END['L'][1],END['L'][2])]
    lie=[(SL+8,(.20,-.80,.10),(-60,0,0)),(66,(.20,-.80,.10),(-60,0,0)),(80,(.19,-.62,.12),(-40,0,0))]
    FR=air_feet([(0,(.17,-.76,-.18),(-8,0,0)),(HOLD+3,(.20,-.66,-.36),(-20,0,0)),(SL-6,(.22,-.60,.22),(-46,0,0))]+lie,GR,f,Wq,h,tr)
    lil=[(SL+8,(-.27,-.72,.16),(-58,0,0)),(66,(-.27,-.72,.16),(-58,0,0)),(80,(-.24,-.60,-.02),(-30,0,0)),(88,(-.26,-.42,-.38),(-6,0,0))]
    FL=air_feet([(0,(-.18,-.74,-.26),(-4,0,0)),(HOLD+3,(-.24,-.74,-.44),(-10,0,0)),(SL-6,(-.30,-.76,.05),(-30,0,0))]+lil,GL,f,Wq,h,tr)
    feet={}; wl=np.interp(f,[0,HOLD-1,HOLD+1,SL+16,SL+26],[0,0,1,1,0]) if not B else np.interp(f,[0,HOLD-1,HOLD+1,SL+14,47],[0,0,1,1,0])
    for s,(pos,ang) in (('R',FR),('L',FL)):
        hp=Pw+Wq.apply(TH[s]); x=lag_points(f,hp,pos,limp(.03,.035,.3),limp(.05,.10,.5),.36,.862,.0042,np.interp(f,[0,HOLD,SL,n],[.2,.2,.12,.12]),side=legside(s),frame=Wq); x=hp+Wq.apply(GF(Wq.inv().apply(x-hp),1.1,axis=0))
        feet[s]=(pos*(1-wl[:,None])+x*wl[:,None],ang)
    o,_,l=build(n,H,Wq,Cq,Hs,arms['R'],arms['L'],feet['L'],feet['R'],travel)
    b1=.11 if not B else .17; c=curve([0,HOLD,HOLD+4,SL-3,SL,SL+4,SL+8,SL+10,SL+12,n],[0,0,.03,.02,0,b1,0,b1*.22,0,0],f)
    keep=[i for i in range(n+1) if B or not 45<=i<66]; cut=0 if B else 21
    plant={'L':[[90-cut,94-cut,110-cut,116-cut],[119-cut,122-cut,999,999]],'R':[[86-cut,92-cut,98-cut,104-cut],[109-cut,112-cut,999,999]]}
    return dict(frames=[o[i] for i in keep],clear=c[keep].tolist(),travel=tr[keep].tolist(),reach=X,air=SL,knee=0,plant=plant,slam=SL),l
if __name__=='__main__':
    D=json.load(open('anim.json'))
    for k in sys.argv[1] if len(sys.argv)>1 else 'AB':
        print('案',k); d,l=slam(k); D['Falldown']=d; json.dump(D,open('anim_%s.json'%k,'w'))

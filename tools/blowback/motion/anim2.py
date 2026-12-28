"""吹っ飛びとノックダウンの表を作る(60分の1秒ごと、19関節)。
体の向き、腕の向き、足が床に着く位置を決めて、毎コマ解く。
腕は「肩から手首への向き、ひじの曲げ、ひじの張り出し」で決める。手首と前腕は待機の持ち方を基準にし、余計に回さない。
足は「つま先が床のどこに着いているか」で決める。着いている間は床の上を動かない。"""
import sys; from solve import *
from scipy.interpolate import PchipInterpolator as PC
WAIT=json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'wait.json')))
SOLE=np.array([0,-.2344,-.2]); TIP=np.array([0,-.2187,-.3635])
UP=np.array([0,1.,0])
def nat(a):
    """ひじの自然な張り出し: 前へ出した腕は下、上げた腕は前、下げた腕は後ろ"""
    x,y,z=a; e=np.array([0,z,-y])+np.array([0,-.7,.7])*abs(x); return e
def basis(a,roll,k):
    a=U(a); e=nat(a)+np.array([.45*k,0,0]); e=U(e-a*(e@a)); return a,R.from_rotvec(a*np.radians(roll)*k).apply(e)
def shoulder(u,k): return R.from_euler('YXZ',[k*30*np.clip(-u[2],-1,1),0,k*32*np.clip(u[1],-1,1)],degrees=True)
def armq(p,s):
    k=1 if s=='R' else -1; a,e=basis(p[:3],p[4],k); b=np.radians(p[3])/2
    u=a*np.cos(b)+e*np.sin(b); f=a*np.cos(b)-e*np.sin(b); h=U(np.cross(u,f)*k)
    off=np.array(POS['Forearm_'+s]); QU=fr(u,h,k)*R.from_euler('y',np.arctan2(off[2]*k,abs(off[0])))*R.from_rotvec(p[12:15])
    QF=fr(f,h,k)*R.from_euler('x',p[5]*k,degrees=True)
    So=shoulder(u,k)*R.from_rotvec(p[9:12])
    return {'Shoulder_'+s:So,'UpperArm_'+s:So.inv()*QU,'Forearm_'+s:QU.inv()*QF,'Hand_'+s:R.from_rotvec(p[6:9])*HAND[s]}
HAND={s:R.from_quat(WAIT['Hand_'+s]['now']) for s in 'LR'}
def waitarm(s):
    """待機の腕を、上の決め方の数に直す"""
    q={j:R.from_quat(WAIT[j+'_'+s]['now']) for j in ('Shoulder','UpperArm','Forearm','Hand')}
    QU=q['Shoulder']*q['UpperArm']; QF=QU*q['Forearm']; u=QU.apply(U(POS['Forearm_'+s])); k=1 if s=='R' else -1; f=QF.apply([k,0,0])
    g=lambda x: np.r_[(lambda a,e,b:(np.r_[a*np.cos(b)+e*np.sin(b)-u,a*np.cos(b)-e*np.sin(b)-f]))(*basis(x[:3],x[4]*50,k),np.radians(x[3]*50)/2),np.linalg.norm(x[:3])-1]
    best=min((least_squares(g,[*U(u+f),1,r]) for r in (-2,-1,0,1,2)),key=lambda r:r.cost)
    p=np.r_[best.x[:3],best.x[3]*50,best.x[4]*50,np.zeros(10)]
    # 残りの前腕のひねり、肩、上腕のずれ
    t=armq(p,s); p[9:12]=(t['Shoulder_'+s].inv()*q['Shoulder']).as_rotvec(); t=armq(p,s)
    QU0=t['Shoulder_'+s]*t['UpperArm_'+s]; p[12:15]=(QU0.inv()*QU).as_rotvec(); t=armq(p,s); r=(t['Forearm_'+s].inv()*q['Forearm']).as_rotvec(); p[5]=np.degrees(r[0])*k
    t=armq(p,s); print('待機の腕',s,p.round(2),'残り',[round(np.degrees((t[j+'_'+s].inv()*q[j]).magnitude()),1) for j in q]); return p
WA={s:waitarm(s) for s in 'LR'}
def A(a,b,roll=0,ft=0,hand=(0,0,0)): return np.r_[U(a),b,roll,ft,np.radians(hand),np.zeros(6)]
def curve(t,v,f): return PC(np.array(t,float),np.array(v,float))(np.clip(f,t[0],t[-1]))
def flat(x,z,yaw,lift=0,pitch=0,roll=0,tip=False):
    """足首の下(平らに立った時)が x,z になる足。つま先を下げた時は、つま先を軸に回す"""
    b=TIP if pitch<-1 else SOLE; F0=E(yaw,0,0); F=E(yaw,pitch,roll); g=np.array([x,0,z])+F0.apply([b[0],0,b[2]]); g[1]=.2344+b[1] if False else 0
    y0=(-F.apply(b))[1]
    return g-F.apply(b)+UP*lift,(yaw,pitch,roll)
def leg2(prev,W,hip,s,a,F):
    t=W.inv().apply(a-hip); kn=np.array(POS['LowerLeg_'+s]); an=np.array(POS['Foot_'+s]); L=np.linalg.norm(t); far=max(0,L-.878); t=t*min(1,.878/L)
    g=lambda p: np.r_[(R.from_rotvec([p[0],0,p[1]]).apply(kn+R.from_euler('x',-p[2]).apply(an))-t),0 if prev is None else .004*(p[0]-prev[0]),0 if prev is None else .004*(p[1]-prev[1])]
    best=None
    for x0 in ([prev] if prev is not None else [])+[[.3,0,.5],[1.2,0,1.4],[-.3,0,.6],[0,0,1.5]]:
        r=least_squares(g,np.clip(x0,[-1.55,-1.25,.03],[2.35,1.25,2.45]),bounds=([-1.6,-1.3,.02],[2.4,1.3,2.5])); c=r.cost+(0 if prev is None else 1e-4*np.sum((r.x-prev)**2))
        if best is None or c<best[0]-1e-7: best=(c,r)
    p=best[1].x; T=R.from_rotvec([p[0],0,p[1]]); S=R.from_euler('x',-p[2]); rel=(W*T*S).inv()*F; v=rel.as_rotvec(degrees=True); n=np.linalg.norm(v)
    return p,T,S,R.from_rotvec(v*min(1,64/max(n,1e-6)),degrees=True),far*100+np.linalg.norm(best[1].fun[:3])*100,n
def E3(a): return R.from_euler('YXZ',a,degrees=True)
def ground_feet(X,f): return curve([k[0] for k in X],[k[1] for k in X],f),E3(curve([k[0] for k in X],[k[2] for k in X],f))
def air_feet(keys,ground,f,Wq,hip,tr):
    """宙と、うつ伏せの足。keys=[(コマ, 腰から見た足首の位置, 腰から見た足の向き)]。最後は ground(床の足取り)へつなぐ"""
    end=ground[0][0]; pos,ang=ground_feet(ground,np.maximum(f,end)); m=int(end)
    P0=np.c_[hip[:,1],hip[:,0],tr]; last=Wq[m].inv().apply(pos[m]-P0[m]); la=(Wq[m].inv()*ang[m]).as_rotvec(degrees=True)
    T=[k[0] for k in keys]+[end]; V=curve(T,[k[1] for k in keys]+[last],np.minimum(f,end)); A=curve(T,[k[2] for k in keys]+[la],np.minimum(f,end))
    q=ang.as_quat().copy()
    for i in range(m): pos[i]=P0[i]+Wq[i].apply(V[i]); q[i]=(Wq[i]*R.from_rotvec(A[i],degrees=True)).as_quat()
    return pos,R.from_quat(q)
def build(n,H,W,C,Hd,armR,armL,FL,FR,travel,lagarm=1.0):
    """H=[(コマ,腰の高さ,横)], W/C/Hd=[(コマ,向き,反り,傾き)], arm=[(コマ,数)], FL/FR=[(コマ,足首の位置(世界),角度)]"""
    f=np.arange(n+1.); tr=curve([k[0] for k in travel],[k[1] for k in travel],f)
    h=curve([k[0] for k in H],[k[1:] for k in H],f); w,c,d=[X if isinstance(X,R) else E3(curve([k[0] for k in X],[k[1:] for k in X],f)) for X in (W,C,Hd)]
    arms={}
    for s,ar in (('R',armR),('L',armL)):
        g=np.clip(f-lagarm*np.clip(f/6,0,1)*np.clip((n-f)/6,0,1),0,n); arms[s]=ar if isinstance(ar,np.ndarray) else curve([k[0] for k in ar],[k[1] for k in ar],g)
    feet={s:X if isinstance(X,tuple) else ground_feet(X,f) for s,X in (('L',FL),('R',FR))}
    out=[]; prev={'L':None,'R':None}; log=[]
    for i in range(n+1):
        Wq=w[i]; Cq=c[i]; T=Wq*R.from_rotvec((Wq.inv()*Cq).as_rotvec()*.5); rot={'Waist':Wq,'Torso':Wq.inv()*T,'Chest':T.inv()*Cq}
        x=(Cq.inv()*d[i]).as_rotvec(); m=np.degrees(np.linalg.norm(x)); x=x*min(1,75/max(m,1e-6)); rot['Neck']=R.from_rotvec(x*.45); rot['Head']=R.from_rotvec(x*.55)
        for s in 'LR': rot.update(armq(arms[s][i],s))
        P0=np.array([h[i,1],h[i,0],0.]); row=[]
        for s in 'LR':
            a=feet[s][0][i]-[0,0,tr[i]]; p,Tq,Sq,Fq,e,an=leg2(prev[s],Wq,P0+Wq.apply(POS['Thigh_'+s]),s,a,feet[s][1][i]); prev[s]=p
            rot['Thigh_'+s]=Tq; rot['LowerLeg_'+s]=Sq; rot['Foot_'+s]=Fq; row+=[*np.degrees(p),e,an]
        log.append(row); out.append(dict(rot={j:rot[j].as_quat().tolist() for j in J},w=[float(h[i,1]),float(h[i,0]-POS['Waist'][1]-FLOOR),float(tr[i])]))
    q=np.array([[o['rot'][j] for j in J] for o in out]); dq=np.degrees(2*np.arccos(np.clip(np.abs((q[1:]*q[:-1]).sum(-1)),0,1))); log=np.array(log)
    print('  1コマの最大の動き:',[(J[a],int(b),round(float(dq[b,a]))) for a in range(19) for b in [dq[:,a].argmax()] if dq[b,a]>22])
    for k,s in enumerate('LR'): L=log[:,k*5:k*5+5]; print('  脚%s 前%d〜%d 横%d ひざ%d 足首%d 届かない%.1fcm@%d'%(s,L[:,0].min(),L[:,0].max(),abs(L[:,1]).max(),L[:,2].max(),L[:,4].max(),L[:,3].max(),L[:,3].argmax()))
    return out,tr,log
WR=dict(W=(-20,0,0),C=(-30.4,-14,2.7),Hd=(.6,-4.6,.9),H=(.9204,0))
END=dict(L=(-.362,-.287,-11.2),R=(.174,.376,-24))
def foot(t,x,z,yaw,lift=0,pitch=0,roll=0): a,F=flat(x,z,yaw,lift,pitch,roll); return (t,a,F)
def toe(t,x,z,yaw,pitch):
    """つま先の先を x,z に着けて、かかとを上げた足"""
    F=E(yaw,pitch,0); return (t,np.array([x,0,z])-F.apply(TIP),(yaw,pitch,0))
def knock():
    n=135; X=1.2
    travel=[(0,0),(9,.30),(20,.66),(33,.93),(38,.95),(98,.95),(112,1.03),(128,X),(n,X)]
    H=[(0,.90,0),(9,.905,0),(18,.85,0),(33,.535,0),(37,.49,0),(42,.50,0),(98,.50,0),(108,.60,0),(120,.83,0),(n,*WR['H'])]
    W=[(0,-14,3,0),(9,-2,9,2),(20,-6,3,2),(35,-4,-8,0),(98,-4,-8,0),(112,-10,-14,0),(124,-16,-6,0),(n,*WR['W'])]
    C=[(0,-20,10,2),(8,2,31,6),(17,-3,8,3),(35,-10,-34,-3),(40,-10,-42,-3),(68,-10,-39,-3),(96,-10,-42,-3),(112,-16,-34,0),(124,-26,-20,2),(n,*WR['C'])]
    Hd=[(0,0,10,2),(10,10,44,6),(20,2,24,2),(36,-6,-48,-4),(41,-6,-58,-4),(68,-6,-54,-4),(90,-6,-56,-4),(102,-2,-14,0),(n,*WR['Hd'])]
    aR=[(0,A((.6,-.55,-.55),50)),(9,A((.85,-.2,-.15),35)),(20,A((.8,-.35,-.3),35)),(35,A((.50,-.80,-.25),35,0,0,(0,0,0))),(98,A((.50,-.80,-.25),35)),(113,A((.6,-.62,-.45),48)),(n,WA['R'])]
    aL=[(0,A((-.55,.0,-.8),60)),(8,A((-.75,.62,-.1),35)),(19,A((-.8,.35,-.35),40)),(35,A((-.38,-.62,-.68),55)),(98,A((-.38,-.62,-.68),55)),(114,A((-.4,-.45,-.75),75)),(n,WA['L'])]
    rz=.95+.45+.117
    FR=[foot(0,.20,.37,-24),foot(1,.20,.37,-24),foot(5,.23,.55,-24,.10,-18),foot(9,.24,.76,-24),foot(19,.24,.76,-24),toe(21,.13,.76-.36,-22,-14),(26,np.array([.22,.36,1.10]),(-14,-50,0)),toe(31,.20,rz,-6,-74),toe(99,.20,rz,-6,-74),(105,np.array([.20,.44,1.42]),(-12,-50,0)),foot(112,END['R'][0],X+END['R'][1],END['R'][2]),foot(n,END['R'][0],X+END['R'][1],END['R'][2])]
    FL=[foot(0,-.30,-.30,-2),foot(8,-.30,-.30,-2),foot(14,-.29,.02,2,.13,16),foot(20,-.28,.31,6),foot(111,-.28,.31,6),foot(116,-.32,.62,-2,.09,-14),foot(122,END['L'][0],X+END['L'][1],END['L'][2]),foot(n,END['L'][0],X+END['L'][1],END['L'][2])]
    o,tr,l=build(n,H,W,C,Hd,aR,aL,FL,FR,travel); return o,np.zeros(n+1),tr
def blow():
    """後ろへ縦に1回転して、片ひざで着く"""
    n=54; X=3.4; f=np.arange(n+1.)
    travel=[(0,0),(12,1.62),(24,2.88),(32,3.22),(37,3.25),(41,3.25),(48,3.32),(n,X)]
    H=[(0,.95,0),(3,1.17,0),(7,1.48,0),(11,1.60,0),(15,1.50,0),(19,1.22,0),(24,.84,0),(33,.54,0),(37,.50,0),(41,.51,0),(48,.80,0),(n,*WR['H'])]
    w=360
    W=[(0,-14,12,0),(4,-12,52,0),(10,-8,160,0),(16,-6,268,0),(21,-4,328,0),(25,-4,346,0),(33,-4,w-8,0),(41,-4,w-8,0),(48,-14,w-10,0),(n,-20,w,0)]
    C=[(0,-20,36,2),(4,-16,72,3),(10,-10,146,2),(16,-8,244,0),(21,-8,302,-2),(26,-10,322,-3),(34,-10,w-38,-3),(41,-10,w-36,-3),(48,-22,w-24,0),(n,-30.4,w-14,2.7)]
    Hd=[(0,-6,44,2),(4,-6,66,2),(10,-4,140,0),(16,-2,244,0),(21,0,320,0),(26,0,346,0),(34,0,w-16,0),(41,0,w-12,0),(n,.6,w-4.6,.9)]
    aR=[(0,A((.78,-.05,-.62),34)),(6,A((.80,-.30,-.52),34)),(11,A((.66,-.60,-.42),36)),(16,A((.62,.42,-.62),62,16,-24)),(20,A((.80,-.10,-.58),46,6,-8)),(25,A((.90,-.25,-.20),34)),(34,A((.80,-.50,-.25),42)),(41,A((.78,-.52,-.3),44)),(48,A((.65,-.6,-.4),52)),(n,WA['R'])]
    aL=[(0,A((-.72,.15,-.66),40)),(10,A((-.86,.15,-.46),36)),(20,A((-.78,-.10,-.6),50)),(34,A((-.42,-.58,-.68),58)),(41,A((-.42,-.58,-.68),58)),(n,WA['L'])]
    kz=3.25+.45+.117; lz=3.25-.62
    h=curve([k[0] for k in H],[k[1:] for k in H],f); tr=curve([k[0] for k in travel],[k[1] for k in travel],f); Wq=E3(curve([k[0] for k in W],[k[1:] for k in W],f))
    GL=[foot(24,-.27,lz,6),foot(44,-.27,lz,6),foot(49,-.32,lz+.27,-2,.08,-10),foot(53,END['L'][0],X+END['L'][1],END['L'][2]),foot(n,END['L'][0],X+END['L'][1],END['L'][2])]
    GR=[toe(32,.20,kz,-6,-74),toe(38,.20,kz,-6,-74),(43,np.array([.20,.42,3.68]),(-12,-46,0)),foot(47,END['R'][0],X+END['R'][1],END['R'][2]),foot(n,END['R'][0],X+END['R'][1],END['R'][2])]
    FL=air_feet([(0,(-.18,-.80,-.16),(0,0,0)),(4,(-.18,-.78,-.30),(-14,0,0)),(10,(-.19,-.50,-.42),(-24,0,0)),(16,(-.20,-.52,-.40),(-20,0,0)),(20,(-.24,-.66,-.32),(-6,0,0))],GL,f,Wq,h,tr)
    FR=air_feet([(0,(.18,-.78,.10),(-20,0,0)),(4,(.18,-.76,-.10),(-26,0,0)),(10,(.20,-.56,-.28),(-30,0,0)),(16,(.20,-.56,-.26),(-30,0,0)),(23,(.21,-.62,.10),(-36,0,0))],GR,f,Wq,h,tr)
    o,tr,l=build(n,H,W,C,Hd,aR,aL,FL,FR,travel); return o,np.where(f<24,.03*np.sin(np.pi*np.minimum(f,24)/24),0),tr
def look(u,fr_):
    """頭の向き u と、胸の正面 fr_ から、体の向き"""
    u=U(u); b=np.asarray(fr_,float); b=U(b-u*(b@u)); return R.from_matrix(np.c_[np.cross(b,u),u,-b])
def fall():
    """3回目に当たった時。頭が後ろ(画面の手前)へ倒れ、斜めに回って敵の側へ来て、うつ伏せに落ちる。それから片ひざをへて立つ"""
    n=135; X=1.8; f=np.arange(n+1.); K=X-.25
    travel=[(0,0),(10,.62),(20,1.16),(27,1.42),(40,K),(98,K),(112,K+.08),(128,X),(n,X)]
    H=[(0,.93,0),(5,1.13,0),(10,1.21,0),(16,1.06,0),(22,.68,0),(28,.27,0),(33,.24,0),(66,.24,0),(80,.42,0),(92,.50,0),(98,.50,0),(108,.60,0),(120,.83,0),(n,*WR['H'])]
    import spin; air,_,_=spin.solve(T=33,near=12,beta=40,tws=(-1,),ww=.8) # 1つの回転のまま、うつ伏せの角度まで
    up=[(33,0,-88.9,0),(40,0,-88,0),(66,0,-88,0),(80,0,-58,0),(90,-4,-24,0),(98,-4,-8,0),(112,-10,-14,0),(124,-16,-6,0),(n,*WR['W'])]
    late=E3(curve([k[0] for k in up],[k[1:] for k in up],f)); Wq=R.concatenate([air[int(i)] if i<33 else late[int(i)] for i in f])
    bend=curve([0,8,20,32,40,66,80,90,98],[(-12,22,4),(-10,12,6),(-6,2,4),(0,3,0),(0,3,0),(0,3,0),(0,10,0),(-3,-20,-3),(-6,-34,-3)],np.minimum(f,98))
    CK=[(98,-10,-42,-3),(112,-16,-34,0),(124,-26,-20,2),(n,*WR['C'])]; cl=E3(curve([k[0] for k in CK],[k[1:] for k in CK],np.maximum(f,98)))
    Cq=R.concatenate([Wq[int(i)]*E3(bend[int(i)]) if i<98 else cl[int(i)] for i in f])
    hb=curve([0,8,20,32,40,66,80,90,98],[(-6,14,0),(-10,8,0),(-4,0,0),(10,5,0),(14,4,0),(14,4,0),(0,-14,0),(0,-20,0),(4,-14,0)],np.minimum(f,98))
    HK=[(98,-6,-56,-4),(106,-2,-14,0),(n,*WR['Hd'])]; hl=E3(curve([k[0] for k in HK],[k[1:] for k in HK],np.maximum(f,98)))
    Hq=R.concatenate([Cq[int(i)]*E3(hb[int(i)]) if i<98 else hl[int(i)] for i in f])
    PR=A(PRONE['R'][0],*PRONE['R'][1:]); PL=A(PRONE['L'][0],*PRONE['L'][1:])
    aR=[(0,A((.80,-.10,-.55),34)),(10,A((.90,.15,-.35),30)),(17,A((.86,.36,-.36),44)),(23,PR),(66,PR),(80,A((.55,-.10,-.85),46,8,-10)),(90,A((.52,-.60,-.55),40)),(98,A((.50,-.80,-.25),35)),(113,A((.6,-.62,-.45),48)),(n,WA['R'])]
    aL=[(0,A((-.80,.30,-.40),36)),(8,A((-.58,-.02,-.81),66)),(13,A((-.58,.05,-.81),66)),(20,A((-.72,.38,-.58),52)),(26,PL),(66,PL),(80,A((-.50,-.10,-.86),46,8,14)),(90,A((-.42,-.50,-.72),52)),(98,A((-.38,-.62,-.68),55)),(114,A((-.4,-.45,-.75),75)),(n,WA['L'])]
    h=curve([k[0] for k in H],[k[1:] for k in H],f); tr=curve([k[0] for k in travel],[k[1] for k in travel],f)
    rz=K+.45+.117; b=K-.95
    GR=[toe(92,.20,rz,-6,-74),toe(98,.20,rz,-6,-74),(105,np.array([.20,.44,b+1.42]),(-12,-50,0)),foot(112,END['R'][0],X+END['R'][1],END['R'][2]),foot(n,END['R'][0],X+END['R'][1],END['R'][2])]
    GL=[foot(94,-.28,b+.31,6),foot(110,-.28,b+.31,6),foot(116,-.32,b+.62,-2,.09,-14),foot(122,END['L'][0],X+END['L'][1],END['L'][2]),foot(n,END['L'][0],X+END['L'][1],END['L'][2])]
    FR=air_feet([(0,(.18,-.80,-.05),(-10,0,0)),(6,(.20,-.74,-.24),(-24,0,0)),(13,(.24,-.62,.20),(-44,0,0)),(20,(.20,-.72,.26),(-56,0,0)),(26,(.17,-.82,.10),(-62,0,0)),(30,(.17,-.83,.07),(-62,0,0)),(66,(.17,-.83,.07),(-62,0,0)),(80,(.19,-.62,.12),(-40,0,0))],GR,f,Wq,h,tr)
    FL=air_feet([(0,(-.18,-.80,-.20),(-6,0,0)),(6,(-.22,-.72,-.36),(-14,0,0)),(13,(-.28,-.70,-.12),(-34,0,0)),(20,(-.25,-.76,.16),(-52,0,0)),(26,(-.21,-.83,.08),(-62,0,0)),(30,(-.21,-.84,.05),(-62,0,0)),(66,(-.21,-.84,.05),(-62,0,0)),(80,(-.24,-.60,-.02),(-30,0,0)),(88,(-.26,-.42,-.38),(-6,0,0))],GL,f,Wq,h,tr)
    o,tr,l=build(n,H,Wq,Cq,Hq,aR,aL,FL,FR,travel); c=np.where(f<26,.03*np.sin(np.pi*np.minimum(f,26)/26),0)
    keep=[i for i in range(n+1) if not 42<=i<63] # 倒れたままの間を21コマ詰める(動けない長さの最長を、前の版の3.7秒に収める)
    return [o[i] for i in keep],c[keep],tr[keep]
PRONE=dict(R=((.59,.48,-.65),70,22,-29,(-11,-2,-3)),L=((-.60,.40,-.69),64,26,49,(-19,5,-22)))
PLANT={'Blowback':{'L':[[20,24,44,49],[51,53,999,999]],'R':[[28,32,38,43],[45,47,999,999]]},'Knockdown':{'L':[[-2,-1,7,12],[17,20,110,116],[119,122,999,999]],'R':[[-2,-1,1,3],[7,9,18,24],[28,31,98,104],[109,112,999,999]]},
    'Falldown':{'L':[[69,73,89,95],[98,101,999,999]],'R':[[65,71,77,83],[88,91,999,999]]}}
KNEE={'Blowback':34,'Knockdown':37,'Falldown':0}
AIR={'Blowback':24,'Knockdown':0,'Falldown':26}
if __name__=='__main__':
    out={}
    for nm,fn in (('Blowback',blow),('Knockdown',knock),('Falldown',fall)):
        print(nm); o,c,s=fn(); out[nm]=dict(plant=PLANT[nm],knee=KNEE[nm],air=AIR[nm],reach=float(s[-1]),frames=o,clear=np.asarray(c).tolist(),travel=s.tolist())
    json.dump(out,open('anim.json','w'))

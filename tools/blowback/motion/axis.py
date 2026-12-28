"""3回目の倒れ方。体を宙で横に寝かせ、頭から足までの軸で回って(きりもみ)、うつ伏せに叩きつけられる。
   HEAD = 倒れた時の頭の向き。0 で画面の左、-90 で敵の側"""
from ragdoll import *
import sys
HEAD=0.
Y=lambda a: R.from_euler('y',a,degrees=True)
def blade_dir(p): r=armq(p,'R'); return (r['Shoulder_R']*r['UpperArm_R']*r['Forearm_R']*r['Hand_R']).apply(U((0,-.02,-1.68)))
def tuck(seeds=((.55,-.35,-.75),(.75,-.2,-.5),(.6,-.6,-.4),(.8,.1,-.5)),hold=.6,to=(.10,-1,.06)):
    """回る間の右腕。ひじを曲げ、剣が脚に沿って足の方を向く"""
    best=None
    for d in seeds:
        for roll in (-60,-20,20,60):
            def g(x):
                p=A(x[:3],x[3]*60,x[4]*60,x[5]*60,x[6:9]*30); b=blade_dir(p)
                return np.r_[(b-U(to))*3,(x[:3]-U(d))*hold,x[4]*.12,x[5]*.35,x[6:9]*.35,(x[3]-1.35)*.4]
            r=least_squares(g,[*U(d),1.4,roll/60,0,0,0,0],bounds=([-1.2]*3+[.5,-1.6,-1.2]+[-1.2]*3,[1.2]*3+[2.0,1.6,1.2]+[1.2]*3))
            if best is None or r.cost<best.cost: best=r
    x=best.x; p=A(x[:3],x[3]*60,x[4]*60,x[5]*60,x[6:9]*30); print('  剣の向き',np.round(blade_dir(p),2),'ひじ%.0f 腕%s'%(x[3]*60,np.round(x[:3],2)),'手首',np.round(x[6:9]*30),'ひねり',np.round(x[4:6]*60)); return p
def axis(tot,left=34.,SL=26,X=1.9,pre=0.):
    """tot 体の軸で回る角度。正は胸が先に上を向く、負は胸が先に下を向く。270か-450で、うつ伏せに着く"""
    sg=np.sign(tot); tot=abs(tot)
    HOLD=3; n=135; f=np.arange(n+1.); K=X-.25; slide=.34
    travel=[(0,0),(HOLD,.07),(SL,K-slide),(SL+4,K-slide*.55),(SL+10,K-slide*.16),(SL+18,K),(98,K),(112,K+.08),(128,X),(n,X)]
    tr=curve([k[0] for k in travel],[k[1] for k in travel],f)
    H=[(0,.90,0),(HOLD,.84,0),(HOLD+6,1.12,0),(HOLD+11,1.20,0),(SL-6,.92,0),(SL,.29,0),(66,.24,0),(80,.42,0),(92,.50,0),(98,.50,0),(108,.60,0),(120,.83,0),(n,*WR['H'])]
    h=curve([k[0] for k in H],[k[1:] for k in H],f)
    S=look((-.02,1,-.10),(.05,-.05,-1)); G=Y(HEAD)
    P=G*look((-1,.02,0),(0,-1,0))
    # 軸の回り: 当たってすぐ速く、床まで速さを保つ。床で残りを転がって、うつ伏せで止まる
    def phi(i):
        # 当たった瞬間は、体が逆へひねられる。その戻りから一気に回る
        if i<=HOLD: return -pre*np.sin(np.pi/2*i/HOLD)
        if i<=SL:
            T=SL-HOLD; u=(i-HOLD)/T; a=.16; g=(u*u/(2*a) if u<a else u-a/2)/(1-a/2); return (tot+pre-left)*g-pre
        t=i-SL; return tot-left*np.exp(-t/4.2)*np.cos(t*.16)
    # 体の軸は、立った向きから左へ倒れる。倒れ切った後は、寝たまま
    lean=curve([0,HOLD,HOLD+4,HOLD+9,HOLD+13,SL-4,SL,SL+4,n],[0,3,38,80,93,96,86,91,89],f)
    ax=G.apply([0,0,1])
    W=[]
    for i in range(n+1):
        T=R.from_rotvec(np.radians(lean[i])*ax); e=min(1,i/12); s0=R.from_rotvec(S.as_rotvec()*(1-e)); base=Y(HEAD*min(1,i/14))
        W.append(T*base*Y(-sg*phi(i))*s0)
    # 起き上がり: 腕で押し上げながら、敵の方へ向き直る
    KW={98:E3((-4,-8,0))}; ups=[(50,P),(64,P),(74,G*look((-.93,.36,-.05),(-.33,-.93,-.12))),(84,look((-.55,.80,-.22),(-.40,-.50,-.77))),(91,look((-.18,.95,-.25),(-.12,-.32,-.94))),(98,KW[98])]
    rv=curve([k[0] for k in ups],[(KW[98].inv()*k[1]).as_rotvec() for k in ups],np.minimum(f,98)); up2=[(98,-4,-8,0),(112,-10,-14,0),(124,-16,-6,0),(n,*WR['W'])]; late=E3(curve([k[0] for k in up2],[k[1:] for k in up2],np.maximum(f,98)))
    Wq=R.concatenate([W[int(i)] if i<50 else KW[98]*R.from_rotvec(rv[int(i)]) if i<98 else late[int(i)] for i in f])
    q=Wq.as_quat(); 
    for i in range(1,n+1):
        if q[i]@q[i-1]<0: q[i]*=-1
    s=GF(q,1.2,axis=0); m=np.clip((f-44)/8,0,1)[:,None]*np.clip((n-f)/6,0,1)[:,None]; Wq=R.from_quat(q*(1-m)+s*m)
    bend=[(0,(-6,6,0)),(HOLD-1,(-10,-46,-8)),(HOLD+2,(-12,-52,-10)),(HOLD+8,(-6,-20,-6)),(SL-6,(-6,-6,4)),(SL,(-6,14,8)),(SL+3,(2,26,3)),(SL+9,(0,-3,0)),(SL+14,(0,3,0)),(64,(0,3,0)),(76,(0,16,0)),(90,(-3,-20,-3)),(98,(-6,-34,-3))]
    bend=curve([k[0] for k in bend],[k[1] for k in bend],np.minimum(f,98))
    CK=[(98,-10,-42,-3),(112,-16,-34,0),(124,-26,-20,2),(n,*WR['C'])]; cl=E3(curve([k[0] for k in CK],[k[1:] for k in CK],np.maximum(f,98)))
    Cq=R.concatenate([Wq[int(i)]*E3(bend[int(i)]) if i<98 else cl[int(i)] for i in f])
    Pw=np.c_[h[:,1],h[:,0],tr]; T2=Wq*R.from_rotvec((Wq.inv()*Cq).as_rotvec()*.5); Pt=Pw+Wq.apply(POS['Torso']); Pc=Pt+T2.apply(POS['Chest'])
    hb=[(0,(-4,6,0)),(HOLD,(-4,-20,0)),(HOLD+7,(18,16,-10)),(SL-3,(22,10,-14)),(SL,(14,-16,-6)),(SL+4,(14,12,0)),(66,(14,4,0)),(80,(0,-14,0)),(90,(0,-20,0)),(98,(4,-14,0))]
    hb=curve([k[0] for k in hb],[k[1] for k in hb],np.minimum(f,98)); HK=[(98,-6,-56,-4),(106,-2,-14,0),(n,*WR['Hd'])]; hl=E3(curve([k[0] for k in HK],[k[1:] for k in HK],np.maximum(f,98)))
    Hs=R.concatenate([Cq[int(i)]*E3(hb[int(i)]) if i<98 else hl[int(i)] for i in f])
    PR=A(PRONE['R'][0],*PRONE['R'][1:]); PL=A(PRONE['L'][0],*PRONE['L'][1:]); TK=tuck() if sg<0 else tuck(((.12,-.5,-.85),(.3,-.55,-.75),(.2,-.2,-.95)),1.6,(.16,-1,-.05))
    # 右腕は剣を脚に沿わせ、左腕は回りに置いていかれて、背中の側へ流れて開く
    aR=[(0,A((.72,-.35,-.60),40)),(HOLD+7,TK),(SL-6,TK),(SL+1,A((.74,.46,-.30),*PRONE['R'][1:])),(SL+7,PR),(66,PR),(80,A((.55,-.10,-.85),46,8,-10)),(90,A((.52,-.60,-.55),40)),(98,A((.50,-.80,-.25),35)),(113,A((.6,-.62,-.45),48)),(n,WA['R'])]
    aL=[(0,A((-.62,-.30,-.72),54)),(HOLD+2,A((-.50,-.20,-.84),40)),(HOLD+9,A((-.62,.72,-.22),52,26,30)),(SL-8,A((-.40,.88,-.22),58,26,40)),(SL,A((-.46,.80,-.36),62,26,46)),(SL+8,PL),(66,PL),(80,A((-.50,-.10,-.86),46,8,14)),(90,A((-.42,-.50,-.72),52)),(98,A((-.38,-.62,-.68),55)),(114,A((-.4,-.45,-.75),75)),(n,WA['L'])]
    if sg>0: aL=aL[:2]+[(HOLD+9,A((-.86,.10,-.10),44)),(SL-5,A((-.86,.34,.10),40)),(SL+2,A((-.80,.44,-.10),46,26,30)),(SL+7,PL)]+aL[6:]
    arms={s:curve([k[0] for k in ks],[k[1] for k in ks],f) for s,ks in (('R',aR),('L',aL))}
    arms['R']=clear_blade(arms['R'],Pc,Cq,SL-9 if sg<0 else SL-13,SL+18,(60,78),flat=SL-3)
    rz=K+.45+.117; b=K-.95
    GR=[toe(92,.20,rz,-6,-74),toe(98,.20,rz,-6,-74),(105,np.array([.20,.44,b+1.42]),(-12,-50,0)),foot(112,END['R'][0],X+END['R'][1],END['R'][2]),foot(n,END['R'][0],X+END['R'][1],END['R'][2])]
    GL=[foot(94,-.28,b+.31,6),foot(110,-.28,b+.31,6),foot(116,-.32,b+.62,-2,.09,-14),foot(122,END['L'][0],X+END['L'][1],END['L'][2]),foot(n,END['L'][0],X+END['L'][1],END['L'][2])]
    # 脚は力が抜け、左右ばらばらに開いて、体の回りに遅れる
    FR=air_feet([(0,(.17,-.76,-.18),(-8,0,0)),(HOLD+2,(.18,-.66,-.40),(-20,0,0)),(HOLD+9,(.27,-.74,.22),(-46,0,0)),(SL-5,(.24,-.70,.30),(-50,0,0)),(SL+3,(.22,-.74,.30),(-56,0,0)),(SL+9,(.20,-.80,.10),(-60,0,0)),(66,(.20,-.80,.10),(-60,0,0)),(78,(.20,-.60,.02),(-44,0,0))],GR,f,Wq,h,tr)
    FL=air_feet([(0,(-.18,-.74,-.26),(-4,0,0)),(HOLD+2,(-.22,-.72,-.42),(-10,0,0)),(HOLD+9,(-.32,-.78,-.10),(-34,0,0)),(SL-5,(-.34,-.76,-.16),(-30,0,0)),(SL+3,(-.30,-.70,.28),(-50,0,0)),(SL+9,(-.27,-.72,.16),(-58,0,0)),(66,(-.27,-.72,.16),(-58,0,0)),(78,(-.24,-.60,-.06),(-34,0,0)),(87,(-.26,-.44,-.36),(-8,0,0))],GL,f,Wq,h,tr)
    o,_,l=build(n,H,Wq,Cq,Hs,arms['R'],arms['L'],FL,FR,travel)
    c=curve([0,HOLD,HOLD+4,SL-3,SL,SL+4,SL+8,SL+10,SL+12,n],[0,0,.03,.02,0,.11,0,.024,0,0],f)
    a,z=45,66; keep=[i for i in range(n+1) if not a<=i<z]; cut=z-a
    plant={'L':[[90-cut,94-cut,110-cut,116-cut],[119-cut,122-cut,999,999]],'R':[[86-cut,92-cut,98-cut,104-cut],[109-cut,112-cut,999,999]]}
    return dict(frames=[o[i] for i in keep],clear=c[keep].tolist(),travel=tr[keep].tolist(),reach=X,air=SL,knee=0,plant=plant,slam=SL),l
if __name__=='__main__':
    D=json.load(open('anim.json'))
    for k,t in (('C',(270,34.,23,1.9,50.)),('D',(-450,20.))):
        if len(sys.argv)>1 and k not in sys.argv[1]: continue
        print('案',k); d,l=axis(*t); print('  届かない',l); D['Falldown']=d; json.dump(D,open('anim_%s.json'%k,'w'))

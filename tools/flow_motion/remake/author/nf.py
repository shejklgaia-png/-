"""残りの技の間の動き。了承済みの決めポーズ(ktab.pkl)の間をつなぐ。使い方: nf.py 出力名 技…  環境変数 DRAFT=1 で速い確認
部品: 前の技の止め → つなぎ(link) → 振りかぶり → 振り(inn) → 当たり → 振り抜き(out_) → 止め → 戻り(back)"""
import os; os.environ.setdefault('NECK','115'); os.environ.setdefault('HTURN','125')
from kp import *
import flow as FL
KT=pk.load(open('../out/kf/ktab.pkl','rb')); FEET={}
KT['K']=dict(p=EKA,e=pk.load(open('../out/r2.pkl','rb'))['FLOW_1'][2]['e'][72],kw=dict(LG=0.),oa=90,od=11)
KT['LRX']=dict(p=LRX,e=None,kw=dict(LG=.25),oa=90,od=11); KT['hit']=dict(p=HITA,e=None,kw=dict(LG=.41),oa=90,od=11)
KP_=lambda k:KT[k]['p']
def pw(n,pts):
    """(コマ,値)の並びを、なめらかにつなぐ"""
    f=np.arange(n+1.); y=np.full(n+1,float(pts[0][1]))
    for (a,u),(b,v) in zip(pts,pts[1:]): x=np.clip((f-a)/max(b-a,1e-6),0,1); y=np.where(f>=a,u+(v-u)*x*x*(3-2*x),y)
    return y
mx=lambda a,b,s:tuple(np.asarray(a,float)*(1-s)+np.asarray(b,float)*s)
def md(a,b,s,**q):
    """2つの形の間。W/C/g/d は個別に差し替えられる"""
    return shift((mx(a[0],b[0],s),mx(a[1],b[1],s),mx(a[2],b[2],s),mx(a[3],b[3],s),q.pop('d',a[4]),tuple(mx(x,y,s) for x,y in zip(a[5],b[5]))),**q)
def larm(C,d,e,up=.17,side=-.17,ext=.985):
    """左腕を伸ばして流す時の握り(胸から見た)"""
    return handL((None,None,C,None,d,None),e,0.,TS,ext=ext,lift=tuple(e*up+np.cross(V(*d),e)*side))
def rarm(C,d,e,oa=90,od=8):
    C_=R.from_euler('YXZ',C,degrees=True); D=V(*d); return grab(C_,unit(D*1.88+off(d,e,oa,od)),D,e,TS)
CL2={}; KL=float(os.environ.get('KL','.6'))
def inn(h,a,b,th,out=None,prog=((8.2,.17,.21),(6.2,.36,.44),(4.5,.535,.62),(3.,.70,.77),(1.6,.85,.88)),ph=(None,None,165,134,72),gs=None,up=0):
    """振り: 体が先に回り、剣は手前に残ってから一気に回る。prog=(当たりの何コマ前, 胸の進み, 腰の進み)  ph=斬る面の上の位置"""
    o=[]
    for i,((t,c,w),p) in enumerate(zip(prog,ph)):
        d=PLN(p,th) if np.isscalar(p) else p; g=gs[i] if gs else mx(a[3],b[3],c); o.append(P(h-t,shift(a,W=mx(a[0],b[0],w),w=tuple(np.array(mx(a[1],b[1],w))+(up*(0,.35,.8,1,.7)[i],0)),C=mx(a[2],b[2],c),g=g,d=d,feet=tuple(mx(x,y,w) for x,y in zip(a[5],b[5])))))
    return o+[P(h,b)]
def solve2(name):
    """1つの技を解く"""
    s=CL2[name]; n=s['total']; ks=s['keys']; f=np.arange(n+1.); c0=s['cancel']; ch=s['ch']; hits=s['hits']
    M.GR,M.GL=np.array([.168,-.058,0]),np.array([-.168,-.058,0]); M.HITS[:]=s.get('pins',hits); M.SMB,M.SMD=s.get('sm',(.6,.8)); M.LAG.update(dict(W=0.,w=0.,C=0.)); M.NECK,M.HTURN=s.get('neck',(115.,125.)); M.LOWAT=s.get('low',{}); M.HIGH=s.get('high',.30); M.TWK=1.; M.RATE=float(os.environ.get("RT","2.5"))
    M.LEFTP=(1-pw(n,ch['HR']),np.radians(pw(n,ch['AZV'])),pw(n,ch['LG'])); M.HOLDPHI=None; M.LOCK=None; M.PHIFIX=s['fix']; M.RETPHI=(c0,s['length'],FL.EA) if s.get('ret',1) else None
    L=pw(n,ch['L']) if 'L' in ch else np.zeros(n+1); fore=None
    for k in range(3 if not os.environ.get('FAST') else 1):
        c=build(ks,n,s['e0'],FL.EI if s.get('ret',1) else s.get('e1'),[],fore,None)
        for a in ('H','HR','LG','SL','LL','PWM','SGM','WL','KEEP','FP'):
            if a in ch: c[a]=pw(n,ch[a])
        c['AZV']=np.radians(pw(n,ch['AZV'])); FA=os.environ.get('FA','')
        if FA: a_,b_=map(int,FA.split(',')); c['AZV'][a_:b_+1]=np.nan
        c['OFA']=(pw(n,ch['OA']),pw(n,ch['OD'])); c['PINS']=[c0]; c['SMOV']=.6
        if k<2 and not os.environ.get('FAST'):
            F,Y,_=solve(c,L,[0,c0],light=True); F=F if fore is None else F+fore[0]; Y=Y if fore is None else Y+fore[1]; fore=(unit(GF(F,1.5,axis=0,mode='nearest')),unit(GF(Y,1.5,axis=0,mode='nearest')))
    if 'S' in s: c['S']=s['S'](c)
    r,i=solve(c,L,[0,c0]); c['L_']=L; c['cancel']=c0; return name,r,i,c
A0,ID=FL.A0,FL.ID
AIR_L,AIR_R=FL.AIR_L,FL.AIR_R
def back(c,end,mids):
    """止めで終わる時の戻り。36コマで空中の構え、さらに44コマで着地"""
    n=36; o=[]
    for u,d,g in mids:
        s=u*u*(3-2*u); o.append(P(c+n*u,(mx(end[0],A0[0],s),mx(end[1],A0[1],s),mx(end[2],A0[2],s),g,d,tuple(mx(a,b,s) for a,b in zip(end[5],A0[5])))))
    return o+[P(c+n,A0),P(c+n+18,shift(ID,w=(-.24,0),W=(-32,-8,0),C=(-60,-20,5),d=(158,-13))),P(c+n+44,ID)]
RETL=FL.RETK      # 左下の止めから
RETLU=[(.14,(-118,34),(-.70,.10,-.36)),(.27,(-72,32),(-.52,.12,-.50)),(.39,(-25,32),(-.33,.12,-.60))]+FL.RETK[3:]   # 左上の止めから
def hands_L(h,c,z,lg0=0.,LG0=.33,LGH=.41,rel=(1,3.4)):
    """左手で流す技の持ち方: 前の技の止め(左手だけ) → 左手が柄の下へ滑り、右手がつばに付いて握る → 当たり → 右手が離れ、左手がつばの近くへ寄る → 戻りで握り直す"""
    n=c+80; return dict(H=[(0,1),(n,1)],HR=[(0,0),(z-7,0),(z,1),(h+rel[0],1),(h+rel[1],0),(c+18,0),(c+25,1)],
      LG=[(0,lg0),(z-5,LG0),(h-9,LG0),(h-.5,LGH),(h+1.1,LGH),(h+5.7,0),(c+4,0),(c+14,.25)],SL=[(0,TS),(c+20,TS),(c+60,0)],
      LL=[(0,1),(4,0),(h+3,0),(h+6,1),(c+5,1),(c+14,0)],L=[(h-4,0),(h-1,1),(h+1,1),(h+2,0)],
      PWM=[(0,1),(3,.3),(z+4,.3),(z+9,1),(h-8,1),(h-4,9),(c,9),(c+6,1)],SGM=[(0,1),(h-8,1),(h-4,5),(c,5),(c+6,1)],WL=[(c+1,1),(c+3,.08)],AZV=[(0,205),(c+40,205),(c+76,217)],FP=[(h-1,0),(h,1),(h+11,1),(h+29,0)])
def U(p):
    x=KT['K']['p']; a,b,z=KP_('u0'),KP_('u1'),KP_('u2'); h=41; c=69; n=22
    F_=lambda u:md(x,a,u)[5]
    lk=[P(4,((66,-32,0),(.05,-.12),(84,-30,-18),(-.72,.10,-.30),(-138,6),F_(.12))),
        P(8,((36,-24,0),(.10,-.06),(44,-18,-8),(-.46,.44,-.42),(-140,34),F_(.35))),
        P(12,((-10,-14,0),(.14,.0),(-14,-4,-2),(.02,.52,-.32),(-150,60),F_(.6))),
        P(16,((-56,-20,2),(.08,.03),(-86,-6,2),(.22,.40,-.33),(-138,36),F_(.8))),
        P(19.5,((-84,-30,3),(.02,.03),(-134,-15,3),(.21,.18,-.37),(-114,6),F_(.95)))]
    ks=[P(0,x)]+lk+[P(n,a),P(h-10.5,shift(a,W=(-96,-35,3),C=(-158,-21,4),w=(-.04,.02)))]
    ks+=inn(h,a,b,-38,prog=((8.2,.14,.21),(6.2,.27,.44),(4.5,.43,.62),(3.,.58,.77),(1.6,.78,.88)),ph=((-116,-14),(-150,-20),PLN(165,-40),PLN(134,float(os.environ.get('T1','-26'))),PLN(72,float(os.environ.get('T2','-28')))),
      gs=[(.20,.06,-.37),(.24,.06,-.33),(.32,.10,-.33),(.40,.16,-.34),(.52,.30,-.29)],up=float(os.environ.get('UP','.07')))
    mdl=lambda s,g,d,dc=0:P(h+s*9,shift(md(b,z,s),g=g,d=d,C=tuple(np.array(mx(b[2],z[2],s))+(dc,0,0))))
    ks+=[mdl(1/9,(.53,.51,-.42),PLN(-24,-42),8),mdl(2.2/9,(.28,.47,-.72),PLN(-50,-43),16),mdl(3.6/9,(-.12,.39,-.76),PLN(-75,-44),17),mdl(5.2/9,(-.49,.28,-.55),(-100,44),11),mdl(7/9,(-.71,.20,-.33),(-123,40),5)]
    ks+=[P(h+10,z),P(h+17,shift(z,W=(70,10,0),C=(88,16,-7),d=(-141,33))),P(c,z)]+back(c,z,RETLU)
    CL2[f'FLOW_U_{p}']=dict(keys=ks,total=c+80,length=c+36,cancel=c,hits=[h],pins=[h-3,h,h+5,h+10],low={h+a:v for a,v in ((-6,.40),(-5,.46),(-4,.52),(-3,.54),(-2,.54),(-1,.54))} if os.environ.get('LA','1')=='1' else {},e0=KT[p]['e'],fix=[(n,c,h,KT['u1']['e'])],
      ch=dict(hands_L(h,c,12),KEEP=[(0,0),(3,KL),(n-4,KL),(n,2.5),(h-10,2.5),(h-7,0),(h-3,0),(h-1,2.5),(h+4,2.5),(h+8,0)],OA=[(0,KT['u1']['oa'])],OD=[(0,KT['u1']['od'])]))
U('K')
def rep(n,r,i,c):
    import resid
    FL.CL.setdefault(n,(0,dict(length=c['cancel']+36))); s=CL2[n]
    print('傾け%.0f度'%max(q['om'] for q in i),'体との重なり',resid.resid(n,r,i,c)); FL.CL[n]=(0,dict(length=s['length'],cancel=s['cancel'],hits=s['hits'])); FL.report({n:(r,i,c)})
if __name__=='__main__':
    out,names=sys.argv[1],sys.argv[2:]; o={}
    for n,r,i,c in pmap(solve2,names) if len(names)>1 else map(solve2,names): o[n]=(r,i,c); rep(n,r,i,c)
    pk.dump(o,open(f'../out/{out}.pkl','wb'))

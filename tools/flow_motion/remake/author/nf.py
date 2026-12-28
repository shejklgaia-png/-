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
    M.LEFTP=(1-pw(n,ch['HR']),np.radians(pw(n,ch['AZV'])),pw(n,ch['LG'])); M.LPOM=s.get('lpom',0.); M.POMR=pw(n,ch['HR'])*(1-pw(n,ch['H'])); M.HOLDPHI=None; M.LOCK=None; M.PHIFIX=s['fix']; M.RETPHI=(c0,s['length'],FL.EA) if s.get('ret',1) else None
    L=pw(n,ch['L']) if 'L' in ch else np.zeros(n+1); fore=None; M.FOREL=None; fl=0
    for k in range(3 if not os.environ.get('FAST') else 1):
        c=build(ks,n,s['e0'],FL.EI if s.get('ret',1) else s.get('e1'),[],fore,None)
        for a in ('H','HR','HG','HRG','LG','SL','LL','PWM','SGM','WL','KEEP','FP'):
            if a in ch: c[a]=pw(n,ch[a])
        c['AZV']=np.radians(pw(n,ch['AZV'])); FA=s.get('free',os.environ.get('FA',''))
        if FA: a_,b_=map(int,FA.split(',')); c['AZV'][a_:b_+1]=np.nan
        c['OFA']=(pw(n,ch['OA']),pw(n,ch['OD'])); c['PINS']=[c0]; c['SMOV']=.6
        if k<2 and not os.environ.get('FAST'):
            F,Y,_=solve(c,L,[0,c0],light=True); F=F if fore is None else F+fore[0]; Y=Y if fore is None else Y+fore[1]; fore=(unit(GF(F,1.5,axis=0,mode='nearest')),unit(GF(Y,1.5,axis=0,mode='nearest'))); fl=fl+M.FL_OUT; M.FOREL=unit(GF(fl,1.5,axis=0,mode='nearest')) if s.get('lpom') else None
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
GU=float(os.environ.get('GU','.04'))
def U(p):
    x=KT['K']['p']; a,b,z=KP_('u0'),KP_('u1'),KP_('u2'); h=41; c=69; n=22
    F_=lambda u:md(x,a,u)[5]
    lk=[P(4,((66,-32,0),(.05,-.12),(84,-30,-18),(-.72,.10,-.30),(-138,6),F_(.12))),
        P(8,((36,-24,0),(.10,-.06),(44,-18,-8),(-.46,.44,-.42),(-140,34),F_(.35))),
        P(12,((-10,-14,0),(.14,.0),(-14,-4,-2),(.02,.52,-.32),(-150,60),F_(.6))),
        P(16,((-56,-20,2),(.08,.03),(-86,-6,2),(.22,.40,-.33),(-138,36),F_(.8))),
        P(19.5,((-84,-30,3),(.02,.03),(-134,-15,3),(.21,.18,-.37),(-114,6),F_(.95)))]
    ks=[P(0,x)]+lk+[P(n,a),P(h-10.5,shift(a,W=(-96,-35,3),C=(-158,-21,4),w=(-.04,.02)))]
    ks+=inn(h,a,b,-38,prog=((8.2,.14,.21),(6.2,.27,.44),(4.5,.43,.62),(3.,.58,.77),(1.6,.78,.88)),ph=((-116,-14),(-150,-20),PLN(165,-40),PLN(134,float(os.environ.get('T1','-18'))),PLN(72,float(os.environ.get('T2','-18')))),
      gs=[(.20,.06,-.37),(.24,.06+GU*.3,-.33),(.32,.10+GU*.7,-.33),(.40,.16+GU,-.34),(.52,.30+GU*.7,-.29)],up=float(os.environ.get('UP','.07')))
    mdl=lambda s,g,d,dc=0:P(h+s*9,shift(md(b,z,s),g=g,d=d,C=tuple(np.array(mx(b[2],z[2],s))+(dc,0,0))))
    ks+=[mdl(1/9,(.53,.51,-.42),PLN(-24,-42),8),mdl(2.2/9,(.28,.47,-.72),PLN(-50,-43),16),mdl(3.6/9,(-.12,.39,-.76),PLN(-75,-44),17),mdl(5.2/9,(-.49,.28,-.55),(-100,44),11),mdl(7/9,(-.71,.20,-.33),(-123,40),5)]
    ks+=[P(h+10,z),P(h+17,shift(z,W=(70,10,0),C=(88,16,-7),d=(-141,33))),P(c,z)]+back(c,z,RETLU)
    CL2[f'FLOW_U_{p}']=dict(keys=ks,total=c+80,length=c+36,cancel=c,hits=[h],pins=[h-3,h,h+5,h+10],low={h+a:v+float(os.environ.get('LU','.14')) for a,v in ((-6,.40),(-5,.46),(-4,.52),(-3,.54),(-2,.54),(-1,.54))} if os.environ.get('LA','1')=='1' else {},e0=KT[p]['e'],fix=[(n,c,h,KT['u1']['e'])],
      ch=dict(hands_L(h,c,12),KEEP=[(0,0),(3,KL),(n-4,KL),(n,2.5),(h-10,2.5),(h-7,0),(h-3,0),(h-1,2.5),(h+4,2.5),(h+8,0)],OA=[(0,KT['u1']['oa'])],OD=[(0,KT['u1']['od'])]))
def FIX(*z): return list(z)
def S_whirl(a,b,g):
    """a〜b コマの間に、体ごと1回転(g=1 左回り, -1 右回り)。胸の速さを前後とつなぐ"""
    def f(c):
        C=np.degrees(np.unwrap(np.radians(c['C'][:,0]))); D=C[b]+360*g-C[a]; T=b-a; va=(C[a+1]-C[a-1])/2*T; vb=(C[b+1]-C[b-1])/2*T; x=np.arange(len(C),dtype=float); u=np.clip((x-a)/T,0,1)
        N=C[a]+va*(u**3-2*u*u+u)+D*(3*u*u-2*u**3)+vb*(u**3-u*u); S=np.where(x<=a,0,np.where(x>=b,360.*g,N-C)); S=GF(S,1.5,mode='nearest'); S[:max(0,a-5)]=0; S[0]=0; S[b+6:]=360.*g; return S
    return f
def world_d(ks,n,S,marks):
    """回転の間の刃先: 地面から見た向き(時刻,方位,仰角)で書いて、回転の分を引いた鍵に直す。回っている間も剣が止まらない"""
    f=np.arange(n+1.); s=S({'C':channel(ks,'C',f,0.)}); t_=[k['t'] for k in ks]; o=[]
    for t,az,el in marks: o.append(dict(ks[int(np.argmin(np.abs(np.array(t_)-t)))],t=t,d=(az+float(np.interp(t,f,s)),el)))
    for x in o:
        for y in ('W','w','C','g','L','R'): x[y]=tuple(np.array([np.interp(x['t'],t_,[k[y][i] for k in ks]) for i in range(len(ks[0][y]))])) if y not in ('W','C','w','g') else tuple(PC(t_,np.array([k[y] for k in ks],float))(x['t']))
    a,b=marks[0][0],marks[-1][0]; return [k for k in ks if k['t']<a-.01]+o+[k for k in ks if k['t']>b+.01]
KR=float(os.environ.get('KR','.6'))
def SR(p):
    """右2連: 左の振りかぶり r0 → 右下へ r1 → 右手で流して r2、そのまま右へ1回転 → r3 → 右上へ r4 → 右上で止め r5"""
    x=KP_('K'); r0,r1,r2,r3,r4,r5=[KP_('r%d'%i) for i in range(6)]; h,h2,c,n=26,52,74,12; F_=lambda u:md(x,r0,u)[5]
    lk=[P(4,((86,-30,0),(.05,-.10),(108,-26,-18),(-.66,.02,-.34),(-158,-4),F_(.2))),P(8,((92,-14,-1),(.12,.02),(126,-4,-10),(-.40,.20,-.40),(172,2),F_(.6)))]
    ks=[P(0,x)]+lk+[P(n,r0),P(h-9.5,shift(r0,W=(97,-2,-3),C=(140,15,-1),w=(.15,.11)))]
    ks+=inn(h,r0,r1,135,prog=((7.6,.17,.24),(5.8,.34,.46),(4.2,.52,.64),(2.8,.69,.79),(1.5,.85,.89)),ph=((134,4),(162,10),PLN(158,135),PLN(124,135),PLN(66,135)))
    q=lambda s,dc,g,d:P(h+s,shift(md(r1,r2,s/5),C=tuple(np.array(mx(r1[2],r2[2],s/5))+(dc,0,0)),g=g,d=d))
    ks+=[q(1,-3,(.36,.08,-.53),PLN(-16,135)),q(2,-6,(.42,.03,-.52),PLN(-34,135)),q(3.4,-5,(.48,.0,-.48),PLN(-54,135)),P(h+5,shift(r2,w=(.13,-.14)))]
    ks+=[P(h+9,((-38,-40,2),(.24,-.10),(-34,-36,10),(.42,.02,-.46),(30,-30),md(r2,r3,.35)[5])),P(h+13.5,((-20,-38,2),(.29,-.05),(0,-37,11),(.24,.12,-.52),(-38,-26),md(r2,r3,.7)[5])),P(h2-6.5,shift(r3,d=(-122,-22),C=(28,-35,11))),P(h2-4.4,shift(r3,feet=md(r3,r4,.3)[5]))]
    ks+=inn(h2,shift(r3,feet=md(r3,r4,.3)[5]),r4,210,prog=((3.2,.32,.35),(2.1,.60,.62),(1.05,.83,.84)),ph=(PLN(126,210),PLN(90,210),PLN(44,210)))
    z=r5; mdl=lambda s,d,dc=0:P(h2+s,shift(md(r4,z,s/9),d=d,C=tuple(np.array(mx(r4[2],z[2],s/9))+(dc,0,0))))
    ks+=[mdl(1,PLN(-26,218),-2),mdl(2.2,PLN(-52,222),-4),mdl(3.6,PLN(-75,224),-6),mdl(5.2,(100,44),-6),mdl(7,(123,40),-4),P(h2+10,z),P(h2+15,shift(z,W=(-70,10,0),C=(-92,16,7),d=(141,33))),P(c,z)]+back(c,z,[(.30,(146,32),(.62,.18,-.34)),(.60,(154,16),(.40,.12,-.38)),(.82,(158,0),(.28,.09,-.35))])
    SW_=S_whirl(h+4,h2-5,-1); ks=lift(ks,h,.11,12,12.); ks=world_d(ks,c+80,SW_,[(h+t,a,e) for t,a,e in ((7,98,-19),(9.5,121,-18),(12,146,-18),(14.5,171,-17),(17,196,-17),(19.5,216,-18))])
    CL2[f'FLOW_SR_{p}']=dict(keys=ks,total=c+80,length=c+36,cancel=c,hits=[h,h2],pins=[h-3,h,h+5,h2-3,h2,h2+5,h2+10],e0=KT[p]['e'],fix=[(n,h+3,h,KT['r1']['e']),(h2-5,c,h2,KT['r4']['e'])],S=SW_,low={**{h+a:v for a,v in ((2,.50),(3,.60),(4,.60),(5,.58),(6,.57),(7,.57),(8,.57),(10,.57),(12,.58),(14,.59))},**{h2+a:.68 for a in range(-9,0)}},
      ch=dict(H=[(0,1),(h+1,1),(h+8,0),(h2-15,0),(h2-4.5,1),(h2+1,1),(h2+10,0),(c+8,0),(c+20,1)],HR=[(0,0),(4,0),(10.5,1)],HG=[(0,1),(h+1,1),(h+3,0),(h2-9,0),(h2-4.5,1),(h2+1,1),(h2+3,0),(c+10,0),(c+20,1)],LG=[(0,0),(8,.14),(h-9,.14),(h-1,.35),(h+3,.36),(h2-8,.2),(h2-1,.30),(h2+4,.36),(c+4,.36),(c+18,.25)],SL=[(0,TS),(c+20,TS),(c+60,0)],LL=[(0,1),(4,0)],
        L=[(h-4,0),(h-1,1),(h+6,1),(h+10,0),(h2-3.5,0),(h2-1,1),(c+2,1),(c+7,0)],PWM=[(0,1),(3,.3),(8,.3),(n,1),(h-8,1),(h-4,9),(h+5,9),(h+9,1),(h2-8,1),(h2-4,9),(c,9),(c+6,1)],SGM=[(0,1),(h-8,1),(h-4,5),(h+5,5),(h+9,1),(h2-8,1),(h2-4,5),(c,5),(c+6,1)],
        KEEP=[(0,0),(3,KL),(n-3,KL),(n,2.5),(h-9,2.5),(h-6,0),(h-3,0),(h-1,2.5),(h+4,2.5),(h+8,KL),(h2-7,KL),(h2-1,2.5),(h2+4,2.5),(h2+8,KR),(c+30,KR),(c+44,0)],AZV=[(0,205),(n,137.5),(h-8,137.5),(h-1,201),(h+4,201),(h2-7,105),(c+20,105),(c+50,217)],OA=[(h,KT['r1']['oa']),(h+1,KT['r1']['oa']),(h+5,45),(h2+1,45),(h2+6,20)],OD=[(h+1,4.4),(h+5,11),(h2-6,11),(h2-1,8),(h2+1,8),(h2+6,10)],FP=[(h-1,0),(h,1),(h2-16,1),(h2-8,0),(h2-1,0),(h2,1),(h2+11,1),(h2+29,0)]))
def lift(ks,h,up,el,n=9.):
    """当たりの後だけ、体を up(m) 浮かせ、剣の通り道を el(度) 寝かせる。ゲームが沈めた体が戻り切る前に、剣先が床へ近づくのを防ぐ"""
    o=[]
    for k in ks:
        u=max(0,min(1,(k['t']-h)/n)); b=np.sin(np.pi*u)
        o.append(dict(k,w=(k['w'][0]+up*b,k['w'][1]),d=(k['d'][0],k['d'][1]+(el*b if k['d'][1]<0 else 0))) if 0<u<1 else k)
    return o
def after_L(b,z,h):
    """左上へ斬り上げた後: 柄を前へ押し出し、胸を先に左へ回して、左手だけで左上へ流して止める"""
    mdl=lambda s,g,d,dc=0:P(h+s*9,shift(md(b,z,s),g=g,d=d,C=tuple(np.array(mx(b[2],z[2],s))+(dc,0,0))))
    return [mdl(1/9,(.53,.51,-.42),PLN(-24,-42),8),mdl(2.2/9,(.28,.47,-.72),PLN(-50,-43),16),mdl(3.6/9,(-.12,.39,-.76),PLN(-75,-44),17),mdl(5.2/9,(-.49,.28,-.55),(-100,44),11),mdl(7/9,(-.71,.20,-.33),(-123,40),5),P(h+10,z),P(h+17,shift(z,W=(70,10,0),C=(88,16,-7),d=(-141,33)))]
def over_K(x,a,n):
    """左の止めから: 剣はその場に残し、体が右へ回りながら柄を頭の上へ上げて、背中側へ下ろす"""
    F_=lambda u:md(x,a,u)[5]; q=n/22.; W1,C1=a[0],a[2]
    return [P(4*q,((66,-32,0),(.05,-.12),(84,-30,-18),(-.72,.10,-.30),(-138,6),F_(.12))),P(8*q,((36,-24,0),(.10,-.06),(44,-18,-8),(-.46,.44,-.42),(-140,34),F_(.35))),
        P(12*q,((-10,-14,0),(.14,.0),(-14,-4,-2),(.02,.52,-.32),(-150,60),F_(.6))),P(16*q,((-56,-20,2),(.08,.03),(-86,-6,2),(.22,.40,-.33),(-138,36),F_(.8))),P(19.5*q,((W1[0]*.9,-20,3),(.05,.05),(C1[0]*.87,-6,3),(.21,.24,-.36),(-114,6),F_(.95)))]
VS=os.environ.get('VS','B')
def SL(p):
    """左2連: 1撃目は基本の振り。左手で流しながら左へ1回転し、2撃目は右下から左上へ斬り上げる"""
    x=KP_('K'); a,b,mid=FL.LRX,FL.HITA,FL.MIDA; s3,u1,z=KP_('s3'),KP_('u1'),KP_('u2'); h,h2,c,n=38,64,86,20
    a2=shift(a,W=(-105,-2,3),C=(-178,8,6),d=(-90,0),w=(.15,.11)); ks=[P(0,x)]+over_K(x,a,n)+[P(n,a),P(h-10.5,a2)]+[dict(k,w=(k['w'][0]+.11*max(0,min(1,(k['t']-h)/5)),k['w'][1])) for k in FL.cutL(h) if k['t']<h+6]
    ks+=[P(h+9,((36,-40,-2),(.24,-.10),(34,-36,-10),dict(A=(-.44,.02,-.46),B=(-.58,-.10,-.36),C=(-.50,-.04,-.42))[VS],(-98,-30),md(mid,s3,.35)[5])),P(h+13.5,((16,-38,-2),(.29,-.05),(-6,-34,-6),dict(A=(-.12,.12,-.56),B=(-.24,-.04,-.70),C=(-.18,.04,-.64))[VS],(-140,-28),md(mid,s3,.7)[5])),P(h2-6.5,shift(s3,d=(130,-20),C=(-50,-25,-4))),P(h2-4.4,shift(s3,feet=md(s3,u1,.3)[5]))]
    ks+=inn(h2,shift(s3,feet=md(s3,u1,.3)[5]),u1,-38,prog=((3.2,.32,.35),(2.1,.60,.62),(1.05,.83,.84)),ph=(PLN(122,-17),PLN(86,-18),PLN(42,-32)),gs=[(.42,.14,-.38),(.50,.28,-.34),(.58,.39,-.27)],up=0)
    ks+=after_L(u1,z,h2)+[P(c,z)]+back(c,z,RETLU); S=S_whirl(h+4,h2-5,1); ks=lift(ks,h,.12,12,12.)
    ks=world_d(ks,c+80,S,[(h+t,-a_,e) for t,a_,e in ((6.5,100,-18),(9.5,128,-17),(12,151,-16),(14.5,175,-16),(17,198,-16),(19.5,217,-17))])
    CL2[f'FLOW_SL_{p}']=dict(keys=ks,total=c+80,length=c+36,cancel=c,hits=[h,h2],pins=[h-3,h,h+5,h2-3,h2,h2+5,h2+10],e0=KT[p]['e'],fix=[(n,h+6,h,EHIT),(h2-5,c,h2,KT['u1']['e'])],S=S,lpom=4.,low={**{h+a:v for a,v in ((2,.50),(3,.60),(4,.60),(5,.58),(6,.57),(7,.57),(8,.57),(10,.57),(12,.58),(14,.59))},**{h2+a:.68 for a in range(-9,0)}},
      ch=dict(H=[(0,1),(c,1)],HR=[(0,0),(5,0),(12,1),(h+1,1),(h+3.4,0),(h2-15,0),(h2-5,1),(h2+1,1),(h2+3.4,0),(c+18,0),(c+25,1)],HRG=[(0,0),(5,0),(12,1),(h+1,1),(h+3,0),(h2-9,0),(h2-5,1),(h2+1,1),(h2+3,0),(c+18,0),(c+25,1)],
        LG=[(0,0),(7,.25),(h-9,.25),(h-.5,.41),(h+1.1,.41),*dict(A=[(h+5.7,0),(h+7.5,0),(h+14,.32)],B=[(h+14,.41)],C=[(h+5.7,.2),(h+12,.36)])[VS],(h2-4,.32),(h2-.5,.41),(h2+1.1,.41),(h2+5.7,0),(c+4,0),(c+14,.25)],SL=[(0,TS),(c+20,TS),(c+60,0)],LL=[(0,1),(4,0),(h+3,0),(h+6,1),(h+9,0),(h2+3,0),(h2+6,1),(c+5,1),(c+14,0)],
        L=[(h-4,0),(h-1,1),(h+1,1),(h+2,0),(h2-3.5,0),(h2-1,1),(h2+1,1),(h2+2,0)],PWM=[(0,1),(3,.3),(16,.3),(21,1),(h-8,1),(h-4,9),(h+6,9),(h+10,1),(h2-8,1),(h2-4,9),(c,9),(c+6,1)],SGM=[(0,1),(h-8,1),(h-4,5),(h+6,5),(h+10,1),(h2-8,1),(h2-4,5),(c,5),(c+6,1)],WL=[(c+1,1),(c+3,.08)],
        KEEP=[(0,0),(3,KL),(n-3,KL),(n,2.5),(h-10,2.5),(h-7,0),(h-3,0),(h-1,2.5),(h+4,2.5),(h+8,KL),(h2-7,KL),(h2-1,2.5),(h2+4,2.5),(h2+8,0)],AZV=[(0,205),(c+40,205),(c+76,217)],OA=[(h+2,90),(h2-6,KT['u1']['oa'])],OD=[(h+2,11),(h2-6,KT['u1']['od'])],FP=[(h-1,0),(h,1),(h2-16,1),(h2-8,0),(h2-1,0),(h2,1),(h2+11,1),(h2+29,0)]))
EHIT=pk.load(open('../out/r2.pkl','rb'))['FLOW_1'][2]['e'][42]
def V_(p):
    """溜め: 剣を右肩の上へ運び、肩から少し浮かせて抱える"""
    x=KP_('K'); c0=KP_('c0'); c,n=40,27
    ks=[P(0,x)]+over_K(x,c0,n)+[P(n,c0),P(33,shift(c0,w=(.085,.10),C=(-132,9.5,2))),P(c,c0)]+[P(c+9,((-60,-8,5),(.10,.08),(-112,5,4),(.25,.36,-.33),(-128,-8),md(c0,A0,.3)[5])),P(c+20,((-52,-18,4),(.08,.03),(-94,-8,7),(.24,.24,-.33),(-172,-6),md(c0,A0,.7)[5])),P(c+36,A0),P(c+54,shift(ID,w=(-.24,0),W=(-32,-8,0),C=(-60,-20,5),d=(158,-13))),P(c+80,ID)]
    CL2[f'FLOW_V_{p}']=dict(keys=ks,total=c+80,length=c+36,cancel=c,hits=[],pins=[],e0=KT[p]['e'],fix=[(n,c,c,KT['c0']['e'])],
      ch=dict(H=[(0,1)],HR=[(0,0),(6,0),(15,1)],LG=[(0,0),(9,.33),(n,.37),(c,.37),(c+20,.25)],SL=[(0,TS),(c+20,TS),(c+60,0)],LL=[(0,1),(4,0)],PWM=[(0,1),(3,.3),(20,.3),(n,1)],KEEP=[(0,0),(3,KL),(n-4,KL),(n,2.5),(c,2.5),(c+6,0)],AZV=[(0,205),(c+30,205),(c+76,217)],OA=[(0,90)],OD=[(0,11)]))
HE=shift(KP_('c0'),W=(-78,-10,5),w=(.05,.10),C=(-139,8,2),d=(-98,-8))
def H_():
    c0=KP_('c0'); c=96; y=lambda u,up=0:shift(md(c0,HE,u),d=(mx(c0[4],HE[4],u)),w=(mx(c0[1],HE[1],u)[0]+up,.10))
    ks=[P(0,c0),P(20,y(.35)),P(27,y(.4)),P(33,y(.4,.03)),P(52,y(.75)),P(58,y(.78)),P(65,y(.8,.03)),P(96,HE)]+[P(c+9,((-60,-8,5),(.10,.08),(-112,5,4),(.25,.36,-.33),(-128,-8),md(c0,A0,.3)[5])),P(c+20,((-52,-18,4),(.08,.03),(-94,-8,7),(.24,.24,-.33),(-172,-6),md(c0,A0,.7)[5])),P(c+36,A0),P(c+54,shift(ID,w=(-.24,0),W=(-32,-8,0),C=(-60,-20,5),d=(158,-13))),P(c+80,ID)]
    CL2['FLOW_H']=dict(keys=ks,total=c+80,length=c+36,cancel=c,hits=[],pins=[],e0=KT['c0']['e'],fix=[(0,c,0,KT['c0']['e'])],
      ch=dict(H=[(0,1)],HR=[(0,1)],LG=[(0,.37),(c,.37),(c+20,.25)],SL=[(0,TS),(c+20,TS),(c+60,0)],PWM=[(0,1)],KEEP=[(0,2.5),(c,2.5),(c+6,0)],AZV=[(0,205),(c+30,205),(c+76,217)],OA=[(0,90)],OD=[(0,11)]))
def A_(big):
    """溜め斬り: 肩から浮かせ(c1)、体から先に回して、縦に近い袈裟で叩き落とす(c2)。低く沈んで左手で流して止める(c3)"""
    a=HE if big else KP_('c0'); h=23 if big else 17; c=90 if big else 66; c1,b,z=KP_('c1'),KP_('c2'),KP_('c3'); up=shift(c1,W=(c1[0][0]-3*big,)+tuple(c1[0][1:]),C=(c1[2][0]-5*big,)+tuple(c1[2][1:]))
    t1=h-7.; ks=[P(0,a)]+([P(5,md(a,up,.25))] if big else [])+[P(t1-(4 if big else 0),up)]+([P(t1,shift(up,w=(up[1][0]-.01,up[1][1])))] if big else [])
    ks+=inn(h,up,b,56,prog=((5.4,.22,.36),(4.1,.43,.58),(2.9,.63,.74),(1.6,.81,.87)),ph=((-173,25),PLN(154,56),PLN(121,56),PLN(68,56)),gs=[(.33,.52,-.36),(.35,.54,-.34),(.33,.52,-.36),(.31,.42,-.44)])
    m_=lambda s,g,d,dc=0:P(h+s,shift(md(b,z,s/9),g=g,d=d,C=tuple(np.array(mx(b[2],z[2],s/9))+(dc,0,0))))
    ks+=[m_(1,(.27,.14,-.53),PLN(-18,56),3),m_(2,(.10,-.04,-.76),PLN(-37,56),12),m_(3,(-.18,-.15,-.78),(-42,-40),14),m_(4,(-.42,-.21,-.62),(-62,-39),9),m_(5.2,(-.56,-.18,-.44),(-85,-37),6),m_(8,(-.70,-.13,-.28),(-122,-28),3),P(h+13,z),P(h+20,shift(z,W=(91,-44,0),w=(-.05,-.26),C=(113,-44,-23),d=(-152,-20))),P(c,z)]+back(c,z,FL.RETK)
    ks=lift(ks,h,.16,9,13.)
    CL2['FLOW_M' if big else 'FLOW_A']=dict(keys=ks,total=c+80,length=c+36,cancel=c,hits=[h],pins=[h-3,h,h+5,h+13],e0=KT['c0']['e'],fix=[(0,c,h,KT['c2']['e'])],low={h+2:.42,h+3:.46,h+4:.44,h+5:.40,h+6:.36,h+7:.32,h+8:.30},
      ch=dict(H=[(0,1)],HR=[(0,1),(h+1,1),(h+3.4,0),(c+18,0),(c+25,1)],LG=[(0,.37),(h-7.6,.33),(h-.5,.40),(h+1.1,.40),(h+5.7,0),(c+4,0),(c+14,.25)],SL=[(0,TS),(c+20,TS),(c+60,0)],LL=[(h+3,0),(h+6,1),(c+5,1),(c+14,0)],L=[(h-4,0),(h-1,1),(h+1,1),(h+2,0)],PWM=[(0,1),(h-7,1),(h-4,9),(c,9),(c+6,1)],SGM=[(0,1),(h-7,1),(h-4,5),(c,5),(c+6,1)],WL=[(c+1,1),(c+3,.08)],
        KEEP=[(0,2.5),(h-8,2.5),(h-6,0),(h-3,0),(h-1,2.5),(h+4,2.5),(h+8,0)],AZV=[(0,205),(c+40,205),(c+76,217)],OA=[(0,KT['c2']['oa'])],OD=[(0,KT['c2']['od'])],FP=[(h-1,0),(h,1),(h+11,1),(h+29,0)]))
U('K'); SR('K'); SL('K'); V_('K'); H_(); A_(0); A_(1)
# ── 前の技ちがい: 了承済みの K の版をそのまま使い、つなぎ(構えに入るまで)だけを差し替える ──
def _end(f,n):
    c=pk.load(open(f'../out/ok/{f}.pkl','rb'))[n][2]; return c['e'][c['cancel']]
START={'V':(KP_('c3'),('w_a','FLOW_A'),'low'),'U':(KP_('u2'),('w_uk','FLOW_U_K'),'left'),'SL':(KP_('u2'),('w_uk','FLOW_U_K'),'left'),'SR':(KP_('r5'),('w_srk','FLOW_SR_K'),'right')}
TIM={'U':(41,22,{'V':(0,22),'U':(12,34),'SR':(-6,17),'SL':(0,22)}),'SR':(26,12,{'V':(1,13),'U':(3,15),'SR':(12,24),'SL':(-3,10)}),
     'SL':(38,20,{'V':(0,20),'U':(10,30),'SR':(-15,10),'SL':(0,20)}),'V':(40,27,{'V':(0,27),'U':(2,30),'SR':(-14,15),'SL':(0,27)})}   # 技:(元の当たり, 元の構えのコマ, {前の技:(ずらすコマ, 構えのコマ)})
def link(kind,to,x,a,n,turn):
    F_=lambda u:md(x,a,u)[5]; m=-1 if kind=='right' else 1; mir=lambda W,w,C,g,d,u:((m*W[0],W[1],m*W[2]),w,(m*C[0],C[1],m*C[2]),(m*g[0],g[1],g[2]),(m*d[0],d[1]),F_(u))
    if turn:   # 左へ回りながら: 剣は後ろの高い所に残し、体が先に回る
        return [P(n*u,(tuple(mx(x[0],a[0],u)),(.22-.10*u,.04),tuple(mx(x[2],a[2],u)),g,(-138,30),F_(u))) for u,g in ((.2,(-.60,.24,-.40)),(.4,(-.28,.32,-.52)),(.6,(.02,.32,-.54)),(.8,(.18,.24,-.44)))]
    if (kind=='left')==(to!='SR'):   # 反対側の構えへ: 柄を頭の上へ通して、背中側へ下ろす
        return [P(n*.2,mir((40,-8,0),(.24,.03),(50,2,-6),(-.62,.36,-.40),(-140,46),.2)),P(n*.45,mir((-4,-12,0),(.18,.02),(-10,-3,-2),(-.02,.52,-.33),(-150,60),.5)),P(n*.7,mir((-52,-16,2),(.12,.03),(-82,-5,2),(.21,.42,-.33),(-138,36),.78)),P(n*.88,(tuple(mx((m*-52,-16,2),a[0],.75)),(.09,.05),tuple(mx((m*-82,-5,2),a[2],.75)),(m*.20,.28,-.36),(m*-112,8),F_(.94)))]
    return [P(n*.45,(tuple(mx(x[0],a[0],.45)),(.24,.05),tuple(mx(x[2],a[2],.5)),tuple(np.array(mx(x[3],a[3],.5))+(0,.10,-.06)),(m*-178,30),F_(.45)))]   # 同じ側の構えへ: 高い所を後ろへ回す
def derive(t,p):
    h0,n0,T=TIM[t]; dh,n=T[p]; x,ef,kind=START[p]; k=CL2[f'FLOW_{t}_K']; s=dict(k); z=lambda q:q*n/n0 if q<=n0 else max(n+(q-n0)*.2,q+dh); turn=p=='U' and t!='SR'
    tail=[dict(q,t=z(q['t'])) for q in k['keys'] if q['t']>=n0-.01]; a=tail[0]; pa=tuple(a[y] for y in ('W','w','C','g','d'))+((a['L'],a['R']),)
    s['keys']=[P(0,x)]+(link(kind,t,x,pa,n,turn) if kind!='low' else [dict(q,t=z(q['t'])) for q in k['keys'] if 0<q['t']<n0-.01])+tail
    for y in ('total','length','cancel'): s[y]=k[y]+dh
    s['hits']=[q+dh for q in k['hits']]; s['pins']=[q+dh for q in k['pins']]; s['low']={q+dh:v for q,v in k.get('low',{}).items()}; s["e0"]=_end(*ef) if ef else KT["h2"]["e"]; s['fix']=[(int(round(z(a_))),b+dh,r+dh,e) for a_,b,r,e in k['fix']]
    ch={y:[(z(q[0]),)+tuple(q[1:]) for q in v] for y,v in k['ch'].items()}
    if kind=='right':   # 右手だけで持って始まる: 左手が後から柄を握る
        cut=lambda y,head,at=None: ch.__setitem__(y,head+[q for q in ch.get(y,[(0,head[-1][1])]) if q[0]>(n if at is None else at)])
        v=lambda y,d=0.: float(np.interp(n,[q[0] for q in ch[y]],[q[1] for q in ch[y]])) if y in ch else d
        hd=[(0,0),(n*.4,0),(n*.92,1)]; cut('H',hd); cut('HR',[(0,1),(n,1)]); 
        if 'HG' in ch: cut('HG',hd)
        if 'HRG' in ch: cut('HRG',[(0,1),(n,1)])
        lg=v('LG'); cut('LG',[(0,.36),(n*.35,.36),(n*.85,lg)]); az=v('AZV'); cut('AZV',[(0,105),(n*.35,105),(n*.9,az)]); cut('LL',[(0,0),(n,0)])
        if 'L' in ch: cut('L',[(0,1),(n*.4,0)])
        oa,od=v('OA'),v('OD'); cut('OA',[(0,20),(n*.3,20),(n*.9,oa)]); cut('OD',[(0,10),(n*.3,10),(n*.9,od)])
    s['ch']=ch; m0=k.get('S'); W0=(26,52) if t=='SR' else (38,64); S0=S_whirl(W0[0]+dh+4,W0[1]+dh-5,-1 if t=='SR' else 1) if m0 is not None else None
    if turn:
        S1=S_whirl(1,n-1,1); s['S']=(lambda c:S1(c)+S0(c)) if S0 else S1
        s['keys']=world_d(s['keys'],s['total'],s['S'],[(n*u,az,el) for u,az,el in ((.12,-138,38),(.28,-134,38),(.45,-127,33),(.62,-118,23),(.8,-107,10),(.92,-101,1))])
    elif S0: s['S']=S0
    CL2[f'FLOW_{t}_{p}']=s
for t_ in ('U','SR','SL','V'):
    for p_ in ('V','U','SR','SL'): derive(t_,p_)
def rep(n,r,i,c):
    import resid
    FL.CL.setdefault(n,(0,dict(length=c['cancel']+36))); s=CL2[n]
    print('傾け%.0f度'%max(q['om'] for q in i),'体との重なり',resid.resid(n,r,i,c)); FL.CL[n]=(0,dict(length=s['length'],cancel=s['cancel'],hits=s['hits'])); FL.report({n:(r,i,c)})
if __name__=='__main__':
    out,names=sys.argv[1],sys.argv[2:]; o={}
    for n,r,i,c in pmap(solve2,names) if len(names)>1 else map(solve2,names): o[n]=(r,i,c); rep(n,r,i,c)
    pk.dump(o,open(f'../out/{out}.pkl','wb'))

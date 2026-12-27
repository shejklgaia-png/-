import os
import make as M, json, re, base64, gzip, sys
from make import *
from multiprocessing import Pool
DN=np.array([0,-1.,0]); UP=-DN
GND=((-.28,-.60,-.33),(.33,-.60,.21)); FA=((-.26,-.44,.44),(.24,-.50,.14))
LUN=((-.18,-.40,-.42),(.22,-.32,.60)); STR=((-.24,-.62,.16),(.22,-.56,.42)); TUCK=((-.24,-.36,.16),(.26,-.44,-.12)); FOLD=((-.22,-.42,.46),(.24,-.50,.62)); SETL=((-.30,-.50,.10),(.30,-.54,.24))
def k(t,W,w,C,g,d,f): return K(t,W,w,C,g,d,f)
A0=(( -46,-32,3),(.02,-.06),(-76,-26,10),(.22,.08,-.32),(158,-9),FA)
ID=(( -34,-2,0),(-.20,0),(-62,-16,6),(.22,.02,-.30),(158,-16),GND)
EK=((80,-38,0),(.02,-.16),(126,-36,-24),(.11,.17,-.46),(-128,-24),AIR_L)
def FT(y,a=-.44,b=-.50,w=.34,t=.14):
    """腰と一緒に回る足"""
    c_,s_=np.cos(np.radians(y)),np.sin(np.radians(y)); m=lambda x,h,z:(x*c_+z*s_,h,-x*s_+z*c_); return (m(-w,a,t),m(w,b,t))
TL,TR=FT(45,-.52,-.42),FT(-45,-.42,-.52)
EV=((80,-42,0),(.10,-.24),(124,-44,-26),(.09,.18,-.45),(-134,-28),AIR_L)
EU=((66,12,0),(.34,.12),(102,18,-10),(.11,.38,-.33),(-160,68),STR)
EL=((82,-20,0),(.05,-.08),(134,-22,-10),(.0,.18,-.45),(-164,-4),TL)
ER=((-82,-18,0),(.05,-.08),(-132,-18,10),(.30,.20,-.42),(160,-2),TR)
TOP=((-98,-16,5),(.12,.10),(-150,-22,12),(.20,.05,-.31),(-171,44),FT(-58,-.42,-.52))
END=dict(K=EK,V=EV,U=EU,SR=ER,SL=EL)
def P(t,p): return K(t,*p)
def shift(p,**q):
    n=['W','w','C','g','d','f']; return tuple(q.get(a,b) for a,b in zip(n,p))
# 振りに入る前に、前の技の終わりから剣を運ぶ途中の鍵 (割合, 刃先, 握り)
def ret(t0,end,key):
    """途中で止めた時の戻り: 32コマで空中の構え、44コマで着地"""
    mid={'K':[(.30,(-78,14),(.16,.40,-.38)),(.52,(-8,48),(.22,.34,-.30)),(.76,(82,46),(.24,.20,-.30))],
         'V':[(.30,(-78,14),(.16,.40,-.38)),(.52,(-8,48),(.22,.34,-.30)),(.76,(82,46),(.24,.20,-.30))],
         'U':[(.35,(-176,40),(.17,.34,-.32)),(.70,(168,10),(.23,.20,-.33))],
         'SR':[(.30,(-78,18),(.12,.36,-.40)),(.52,(-8,48),(.22,.34,-.32)),(.76,(82,46),(.24,.20,-.30))],
         'SL':[(.5,(142,6),(.27,.16,-.34))]}[key]
    n=36; out=[]
    for u,d,g in mid:
        s=u*u*(3-2*u); mix=lambda a,b:tuple(np.array(a)*(1-s)+np.array(b)*s)
        out.append(K(t0+n*u,mix(end[0],A0[0]),mix(end[1],A0[1]),mix(end[2],A0[2]),g,d,tuple(mix(a,b) for a,b in zip(end[5],A0[5]))))
    return out+[P(t0+n,A0),P(t0+n+18,shift(ID,w=(-.24,0),W=(-32,-8,0),C=(-60,-20,5),d=(158,-13))),P(t0+n+44,ID)]
CL={}
def turn(b,T,spec):
    """切り上げの終わりから1回転でつなぐ途中の鍵。刃先は胸から見た向き(+が右)で決め、体の後ろへ遅らせる"""
    o=[]
    for u,az,el,g in spec:
        e=u*u*(3-2*u); y=EU[2][0]*(1-e)+b[2][0]*e; a=(az-y+180)%360-180
        o.append(P(u*T,mixp(EU,b,e,d=(a,el),g=g)))
    return o
def clip(name,keys,end,key,hold=0,**info):
    c=keys[-1]['t']; info['cancel']=c; kk=keys+([P(c+hold,end)] if hold else [])+ret(c+hold,end,key); info['length']=c+hold+36; info['total']=info['length']+44
    CL[name]=(kk,info)
LINK=['K','V','U','SR','SL']
NEXT=lambda me:dict(F=[f'FLOW_U_{me}',1],B=[f'FLOW_V_{me}',1],R=[f'FLOW_SR_{me}',1],L=[f'FLOW_SL_{me}',1],N=[{'K':'FLOW_SR_K','V':'FLOW_U_V','U':'FLOW_V_U','SR':'FLOW_V_SR','SL':'FLOW_V_SL'}[me],1])
SRC=dict(K=['FLOW_1'],V=['FLOW_A','FLOW_M'],**{x:[f'FLOW_{x}_{p}' for p in LINK] for x in ('U','SR','SL')})
# 1段目 袈裟
clip('FLOW_1',[P(0,A0),
 k(14,(-68,-14,2),(.12,.0),(-106,-2,14),(.29,.24,-.34),(-176,24),AIR_R),
 k(27,(-84,2,0),(.24,.08),(-128,12,18),(.31,.40,-.30),(-142,42),AIR_R),
 k(34,(-85,3,0),(.25,.08),(-130,13,18),(.31,.41,-.29),(-139,40),AIR_R),
 k(39,(-46,-12,0),(.18,-.06),(-88,-2,10),(.36,.36,-.36),(108,60),AIR_R),
 k(42,(-6,-26,0),(.10,-.18),(-28,-18,-4),(.30,.28,-.44),(14,6),AIR_R),
 k(47,(50,-38,0),(.03,-.27),(54,-34,-18),(.15,.22,-.46),(-54,-21),AIR_L),
 k(55,(86,-42,0),(-.02,-.26),(134,-40,-28),(.09,.19,-.45),(-134,-26),AIR_L),
 P(72,EK)],EK,'K',cuts=[(36,53)],hits=[42],damage=[48.],heavy=[0],track=3.,edge0='A0',next=NEXT('K'),frm=[],after=0)
def lead(p,mid,t,end): return [P(0,END[p])]+[K(u*t,*q) for u,q in mid]
def mixp(a,b,s,**q):
    m=lambda x,y:tuple(np.array(x,float)*(1-s)+np.array(y,float)*s); r=[m(a[i],b[i]) for i in range(5)]+[tuple(m(x,y) for x,y in zip(a[5],b[5]))]; return shift(tuple(r),**q)
# 下: 溜め
_L=[(.28,(-78,16)),(.52,(-6,50)),(.76,(86,58))]; _G=[(.14,.38,-.38),(.22,.36,-.32),(.24,.22,-.30)]
VIA={'K':_L,'SL':_L,'V':_L,'U':[(.26,(-92,72)),(.5,(0,70)),(.76,(92,64))],'SR':[(.5,(164,20))]}
GVIA={'K':_G,'SL':_G,'V':_G,'U':[(.13,.38,-.33),(.18,.34,-.33),(.22,.22,-.32)],'SR':[(.26,.12,-.36)]}
for p in LINK:
    n={'U':36,'SR':26}.get(p,40); s=lambda u:u*u*(3-2*u)
    ks=[P(0,END[p])]+[P(u*n*.9,mixp(END[p],TOP,s(min(1,u)),d=d,g=g)) for (u,d),g in zip(VIA[p],GVIA[p])]+[P(n*.9,shift(TOP,w=(.15,.09))),P(n,TOP)]
    if p=='U':   # 切り上げの流れのまま左へ回り、背中側で剣を抱える
        n=42; ks=[P(0,EU)]+turn(TOP,n,[(.25,-34,62,(.12,.38,-.34)),(.50,2,60,(.17,.32,-.34)),(.75,28,52,(.20,.18,-.32))])+[P(n,TOP)]
    ks[0]['stage']=(n,3,1.5)
    clip(f'FLOW_V_{p}',ks,TOP,'SL',charge='windup',hits=[],damage=[],heavy=[],next={'H':['FLOW_H',0],'0':['FLOW_A',0]},frm=SRC[p],src=p,edge1='TOP',spin=(n,0) if p=='U' else None)
def hold():
    a=TOP; ks=[P(0,a)]
    # 溜まるほど深くひねって沈み、剣を抱え込む。段階が上がる直前だけ、少し浮く
    low=lambda y,c,el,wz=.10:shift(a,w=(y,wz),W=(-98-c*.6,-16-c*.5,5),C=(-150-c,-22-c*.6,12),d=(189+c*.4,el),g=(.20-c*.001,.05-c*.002,-.31+c*.001))
    ks+=[P(20,low(.05,4,42)),P(27,low(.07,5,42)),P(33,low(.02,8,40)),P(52,low(.0,10,39)),P(58,low(.025,11,39)),P(65,low(-.03,13,37)),P(96,low(-.04,14,36))]; return ks
hk=hold(); HE=(hk[-1]['W'],hk[-1]['w'],hk[-1]['C'],hk[-1]['g'],hk[-1]['d'],TOP[5])
clip('FLOW_H',hk,HE,'SL',charge='hold',hits=[],damage=[],heavy=[],levels=[28,60],next={'0':['FLOW_A',0],'1':['FLOW_A',0],'2':['FLOW_M',0]},frm=[f'FLOW_V_{p}' for p in LINK],edge0='TOP',edge1='TOP')
def smash(big):
    """抱えた剣を担ぎ上げ、縦寄りの袈裟。腰→腹→胸の順に、斜め下へ回し込む"""
    a=HE if big else TOP; s=6 if big else 0; q=4*big
    ks=[P(0,a),k(7+s,(-104-q,-2,4),(.32+.05*big,.08),(-162-q,2,16),(.26,.32,-.32),(-166,56),TOP[5]),
     k(11+s,(-76,2,0),(.36,.02),(-134,8,14),(.31,.45,-.28),(150,74),TR),
     k(14+s,(-36,-10,0),(.18,-.06),(-80,-2,8),(.33,.42,-.36),(34,62),AIR_R),
     k(17+s,(2,-28,0),(-.04,-.16),(-24,-20,-4),(.29,.28,-.44),(8,8),AIR_R),
     k(20+s,(32,-38,0),(.05,-.24),(24,-38,-14),(.20,.21,-.46),(-20,-21),AIR_L),
     k(24+s,(60,-42-q*.5,0),(.20,-.27),(80,-42-q*.5,-24),(.13,.19,-.46),(-76,-30),AIR_L),
     k(31+s,(82,-44-q*.5,0),(.17,-.26),(124,-46-q,-28),(.09,.17,-.45),(-134,-29),AIR_L)]
    if big: ks+=[k(62,(82,-45,0),(.14,-.25),(127,-46,-28),(.09,.17,-.45),(-137,-28),AIR_L),P(90,EV)]
    else: ks+=[P(66,EV)]
    ks[0]['stage']=(ks[-1]['t'],2.5,1.2); return ks
clip('FLOW_A',smash(0),EV,'V',charge='release',hits=[17],damage=[72.],heavy=[0],power=[1.0,1.3,1.3],next=NEXT('V'),frm=[f'FLOW_V_{p}' for p in LINK]+['FLOW_H'],cuts=[(12,25)],edge0='TOP')
clip('FLOW_M',smash(1),EV,'V',charge='max',hits=[23],damage=[137.],heavy=[0],next=NEXT('V'),frm=['FLOW_H'],cuts=[(18,31)],edge0='TOP')
# 上: 低く寄って切り上げ
RU=((-66,-54,4),(-.22,-.08),(-104,-46,10),(.27,.02,-.27),(150,-16),LUN)
UVIA={'K':[(.26,(-74,16),(.14,.38,-.40)),(.50,(-6,52),(.22,.34,-.32)),(.74,(88,42),(.26,.20,-.30))],'SL':[(.26,(-74,18),(.12,.36,-.40)),(.50,(-6,52),(.22,.34,-.32)),(.74,(88,42),(.26,.20,-.30))],
 'V':[(.26,(-74,16),(.14,.38,-.40)),(.50,(-6,52),(.22,.34,-.32)),(.74,(88,42),(.26,.20,-.30))],'U':[(.4,(-168,14),(.16,.38,-.17)),(.72,(166,-6),(.24,.18,-.24))],'SR':[(.5,(140,6),(.29,.14,-.34))]}
for p in LINK:
    n={'U':36,'SR':18}.get(p,24); s=lambda u:u*u*(3-2*u)
    ks=[P(0,END[p])]+[P(u*n,mixp(END[p],RU,s(u),d=d,g=g)) for u,d,g in UVIA[p]]+[P(n,RU)]; h=n+17
    if p=='U': ks=[P(0,EU)]+turn(RU,n,[(.25,-34,50,(.12,.36,-.36)),(.50,0,32,(.17,.30,-.38)),(.75,30,6,(.24,.13,-.36))])+[P(n,RU)]
    ks+=[P(h-6,shift(RU,W=(-66,-55,4),w=(-.24,-.10),C=(-108,-47,10),d=(154,-17))),
     k(h-3,(-34,-36,0),(-.10,-.16),(-72,-34,4),(.31,.06,-.38),(82,-19),LUN),
     k(h,(-6,-12,0),(.08,-.17),(-28,-14,-6),(.25,.14,-.46),(14,-1),LUN),
     k(h+4,(40,6,0),(.26,-.06),(44,8,-14),(.13,.37,-.42),(-42,46),STR),
     k(h+10,(56,15,0),(.40,.04),(82,22,-14),(.10,.42,-.32),(-88,70),STR),
     k(h+17,(61,15,0),(.40,.09),(92,21,-12),(.11,.39,-.33),(-138,71),STR),P(h+28,EU)]
    clip(f'FLOW_U_{p}',ks,EU,'U',hits=[h],damage=[54.],heavy=[0],track=3.4,next=NEXT('U'),frm=SRC[p],cuts=[(h-5,h+9)],src=p,spin=(n+15,1.8) if p=='U' else None)
# 左右: その場の2連
WR=((-92,-8,0),(.12,.03),(-150,-4,10),(.30,.22,-.34),(-172,14),TR); WL=((92,-8,0),(.12,.03),(150,-6,-10),(-.10,.22,-.36),(172,14),TL)
# 十字斬り: どちらも上から斜め下へ。CR=右上→左下、CLf=左上→右下
CR=lambda h,e:[k(h-4,(-50,-6,4),(.12,.02),(-88,2,16),(.28,.44,-.34),(112,62),FT(-25)),k(h,(8,-20,0),(.05,-.10),(-26,-16,6),(.27,.25,-.47),(8,e),FT(0)),k(h+5,(58,-30,0),(.12,-.04),(66,-38,-10),(.08,.10,-.46),(-68,-32),FT(25))]
CLf=lambda h,e:[k(h-4,(50,-6,-4),(.12,.02),(62,2,-16),(.08,.44,-.36),(-112,62),FT(25)),k(h,(-20,-20,0),(.05,-.10),(-40,-16,-6),(.20,.25,-.47),(-4,e),FT(0)),k(h+5,(-60,-30,0),(.12,-.04),(-88,-38,10),(.30,.10,-.42),(70,-32),FT(-25))]
over=dict(EL=((92,-10,0),(.08,.0),(150,-8,-12),(-.06,.26,-.38),(172,22),TL),ER=((-92,-8,0),(.08,.0),(-150,-4,10),(.31,.27,-.35),(-172,24),TR))
_S=[(.3,(-76,22),(.12,.36,-.40)),(.6,(12,48),(.22,.34,-.36)),(.82,(100,34),(.28,.28,-.34))]
SVIA={(p,'SR'):[] for p in LINK}|{(p,'SL'):_S for p in LINK}|{('SL','SR'):[(.3,(80,26),(.24,.30,-.44)),(.55,(-10,42),(.10,.32,-.44)),(.8,(-104,28),(-.02,.27,-.40))],('U','SR'):[],('U','SL'):[(.27,(-88,68),(.13,.38,-.33)),(.52,(4,60),(.20,.36,-.34)),(.78,(96,44),(.27,.28,-.34))],('SL','SL'):[]}
N0={('K','SR'):12,('SR','SR'):9,('V','SR'):13,('U','SR'):15,('SL','SR'):24,('K','SL'):24,('SR','SL'):24,('V','SL'):24,('U','SL'):34,('SL','SL'):9}
_sw=lambda D:{({'SR':'SL','SL':'SR'}.get(p,p),x):v for (p,x),v in D.items()}   # 右2連は右、左2連は左で終わる
SVIA=_sw(SVIA); N0=_sw(N0)
GAP=26; PULL=4   # 剣先を真後ろ（プレイヤー側）へ引いて見せるコマ
# 回る間の姿勢（胸から見て、剣は後ろへ引きずる）: 腰の向き, 胸の向き, 刃先の向き, 刃先の高さ
WH=lambda w,c,az,el:((w,-16,0),(.10,-.06),(c,-14,0),(.18+.10*(-c/90.),.14,-.45),(az,el),FT(w*.45))
WR_=lambda w,c,az,el:shift(WH(w,c,az,el),g=(.17-.05*(c/90.),.14,-.46))
UPR=lambda h:[k(h-4,(48,-22,0),(.06,-.12),(56,-20,4),(.06,.14,-.46),(-88,int(os.environ.get('LO','-25'))),FT(25)),k(h,(-16,-14,0),(.08,-.06),(-40,-14,1),(.20,.20,-.47),(-4,2),FT(0)),k(h+5,(-60,4,0),(.18,.06),(-94,-4,-3),(.29,.30,-.40),(82,int(os.environ.get('HI','38'))),FT(-25))]
UPL=lambda h:[k(h-4,(-48,-22,0),(.06,-.12),(-86,-24,-10),(.30,.10,-.43),(86,-27),FT(-25)),k(h,(8,-12,0),(.08,-.04),(-26,-10,-4),(.27,.20,-.47),(8,2),FT(0)),k(h+5,(58,4,0),(.18,.06),(70,6,8),(.08,.40,-.40),(-78,44),FT(25))]
for x in ('SR','SL'):
    for p in LINK:
        n=N0[p,x]; s=lambda u:u*u*(3-2*u); a,b=(WL,WR) if x=='SR' else (WR,WL)
        ks=[P(0,END[p])]+[P(u*n,mixp(END[p],a,s(u),d=d,g=g)) for u,d,g in SVIA[p,x]]+[P(n,a)]; h=n+10+PULL; h2=h+GAP
        if (p,x)==('U','SL'): ks=[P(0,EU)]+turn(WR,n,[(.25,-34,48,(.12,.36,-.36)),(.50,0,36,(.17,.34,-.38)),(.75,30,22,(.25,.26,-.38))])+[P(n,a)]
        ks+=[P(n+PULL,shift(a,w=(.13,.05)))]
        # 一撃目は斜め下へ。振り抜いた勢いのまま同じ向きへ回り、二撃目は反対の角の下から斜め上へ
        if x=='SR': ks+=CLf(h,0)+[P(h+9,WR_(-52,-72,62,-27)),P(h+GAP//2+1,WR_(-6,-18,16,-21)),P(h2-8,WR_(36,40,-46,-22))]+UPR(h2)+[P(h2+11,over['ER']),P(h2+20,ER)]; e,key=ER,'SL'
        else: ks+=CR(h,0)+[P(h+9,WH(52,44,-34,-26)),P(h+GAP//2+1,WH(6,-14,8,-21)),P(h2-8,WH(-36,-72,68,-23))]+UPL(h2)+[P(h2+11,over['EL']),P(h2+20,EL)]; e,key=EL,'SR'
        ks[0]['stage']=(h2+20,2.5,1.2,h+4,h2-3)
        clip(f'FLOW_{x}_{p}',ks,e,key,hits=[h,h2],damage=[34.,34.],heavy=[],track=.35,still=1,next=NEXT(x),frm=SRC[p],cuts=[(h-5,h+4),(h2-1,h2+5)],src=p,spin=(n+3,1.5) if (p,x)==('U','SL') else None,whirl=(h+4,h2-3,-1 if x=='SR' else 1))
EDG={}; import os
TAIL=float(os.environ.get('TAIL','-20'))
RIN=float(os.environ.get('RIN','8')); ROUT=float(os.environ.get('ROUT','8'))
def rest(p,prefer=None):
    """止まった姿勢で、右手首が一番楽な刃の向き"""
    d=V(*p[4]); x=np.cross(d,[0,1.,0]); x/=np.linalg.norm(x); y=np.cross(d,x); bst=(1e9,None)
    for a in np.radians(np.arange(0,360,10)):
        e=x*np.cos(a)+y*np.sin(a); c=build([P(0,p),P(3,p)],3,e,e,[]); c['e']=np.tile(e,(4,1)); m=solve(c,light=True)[2].min(1).mean()
        if m<bst[0]: bst=(m,e)
    return bst[1]
from make import *
EA,EI=rest(A0),rest(ID)
def make(name):
    import make as _m; q=name.startswith('FLOW_SR'); _m.TWK=float(os.environ.get('TWK','8')) if q else 1.; _m.RATE=float(os.environ.get('RATE','1.0')) if q else .55
    ks,info=CL[name]; e0=info.get('edge0'); e1=info.get('edge1'); p=info.get('src')
    if p: e0=EDG[p]
    if isinstance(e0,str): e0=EDG[e0] if e0!='A0' else EA
    if isinstance(e1,str): e1=EDG[e1]
    n=info['total']; cu=info.get('cuts',[]); f=np.arange(n+1.); L=np.zeros(n+1)
    for h in info['hits']: L=np.maximum(L,np.clip(np.minimum((f-(h-2-RIN))/RIN,((h+3+ROUT)-f)/ROUT),0,1))
    L=L*L*(3-2*L); fore=None
    for k in range(3):   # 刃の向き → 前腕の向き → 刃の向き、と決め直す
        c=build(ks,n,e0,EI,cu,fore,(cu[-1][1],info['cancel'],TAIL) if name.startswith('FLOW_SL') and TAIL<900 else None) if e1 is None else fixed(ks,n,e0,e1,info['cancel'],fore)
        if k<2:
            F,Y,_=solve(c,L,[0,info['cancel']],light=True); sg=1.5
            F=F if fore is None else F+fore[0]; Y=Y if fore is None else Y+fore[1]; fore=(unit(GF(F,sg,axis=0,mode='nearest')),unit(GF(Y,sg,axis=0,mode='nearest')))
    return c,L
def run(name):
    info=CL[name][1]; c,L=make(name); n=info['total']; f=np.arange(n+1.)
    sp=info.get('spin')
    if sp:   # 胸の向きが、前の流れのまま左へ回り続け、止まらずに振りへ入るように、体ごとの回りを決める
        T,p=sp; C=np.degrees(np.unwrap(np.radians(c['C'][:,0]))); C=C+360*np.round((c['C'][0,0]-C[0])/360); u=np.clip(f/T,0,1); D=C[int(T)]+360-C[0]; v0=.9*T
        e=u**p if p else u*u*(3-2*u); N=C[0]+v0*u*(1-u)**2+D*e; S=np.where(f<=T,N-C,360.)
        from scipy.ndimage import gaussian_filter1d as gf
        pad=np.concatenate([2*S[0]-S[12:0:-1],S]); S=gf(pad,3.)[12:]; S=S-S[0]*np.clip(1-f/10,0,1); c['S']=np.where(f>T+12,360.,S)
    wh=info.get('whirl')
    if wh:   # 一撃目の振り抜きから二撃目の振り出しまで、速さをつないだまま1回りする
        a,b,g=wh; C=np.degrees(np.unwrap(np.radians(c['C'][:,0]))); D=C[b]+360*g-C[a]; T=b-a; va=(C[a+1]-C[a-1])/2*T; vb=(C[b+1]-C[b-1])/2*T; u=np.clip((f-a)/T,0,1)
        N=C[a]+va*(u**3-2*u*u+u)+D*(3*u*u-2*u**3)+vb*(u**3-u*u); S=np.where(f<=a,0,np.where(f>=b,360.*g,N-C)); from scipy.ndimage import gaussian_filter1d as gf
        S=gf(S,1.5,mode='nearest'); S[:a-5]=0; S[b+6:]=360.*g; c['S']=S+(c['S'] if 'S' in c else 0)
    r,i=solve(c,L,[0,info['cancel']]); return name,r,i,c
def fixed(ks,n,e0,e1,c0,fore):
    a=[x for x in ks if x['t']<=c0]; b=[x for x in ks if x['t']>=c0]; b=[dict(x,t=x['t']-c0) for x in b]
    A=build(a,c0,e0,e1,[],None if fore is None else (fore[0][:c0+1],fore[1][:c0+1])); B=build(b,n-c0,e1,EI,[],None if fore is None else (fore[0][c0:],fore[1][c0:]))
    return {q:np.concatenate([A[q],B[q][1:]]) for q in A}
def endedge(name,at): return make(name)[0]['e'][at]
EDG['TOP']=rest(TOP)
EDG['K']=endedge('FLOW_1',72)
EDG['V']=endedge('FLOW_A',CL['FLOW_A'][1]['cancel'])
for x in ('U','SR','SL'): EDG[x]=endedge(f'FLOW_{x}_K',CL[f'FLOW_{x}_K'][1]['cancel'])
def stances():
    a=ID; b=shift(ID,w=(-.222,0),W=(-33,-3,0),C=(-61,-19,6),g=(.22,.012,-.30),d=(158,-17.5))
    r,_=solve(build([P(-48,a),P(-24,b),P(0,a),P(24,b),P(48,a),P(72,b),P(96,a)] if False else [P(0,a),P(24,b),P(48,a)],48,EI,EI,[])); rows=list(r[:48])
    one=lambda p,e=None:solve(build([P(0,p),P(6,p)],6,rest(p) if e is None else e,rest(p) if e is None else e,[]))[0][3]
    rows.append(one(((-6,-14,0),(-.12,0),(-22,-26,3),(.28,.03,-.26),(158,-10),((-.27,-.69,-.34),(.23,-.73,.2)))))
    rows.append(one(A0,EA)); rows.append(one(A0,EA)); return np.array(rows)
def main():
    t,old=load(); t=open('../out/poses_before.gd').read(); names=list(CL)
    with Pool(4) as pool: res={n:(r,i,c) for n,r,i,c in pool.map(run,names,chunksize=1)}
    st=stances(); g=json.loads(re.search(r'const STANCES = (\{.*\})',t)[1])['GHEAVY']
    st=np.concatenate([st,old[[g['guard'],g['guard_hit'],g['nexus']]]]); at=len(old); S=dict(idle=at,run=at+48,boost=at+49,approach=at+50,guard=at+51,guard_hit=at+52,nexus=at+53)
    rows=[old,st]; at+=len(st); lines=[]
    for n in names:
        r,i,c=res[n]; f=CL[n][1]; hit=f['hits']
        def hy(h): return round(float(i[h]['g'][1]+c['d'][h][1]*1.0),3)
        o=dict(start=at,length=f['length'],total=f['total'],hits=hit,cancel=f['cancel'],sides=['H']*len(hit),damage=f['damage'],heavy=f['heavy'],strike=[hy(h) for h in hit] or [1.4],**{'from':f['frm']},low=round(float(r[:f['length'],79].min())/1000,3),next=f['next'])
        for q in ('charge','levels','power','track','still'):
            if q in f: o[q]=f[q]
        lines.append(f'    "{n}": '+json.dumps(o)+','); rows.append(r); at+=len(r)
    al=np.concatenate(rows).astype('<i2'); b=al.tobytes()
    t=re.sub(r'const COUNT = \d+',f'const COUNT = {len(al)}',t); t=re.sub(r'const BYTES = \d+',f'const BYTES = {len(b)}',t)
    t=re.sub(r'(const STANCES = \{.*)\}',lambda m:m[1]+', "FLOW": '+json.dumps(S)+'}',t,count=1)
    i=t.index('const CLIPS = {\n')+len('const CLIPS = {\n'); j=t.index('const COMBOS',i); j=t.rindex('}',i,j); body=t[i:j].rstrip(); body=body if body.endswith(',') else body+','
    t=t[:i]+body+'\n'+'\n'.join(lines)[:-1]+'\n'+t[j:]
    i=t.index('const COMBOS = {\n')+len('const COMBOS = {\n')
    t=t[:i]+'    "FLOW": {"count": 3, "stages": ["FLOW_1", "FLOW_SR_K", "FLOW_V_SR"], "reach": 1.95, "stop": 1.4, "close": 1, "drag": "B", "chase": 1.6, "view": "charge"},\n'+t[i:]
    t=re.sub(r'const FRAMES = "[^"]+"',lambda m:'const FRAMES = "'+base64.b64encode(gzip.compress(b,9,mtime=0)).decode()+'"',t)
    open('../game/assets/arms/poses.gd','w').write(t); print('rows',len(al)-len(old),'bytes',len(t))
    import pickle; pickle.dump({n:(r,i,dict(c),CL[n][1]) for n,(r,i,c) in res.items()},open('../out/flow.pkl','wb')); report(res)
def report(res):
    for n,(r,i,c) in res.items():
        f=CL[n][1]; L=f['length']; q=lambda k:np.array([x[k] for x in i]); wR,wL,sh,tip,so,g=map(q,('wR','wL','shift','tip','sole','g')); tR,tL=q('tR'),q('tL')
        qr=r[:,:76].reshape(len(r),19,4)/32767.; dq=np.degrees(2*np.arccos(np.clip(np.abs((qr[1:]*qr[:-1]).sum(-1)),0,1))); a,j=np.unravel_index(dq.argmax(),dq.shape)
        roll=0;rs=0;ph=np.degrees(c['phi']);sp=np.degrees(c['step'])
        for s in range(0,(f['cancel'] if 'charge' in f and f['charge']!='release' else L)-4):
            if sp[s+1:s+5].max()<1.2: roll=max(roll,abs(ph[s+4]-ph[s])); rs=s if roll==abs(ph[s+4]-ph[s]) else rs
        print(f"{n:11s} L{L:3d} c{f['cancel']:3d} h{f['hits']} wrR{wR[:L].max():4.0f}@{wR[:L].argmax()} wrL{wL[:L].max():4.0f}@{wL[:L].argmax()} twR{tR.min():4.0f}/{tR.max():3.0f} twL{tL.min():4.0f}/{tL.max():3.0f} shift{sh.max()*100:3.0f}cm@{sh.argmax()} tipmin{tip[:L,1].min():.2f}@{tip[:L,1].argmin()} sole{so[:L].min():.2f} jump{dq[:L].max():3.0f} {J[dq[:L].max(0).argmax()]}@{dq[:L].max(1).argmax()} n40={(dq[:L].max(1)>40).sum()} roll{roll:3.0f}@{rs} ひじ回りR{q('sw')[:L,0].min():.0f}/{q('sw')[:L,0].max():.0f} L{q('sw')[:L,1].min():.0f}/{q('sw')[:L,1].max():.0f}")
if __name__=='__main__':
    import time; T=time.time(); main(); print(round(time.time()-T),'s')

import os
os.environ.setdefault('NEAR','.39')
import make as M, json, re, base64, gzip, sys
from make import *
from multiprocessing import Pool
DN=np.array([0,-1.,0]); UP=-DN
GND=((-.28,-.60,-.33),(.33,-.60,.21)); FA=((-.26,-.44,.44),(.24,-.50,.14))
LUN=((-.18,-.40,-.42),(.22,-.32,.60)); STR=((-.24,-.62,.16),(.22,-.56,.42)); TUCK=((-.24,-.36,.16),(.26,-.44,-.12)); FOLD=((-.22,-.42,.46),(.24,-.50,.62)); SETL=((-.30,-.50,.10),(.30,-.54,.24))
def k(t,W,w,C,g,d,f): return K(t,W,w,C,g,d,f)
A0=(( -46,-32,3),(.02,-.06),(-76,-26,10),(.22,.08,-.32),(158,-9),FA)
ID=(( -34,-2,0),(-.20,0),(-62,-16,6),(.22,.02,-.30),(158,-16),GND)
EK=((80,-38,0),(.02,-.16),(104,-36,-24),(-.26,.13,-.43),(-128,-18),AIR_L)
def FT(y,a=-.44,b=-.50,w=.34,t=.14):
    """腰と一緒に回る足"""
    c_,s_=np.cos(np.radians(y)),np.sin(np.radians(y)); m=lambda x,h,z:(x*c_+z*s_,h,-x*s_+z*c_); return (m(-w,a,t),m(w,b,t))
TL,TR=FT(45,-.52,-.42),FT(-45,-.42,-.52)
EV=((88,-40,0),(.10,-.24),(116,-42,-20),(-.30,.14,-.40),(-170,-16),AIR_L)
EU=((66,12,0),(.34,.12),(86,18,-10),(-.20,.40,-.34),(-160,68),STR)
EL=((82,-20,0),(.05,-.08),(110,-22,-10),(-.30,.18,-.41),(-164,-4),TL)
ER=((-82,-18,0),(.05,-.08),(-132,-18,10),(.30,.20,-.42),(160,-2),TR)
TOP=((-98,-16,5),(.12,.10),(-150,-22,12),(.20,.05,-.31),(-171,44),FT(-58,-.42,-.52))
PO=os.environ.get('POSE','A')
if PO=='A': TOP=((-66,-4,5),(.14,.10),(-104,17,12),(.37,.38,-.31),(-93,-21),FT(-46,-.42,-.52))
if PO=='B': TOP=((-86,-10,5),(.10,.12),(-138,-6,12),(.30,-.02,-.34),(176,-26),FT(-58,-.42,-.52))
if PO=='C': TOP=((-110,-34,5),(-.06,.10),(-168,-44,12),(.16,-.04,-.44),(180,80),FT(-58,-.42,-.52))
LR=((-70,-1,4),(.17,.10),(-134,15,12),(.24,.34,-.35),(-165,14),AIR_R)     # 担ぎから剣を肩の上へ少し浮かせ、刀身を手前(カメラ側)へ伸ばした、共通の振りかぶり(右)
LL=((70,-1,-4),(.17,.10),(134,15,-12),(-.02,.34,-.36),(162,14),AIR_L)       # 同じ形の左
def P(t,p): return K(t,*p)
def rest(p,hold=1.):
    """止まった姿勢で、右手首が一番楽な刃の向き"""
    d=V(*p[4]); x=np.cross(d,[0,1.,0]); x/=np.linalg.norm(x); y=np.cross(d,x); bst=(1e9,None)
    for a in np.radians(np.arange(0,360,10)):
        e=x*np.cos(a)+y*np.sin(a); c=build([P(0,p),P(3,p)],3,e,e,[]); c['e']=np.tile(e,(4,1)); m=solve(c,light=True)[2].min(1).mean()
        if m<bst[0]: bst=(m,e)
    return bst[1]
def upedge(p):
    """溜め: 刃を真上へ向ける"""
    d=V(*p[4]); return unit(UP-d*(UP@d))
SLIDE=float(os.environ.get('SLIDE','.26'))   # 振る間、右手を柄の端の方へ滑らせる量
def open_arms(p,e=None,hold=1.):
    """止まる姿勢の握りを、両ひじが折りたたまれない所まで体から離す"""
    for _ in range(3):
        e_=rest(p) if e is None else e(p); c_=build([P(0,p),P(6,p)],6,e_,e_,[]); c_['H']=np.full(7,abs(hold)); c_['HR']=np.full(7,float(hold>=0)); c_['SL']=np.zeros(7); c_['LG']=np.full(7,.25*float(hold>=0)); i=solve(c_)[1][3]
        g=R.from_euler('YXZ',p[2],degrees=True).inv().apply(i['g']-i['chest']); d_=i['d']; p=p[:3]+(tuple(g),(np.degrees(np.arctan2(d_[0],-d_[2])),np.degrees(np.arcsin(np.clip(d_[1],-1,1)))))+p[5:]
    return p
if os.environ.get('TOPX'): _t=eval(os.environ['TOPX']); TOP=TOP[:2]+(_t[2],_t[0],_t[1])+TOP[5:]
import multiprocessing as mp, hashlib, pickle as pk
_dir=os.path.dirname(os.path.abspath(__file__)); _src=lambda: ''.join(open(os.path.join(_dir,x)).read() for x in ('flow.py','make.py','rig.py'))
KEYH=hashlib.md5((_src()+repr(sorted((k,v) for k,v in os.environ.items() if k in ('NEAR','CLEAR','HEAD','TOPX','POSE','RIN','ROUT','TAIL','SOLID')))).encode()).hexdigest()[:10]; CACHE=os.path.join(_dir,'cache'); os.makedirs(CACHE,exist_ok=True)
def pmap(fn,args,k=4):
    """fork だけで分担する(読み込みの途中でも使える)"""
    args=list(args); d=f'{CACHE}/tmp{os.getpid()}'; run=[]
    def done(p):
        if os.waitstatus_to_exitcode(os.waitpid(p,0)[1]): raise RuntimeError('分担した計算が失敗')
    for w in range(min(k,len(args))):
        p=os.fork()
        if p==0:
            try:
                for i in range(w,len(args),k): pk.dump(fn(args[i]),open(f'{d}_{i}','wb'))
                os._exit(0)
            except BaseException: import traceback; traceback.print_exc(); os._exit(1)
        run.append(p)
    for p in run: done(p)
    o=[]
    for i in range(len(args)): o.append(pk.load(open(f'{d}_{i}','rb'))); os.remove(f'{d}_{i}')
    return o
def kept(name,make_):
    """重い下ごしらえは、元の数字が同じなら保存した物を使う"""
    p=f'{CACHE}/{name}_{KEYH}.pkl'
    if os.path.exists(p): return pk.load(open(p,'rb'))
    v=make_(); pk.dump(v,open(p,'wb')); return v
def _settle(a): return open_arms(a[0],upedge if a[1]=='TOP' else None,a[2])
def _settle_all():
    return pmap(_settle,[(A0,'',1.),(ID,'',1.),(EK,'',-1.),(EV,'',-1.),(EU,'',-1.),(EL,'',-1.),(ER,'',0.),(TOP,'TOP',1.),(LR,'TOP',1.),(LL,'TOP',1.)])
A0,ID,EK,EV,EU,EL,ER,TOP,LR,LL=kept('pose',_settle_all)
if __name__=='__main__': print({k:np.round(v[3],2).tolist() for k,v in dict(LR=LR,LL=LL,A0=A0,ID=ID,EK=EK,EV=EV,EU=EU,EL=EL,ER=ER,TOP=TOP).items()},{k:np.round(v[4]).tolist() for k,v in dict(LR=LR,LL=LL,A0=A0,ID=ID,EK=EK,EV=EV,EU=EU,EL=EL,ER=ER,TOP=TOP).items()})
END=dict(K=EK,V=EV,U=EU,SR=ER,SL=EL)
def shift(p,**q):
    n=['W','w','C','g','d','feet']; return tuple(q.get(a,b) for a,b in zip(n,p))
# 振りに入る前に、前の技の終わりから剣を運ぶ途中の鍵 (割合, 刃先, 握り)
RETK=[(.14,(-113,-9),(-.66,-.09,-.33)),(.27,(-70,3),(-.52,-.04,-.50)),(.39,(-25,20),(-.33,.04,-.62)),(.52,(21,33),(-.05,.15,-.62)),(.64,(55,36),(.14,.22,-.52)),(.76,(89,30),(.26,.23,-.47)),(.88,(127,13),(.23,.13,-.46))]   # 振った道を逆にたどって正面へ戻り(左ひざの上を越える)、届く所へ来てから右手で握り直して、右の構えへ運ぶ
def ret(t0,end,key):
    """途中で止めた時の戻り: 32コマで空中の構え、44コマで着地"""
    mid={'K':RETK,   # 振り抜いた道を正面へ戻り、当たりの時と同じ楽な握りで右手へ持ち替えてから、右の構えへ運ぶ。剣は軸のまわりにほとんど回さない
         'V':[(.30,(-78,14),(.16,.40,-.38)),(.52,(-8,48),(.22,.34,-.30)),(.76,(82,46),(.24,.20,-.30))],
         'U':[(.35,(-176,40),(.17,.34,-.32)),(.70,(168,10),(.23,.20,-.33))],
         'SR':[(.30,(-78,18),(.12,.36,-.40)),(.52,(-8,48),(.22,.34,-.32)),(.76,(82,46),(.24,.20,-.30))],
         'SL':[(.5,(130,28),(.27,.25,-.36))]}[key]
    n=36; out=[]
    for u,d,g in mid:
        s=u*u*(3-2*u); mix=lambda a,b:tuple(np.array(a)*(1-s)+np.array(b)*s)
        out.append(K(t0+n*u,mix(end[0],A0[0]),mix(end[1],A0[1]),mix(end[2],A0[2]),g,d,tuple(mix(a,b) for a,b in zip(end[5],A0[5]))))
    return out+[P(t0+n,A0),P(t0+n+18,shift(ID,w=(-.24,0),W=(-32,-8,0),C=(-60,-20,5),d=(158,-13))),P(t0+n+44,ID)]
CL={}
def side(n): return 'R' if n.startswith('FLOW_SR') or n in ('GHEAVY_2','GHEAVY_M','GHEAVY_R2','GHEAVY_L2') else 'L'   # 振り抜く側の手で持つ
RS=('SR','HR')
def turn(b,T,spec):
    """切り上げの終わりから1回転でつなぐ途中の鍵。刃先は胸から見た向き(+が右)で決め、体の後ろへ遅らせる"""
    o=[]
    for u,az,el,g in spec:
        e=u*u*(3-2*u); y=EU[2][0]*(1-e)+b[2][0]*e; a=(az-y+180)%360-180
        o.append(P(u*T,mixp(EU,b,e,d=(a,el),g=g)))
    return o
def clip(name,keys,end,key,hold=0,**info):
    if info.get('hits') and side(name)=='L' and not info.get('base'):   # 左手で持って、左の外へ開いて振り抜く
        h=info['hits'][-1]
        for x in keys:
            if h<x['t']<keys[-1]['t']: u=min(1,(x['t']-h)/12.); x['g']=tuple(np.array(x['g'])*(1-u)+(np.array(end[3])+(np.array([-.04,.09,-.03]) if name=='FLOW_M' else 0))*u); C=x['C']; x['C']=(C[0]*(1-.16*u),)+tuple(C[1:])
    c=keys[-1]['t']; info['cancel']=c; kk=keys+([P(c+hold,end)] if hold else [])+ret(c+hold,end,key); info['length']=c+hold+36; info['total']=info['length']+44
    CL[name]=(kk,info)
LINK=['K','V','U','SR','SL']
NEXT=lambda me:dict(F=[f'FLOW_U_{me}',1],B=[f'FLOW_V_{me}',1],R=[f'FLOW_SR_{me}',1],L=[f'FLOW_SL_{me}',1],N=[{'K':'FLOW_SR_K','V':'FLOW_U_V','U':'FLOW_V_U','SR':'FLOW_V_SR','SL':'FLOW_V_SL'}[me],1])
SRC=dict(K=['FLOW_1'],V=['FLOW_A','FLOW_M'],**{x:[f'FLOW_{x}_{p}' for p in LINK] for x in ('U','SR','SL')})
def PLN(p,th,a0=7,e0=2):
    """1枚の平らな面の上の刃先の向き。p=当たりから手前へ戻る角度(振り抜きは負)、th=面の傾き(90で縦)"""
    p,th=np.radians([p,th]); F=V(a0,e0); r_=np.array([-F[2],0,F[0]]); r_/=np.linalg.norm(r_); u_=np.cross(r_,F); d=np.cos(p)*F+np.sin(p)*(np.cos(th)*r_+np.sin(th)*u_)
    return (np.degrees(np.arctan2(d[0],-d[2])),np.degrees(np.arcsin(d[1])))
def PLM(p,th): a,e=PLN(p,th,4,0); return (-a,e)
def swingL(h,th=45,lo=0,far=(-134,-14),ft=None):
    """右の振りかぶりから左下へ。体が先に回り、剣は手前に残ってから、自機のまわりを一気に回って振り切る。h=当たり th=面の傾き lo=振り抜いた体の沈み"""
    return [k(h-6.6,(-60,-3,3),(.18,.09),(-117,12,11),(.27,.39,-.32),(-174,10),AIR_R),
     k(h-5.0,(-47,-7,1),(.17,.06),(-96,6,8),(.31,.45,-.28),PLN(163,th),AIR_R),
     k(h-3.6,(-32,-11,0),(.15,.03),(-70,1,5),(.33,.47,-.30),PLN(130,th),AIR_R),
     k(h-2.0,(-15,-18,0),(.11,-.01),(-42,-9,1),(.31,.41,-.38),PLN(78,th),AIR_R),
     k(h,(6,-26,0),(.06,-.08),(-14,-18,-4),(.30,.28,-.44),PLN(4,th),AIR_R),
     k(h+3.2,(54,-34-lo*.5,0),(.00-lo*.004,-.13),(60,-30-lo*.5,-15),(.15,.25,-.48),PLN(-78,th-5 if ft is None else ft),AIR_L),
     k(h+8.,(86,-42-lo,0),(-.04-lo*.006,-.22-lo*.004),(134,-39-lo,-27),(.06,.19,-.47),far,AIR_L)]
def swingR(h,th=45,to=()):
    """左の振りかぶりから右下へ"""
    return [k(h-7.6,(62,-3,-3),(.18,.09),(118,12,-11),(-.02,.40,-.33),(176,9),AIR_L),
     k(h-6,(48,-6,-1),(.18,.07),(94,7,-9),(.0,.45,-.32),PLM(163,th),AIR_L),
     k(h-4.4,(30,-10,0),(.15,.02),(62,1,-7),(.04,.45,-.36),PLM(128,th),AIR_L),
     k(h-2.4,(10,-20,0),(.09,-.08),(20,-12,-6),(.11,.36,-.43),PLM(76,th),AIR_L),
     k(h,(-13,-28,0),(.03,-.20),(-24,-24,-6),(.20,.24,-.47),PLM(4,th),LUN)]+list(to)
def deep(p,s=1,**q):
    """溜めている間: 気づくか気づかないかだけ、深くねじって沈む"""
    return shift(p,**{**dict(W=(p[0][0]*1.03,p[0][1],p[0][2]),w=(p[1][0]-.02*s,p[1][1]+.01),C=(p[2][0]*1.03,p[2][1],p[2][2]),g=(p[3][0],p[3][1]+.005,p[3][2]),d=(p[4][0]-np.sign(p[4][0]),p[4][1]+2)),**q})
def settle(p,a=6,b=4,**q):
    """剣が先に止まり、体だけ少し行き過ぎてから戻る"""
    s=np.sign(p[2][0]); return shift(p,**{**dict(W=(p[0][0]+s*7,p[0][1]-4,p[0][2]),w=(p[1][0]-.05,p[1][1]-.04),C=(p[2][0]+s*12,p[2][1]-3,p[2][2]-s*2),d=(p[4][0]-s*a,p[4][1]-b)),**q})
# 1段目 袈裟。担ぎから少し浮かせた形で溜め、左下へ一気に振り抜く
AF,AG=0,15
# 手前に横たえる振りかぶり(右): 腰→腹→胸の順にねじって胸の前面を手前(カメラ側)へ向け、刀身を自機の手前へ水平に横たえる
LRX=((-103,-2,3),(.17,.10),(-175,8,6),(.13,.30,-.34),(-92,1),AIR_R)
S0=10.5
# 基本の振り(2026-12-28 ユーザーが決めた5枚): LRX=振りかぶり OUTA=振り出し HITA=当たり MIDA=左下を通る EKA=止め(A案)
OUTA=((-18,-17,0),(.12,-.01),(-56,-4,-6),(.33,.49,-.36),PLN(134,45),AIR_R)
HITA=((8,-26,-30),(.06,-.09),(-5,-10,-32),(.204,.108,-.520),PLN(4,45),AIR_R)
MIDA=((47,-34,0),(.03,-.14),(56,-29,-13),(-.489,-.188,-.395),(-75,-32),AIR_L)
EKA=((80,-38,0),(.02,-.16),(100,-36,-24),(-.755,-.086,-.225),(-140,-10),AIR_L)
BASE0,BASE1=179.,217.   # 構えの左手の握りの向き(始め, 終わり)
GRIP=205.   # 左手の握りの向き(柄を軸に、度)。振りかぶりから止めまで変えない=左手だけで流す時、手のひらが下
TS=-.04     # 右手をつばに付ける
def cutL(h,th=45):
    """体が先、剣が後の袈裟。手前に横たえた剣を、腰→胸の順にほどく体が引き、自機のまわりを約270度回して斬る。剣は先に止まり、体が行き過ぎる"""
    return [k(h-8.2,(-80,-4,3),(.17,.08),(-146,7,7),(.15,.33,-.36),(-113,-4),AIR_R),
     k(h-6.2,(-54,-9,2),(.16,.05),(-114,4,4),(.25,.42,-.35),(-148,-9),AIR_R),
     k(h-4.5,(-34,-13,1),(.14,.02),(-84,0,-1),(.32,.50,-.33),PLN(168,th),AIR_R),
     P(h-3,OUTA),
     k(h-1.6,(-5,-22,-14),(.09,-.05),(-31,-8,-20),(.29,.33,-.47),PLN(72,th),AIR_R),
     P(h,HITA),
     *[k(h+t,*[tuple(np.array(HITA[x])*(1-t/5)+np.array(MIDA[x])*t/5+np.array(z)) for x,z in ((0,(0,0,0)),(1,(0,0)),(2,(c_,0,0)))],g,{1:PLN(-16,th),2:PLN(-34,th),3:(PLN(-52,th)[0],PLN(-52,th)[1]+float(os.environ.get('UPD','7'))),4:(-61,-31+float(os.environ.get('UPD','7'))*.6)}[t],tuple(tuple(np.array(a)*(1-t/5)+np.array(b)*t/5) for a,b in zip(AIR_R,AIR_L)))   # 当たりの直後: 柄を前へ押し出し、胸を先に左へ回して、柄の端に胴体の前をくぐらせる
       for t,c_,g in ((1,3,(.21,.0,-.51)),*eval(os.environ.get('MK','((2,14,(.04,-.09,-.76)),(3,16,(-.23,-.18,-.77)),(4,8,(-.45,-.23,-.60)))')))],
     P(h+5,shift(MIDA,d=(-75,-32+float(os.environ.get('MD','2.5'))))),
     k(h+8,(66,-37,0),(.01,-.16),(82,-33,-19),(-.65,-.14,-.31),(-110,-25),AIR_L)]
clip('FLOW_1',[P(0,A0),
 k(6.5,(-62,-12,3),(.10,.03),(-106,-4,12),(.29,.23,-.34),(172,0),AIR_R),k(11,(-92,-5,3),(.15,.08),(-152,4,9),(.20,.27,-.34),(-136,0),AIR_R),
 P(16,LRX),P(42-S0,shift(LRX,W=(-105,-2,3),C=(-178,8,6),d=(-90,0),w=(.15,.11)))]+cutL(42)+[P(55,shift(EKA,C=(98,-36,-24),d=(-140,-10))),P(61,shift(EKA,W=(84,-40,0),w=(-.01,-.18),C=(106,-38,-25),d=(-142,-11))),P(72,EKA)],EKA,'K',base=1,pins=[39,42,47,55],cuts=[(38,43)],flow=(42,72),hits=[42],damage=[48.],heavy=[0],track=3.,edge0='A0',keep=[(16,32),(40,46)],next=NEXT('K'),frm=[],after=0)
def lead(p,mid,t,end): return [P(0,END[p])]+[K(u*t,*q) for u,q in mid]
def mixp(a,b,s,**q):
    m=lambda x,y:tuple(np.array(x,float)*(1-s)+np.array(y,float)*s); r=[m(a[i],b[i]) for i in range(5)]+[tuple(m(x,y) for x,y in zip(a[5],b[5]))]; return shift(tuple(r),**q)
# 下: 溜め
_L=[(.28,(-78,16)),(.52,(-6,50)),(.76,(86,58))]; _G=[(.14,.38,-.38),(.22,.36,-.32),(.24,.22,-.30)]
VIA={'K':_L,'SL':_L,'V':_L,'U':[(.26,(-92,72)),(.5,(0,70)),(.76,(92,64))],'SR':[(.5,(164,20))]}
GVIA={'K':_G,'SL':_G,'V':_G,'U':[(.13,.38,-.33),(.18,.34,-.33),(.22,.22,-.32)],'SR':[(.26,.12,-.36)]}
if PO=='A':   # 剣を立てて頭の上を越え、右肩の後ろへ垂らす
    _L=[(.28,(-72,24)),(.52,(-14,64)),(.76,(178,66)),(.90,(-128,24))]; _G=[(.16,.38,-.38),(.22,.46,-.30),(.26,.50,-.20),(.27,.49,-.12)]
    VIA={'K':_L,'SL':_L,'V':_L,'U':[],'SR':[(.35,(172,38)),(.66,(-172,56)),(.88,(-126,14))]}; GVIA={'K':_G,'SL':_G,'V':_G,'U':[],'SR':[(.29,.32,-.36),(.28,.47,-.24),(.27,.49,-.13)]}
    VIA['K']=[(.13,(-114,2)),(.30,(-78,24))]+_L[1:]; GVIA['K']=[(-.22,.22,-.52),(.02,.35,-.47)]+_G[1:]   # 左手で運ぶ間は、柄を体から前へ離す
for p in LINK:
    n={'U':36,'SR':26}.get(p,40); s=lambda u:u*u*(3-2*u)
    ks=[P(0,END[p])]+[P(u*n*.8,mixp(END[p],TOP,s(min(1,u)),d=d,g=g)) for (u,d),g in zip(VIA[p],GVIA[p])]+[P(n*.8,shift(TOP,w=(.155,.09))),P(n,TOP)]
    if p=='U':   # 切り上げの流れのまま左へ回り、背中側で剣を抱える
        n=42; ks=[P(0,EU)]+turn(TOP,n,[(.25,-62,72,(.13,.42,-.32)),(.50,-110,74,(.19,.47,-.27)),(.75,-170,44,(.25,.50,-.17))])+[P(n,TOP)]
    ks[0]['stage']=(n,3,1.5)
    clip(f'FLOW_V_{p}',ks,TOP,'SL',charge='windup',hits=[],damage=[],heavy=[],next={'H':['FLOW_H',0],'0':['FLOW_A',0]},frm=SRC[p],src=p,edge1='TOP',spin=(n,0) if p=='U' else None)
def hold():
    a=TOP; ks=[P(0,a)]
    if PO: return ks+[P(t,shift(a,w=(a[1][0]+y,a[1][1]),W=(a[0][0]+y*60,a[0][1],a[0][2]),C=(a[2][0]+y*90,a[2][1]-y*30,a[2][2]))) for t,y in ((20,-.05),(27,-.04),(33,-.06),(52,-.08),(58,-.07),(65,-.10),(96,-.11))]
    # 溜まるほど深くひねって沈み、剣を抱え込む。段階が上がる直前だけ、少し浮く
    low=lambda y,c,el,wz=.10:shift(a,w=(y,wz),W=(-98-c*.6,-16-c*.5,5),C=(-150-c,-22-c*.6,12),d=(189+c*.4,el),g=(.20-c*.001,.05-c*.002,-.31+c*.001))
    ks+=[P(20,low(.05,4,42)),P(27,low(.07,5,42)),P(33,low(.02,8,40)),P(52,low(.0,10,39)),P(58,low(.025,11,39)),P(65,low(-.03,13,37)),P(96,low(-.04,14,36))]; return ks
hk=hold(); HE=(hk[-1]['W'],hk[-1]['w'],hk[-1]['C'],hk[-1]['g'],hk[-1]['d'],TOP[5])
clip('FLOW_H',hk,HE,'SL',charge='hold',hits=[],damage=[],heavy=[],levels=[28,60],next={'0':['FLOW_A',0],'1':['FLOW_A',0],'2':['FLOW_M',0]},frm=[f'FLOW_V_{p}' for p in LINK],edge0='TOP',edge1='TOP')
def smash(big):
    """担いだ剣を肩から浮かせて、もう一段深くねじり、体から先に回して、縦に近い袈裟で叩き落とす"""
    a=HE if big else TOP; h=23 if big else 17; b=3 if big else 0; up=shift(LR,W=(-72-b,1,4),w=(.21,.12),C=(-130-2*b,15,12),d=(-162,13),feet=TOP[5])
    ks=[P(0,a),P(h-10.5 if not big else 8,up)]+([P(14,deep(up))] if big else [])+swingL(h,56,4 if big else 2,(EV[4][0]+26,EV[4][1]-4),34)
    e=EV; ks+=[P(h+16,settle(e,5,3)),P(90 if big else 66,e)]
    ks[0]['stage']=(ks[-1]['t'],2.5,1.2); return ks
clip('FLOW_A',smash(0),EV,'V',charge='release',hits=[17],damage=[72.],heavy=[0],power=[1.0,1.3,1.3],next=NEXT('V'),frm=[f'FLOW_V_{p}' for p in LINK]+['FLOW_H'],cuts=[(12,25)],keep=[(2,8)],edge0='TOP')
clip('FLOW_M',smash(1),EV,'V',charge='max',hits=[23],damage=[137.],heavy=[0],next=NEXT('V'),frm=['FLOW_H'],cuts=[(18,31)],keep=[(8,14)],edge0='TOP')
# 上: 低く寄って切り上げ
RU=((-72,-46,4),(-.16,-.06),(-134,-34,10),(.33,.04,-.40),(150,-16),LUN)
UVIA={'K':[(.26,(-76,16),(.08,.38,-.44)),(.50,(-6,52),(.22,.34,-.32)),(.74,(88,42),(.26,.20,-.30))],'SL':[(.26,(-74,18),(.12,.36,-.40)),(.50,(-6,52),(.22,.34,-.32)),(.74,(88,42),(.26,.20,-.30))],
 'V':[(.26,(-74,16),(.14,.38,-.40)),(.50,(-6,52),(.22,.34,-.32)),(.74,(88,42),(.26,.20,-.30))],'U':[(.4,(-168,14),(.16,.38,-.17)),(.72,(150,4),(.28,.20,-.30))],'SR':[(.5,(140,6),(.31,.16,-.36))]}
for p in LINK:
    n={'U':36,'SR':18}.get(p,24); s=lambda u:u*u*(3-2*u)
    ks=[P(0,END[p])]+[P(u*n,mixp(END[p],RU,s(u),d=d,g=g)) for u,d,g in UVIA[p]]+[P(n,RU)]; h=n+17
    if p=='U': ks=[P(0,EU)]+turn(RU,n,[(.25,-34,50,(.12,.36,-.36)),(.50,0,32,(.17,.30,-.38)),(.75,22,2,(.26,.11,-.38))])+[P(n,RU)]
    ks+=[P(h-8,deep(RU,d=(152,-17))),
     k(h-6,(-58,-44,3),(-.17,-.10),(-116,-35,9),(.32,.05,-.41),(134,-17),LUN),
     k(h-3.8,(-40,-38,1),(-.12,-.15),(-84,-35,5),(.31,.07,-.41),(92,-14),LUN),
     k(h-2,(-23,-26,0),(-.02,-.17),(-56,-26,-1),(.28,.10,-.44),(50,-8),LUN),
     k(h,(-6,-12,0),(.08,-.17),(-28,-14,-6),(.25,.14,-.46),(14,-1),LUN),
     k(h+3.5,(40,6,0),(.26,-.06),(44,8,-14),(.30,.35,-.40),(-42,46),STR),
     k(h+8.5,(59,17,0),(.42,.05),(88,25,-14),(.31,.45,-.30),(-92,72),STR),
     k(h+15,(63,16,0),(.42,.09),(96,23,-12),(.31,.44,-.29),(-142,70),STR),P(h+28,EU)]
    clip(f'FLOW_U_{p}',ks,EU,'U',hits=[h],damage=[54.],heavy=[0],track=3.4,next=NEXT('U'),frm=SRC[p],cuts=[(h-5,h+9)],keep=[(n+1,h-9)],src=p,spin=(n+15,1.8) if p=='U' else None)
# 左右: その場の2連
WR=shift(LR,feet=TR); WL=shift(LL,feet=TL)
# 十字斬り: どちらも上から斜め下へ。CR=右上→左下、CLf=左上→右下
CR=lambda h,e:[k(h-4,(-50,-6,4),(.12,.02),(-88,2,16),(.28,.44,-.34),(112,62),FT(-25)),k(h,(8,-20,0),(.05,-.10),(-26,-16,6),(.27,.25,-.47),(8,e),FT(0)),k(h+5,(58,-30,0),(.12,-.04),(66,-38,-10),(.08,.10,-.46),(-68,-32),FT(25))]
CLf=lambda h,e:[k(h-4,(50,-6,-4),(.12,.02),(62,2,-16),(.08,.44,-.36),(-112,62),FT(25)),k(h,(-20,-20,0),(.05,-.10),(-40,-16,-6),(.20,.25,-.47),(-4,e),FT(0)),k(h+5,(-60,-30,0),(.12,-.04),(-88,-38,10),(.30,.10,-.42),(70,-32),FT(-25))]
over=dict(EL=((92,-10,0),(.08,.0),(150,-8,-12),(-.06,.26,-.38),(172,22),TL),ER=((-92,-8,0),(.08,.0),(-150,-4,10),(.31,.27,-.35),(-172,24),TR))
_S=[(.3,(-76,22),(.12,.36,-.40)),(.6,(12,48),(.22,.34,-.36)),(.82,(100,34),(.28,.28,-.34))]
SVIA={(p,'SR'):[] for p in LINK}|{(p,'SL'):_S for p in LINK}|{('SL','SR'):[(.3,(80,26),(.24,.30,-.44)),(.55,(-10,56),(.12,.38,-.42)),(.8,(-104,50),(.08,.44,-.44))],('U','SR'):[],('U','SL'):[(.27,(-88,68),(.13,.38,-.33)),(.52,(4,60),(.20,.36,-.34)),(.78,(96,44),(.27,.28,-.34))],('SL','SL'):[]}
N0={('K','SR'):12,('SR','SR'):9,('V','SR'):13,('U','SR'):15,('SL','SR'):24,('K','SL'):24,('SR','SL'):24,('V','SL'):24,('U','SL'):34,('SL','SL'):9}
_sw=lambda D:{({'SR':'SL','SL':'SR'}.get(p,p),x):v for (p,x),v in D.items()}   # 右2連は右、左2連は左で終わる
SVIA=_sw(SVIA); N0=_sw(N0)
# 左の終わり・右の終わりから、剣を立てて頭の上を越え、反対の肩の上へ
OVR=[(.13,(-114,2),(-.22,.22,-.52)),(.30,(-78,24),(.02,.35,-.47)),(.52,(-14,64),(.22,.46,-.30)),(.76,(178,60),(.26,.48,-.23)),(.90,(-170,30),(.26,.42,-.29))]
OVL=[(.28,(80,24),(.24,.32,-.42)),(.52,(14,64),(.10,.46,-.34)),(.76,(-178,60),(.0,.46,-.28)),(.90,(168,30),(-.03,.41,-.31))]
for _p in ('K','V','SL'): SVIA[_p,'SL']=OVR
SVIA['SR','SR']=OVL; SVIA['SR','SL']=[]; SVIA['SL','SR']=[]
SVIA['K','SR']=[(.45,(-166,0),(-.20,.19,-.50))]
GAP=26; PULL=4   # 剣先を真後ろ（プレイヤー側）へ引いて見せるコマ
# 回る間の姿勢（胸から見て、剣は後ろへ引きずる）: 腰の向き, 胸の向き, 刃先の向き, 刃先の高さ
WH=lambda w,c,az,el:((w,-16,0),(.10,-.06),(c,-14,0),(.18+.10*(-c/90.),.14,-.45),(az,el),FT(w*.45))
WR_=lambda w,c,az,el:shift(WH(w,c,az,el),g=(.17-.05*(c/90.),.14,-.46))
UPR=lambda h:[k(h-4,(48,-22,0),(.06,-.12),(56,-20,4),(.06,.14,-.46),(-88,int(os.environ.get('LO','-25'))),FT(25)),k(h,(-16,-14,0),(.08,-.06),(-40,-14,1),(.20,.20,-.47),(-4,2),FT(0)),k(h+5,(-60,4,0),(.18,.06),(-94,-4,-3),(.29,.30,-.40),(82,int(os.environ.get('HI','38'))),FT(-25))]
UPL=lambda h:[k(h-4,(-48,-22,0),(.06,-.12),(-86,-24,-10),(.30,.10,-.43),(86,-27),FT(-25)),k(h,(8,-12,0),(.08,-.04),(-26,-10,-4),(.27,.20,-.47),(8,2),FT(0)),k(h+5,(58,4,0),(.18,.06),(70,6,8),(.08,.40,-.40),(-78,44),FT(25))]
def rot(y,L,R):
    c_,s_=np.cos(np.radians(y)),np.sin(np.radians(y)); m=lambda q:(q[0]*c_+q[2]*s_,q[1],-q[0]*s_+q[2]*c_); return (m(L),m(R))
SPN=lambda y:rot(y,(-.20,-.34,-.16),(.20,-.40,.50))          # 回る間: 片ひざを抱え、もう片方を後ろへ伸ばす
FIN=lambda g:rot(g*50,(-.30,-.40,-.34),(.30,-.44,.52))          # 決め: 前後に大きく開く
def SP(w,c,az,el,y):
    u=c/90.; return ((w,-46,0),(y+.05,-.06),(c,-48,0),(.18-.09*u,.17,-.45),(az,el),SPN(w*.6))
FR=((-84,2,0),(.22,.08),(-134,0,-6),(.31,.27,-.38),(148,22),FIN(-1)); FLF=((84,2,0),(.22,.08),(124,0,6),(.20,.29,-.42),(-150,22),FIN(1))
for x in ('SR','SL'):
    for p in LINK:
        n=N0[p,x]; s=lambda u:u*u*(3-2*u); a,b=(WL,WR) if x=='SR' else (WR,WL)
        ks=[P(0,END[p])]+[P(u*n,mixp(END[p],a,s(u),d=d,g=g)) for u,d,g in SVIA[p,x]]+[P(n,a)]; h=n+10+PULL; h2=h+GAP
        if (p,x)==('U','SL'): ks=[P(0,EU)]+turn(WR,n,[(.25,-34,50,(.12,.36,-.36)),(.50,10,38,(.18,.36,-.37)),(.75,62,22,(.26,.36,-.33))])+[P(n,a)]
        ks+=[P(n+PULL+2,deep(a))]
        # 一撃目は、踏み込みながら上から斜め下へ深く。その低い形を溜めにして跳び、体を寝かせて剣を後ろへ引きずりながら1回転。
        # 二撃目は、遅れて来た剣で反対の角の下から斜め上へ大きく斬り上げ、伸び切った形で止める
        if x=='SR':
            ks+=[*swingR(h,45),k(h+4,(-60,-40,6),(.11,-.20),(-92,-40,10),(.29,.10,-.44),(78,-19),LUN),
             P(h+9,SP(-52,-86,58,-20,.22)),P(h+GAP//2+1,SP(-2,-20,-8,-17,.32)),P(h2-7,SP(46,48,-82,-18,.29)),
             k(h2-3,(44,-20,0),(.21,-.12),(46,-18,4),(.07,.16,-.46),(-80,-12),SPN(40)),k(h2,(-12,-14,0),(.15,-.10),(-28,-14,2),(.20,.20,-.47),(-4,2),LUN),k(h2+4,(-66,-4,0),(.22,.05),(-104,-4,-6),(.31,.26,-.42),(92,18),FIN(-1)),
             P(h2+9,FR),P(h2+14,mixp(FR,ER,.12)),P(h2+22,ER)]; e,key=ER,'SL'
        else:
            ks+=[*swingL(h,45)[:5],k(h+4,(60,-40,-6),(.11,-.20),(72,-40,-10),(.08,.10,-.46),(-78,-19),LUN),
             P(h+9,SP(52,56,-36,-20,.22)),P(h+GAP//2+1,SP(2,-10,16,-17,.32)),P(h2-7,SP(-46,-82,90,-18,.29)),
             k(h2-3,(-44,-20,0),(.21,-.12),(-78,-18,-6),(.30,.13,-.43),(78,-12),SPN(-40)),k(h2,(8,-14,0),(.15,-.10),(-26,-12,-4),(.27,.20,-.47),(8,2),LUN),k(h2+4,(64,-4,0),(.22,.05),(82,-4,6),(.22,.26,-.43),(-92,18),FIN(1)),
             P(h2+9,FLF),P(h2+14,mixp(FLF,EL,.12)),P(h2+22,EL)]; e,key=EL,'SR'
        ks[0]['stage']=(h2+22,2.5,1.2,h+4,h2-3)
        clip(f'FLOW_{x}_{p}',ks,e,key,hits=[h,h2],damage=[34.,34.],heavy=[],track=.35,still=1,next=NEXT(x),frm=SRC[p],cuts=[(h-5,h+4),(h2-1,h2+5)],keep=[(n+1,h-9)],src=p,spin=(n+3,1.5) if (p,x)==('U','SL') else None,whirl=(h+4,h2-3,-1 if x=='SR' else 1))
exec(compile(open(os.path.join(_dir,'heavy.py')).read(),'heavy.py','exec'))
exec(compile(open(os.path.join(_dir,'normal.py')).read(),'normal.py','exec'))
EDG={}; import os
TAIL=float(os.environ.get('TAIL','-20'))
RIN=float(os.environ.get('RIN','3')); ROUT=float(os.environ.get('ROUT','6'))
from make import *
EA,EI=kept('rest',lambda:(rest(A0),rest(ID)))
RA,RB=1,11   # 当たって両腕が伸び切った直後から、振っている間に手が柄を離れ切るまで
RG=(9,17,28)   # 戻りの持ち替え: 右手が握り始める、握り終わる、左手が握り直し始める(止めの終わりから数えて)
def holds(name,info):
    """両手の握り具合(左,右)。左へ振り抜く技は左手、右へ振り抜く技(右2連)は右手だけで持つ。次の技の出だしで、離した手を握り直す"""
    n=info['total']; f=np.arange(n+1.); q=lambda a,b:(lambda u:u*u*(3-2*u))(np.clip((f-a)/(b-a),0,1)); H=np.ones(n+1); HR=np.ones(n+1)
    if name=='NORMAL_S': return H,HR   # 両手で握ったまま
    c=info['cancel']; p=info.get('src'); z=min(24,(info['hits'] or [99])[0]-5)
    if info.get('derive'):   # 回り込みの間は、片手のまま運ぶ
        w=q(c+8,c+28)
        if p in RS: H*=w
        else: HR*=w
        return H,HR
    if p in RS: H*=q(4,z)
    elif p: HR*=q(4,z)
    if info['hits']:
        h=info['hits'][-1]; w=1-q(h+RA,h+RB)*(1-q(c+8,c+28))
        if info.get('base'): HR*=1-q(h+1,h+float(os.environ.get("HRE","3.4")))*(1-q(c+float(os.environ.get('RH','18')),c+float(os.environ.get('RH','18'))+7))   # 右手は、当たって腕が伸び切った直後に抜ける。左手は離さない
        elif info.get('flow'): HR*=1-q(h+RA,h+RB)*(1-q(c+RG[0],c+RG[1])); H*=1-q(c+RG[1],c+RG[1]+6)*(1-q(c+RG[2],c+RG[2]+8))   # 戻り: 右手が先に握り、左手は離して握り直す。柄を手の中で回さない
        elif side(name)=='R': H*=w
        else: HR*=w
    return H,HR
def slides(name,info):
    """右手の柄の端への滑り SL と、右手から左手までの間隔 LG。当たる時だけ端寄りに持ち、振り抜きでは、持っている手を刃のすぐ手前まで寄せる"""
    n=info['total']; f=np.arange(n+1.); q=lambda a,b:(lambda u:u*u*(3-2*u))(np.clip((f-a)/(b-a),0,1)); c=info['cancel']; S=np.zeros(n+1); p=info.get('src'); lg=np.ones(n+1)
    if info.get('base'):   # 右手は、振りかぶりから当たりまでつばに付けたまま。左手だけになったら、左手がつばの近くへ寄る
        h=info['hits'][0]; return TS*q(0,12)*(1-q(c+20,c+60)),(.25+.16*q(h-9,h-.5)*(1-q(c,c+14)))*(1-q(h+1.1,h+5.7)*(1-q(c+4,c+14)))
    if name=='NORMAL_S':
        for h in info['hits']: S=np.maximum(S,SLIDE*q(h-9,h-2)*(1-q(h+1,h+8)))
        return S,.25-.07*S/.20
    if info['hits']: h,e=info['hits'][0],info['hits'][-1]; w=(23,14) if name[5:7] in ('SR','SL') else (12,2); S=SLIDE*q(h-w[0],h-w[1])*(1-q(e+1,e+16))
    if info.get('derive'): lg*=(1. if p in RS else q(c+8,c+26))
    elif p and p not in RS: lg*=q(5,23)
    if info['hits'] and side(name)=='L': e=info['hits'][-1]; lg*=1-q(e+3,e+18)*(1-q(c+8,c+26))
    return S,(.25-.07*S/.20)*lg
def tailof(name,info,cu):
    """同じ技の終わりは、どの技から来ても同じ刃の向きにそろえる"""
    if name.startswith('GHEAVY'):
        x=info.get('derive') and info['src']; return (0,info['cancel'],EDG[x]) if x and x in EDG else None
    x=name.split('_')[1]; x='V' if x in 'AM' else x
    if name not in ('FLOW_1','FLOW_A') and not name.endswith('_K') and x in EDG: return (cu[-1][1],info['cancel'],EDG[x])
    return (cu[-1][1],info['cancel'],TAIL) if name.startswith('FLOW_SL') and TAIL<900 else None
def make(name):
    import make as _m; _m.GR,_m.GL=(np.array([.110,-.061,0]),np.array([-.110,-.061,0])) if name=='NORMAL_S' else (np.array([.168,-.058,0]),np.array([-.168,-.058,0])); _m.HITS[:]=CL[name][1]['hits'];   # ノーマルの表は、手から握りまでの長さが違う
    _m.HOLDPHI=CL[name][1].get('flow'); _m.LOCK=CL[name][1].get('lock'); _m.RETPHI=(CL[name][1]['cancel'],CL[name][1]['length'],EA) if CL[name][1].get('flow') else None
    _m.SMB,_m.SMD=(float(os.environ.get('SB','.6')),.8) if name=='FLOW_1' else (1.7,1.2)
    _m.LAG.update(dict(W=0.,w=0.,C=0.) if CL[name][1].get('base') else {x:_m.LAG0[x] for x in 'WwC'})   # 決めポーズは、体と剣を同じコマで合わせる。先行は鍵の並びで作る
    if CL[name][1].get('base'): _m.HITS[:]=CL[name][1]['pins']
    _m.NECK,_m.HTURN=(115.,125.) if name=='FLOW_1' else (100.,108.)   # 深くねじる間も、頭は敵の方を見続ける
    _m.LOWAT=eval(os.environ.get('LA','{44:.31,45:.30,46:.28,47:.25,48:.23,49:.22}')) if name=='FLOW_1' else {}
    _m.HIGH=.68 if name[5:7]=='SL' else .58 if name[5:7]=='SR' else float(os.environ.get('HI1','.08')) if name=='FLOW_1' else .28 if name in ('FLOW_A','FLOW_M') else .36; q=name.startswith('FLOW_SR'); u=name.startswith('FLOW_U'); _m.TWK=float(os.environ.get('TWK','8')) if q else float(os.environ.get('UTWK','8')) if u else 1.; _m.RATE=float(os.environ.get('RATE','1.0')) if q else float(os.environ.get('URATE','1.0')) if u else .55
    ks,info=CL[name]; e0=info.get('edge0'); e1=info.get('edge1'); p=info.get('src')
    if p: e0=EDG[p]
    if isinstance(e0,str): e0=EDG[e0] if e0!='A0' else EA
    if isinstance(e1,str): e1=EDG[e1]
    n=info['total']; HH=holds(name,info); ROUT_=1. if info.get('base') else ROUT   # 右手を離したら、右腕の線に剣を引かせない
    cu=info.get('cuts',[]); f=np.arange(n+1.); L=np.zeros(n+1); RI=3 if u else RIN
    for h in info['hits']: L=np.maximum(L,np.clip(np.minimum((f-(h-1-RI))/RI,((h+1+ROUT_)-f)/ROUT_),0,1))
    L=L*L*(3-2*L); fore=None
    for k in range(3):   # 刃の向き → 前腕の向き → 刃の向き、と決め直す
        ei=None if name=='NORMAL_S' else HIe if name[0]=='G' else EI; c=build(ks,n,e0,ei,cu,fore,tailof(name,info,cu)) if e1 is None else fixed(ks,n,e0,e1,info['cancel'],fore,ei)
        c['H'],c['HR']=HH; c['PINS']=[info['cancel']]; c['SL'],c['LG']=slides(name,info)
        if info.get('flow'): c['WL']=np.where(f>info['cancel']+2,.08,1.)   # 戻りの都合で、振りの握りを変えない
        if info.get('base'): h_=info['hits'][0]; q=lambda a,b:(lambda u:u*u*(3-2*u))(np.clip((f-a)/(b-a),0,1)); C_=info['cancel']; c['AZV']=np.radians(BASE0+(GRIP-BASE0)*q(0,14)+(BASE1-GRIP)*q(C_+40,n-4)); c['OFA']=(90,11); u_=np.clip(np.minimum((f-(h_-8))/4,(C_+6-f)/6),0,1); c['SMOV']=.6; c['PWM']=1+float(os.environ.get('PW','8'))*u_; c['SGM']=1+4*u_; c['LL']=q(h_+3,h_+6)*(1-q(C_+5,C_+14))
        if info['hits']: h_=info['hits'][-1]; u=np.clip((f-h_-RB)/18.,0,1); c['FP']=np.where(f<h_,0.,1-u*u*(3-2*u))
        
        for a_,b_ in info.get('keep',[]): c['KEEP']=np.maximum(c.get('KEEP',np.zeros(n+1)),2.5*np.clip(np.minimum((f-a_+4)/4,(b_+4-f)/4),0,1))   # 溜めの間は、決めた形を崩さない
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
def fixed(ks,n,e0,e1,c0,fore,EI):
    a=[x for x in ks if x['t']<=c0]; b=[x for x in ks if x['t']>=c0]; b=[dict(x,t=x['t']-c0) for x in b]
    A=build(a,c0,e0,e1,[],None if fore is None else (fore[0][:c0+1],fore[1][:c0+1])); B=build(b,n-c0,e1,EI,[],None if fore is None else (fore[0][c0:],fore[1][c0:]))
    return {q:np.concatenate([A[q],B[q][1:]]) for q in A}
def endedge(name,at): return make(name)[0]['e'][at]
EDG['TOP']=upedge(TOP); EDG['HT']=upedge(HT)
def _edge(a): return endedge(*a)
def _edges():
    o={}
    o['K'],o['V']=pmap(_edge,[('FLOW_1',72),('FLOW_A',CL['FLOW_A'][1]['cancel'])])
    EDG.update(o)
    o['U'],o['SR'],o['SL'],o['HK']=pmap(_edge,[(f'FLOW_{x}_K',CL[f'FLOW_{x}_K'][1]['cancel']) for x in ('U','SR','SL')]+[('GHEAVY_1',80)])
    EDG['HK']=o['HK']; o['HR']=endedge('GHEAVY_2',80)
    return o
EDGP='../out/edge.pkl'
EDG.update(pk.load(open(EDGP,'rb')) if os.environ.get('DRAFT') and os.path.exists(EDGP) else kept('edge',_edges))
if not os.environ.get('DRAFT') or not os.path.exists(EDGP): pk.dump({x:EDG[x] for x in ('K','V','U','SR','SL','HK','HR')},open(EDGP,'wb'))
def stances():
    a=ID; b=shift(ID,w=(-.222,0),W=(-33,-3,0),C=(-61,-19,6),g=(.22,.012,-.30),d=(158,-17.5))
    r,_=solve(build([P(-48,a),P(-24,b),P(0,a),P(24,b),P(48,a),P(72,b),P(96,a)] if False else [P(0,a),P(24,b),P(48,a)],48,EI,EI,[])); rows=list(r[:48])
    one=lambda p,e=None:solve(build([P(0,p),P(6,p)],6,rest(p) if e is None else e,rest(p) if e is None else e,[]))[0][3]
    rows.append(one(((-6,-14,0),(-.12,0),(-22,-26,3),(.28,.03,-.26),(158,-10),((-.27,-.69,-.34),(.23,-.73,.2)))))
    rows.append(one(A0,EA)); rows.append(one(A0,EA)); return np.array(rows)
def main():
    t,old=load(); t=open('../out/poses_before.gd').read(); names=[n for n in CL if n!='NORMAL_S']; only=os.environ.get('ONLY','').split(',') if os.environ.get('ONLY') else names
    if os.environ.get('USE'): import pickle; res=pickle.load(open(os.environ['USE'],'rb')); only=names
    else:
     with Pool(4) as pool: res={n:(r,i,c) for n,r,i,c in pool.map(run,only,chunksize=1)}
    if only!=names:
        import pickle; keep=pickle.load(open('../out/keep.pkl','rb')); res={n:res[n] if n in res else keep[n][:3] for n in names}
    st=stances(); g=json.loads(re.search(r'const STANCES = (\{.*\})',t)[1])['GHEAVY']
    st=np.concatenate([st,old[[g['guard'],g['guard_hit'],g['nexus']]]]); at=len(old); S=dict(idle=at,run=at+48,boost=at+49,approach=at+50,guard=at+51,guard_hit=at+52,nexus=at+53)
    rows=[old,st]; at+=len(st); lines=[]
    old=old.copy(); rows[0]=old
    for n in names:
        r,i,c=res[n]; f=CL[n][1]; hit=f['hits']
        def hy(h): return round(float(i[h]['g'][1]+c['d'][h][1]*1.0),3)
        if n in GINFO:   # ヘヴィは、今ある行へ上書きする
            q=dict(GINFO[n]); assert len(r)==q['total']+1,n; old[q['start']:q['start']+len(r)]=r; q['strike']=[hy(h) for h in hit] or q['strike']; q['low']=round(float(r[:q['length'],79].min())/1000,3)
            t=re.sub(r'^    "%s": \{"start".*?\}(,?)$'%n,lambda m:'    "%s": %s%s'%(n,json.dumps(q),m[1]),t,flags=re.M); continue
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
    open(os.environ.get('OUT','../game/assets/arms/poses.gd'),'w').write(t); print('rows',len(al)-len(old),'bytes',len(t))
    import pickle; pickle.dump({n:(r,i,dict(c),CL[n][1]) for n,(r,i,c) in res.items()},open(os.environ.get('PKL','../out/flowA.pkl'),'wb')); report(res)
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

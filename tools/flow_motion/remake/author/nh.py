"""ヘヴィ10動作。nf.py と同じ作り方で、了承済みの決めポーズ(横なぎ h1/h2・溜め c0〜c3・右2連の2撃目 r3〜r5)をつなぐ。
  nh.py solve 名前…      新しく解く技(GHEAVY_2 GHEAVY_3 GHEAVY_M GHEAVY_R1 GHEAVY_L1 GHEAVY_R2 GHEAVY_L2) → out/h_名前.pkl
  nh.py build            了承済みのフロウの動きの間合いを変えて作る技(1・H・A)と合わせ、始めと戻りをヘヴィの構えへつなぐ → out/w_heavy.pkl"""
import sys; from nf import *; from nf import _end; import nf, json, re
from putn import fix,deg,Q
def side_sweep():
    """2段目 横なぎ: 振り抜いた左から左肩の後ろへ引き、胸の正面を右へ薙ぐ。右手で流して右下で止める"""
    x=KP_('K'); r0,h1,z=KP_('r0'),KP_('h1'),KP_('h2'); h,c,n=46,80,22; F_=lambda u:md(x,r0,u)[5]; TH=155
    r0l=shift(r0,g=(-.09,.26,-.38),d=(118,-4)); r9=shift(r0l,W=(100,-3,-3),C=(145,14,-1),w=(.15,.11),d=(112,-5))
    ks=[P(0,x),P(5.5,((86,-30,0),(.08,-.09),(110,-26,-18),(-.66,.06,-.34),(-158,8),F_(.2))),P(11,((93,-14,-1),(.16,.03),(130,-4,-10),(-.40,.26,-.40),(172,14),F_(.6))),P(17,shift(r0,w=(.17,.10))),P(24,r0l),P(h-9.5,r9)]
    ks+=inn(h,r9,h1,TH,prog=((7.6,.17,.24),(5.8,.34,.46),(4.2,.52,.64),(2.8,.69,.79),(1.5,.85,.89)),ph=((131,-4),(158,0),PLN(154,TH),PLN(120,TH),PLN(62,TH)))
    q=lambda s,dc,g,d:P(h+s,shift(md(h1,z,s/10),C=tuple(np.array(mx(h1[2],z[2],s/10))+(dc,0,0)),g=g,d=d))
    ks+=[q(1,-3,(.32,.07,-.53),PLN(-16,TH)),q(2,-6,(.42,.05,-.52),PLN(-34,TH)),q(3.4,-9,(.53,.05,-.46),PLN(-54,TH)),q(5.2,-9,(.64,.07,-.37),(84,-22)),q(7.4,-5,(.72,.08,-.29),(114,-17)),P(h+11,z),P(h+18,shift(z,W=(-85,-40,0),C=(-107,-38,24),d=(143,-11))),P(c,z)]+back(c,z,RETH)
    CL2['GHEAVY_2']=dict(keys=ks,total=c+80,length=c+36,cancel=c,hits=[h],pins=[h-3,h,h+5,h+11],e0=KT['K']['e'],fix=[(n,c,h,KT['h1']['e'])],low={h+a:v for a,v in ((2,.44),(3,.46),(4,.44),(5,.42),(6,.40),(7,.38),(8,.36))},ch=dict(right_end(h,c),
      HR=[(0,0),(6,0),(14.5,1)],LL=[(0,1),(5.5,0)],LG=[(0,0),(11,.14),(h-9,.14),(h-1,.38),(h+3,.36),(c+4,.36),(c+18,.25)],
      PWM=[(0,1),(3,.3),(16,.3),(n,1),(h-8,1),(h-4,9),(c,9),(c+6,1)],SGM=[(0,1),(h-8,1),(h-4,5),(c,5),(c+6,1)],KEEP=[(0,0),(3,KL),(n-3,KL),(n,2.5),(h-9,2.5),(h-6,0),(h-3,0),(h-1,2.5),(h+4,2.5),(h+8,KR),(c+30,KR),(c+44,0)],
      AZV=[(0,205),(n,137.5),(h-8,137.5),(h-1,209),(h+4,209),(h+16,105),(c+20,105),(c+50,217)],OA=[(h+1,KT['h1']['oa']),(h+6,90)],OD=[(h+1,KT['h1']['od']),(h+6,8)]))
RETH=[(.25,(122,2),(.62,.10,-.36)),(.5,(140,8),(.46,.10,-.40)),(.78,(155,-4),(.30,.09,-.36))]
def right_end(h,c):
    """右手で流して止める技の持ち方。左手は当たりの後に離れ、戻りで握り直す"""
    return dict(H=[(0,1),(h+1,1),(h+8,0),(c+8,0),(c+20,1)],HG=[(0,1),(h+1,1),(h+3,0),(c+10,0),(c+20,1)],SL=[(0,TS),(c+20,TS),(c+60,0)],L=[(h-4,0),(h-1,1),(c+2,1),(c+7,0)],FP=[(h-1,0),(h,1),(h+11,1),(h+29,0)])
def maxhit():
    """最大溜め: 1撃目は最大溜め斬り。左下で溜め直し、2撃目は右2連の2撃目と同じ斬り上げで右上へ"""
    A_(1); m=CL2.pop('FLOW_M'); h,h2,c=17,74,120; z=KP_('c3'); r3,r4,r5=KP_('r3'),KP_('r4'),KP_('r5')
    T=lambda t:t*10/16. if t<=16 else t-6.
    ks=[dict(k,t=T(k['t'])) for k in m['keys'] if k['t']<=43.01]
    r0=KP_('r0'); lo=shift(r0,W=(84,-24,-2),C=(128,-10,-6),w=(.12,-.02),g=(-.10,.20,-.41),d=(146,-12)); lo2=shift(lo,W=(92,-28,-2),C=(138,-12,-7),w=(.09,-.05),d=(142,-13)); f=lambda s:md(lo2,r4,s)[5]
    ks=[k for k in ks if k['t']<=37.1]+[P(42,shift(md(z,lo,.3),g=(-.66,.05,-.34),d=(-158,2),w=(.08,-.12))),P(47,shift(md(z,lo,.7),g=(-.38,.24,-.41),d=(172,8),w=(.15,-.04))),P(53,lo),P(h2-9.5,lo2)]
    ks+=inn(h2,lo2,r4,210,prog=((7.6,.17,.24),(5.8,.34,.46),(4.2,.52,.64),(2.8,.69,.79),(1.5,.85,.89)),ph=((164,-16),(-164,-21),PLN(150,210),PLN(118,210),PLN(62,210)),gs=[(-.05,.19,-.44),(.01,.18,-.48),(.08,.19,-.52),(.16,.23,-.53),(.25,.30,-.52)])
    mdl=lambda s,d,dc=0:P(h2+s,shift(md(r4,r5,s/9),d=d,C=tuple(np.array(mx(r4[2],r5[2],s/9))+(dc,0,0))))
    ks+=[mdl(1,PLN(-26,218),-2),mdl(2.2,PLN(-52,222),-4),mdl(3.6,PLN(-75,224),-6),mdl(5.2,(100,44),-6),mdl(7,(123,40),-4),P(h2+10,r5),P(h2+17,shift(r5,W=(-70,10,0),C=(-92,16,7),d=(141,33))),P(c,r5)]+back(c,r5,[(.30,(146,32),(.62,.18,-.34)),(.60,(154,16),(.40,.12,-.38)),(.82,(158,0),(.28,.09,-.35))])
    ks=lift(ks,h,.13,11,15.)   # 2撃目の高さまで体が沈んだままなので、当たりの後の低い所をさらに上げる
    ch={}; mc=m['ch']
    for y in ('H','HR','LG','SL','LL','L','PWM','SGM','KEEP','AZV','OA','OD','FP'): ch[y]=[(T(q[0]),q[1]) for q in mc[y] if q[0]<42]
    R=right_end(h2,c); ad=lambda y,l:ch.__setitem__(y,ch.get(y,[])+l)
    ch['H']=[(0,1)]+R['H'][1:]; ch['HG']=[(0,1)]+R['HG'][1:]; ad('HR',[(41,0),(50,1)]); ad('LG',[(40,0),(47,.14),(h2-9,.14),(h2-1,.30),(h2+4,.36),(c+4,.36),(c+18,.25)]); ad('SL',[(c+20,TS),(c+60,0)]) ; ad('LL',[(40,1),(46,0)]); ad('L',R['L'])
    ad('PWM',[(38,9),(42,.3),(48,.3),(52,1),(h2-8,1),(h2-4,9),(c,9),(c+6,1)]); ad('SGM',[(38,5),(42,1),(h2-8,1),(h2-4,5),(c,5),(c+6,1)]); ad('KEEP',[(38,0),(42,KL),(49,KL),(52,2.5),(h2-9,2.5),(h2-6,0),(h2-3,0),(h2-1,2.5),(h2+4,2.5),(h2+8,KR),(c+30,KR),(c+44,0)])
    ch['AZV']=[(0,205),(38,205),(52,137.5),(h2-9,137.5),(h2-1,105),(c+20,105),(c+50,217)]; ad('OA',[(36,KT['c2']['oa']),(48,KT['r4']['oa']),(h2+1,KT['r4']['oa']),(h2+6,20)]); ad('OD',[(36,KT['c2']['od']),(48,KT['r4']['od']),(h2+1,8),(h2+6,10)]); ch['FP']=[(h-1,0),(h,1),(h+11,1),(h+25,0),(h2-1,0),(h2,1),(h2+11,1),(h2+29,0)]
    CL2['GHEAVY_M']=dict(keys=ks,total=c+80,length=c+36,cancel=c,hits=[h,h2],pins=[h-3,h,h+5,h+13,h2-3,h2,h2+5,h2+10],e0=KT['c0']['e'],fix=[(0,34,h,KT['c2']['e']),(h2-9,c,h2,KT['r4']['e'])],low={**{h+2:.46,h+3:.54,h+4:.56,h+5:.56,h+6:.56,h+7:.54,h+8:.52,h+10:.50,h+12:.48},**{h2+a:v for a,v in ((-6,.46),(-5,.52),(-4,.56),(-3,.58),(-2,.58),(-1,.58))}},ch=ch)
def step(name,k,s):
    """回り込みの一歩: 止めの形のまま、進む向き(s=1 右, -1 左)へ体を傾けて運ぶ"""
    e=KP_(k); y=np.sign(e[2][0]); c=48; ft=((-.22,-.40,.30),(.24,-.52,.44)) if s>0 else ((-.24,-.52,.44),(.22,-.40,.30)); L_=k=='K'
    m=lambda q:shift(e,W=(e[0][0]-y*6*q,e[0][1]+12*q,-8*s*q),w=(e[1][0]+.12*q,e[1][1]+.07*q),C=(e[2][0]-y*8*q,e[2][1]+10*q,e[2][2]-9*s*q),d=(e[4][0]+y*8*q,e[4][1]+12*q),feet=tuple(mx(a,b,q) for a,b in zip(e[5],ft)))
    ks=[P(0,e),P(12,m(1)),P(28,m(.94)),P(43,shift(e,w=(e[1][0]-.02,e[1][1]))),P(c,e)]+back(c,e,FL.RETK if L_ else RETH)
    ch=dict(SL=[(0,TS),(c+20,TS),(c+60,0)],KEEP=[(0,2.5),(c,2.5),(c+4,KR),(c+30,KR),(c+44,0)],PWM=[(0,1)],OA=[(0,KT[k]['oa'])],OD=[(0,KT[k]['od'])])
    ch.update(dict(H=[(0,1)],HR=[(0,0),(c+18,0),(c+25,1)],LG=[(0,0),(c+4,0),(c+14,.25)],LL=[(0,1),(c+5,1),(c+14,0)],AZV=[(0,205),(c+40,205),(c+76,217)],WL=[(0,1),(c+1,1),(c+3,.08)]) if L_ else
              dict(H=[(0,0),(c+8,0),(c+20,1)],HR=[(0,1)],HG=[(0,0),(c+10,0),(c+20,1)],LG=[(0,.36),(c+4,.36),(c+18,.25)],AZV=[(0,105),(c+20,105),(c+50,217)],L=[(0,1),(c+2,1),(c+7,0)]))
    CL2[name]=dict(keys=ks,total=c+80,length=c+36,cancel=c,hits=[],pins=[],e0=KT[k]['e'],fix=[(0,c,0,KT[k]['e'])],ch=ch)
def stance():
    """ヘヴィの担ぎ構えと待機を、鍵の形で"""
    import gzip,base64
    t=open('../gbase/assets/arms/poses.gd').read(); F=np.frombuffer(gzip.decompress(base64.b64decode(re.search(r'const FRAMES = "([^"]+)"',t)[1])),'<i2').reshape(-1,96).astype(float); st=json.loads(re.search(r'const STANCES = (\{.*\})',t)[1])['GHEAVY']; o=[]
    for y in ('approach','idle'):
        row=F[st[y]]; rot={b:R.from_quat(row[j*4:j*4+4]) for j,b in enumerate(J)}; P_,Q_=fk(rot,row[76:79]/32767.); B,g=swordpose(row,P_,Q_); d=-B.as_matrix()[:,2]; e3=lambda q:tuple(q.as_euler('YXZ',degrees=True))
        o.append(((e3(Q_['Waist']),tuple(row[77:79]/32767.),e3(Q_['Chest']),tuple(Q_['Chest'].inv().apply(g-P_['Chest'])),(np.degrees(np.arctan2(d[0],-d[2])),np.degrees(np.arcsin(d[1]))),tuple(tuple(P_['Foot_'+s_]-P_['Waist']) for s_ in 'LR')),B.as_matrix()[:,0]))
    return o
def ret(name,k):
    """左の止めから、ヘヴィの担ぎ構えへ戻る(34コマ)。剣は体の前の高い所を通し、右肩の横から後ろへ起こす"""
    (HA,ea),(HI,ei)=stance(); e=KP_(k); n=34; o=[P(-0.,e)]
    for u,d,g in [(.14,(-113,-9),(-.66,-.09,-.33)),(.27,(-70,6),(-.52,-.02,-.50)),(.40,(-22,26),(-.31,.06,-.61)),(.53,(24,44),(-.02,.17,-.60)),(.66,(64,54),(.18,.23,-.50)),(.79,(104,50),(.27,.22,-.43)),(.90,(130,40),(.26,.17,-.38))]:
        s=u*u*(3-2*u); o.append(P(n*u,(mx(e[0],HA[0],s),mx(e[1],HA[1],s),mx(e[2],HA[2],s),g,d,tuple(mx(a,b,s) for a,b in zip(e[5],HA[5])))))
    ks=o+[P(n,HA),P(n+18,shift(HI,w=(HI[1][0]-.04,HI[1][1]))),P(n+44,HI)]
    CL2[name]=dict(keys=ks,total=78,length=34,cancel=0,hits=[],pins=[],e0=KT[k]['e'],fix=[(0,1,0,KT[k]['e'])],ea=ea,ei=ei,ch=dict(H=[(0,1)],HR=[(0,0),(16,0),(23,1)],LG=[(0,0),(4,0),(14,.25)],LL=[(0,1),(5,1),(14,0)],SL=[(0,TS),(20,TS),(60,0)],KEEP=[(0,0)],PWM=[(0,1)],AZV=[(0,205),(10,205),(32,175)],WL=[(0,1),(1,1),(3,.08)],OA=[(0,KT[k]['oa'])],OD=[(0,KT[k]['od'])]))
side_sweep(); maxhit(); ret('RET_K','K'); ret('RET_C','c3')
for n_,k_,s_ in (('GHEAVY_R1','K',1),('GHEAVY_L1','K',-1),('GHEAVY_R2','h2',1),('GHEAVY_L2','h2',-1)): step(n_,k_,s_)
nf.START['HS']=(KP_('h2'),(),'right'); nf.TIM['V'][2]['HS']=(4,30); derive('V','HS'); CL2['GHEAVY_3']=CL2.pop('FLOW_V_HS')
def retime(v,pts):
    """解いた動きの時間だけを変える。pts=[(新しいコマ, 元のコマ)…]"""
    from scipy.spatial.transform import Slerp
    r,i,c=v; r=np.asarray(r,float); n=pts[-1][0]; s=np.interp(np.arange(n+1),[p[0] for p in pts],[p[1] for p in pts]); s=np.array([x if abs(x-round(x))>1e-6 else round(x) for x in s])
    e_=np.r_[2*s[0]-s[8:0:-1],s,2*s[-1]-s[-2:-10:-1]]; w=np.clip(GF(e_,1.2)[8:-8],0,len(r)-1)   # 速さの継ぎ目をなめらかに
    for a,b in pts:
        if a in HK_: k=np.arange(n+1)-a; w=np.where(np.abs(k)<=9,b+k,w)   # 当たりの前後は元のまま
    w=np.maximum.accumulate(w); w[0]=0; w[-1]=len(r)-1; o=np.zeros((n+1,96)); t=np.arange(len(r)); z=np.unwrap(r[:,87]/1000.)*1000
    for j in range(19): o[:,j*4:j*4+4]=Slerp(t,R.from_quat(r[:,j*4:j*4+4]))(w).as_quat()*32767
    for j in range(76,96): o[:,j]=np.interp(w,t,z if j==87 else r[:,j])
    ix=np.clip(np.round(w).astype(int),0,len(r)-1); return np.round(o),[i[q] for q in ix],dict(c,d=np.asarray(c['d'])[ix],e=np.asarray(c['e'])[ix])
HK_=()
def _pose(row):
    rot={b:R.from_quat(np.array(row[j*4:j*4+4],float)) for j,b in enumerate(J)}; P_,Q_=fk(rot,np.array(row[76:79])/32767.); B,g=swordpose(row,P_,Q_); return rot,P_,Q_,B,g
def rel(row):
    """左手の、剣から見た場所と向き"""
    _,P_,Q_,B,g=_pose(row); return B.inv().apply(P_['Hand_L']-g),B.inv()*Q_['Hand_L']
def mixrel(a,b0,b1,u):
    """a に、b0→b1 の差を u だけ足す"""
    return a[0]+(b1[0]-b0[0])*u,R.from_rotvec((b1[1]*b0[1].inv()).as_rotvec()*u)*a[1]
def regrip(row,want):
    """左腕を曲げ直して、左手を剣から見た want の場所と向きへ置く。ひじの向きはできるだけ残す"""
    row=np.array(row,float); rot,P_,Q_,B,g=_pose(row); T=g+B.apply(want[0]); S,E,H=P_['UpperArm_L'],P_['Forearm_L'],P_['Hand_L']; a,b=np.linalg.norm(E-S),np.linalg.norm(H-E); v=T-S; D=np.linalg.norm(v); n=v/D; D=min(D,(a+b)*.998); D=max(D,abs(a-b)*1.02); T=S+n*D
    x=(a*a+D*D-b*b)/(2*D); p=E-S-n*((E-S)@n); p/=np.linalg.norm(p); E2=S+n*x+p*np.sqrt(max(0,a*a-x*x)); al=lambda u_,v_:R.align_vectors([v_/np.linalg.norm(v_)],[u_/np.linalg.norm(u_)])[0]
    def swing(u_,v_): u_=u_/np.linalg.norm(u_); v_=v_/np.linalg.norm(v_); c_=np.cross(u_,v_); m=np.linalg.norm(c_); return R.identity() if m<1e-9 else R.from_rotvec(c_/m*np.arctan2(m,u_@v_))
    U=swing(E-S,E2-S)*Q_['UpperArm_L']; Fo=swing(H-E,T-E2)*Q_['Forearm_L']; Hn=B*want[1]
    for nme,q in (('UpperArm_L',Q_['Shoulder_L'].inv()*U),('Forearm_L',U.inv()*Fo),('Hand_L',Fo.inv()*Hn)):
        j=J.index(nme); y=q.as_quat(); y=y if y@row[j*4:j*4+4]>=0 else -y; row[j*4:j*4+4]=y*32767
    return row
def main_build():
    global HK_
    t=open('../gbase/assets/arms/poses.gd').read(); import gzip,base64
    F0=np.frombuffer(gzip.decompress(base64.b64decode(re.search(r'const FRAMES = "([^"]+)"',t)[1])),'<i2').reshape(-1,96).astype(float); G={m[1]:json.loads(m[2]) for m in re.finditer(r'^    "(GHEAVY_\w+)": (\{"start".*\}),?$',t,re.M)}; st=json.loads(re.search(r'const STANCES = (\{.*\})',t)[1])['GHEAVY']; HA,HI=F0[st['approach']],F0[st['idle']]
    ld=lambda f,n:pk.load(open(f'../out/{f}.pkl','rb'))[n][:3]; D={}
    HK_=(45,); D['GHEAVY_1']=retime(ld('r2','FLOW_1'),[(0,0),(19,17),(36,33),(45,42),(60,57),(80,72),(114,108),(158,152)])
    HK_=(17,); D['GHEAVY_A']=retime(ld('ok/w_a','FLOW_A'),[(0,0),(17,17),(32,32),(72,66),(104,102),(148,146)])
    HK_=(); D['GHEAVY_H']=retime(ld('ok/w_h','FLOW_H'),[(0,0),(4,20),(12,28),(28,42),(42,54),(50,60),(66,66),(94,80),(118,96),(146,132),(190,176)])
    for n in ('GHEAVY_2','GHEAVY_3','GHEAVY_M','GHEAVY_R1','GHEAVY_L1','GHEAVY_R2','GHEAVY_L2'):
        v=ld('h_'+n,n); g=G[n]; c=g['cancel']; HK_=tuple(g['hits']); D[n]=retime(v,[(0,0)]+[(h,h) for h in g['hits']]+[(c,c),(g['length'],c+36),(g['total'],c+80)])
    for n,(r,i,c) in D.items():
        g=G[n]; k,L,T=g['cancel'],g['length'],g['total']; assert len(r)==T+1
        src=[rel(q) for q in r]; hr,hi=rel(HA),rel(HI); sL,sT=src[L],src[T]
        if n=='GHEAVY_1': r=fix(r,HA,0,18); r=np.array([regrip(r[x],mixrel(src[x],src[0],hr,1-(lambda u:u*u*u*(u*(6*u-15)+10))(x/18))) if x<18 else r[x] for x in range(T+1)]); src=[rel(q) for q in r]
        if n in ('GHEAVY_1','GHEAVY_A','GHEAVY_R1','GHEAVY_L1'):   # 左の止めからの戻りは、担ぎ構えへ専用に解いた物を使う
            q=ld('h_RET_C' if n=='GHEAVY_A' else 'h_RET_K','RET_C' if n=='GHEAVY_A' else 'RET_K'); HK_=(); v,_,_=retime(q,[(0,0),(L-k,34),(T-k,78)]); r=np.asarray(r).copy(); r[k:]=fix(np.asarray(v),r[k],0,12); src=[rel(z) for z in r]; sL,sT=src[L],src[T]
        w=np.zeros(T+1); w[k:L+1]=1; Z=2000*np.pi   # 戻り: フロウの構えとの差を、戻りの間に少しずつ足す
        def add(r,want,at,a,b,hold=False):
            q=R.from_quat(Q(want))*R.from_quat(Q(r[at])).inv(); q=R.from_rotvec(q.as_rotvec()); p=want[76:]-r[at,76:]; p[11]=0; o=r.copy()
            for x in range(a,b+1):
                u=(x-a)/(at-a) if x<=at else 1-(x-at)/(b-at); u=u*u*(3-2*u); y=(R.from_rotvec(q.as_rotvec()*u)*R.from_quat(Q(r[x]))).as_quat(); y*=np.where((y*Q(r[x])).sum(1)<0,-1,1)[:,None]; o[x,:76]=y.reshape(-1)*32767; o[x,76:]=r[x,76:]+p*u
            return o
        print(n,'戻りの構えとの差 %.0f度'%deg(HA,r[L]).max(),'終わり %.0f度'%deg(HI,r[T]).max(),end=' '); r=add(r,HA,L,k+8,T); r=add(r,HI,T,L,T); sm=lambda u:u*u*(3-2*u)
        r=np.array([r[x] if x<=k+8 else regrip(r[x],mixrel(mixrel(src[x],sL,hr,sm((x-k-8)/(L-k-8)) if x<=L else sm(1-(x-L)/(T-L))),sT,hi,sm((x-L)/(T-L)) if x>L else 0)) for x in range(T+1)]); c['cancel']=k; D[n]=(np.round(r),i,c); print('1コマの最大 %.0f度 @%d'%max((deg(r[x],r[x+1]).max(),x) for x in range(T)))
    for n,b in (('GHEAVY_R1','GHEAVY_1'),('GHEAVY_L1','GHEAVY_1'),('GHEAVY_R2','GHEAVY_2'),('GHEAVY_L2','GHEAVY_2')):   # 一歩の終わり=始めと同じ止めの形。戻りも同じ
        w,kb=D[b][0],G[b]['cancel']; r,i,c=D[n]; k=G[n]['cancel']; r[:k+1]=fix(fix(r[:k+1],w[kb],0,16)[::-1],w[kb],0,16)[::-1]; m=len(r)-k-1
        t=np.array([kb+(q*(G[b]['length']-kb)/(G[n]['length']-k) if q<=G[n]['length']-k else G[b]['length']-kb+(q-(G[n]['length']-k))*(G[b]['total']-G[b]['length'])/(G[n]['total']-G[n]['length'])) for q in range(m+1)]); from scipy.spatial.transform import Slerp
        for j in range(19): r[k:,j*4:j*4+4]=Slerp(np.arange(len(w)),R.from_quat(w[:,j*4:j*4+4]))(t).as_quat()*32767
        for j in range(76,96): r[k:,j]=np.interp(t,np.arange(len(w)),w[:,j])
        D[n]=(np.round(r),i,c); print(n,'1コマの最大 %.0f度 @%d'%max((deg(r[x],r[x+1]).max(),x) for x in range(len(r)-1)))
    pk.dump(D,open('../out/w_heavy.pkl','wb'))
if __name__=='__main__':
    if sys.argv[1]=='solve':
        for n in sys.argv[2:]:
            if 'ea' in CL2[n]: FL.EA,FL.EI=CL2[n]['ea'],CL2[n]['ei']
            _,r,i,c=solve2(n); rep(n,r,i,c); pk.dump({n:(r,i,c)},open(f'../out/h_{n}.pkl','wb'))
    else: main_build()

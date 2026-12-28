"""新しいヘヴィの表を作る: hvput.py 元のposes.gd 出力。1段目は元の GHEAVY_1 を分け、2・3段目は hv_HV2・hv_HV3 を使う。古いヘヴィの行は外す"""
import sys; ARGV_=sys.argv[1:3]; sys.argv=['x','none']
from hv2 import *; from putn import fix,deg,Q,hold
import gzip,base64
SRC_,OUT_=ARGV_; t=open(SRC_).read()
F=np.frombuffer(gzip.decompress(base64.b64decode(re.search(r'const FRAMES = "([^"]+)"',t)[1])),'<i2').reshape(-1,96).copy()
rx=re.compile(r'^    "(\w+)": (\{"start".*\})(,?)$',re.M); J_={m[1]:json.loads(m[2]) for m in rx.finditer(t)}; st=json.loads(re.search(r'const STANCES = (\{.*\})',t)[1])['GHEAVY']; HA,HI=F[st['approach']].astype(float),F[st['idle']].astype(float)
old=[n for n in J_ if n.startswith('GHEAVY')]; a0=min(J_[n]['start'] for n in old); b0=max(J_[n]['start']+J_[n]['total']+1 for n in old); assert all(not(a0<=j['start']<b0) for n,j in J_.items() if n not in old); assert max(st.values())<a0
CUT=dict(GHEAVY_1=30,HV2=30,HV3=42)
g1=J_['GHEAVY_1']; R1=F[g1['start']:g1['start']+g1['total']+1].astype(float)
def back_to_stance(r,k,L,T):
    """戻りを、ヘヴィの担ぎ構えへつなぐ(nh.py の main_build と同じ)"""
    r=np.asarray(r,float); src=[rel(q) for q in r]; hr,hi=rel(HA),rel(HI); sL,sT=src[L],src[T]
    def add(r,want,at,a,b):
        q=R.from_rotvec((R.from_quat(Q(want))*R.from_quat(Q(r[at])).inv()).as_rotvec()); p=want[76:]-r[at,76:]; p[11]=0; o=r.copy()
        for x in range(a,b+1):
            u=(x-a)/(at-a) if x<=at else 1-(x-at)/(b-at); u=u*u*(3-2*u); y=(R.from_rotvec(q.as_rotvec()*u)*R.from_quat(Q(r[x]))).as_quat(); y*=np.where((y*Q(r[x])).sum(1)<0,-1,1)[:,None]; o[x,:76]=y.reshape(-1)*32767; o[x,76:]=r[x,76:]+p*u
        return o
    r=add(r,HA,L,k+8,T); r=add(r,HI,T,L,T); sm=lambda u:u*u*(3-2*u)
    return np.array([r[x] if x<=k+8 else regrip(r[x],mixrel(mixrel(src[x],sL,hr,sm((x-k-8)/(L-k-8)) if x<=L else sm(1-(x-L)/(T-L))),sT,hi,sm((x-L)/(T-L)) if x>L else 0)) for x in range(T+1)])
D={}
c=g1['cancel']; D[1]=(R1,g1['hits'][0],c,g1['length'],g1['total'],g1['strike'])
prev=R1[c]
for s_,n in ((2,'HV2'),(3,'HV3')):
    r,i,k=pk.load(open(f'../out/hv_{n}.pkl','rb'))[n]; s=CL2[n]; h=s['hits'][0]; r=np.asarray(r,float); print(n,'前の技の終わりとの差 %.1f度'%deg(prev,r[0]).max()); r=fix(r,prev).astype(float)
    r=back_to_stance(r,s['cancel'],s['length'],s['total']); r=hold(np.round(r)); D[s_]=(r,h,s['cancel'],s['length'],s['total'],[round(float(i[h]['g'][1]+k['d'][h][1]),3)]); prev=r[s['cancel']]
rows=[]; at=a0; line=[]; LV=[50,86,126]
DMG=json.loads(open('../hvdmg.json').read()) if os.path.exists('../hvdmg.json') else dict(damage=[48.,48.,66.],power=[1.,1.35,1.9,2.7],levels=[[48,82,122],[48,82,122],[60,94,134]])
SMOOTH=dict(GHEAVY_2=(5,24,2.2),GHEAVY_3=(9,28,2.2),GHEAVY_A2=(16,30,1.6),GHEAVY_A3=(21,31,1.6)) # 技 → (始め, 終わり, ならす幅)。通る道は変えず、腕が1コマだけ急に動く所の時間をならす
def even(r,a,b,wide,cap=0):
    from rig import unrow,fk
    from scipy.ndimage import gaussian_filter1d as gs
    from scipy.spatial.transform import Slerp
    r=np.asarray(r,float); P=[fk(*unrow(q)[:2])[1] for q in r[a:b+1]]
    K=['UpperArm_L','Forearm_L','Hand_L','UpperArm_R','Forearm_R','Hand_R']
    m=np.array([max(np.degrees(((p['Chest'].inv()*p[k]).inv()*(q['Chest'].inv()*q[k])).magnitude()) for k in K) for p,q in zip(P,P[1:])])+.4
    v=gs(m,wide,mode='nearest'); v*=m.sum()/v.sum()
    for _ in range(40 if cap else 0): v=np.minimum(v,cap); v*=m.sum()/v.sum() # 1コマに動く量の上限(度)
    S=np.r_[0,np.cumsum(m)]; x=np.interp(np.r_[0,np.cumsum(v)],S,np.arange(len(S))); x[0]=0; x[-1]=b-a; o=r.copy()
    for n,u in enumerate(x):
        i=min(int(u),b-a-1); f=u-i; p,q=r[a+i],r[a+i+1]; w=p+(q-p)*f
        for k in list(range(0,76,4))+[92]:
            A,B=p[k:k+4],q[k:k+4]; e=R.from_quat(A)*R.from_rotvec((R.from_quat(A).inv()*R.from_quat(B)).as_rotvec()*f); y=e.as_quat(); w[k:k+4]=y*(1 if y@A>0 else -1)*32767
        o[a+n]=w
    print('  ならし',np.round(m).astype(int),'→ 元のコマ',np.round(x+a,1)); return o
FLOW_ON=dict(GHEAVY_A1=(16,24)) # 技 → 当たりの直後(始め, 終わり)。右ひじが1コマで畳まれて跳ねるので、両腕を始めと終わりの間でなめらかに流す。体と終わりの姿勢は同じ
def flow_on(r,a,b):
    r=np.asarray(r,float).copy(); A,B=r[a].copy(),r[b].copy()
    for x in range(a+1,b):
        u=1-(1-(x-a)/(b-a))**1.7
        for j in (5,6,7,8,12,13,14,15):
            k=j*4; p=R.from_quat(A[k:k+4]); y=(p*R.from_rotvec((p.inv()*R.from_quat(B[k:k+4])).as_rotvec()*u)).as_quat(); r[x,k:k+4]=y*(1 if y@r[x-1,k:k+4]>0 else -1)*32767
    return r
GRIP=dict(GHEAVY_3=(16,27),GHEAVY_A2=(24,16)) # 技 → 左手が柄を握り終えるまでの(始め, 終わり)。短いと、体格の違う機体で左ひじが1コマで跳ぶ。(終わり, 始め)と逆に書くと離す時
def put(name,r,info):
    if name in SMOOTH and not os.environ.get('RAW'): r=even(r,*SMOOTH[name])
    if name in FLOW_ON and not os.environ.get('RAW'): r=flow_on(r,*FLOW_ON[name])
    if name in GRIP and not os.environ.get('RAW'):
        a,b=GRIP[name]; r=np.asarray(r,float).copy(); e=max(a,b)+(a>b); r[:e,83]=[1000*(lambda u:u*u*(3-2*u))(min(1,max(0,(x-a)/(b-a)))) for x in range(e)]
    global at
    rows.append(np.round(r).astype('<i2')); line.append((name,dict(dict(start=at),**info))); at+=len(r)
for q in (1,2,3):
    r,h,c,L,T,sk=D[q]; u=CUT[('GHEAVY_1','HV2','HV3')[q-1]]; fr=[] if q==1 else [f'GHEAVY_A{q-1}']
    low=lambda x:round(float(x[:,79].min())/1000,3)
    w=r[:u+1]; print(q,'溜めの終わり4コマの剣の動き',[round(float(deg(r[x],r[x+1]).max()),1) for x in range(u-4,u+4)])
    put(f'GHEAVY_{q}',np.r_[w,w[-1:]],dict(length=u,total=u+1,hits=[],cancel=u,sides=[],damage=[],heavy=[],**{'from':fr},low=low(w),charge='tap',ready=u-4,levels=DMG['levels'][q-1],next={'N':[f'GHEAVY_A{q}',0]}))
    v=r[u:]; put(f'GHEAVY_A{q}',v,dict(length=L-u,total=T-u,hits=[h-u],cancel=c-u,sides=['H'],damage=[DMG['damage'][q-1]],heavy=[],strike=sk,**{'from':[f'GHEAVY_{q}']},low=low(v[:L-u]),charge='release',power=DMG['power'],next={'N':[f'GHEAVY_{q+1}',1]} if q<3 else {}))
N=np.concatenate(rows); d=len(N)-(b0-a0); F2=np.concatenate([F[:a0],N,F[b0:]]); print('行',len(F),'→',len(F2),'1コマの最大',{n:(round(float(max(deg(F2[j['start']+x].astype(float),F2[j['start']+x+1].astype(float)).max() for x in range(j['length'])))),j['length']) for n,j in line})
out=[]; done=False
for l in t.split('\n'):
    m=rx.match(l)
    if m and m[1] in old:
        if not done: out+=[f'    "{n}": {json.dumps(j)},' for n,j in line]; done=True
        continue
    if m and J_[m[1]]['start']>=b0: l=l.replace('"start": %d,'%J_[m[1]]['start'],'"start": %d,'%(J_[m[1]]['start']+d),1)
    out.append(l)
t='\n'.join(out)
def stance(m): # 後ろに並ぶ構えの行も、増減した分だけずらす。忘れると、フロウなど7つの構えが別の技の行を読んで崩れる
    S=json.loads(m[1]); [v.__setitem__(k,x+d) for v in S.values() for k,x in v.items() if isinstance(x,int) and x>=b0]
    return 'const STANCES = '+json.dumps(S)
t=re.sub(r'const STANCES = (\{.*\})',stance,t)
t=re.sub(r'const COUNT = \d+',f'const COUNT = {len(F2)}',t); t=re.sub(r'const BYTES = \d+',f'const BYTES = {F2.nbytes}',t)
t=re.sub(r'^    "GHEAVY": \{.*\},$','    "GHEAVY": {"count": 3, "stages": ["GHEAVY_1", "GHEAVY_2", "GHEAVY_3"], "reach": 1.95, "stop": 1.4, "close": 1, "tap": 1, "chase": 1.6},',t,flags=re.M)
t=re.sub(r'"GHEAVY_[RL]\d": \{[^}]*\}, ','',t); assert '"GHEAVY_R1"' not in t
t=t.replace(' last=最終段の威力の倍率',' last=最終段の威力の倍率 tap=タップで溜め、次のタップで斬る(溜めの間は飛んで動ける)',1)
t=re.sub(r'const FRAMES = "[^"]+"',lambda m:'const FRAMES = "'+base64.b64encode(gzip.compress(F2.astype('<i2').tobytes(),9,mtime=0)).decode()+'"',t); open(OUT_,'w').write(t)

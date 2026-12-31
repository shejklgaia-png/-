"""ROYAL_3 系の足: 予備動作から左足を前、右足を後ろへ開き、着地の構えまで入れ替えない。
python3 tools/royal_finish/legs.py 元のposes.gd 出力.gd  (finish.py の後にかける。左足が前なのは、振りかぶりで腰と右肩を右へ引くので、左足が自然に前へ出て、そのまま踏み込めるから)"""
import sys,re,json,gzip,base64,numpy as np; import finish as g
from finish import R,J; from scipy.optimize import least_squares; from scipy.interpolate import PchipInterpolator as PI
A=np.array; END=154
# コマ: 腰の真ん中から見た足首(m) 左, 右, 靴の前後の傾き(度) 左, 右
KEY={13:((-.25,-.62,-.30),(.26,-.60,.34),-25,-45), 22:((-.25,-.54,-.43),(.27,-.52,.52),-18,-55), 34:((-.25,-.51,-.46),(.27,-.49,.57),-15,-58), 48:((-.26,-.52,-.47),(.28,-.50,.57),-15,-58),
     56:((-.28,-.58,-.58),(.31,-.49,.58),-6,-52), 63:((-.30,-.60,-.60),(.33,-.50,.61),-4,-48), 102:((-.30,-.60,-.56),(.33,-.50,.58),-4,-48)}
KEY.update(eval(sys.argv[3]) if len(sys.argv)>3 else {})
IX={j:i for i,j in enumerate(J)}
def leg(W,PW,s,goal,x0):
    hip=PW+W.apply(g.POS['Thigh_'+s]); kn,an=A(g.POS['LowerLeg_'+s]),A(g.POS['Foot_'+s])
    def pos(x): T=W*R.from_rotvec([x[0],0,x[1]]); return hip+T.apply(kn)+(T*R.from_rotvec([x[2],0,0])).apply(an)
    f=lambda x:np.r_[(pos(x)-goal)*100,(x-x0)*.15]
    r=least_squares(f,np.clip(x0,[-1.2,-.75,-2.4],[2.75,.75,-.1]),bounds=([-1.25,-.8,-2.45],[2.8,.8,-.05])); return r.x,np.linalg.norm(pos(r.x)-goal)
def pitch(Q): return np.degrees(np.arcsin(Q.apply([0,0,-1])[1]))
def go(T,s0,total):
    rows=[g.unrow(T[s0+f]) for f in range(total+1)]; fk=[g.fk(r[0],r[1]) for r in rows]; out=T.copy(); err=0
    w=lambda f:fk[f][0]['Waist']; first=lambda f:tuple(fk[f][0]['Foot_'+s]-w(f) for s in 'LR')
    ks=sorted(KEY); t=[0,3]+ks+[END]; P={}
    for i,s in enumerate('LR'):
        y=[first(0)[i],first(3)[i]]+[A(KEY[k][i]) for k in ks]+[first(END)[i]]; P[s]=PI(t,np.stack(y))
        a=[pitch(fk[0][1]['Foot_'+s]),pitch(fk[3][1]['Foot_'+s])]+[KEY[k][2+i] for k in ks]+[pitch(fk[END][1]['Foot_'+s])]; P['a'+s]=PI(t,a)
    X={s:A([rows[0][0]['Thigh_'+s].as_rotvec()[0],rows[0][0]['Thigh_'+s].as_rotvec()[2],rows[0][0]['LowerLeg_'+s].as_rotvec()[0]]) for s in 'LR'}
    S={s:[] for s in 'LR'}
    for f in range(1,END):
        W=rows[f][0]['Waist']; PW=w(f); so=9
        for s in 'LR':
            x,e=leg(W,PW,s,PW+P[s](f),X[s]); X[s]=x; err=max(err,e); Th=R.from_rotvec([x[0],0,x[1]]); K=R.from_rotvec([x[2],0,0]); D=W*Th*K
            want=float(P['a'+s](f)); c=np.radians(np.arange(-55,31,1.)); v=[abs(pitch(D*R.from_rotvec([q,0,0]))-want)+max(0,abs(np.degrees(q)+12)-30)*.6 for q in c]; q=c[int(np.argmin(v))]; S[s].append((f,Th,K,q))
    for s in 'LR':
        q=A([v[3] for v in S[s]]); q0=rows[0][0]['Foot_'+s].as_rotvec()[0]; q1=rows[END][0]['Foot_'+s].as_rotvec()[0]; q=np.r_[[q0]*4,q,[q1]*4]
        for _ in range(12): q[4:-4]=((np.roll(q,1)+2*q+np.roll(q,-1))/4)[4:-4]
        for (f,Th,K,_),a in zip(S[s],q[4:-4]):
            for j,r in(('Thigh_'+s,Th),('LowerLeg_'+s,K),('Foot_'+s,R.from_rotvec([a,0,0]))):
                z=IX[j]*4; o=T[s0+f][z:z+4]; v=r.as_quat(); out[s0+f][z:z+4]=np.round(v*(1 if v@o>=0 else -1)*32767)
    for f in range(1,END):
        r=g.unrow(out[s0+f]); PP,QQ=g.fk(r[0],r[1]); m=min((PP["Foot_"+s]+QQ["Foot_"+s].apply(v))[1] for s in "LR" for v in [(0,-.08,.1),(0,-.08,-.18)]); out[s0+f][79]=round(max(0,m-.10)*1000)
    return out,err
def run(src,dst):
    t=open(src).read(); m=re.search(r'const FRAMES = "([^"]+)"',t)[1]; T=np.frombuffer(gzip.decompress(base64.b64decode(m)),'<i2').reshape(-1,96).copy()
    for c in('ROYAL_3','ROYAL_3L','ROYAL_3R'):
        l=re.search(r'^    "%s": (\{.*\}),?$'%c,t,re.M); d=json.loads(l[1]); T,e=go(T,d['start'],d['total']); low=round(T[d['start']:d['start']+d['length'],79].min()/1000,3)
        t=t.replace(l[0],re.sub(r'"low": [0-9.]+','"low": %s'%low,l[0])); print(c,'足先のずれ %.0fmm'%(e*1000),'low',d['low'],'→',low)
    t=t.replace(m,base64.b64encode(gzip.compress(T.astype('<i2').tobytes(),9,mtime=0)).decode()); open(dst,'w').write(t)
if __name__=='__main__': run(sys.argv[1],sys.argv[2])

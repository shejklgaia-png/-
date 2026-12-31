"""長剣ロイヤルの3段目(ROYAL_3・3L・3R): 腕を下から伸ばし、胴の折れを減らす。
python3 tools/royal_finish/finish.py 元のposes.gd 出力.gd [数=値 …]
元は、直す前の表(README_ja.md のコミット)。直した後の表にもう一度かけない。"""
import sys
import re,base64,gzip,json,numpy as np
from scipy.spatial.transform import Rotation as R
J=["Waist","Torso","Chest","Neck","Head","Shoulder_L","UpperArm_L","Forearm_L","Hand_L","Thigh_L","LowerLeg_L","Foot_L","Shoulder_R","UpperArm_R","Forearm_R","Hand_R","Thigh_R","LowerLeg_R","Foot_R"]
POS={"Waist":(0,1.0175,-.049),"Torso":(0,.147207,-.018995),"Chest":(0,.132962,.006332),"Neck":(0,.240597,.031657),"Head":(0,.036406,0),
"Shoulder_L":(-.26434,.150373,.075978),"UpperArm_L":(0,0,0),"Forearm_L":(-.239228,0,-.021641),"Hand_L":(-.269089,0,0),
"Shoulder_R":(.26434,.150373,.075978),"UpperArm_R":(0,0,0),"Forearm_R":(.243165,0,-.010571),"Hand_R":(.269089,0,0),
"Thigh_L":(-.174116,-.004749,0),"LowerLeg_L":(0,-.323316,-.007778),"Foot_L":(0,-.568252,.03324),
"Thigh_R":(.174116,-.004749,0),"LowerLeg_R":(0,-.305878,-.012),"Foot_R":(0,-.568252,.03324)}
PAR={"Torso":"Waist","Chest":"Torso","Neck":"Chest","Head":"Neck"}
for s in "LR": PAR.update({"Shoulder_"+s:"Chest","UpperArm_"+s:"Shoulder_"+s,"Forearm_"+s:"UpperArm_"+s,"Hand_"+s:"Forearm_"+s,"Thigh_"+s:"Waist","LowerLeg_"+s:"Thigh_"+s,"Foot_"+s:"LowerLeg_"+s})
GR=np.array([.168,-.058,0.]); GL=np.array([-.168,-.058,0.])
def fk(rot,w):
    """rot: dict joint->Rotation local, w waist delta"""
    P={};Q={}
    for j in J:
        if j=="Waist": Q[j]=rot[j]; P[j]=np.array(POS[j])+w
        else:
            p=PAR[j]; Q[j]=Q[p]*rot[j]; P[j]=P[p]+Q[p].apply(POS[j])
    return P,Q
def unrow(r):
    rot={j:R.from_quat(r[i*4:i*4+4]/32767.) for i,j in enumerate(J)}
    return rot,r[76:79]/32767.,R.from_quat(r[92:96]/32767.),r[80]*.001,r[81]*.001,r[79]*.001
def sword(rot,w,seat,s0,s1):
    P,Q=fk(rot,w); h=P["Hand_R"]+Q["Hand_R"].apply(GR); B=Q["Hand_R"]*seat
    return P,Q,h,B # B: -Z tip, +X edge
A=np.array
K=dict(knee=16.,slope=.36,arm=2.,arm2=6.,blade=1.,hold=0.,in0=49.,in1=58.,out0=100.,out1=132.,drop=0.,slide=0.,inn=11.,up=0.,uf=.15,ux=0.,yaw=-20.,hy=0.,lo=15.,up0=5.,up1=18.,up2=51.,up3=58.)
SM=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
un=lambda v:v/np.linalg.norm(v)
def pit(Q): u=Q.apply([0,1,0]); return np.degrees(np.arctan2(-u[2],u[1]))
def lean(Q,d): return R.from_rotvec(-np.radians(d)*Q.apply([1,0,0]))*Q      # d>0 で前かがみ
def soft(p,k): return p if p<k['knee'] else k['knee']+(p-k['knee'])*k['slope']
def ik(S,H,hint,la,lb):
    """肩S→手首H、肘は hint 側。上腕と前腕の向き"""
    d=H-S; n=np.linalg.norm(d); n2=min(n,(la+lb)*.9985); u=d/n; x=(la*la-lb*lb+n2*n2)/(2*n2); h=np.sqrt(max(la*la-x*x,0)); s=hint-u*(hint@u); s=un(s); return S+u*x+s*h, S+u*n2, n-n2
def turn(a,b):
    a,b=un(a),un(b); v=np.cross(a,b); s=np.linalg.norm(v); return R.identity() if s<1e-9 else R.from_rotvec(v/s*np.arctan2(s,a@b))
def one(r,f,k,lim=1.):
    rot,w,seat,s0,s1,fl=unrow(r); P,Q,h,B=sword(rot,w,seat,s0,s1); m=SM(k['in0'],k['in1'],f)*(1-SM(k['out0'],k['out1'],f)); ma=SM(k['in0'],k['in1'],f)*(1-SM(k['out0']-4,k['out0']+16,f))
    mu=SM(k['up0'],k['up1'],f)*(1-SM(k['up2'],k['up3'],f))*lim
    if m<1e-4 and ma<1e-4 and mu<1e-4: return r.copy(),0
    N=dict(Q)
    for j in('Waist','Torso','Chest'): p=pit(Q[j]); N[j]=lean(Q[j],(soft(p,k)-p)*m)
    N['Torso']=R.from_rotvec(np.radians((k['yaw']*mu+k['hy']*ma)*.5)*N['Torso'].apply([0,1,0]))*N['Torso']; N['Chest']=R.from_rotvec(np.radians((k['yaw']*mu+k['hy']*ma))*N['Chest'].apply([0,1,0]))*N['Chest']
    w2=w+A([0,-k['drop']*m,0]); PN={'Waist':A(POS['Waist'])+w2}
    for j in('Torso','Chest','Neck','Head','Shoulder_L','Shoulder_R'): PN[j]=PN[PAR[j]]+N[PAR[j]].apply(POS[j])
    lat=un(PN['Shoulder_R']-PN['Shoulder_L']); lat0=un(P['Shoulder_R']-P['Shoulder_L']); al=turn(lat0,lat); D=lambda d:R.from_rotvec(np.radians(d)*lat)*al
    c=(k['arm']+(k['arm2']-k['arm'])*SM(58,96,f))*ma; B2=R.from_rotvec((D(k['blade']*ma)).as_rotvec()*(1-mu))*B; over=0; YW=R.from_rotvec([0,np.radians(k['inn']*ma),0]); h2=PN['Shoulder_R']+YW.apply(D(c).apply(P['Hand_R']-P['Shoulder_R']))+(B2*B.inv()*Q['Hand_R']).apply(GR)
    G={'R':h2,'L':h2+B2.apply(B.inv().apply(P['Hand_L']+Q['Hand_L'].apply(GL)-h))}
    mv=Q['Chest'].apply([k['ux'],k['up'],-k['uf']])*mu; mv=mv+(h-h2)*mu; h2=h2+mv; G={a:v+mv for a,v in G.items()}
    sl=k['slide']*ma; G['L']=G['L']+B2.apply([0,0,-1])*sl
    for s,sg,GG in(('R',1,GR),('L',-1,GL)):
        N['Hand_'+s]=B2*B.inv()*Q['Hand_'+s]; Hw=G[s]-N['Hand_'+s].apply(GG); u,fo,sh='UpperArm_'+s,'Forearm_'+s,'Shoulder_'+s
        la=np.linalg.norm(POS[fo]); lb=np.linalg.norm(POS['Hand_'+s]); hint=D(c).apply(P[fo]-(P[u]+P['Hand_'+s])/2)
        if np.linalg.norm(hint)<1e-4: hint=A([0,-1.,0])
        if s=='L' and k['lo']: hint=R.from_rotvec(np.radians(k['lo']*ma)*un(Hw-PN[sh])).apply(hint)
        E,H,ov=ik(PN[sh],Hw,hint,la,lb); over=max(over,ov)
        q=D(c)*Q[u]; N[u]=turn(q.apply(POS[fo]),E-PN[sh])*q; q=D(c)*Q[fo]; N[fo]=turn(q.apply(POS['Hand_'+s]),H-E)*q
        N[sh]=N['Chest']*R.from_rotvec((Q['Chest'].inv()*Q[sh]).as_rotvec())     # 肩当ては胸から同じ
        d0=D(c)*Q[sh]; rel=(N[sh].inv()*d0).as_rotvec(); N[sh]=N[sh]*R.from_rotvec(rel*.5)
    out=r.copy()
    for i,j in enumerate(J):
        q=(N[PAR[j]].inv()*N[j] if j in PAR else N[j]).as_quat(); o=r[i*4:i*4+4]/32767.
        out[i*4:i*4+4]=np.round(q*(1 if q@o>=0 else -1)*32767)
    out[80]+=round(sl*1000); out[81]+=round(sl*1000)
    out[76:79]=np.round(w2*32767)
    return out,over
def run(src,dst,**kw):
    k={**K,**kw}; t=open(src).read(); m=re.search(r'const FRAMES = "([^"]+)"',t)[1]; T=np.frombuffer(gzip.decompress(base64.b64decode(m)),'<i2').reshape(-1,96).copy(); T0=T.copy()
    for c in('ROYAL_3','ROYAL_3L','ROYAL_3R'):
        d=json.loads(re.search(r'^    "%s": (\{.*\}),?$'%c,t,re.M)[1]); ov=0
        n=d['length']; L=np.ones(n)
        for f in range(n):                       # 左手が柄に届く所まで
            while L[f]>.02 and one(T0[d['start']+f],f,k,L[f])[1]>max(.004,one(T0[d['start']+f],f,k,0.)[1]+.002): L[f]-=.05
        L=np.array([L[max(0,i-3):i+4].min() for i in range(n)]); L=np.array([L[max(0,i-3):i+4].mean() for i in range(n)]); print(c,'控えめにした所',L.min().round(2),L.argmin())
        for f in range(n): T[d['start']+f],o=one(T0[d['start']+f],f,k,L[f]); ov=max(ov,o)
        print(c,'届かない %.0fmm'%(ov*1000))
    t=t.replace(m,base64.b64encode(gzip.compress(T.astype('<i2').tobytes(),9,mtime=0)).decode()); open(dst,'w').write(t); return T
if __name__=='__main__': run(sys.argv[1],sys.argv[2],**{a.split('=')[0]:float(a.split('=')[1]) for a in sys.argv[3:]})

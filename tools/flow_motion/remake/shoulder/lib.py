"""肩を入れる直し。表の1行ごとに、胸の回りと肩の前後を足し、右腕と剣の向きを世界で保ったまま運び、左腕を剣へ付け直す"""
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
SM=lambda u:(lambda x:x*x*x*(x*(6*x-15)+10))(np.clip(u,0,1))
def fk(rot,w,so=None):
    """so: {'L':(x,y,z),'R':…} 肩の付け根のずれ(胸から見た m)"""
    P={};Q={}
    for j in J:
        if j=="Waist": Q[j]=rot[j]; P[j]=np.array(POS[j])+w; continue
        p=PAR[j]; o=np.array(POS[j],float)
        if so and j.startswith('Shoulder_'): o=o+so[j[-1]]
        Q[j]=Q[p]*rot[j]; P[j]=P[p]+Q[p].apply(o)
    return P,Q
def swing(u,v):
    u=u/np.linalg.norm(u); v=v/np.linalg.norm(v); c=np.cross(u,v); m=np.linalg.norm(c)
    return R.identity() if m<1e-9 else R.from_rotvec(c/m*np.arctan2(m,u@v))
def yaw(q): f=q.apply([0,0,-1.]); return np.degrees(np.arctan2(f[0],-f[2]))
def reach(rot,P,Q,side,T,Hq,pole=None):
    """手首を T へ。ひじの張り出しは今のまま(pole があればそちらへ)。手の向きは世界で Hq。返り値=届かない長さ"""
    S,E,H=P['UpperArm_'+side],P['Forearm_'+side],P['Hand_'+side]; a,b=np.linalg.norm(E-S),np.linalg.norm(H-E); v=T-S; D0=np.linalg.norm(v); n=v/D0; D=max(min(D0,(a+b)*.9997),abs(a-b)*1.02); T2=S+n*D
    x=(a*a+D*D-b*b)/(2*D); p=(E-S) if pole is None else pole; p=p-n*(p@n); p/=np.linalg.norm(p); E2=S+n*x+p*np.sqrt(max(0,a*a-x*x))
    U=swing(E-S,E2-S)*Q['UpperArm_'+side]; F=swing(H-E,T2-E2)*Q['Forearm_'+side]
    rot['UpperArm_'+side]=Q['Shoulder_'+side].inv()*U; rot['Forearm_'+side]=U.inv()*F; rot['Hand_'+side]=F.inv()*Hq
    return max(0,D0-D)
def elbow(P,s): a=P['Forearm_'+s]-P['UpperArm_'+s]; b=P['Hand_'+s]-P['Forearm_'+s]; return np.degrees(np.arccos(np.clip(a@b/np.linalg.norm(a)/np.linalg.norm(b),-1,1)))
def keys(ks,n):
    """[(コマ,値…)…] をなめらかにつなぐ"""
    ks=sorted(ks); t=np.arange(n); o=np.zeros((n,len(ks[0])-1))
    for x in t:
        if x<=ks[0][0]: o[x]=ks[0][1:]; continue
        if x>=ks[-1][0]: o[x]=ks[-1][1:]; continue
        i=max(k for k in range(len(ks)) if ks[k][0]<=x); a,b=ks[i],ks[i+1]; u=SM((x-a[0])/(b[0]-a[0])); o[x]=np.array(a[1:])*(1-u)+np.array(b[1:])*u
    return o
# ---- ノーマル3段の表 (assets/wr05/poses.gd)
class Normal:
    ONE=16384.
    def __init__(s,path):
        s.t=open(path).read(); g=lambda k:np.frombuffer(base64.b64decode(re.search(r'const %s = "([^"]+)"'%k,s.t)[1]),'<i2')
        s.F=g('FRAMES').reshape(-1,89).astype(float); s.G=g('GRASPS').reshape(-1,9).astype(float); s.off=json.loads(re.search(r'const OFFHAND = (\[.*?\])',s.t)[1]); s.H=json.loads(re.search(r'const HEIGHT_MM = (\[.*?\])',s.t)[1])
    def pose(s,i):
        f=s.F[i]; rot={b:R.from_quat(f[j*4:j*4+4]) for j,b in enumerate(J)}; so={'L':f[80:83]/32767.,'R':f[83:86]/32767.}; P,Q=fk(rot,f[86:89]/32767.,so)
        S=Q['Hand_R']*R.from_quat(f[76:80]); o=P['Hand_R']+Q['Hand_R'].apply(s.G[i,:3]/s.ONE); return rot,so,P,Q,S,o
    def put(s,i,rot,so,S,o):
        """関節、肩、剣(向き S と原点 o)から行を書く"""
        f=s.F[i]; P,Q=fk(rot,f[86:89]/32767.,so)
        for j,b in enumerate(J): q=rot[b].as_quat(); f[j*4:j*4+4]=(q if q@f[j*4:j*4+4]>=0 else -q)*32767
        q=(Q['Hand_R'].inv()*S).as_quat(); f[76:80]=(q if q@f[76:80]>=0 else -q)*32767; f[80:83]=np.array(so['L'])*32767; f[83:86]=np.array(so['R'])*32767
        s.G[i,:3]=Q['Hand_R'].inv().apply(o-P['Hand_R'])*s.ONE; s.G[i,6:9]=S.inv().apply(P['Hand_L']+Q['Hand_L'].apply(GL)-o)*s.ONE
    def save(s,path):
        b=lambda a:base64.b64encode(np.round(a).astype('<i2').tobytes()).decode(); assert np.abs(s.G).max()<32767 and np.abs(s.F).max()<=32767.5
        t=s.t
        for k,v in (('FRAMES',s.F),('GRASPS',s.G)): t=re.sub(r'const %s = "[^"]+"'%k,lambda m:'const %s = "%s"'%(k,b(v)),t)
        t=re.sub(r'const OFFHAND = \[.*?\]',lambda m:'const OFFHAND = '+json.dumps(s.off),t); open(path,'w').write(t)
TIP=np.array([0.0,-0.05,1.84])

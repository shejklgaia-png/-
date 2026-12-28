"""1つの姿勢(腰、腹、胸、頭、腕の向き、足の位置)から、全関節の向きを解く。
床の高さは0。x=右 y=上 z=後ろ(カメラ側)。敵は-z。角度は度。"""
import sys,json,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from rig import R,np,J,POS,PAR,fk
from scipy.optimize import least_squares
FLOOR=.195+.0335
def E(y,p,r): return R.from_euler('YXZ',[y,p,r],degrees=True)
def U(v): v=np.asarray(v,float); return v/np.linalg.norm(v)
def D(az,el):
    """方位(0=敵, 右が正)と仰角"""
    a,e=np.radians([az,el]); return np.array([np.sin(a)*np.cos(e),np.sin(e),-np.cos(a)*np.cos(e)])
def fr(x,y,k):
    x=U(x)*k; y=U(np.asarray(y)-x*(np.asarray(y)@x)); return R.from_matrix(np.c_[x,y,np.cross(x,y)])
def arm(rot,P,Q,s,u,f,tip=None,face=None,local=True,twist=None):
    """u 上腕の向き, f 前腕の向き(胸から見た向き。localがFalseなら世界)。tip 剣先(世界), face 盾の表(世界)"""
    k=1 if s=='R' else -1; C=Q['Chest']; u=U(u); f=U(f)
    if local: u=C.apply(u); f=C.apply(f)
    uc=C.inv().apply(u)
    So=R.from_euler('YXZ',[k*30*np.clip(-uc[2],-1,1),0,k*32*np.clip(uc[1],-1,1)],degrees=True)
    h=np.cross(u,f)*k
    if np.linalg.norm(h)<.05: h=C.apply([0,1,.2])
    off=np.array(POS['Forearm_'+s]); QU=fr(u,h,k)*R.from_euler('y',np.arctan2(off[2]*k,abs(off[0])))
    QF=fr(f,h,k)
    if s=='R':
        if tip is None: Qh=QF*R.from_euler('x',np.radians(15 if twist is None else twist))
        else:
            d=U(tip); x=f-d*(f@d)
            x=U(x) if np.linalg.norm(x)>.05 else U(np.cross(d,[0,1,0])); Qh=R.from_matrix(np.c_[x,np.cross(-d,x),-d])
    else:
        n=C.apply([0,.3,-1]) if face is None else np.asarray(face,float)
        Qh=fr(f,n,k)
    rel=QF.inv()*Qh; x,y,z,w=rel.as_quat(); tw=2*np.arctan2(x,w); tw=(tw+np.pi)%(2*np.pi)-np.pi
    QF=QF*R.from_euler('x',tw*.6)
    rot['Shoulder_'+s]=So; rot['UpperArm_'+s]=(C*So).inv()*QU; rot['Forearm_'+s]=QU.inv()*QF; rot['Hand_'+s]=QF.inv()*Qh
    bend=np.degrees(np.arccos(np.clip(f@(Qh.apply([k,0,0])),-1,1))); return bend
def leg(rot,P,Q,s,a,F,out=0.):
    """a 足首の位置(世界。zは腰から), F 足の向き(向き, つま先上げ, 傾き)。腿は長軸まわりに回さず、ひざは1軸だけ"""
    W=Q['Waist']; hip=P['Waist']+W.apply(POS['Thigh_'+s]); t=W.inv().apply(np.asarray(a,float)-hip)
    kn=np.array(POS['LowerLeg_'+s]); an=np.array(POS['Foot_'+s]); L=np.linalg.norm(t); mx=.888
    if L>mx: t=t*mx/L
    g=lambda p: R.from_rotvec([p[0],0,p[1]]).apply(kn+R.from_euler('x',-p[2]).apply(an))-t
    best=None
    for x0 in ([.3,0,.5],[1.2,0,1.4],[-.3,0,.6],[1.6,0,.8],[.8,0,2.],[0,0,1.5],[0,-.3,1.5]):
        r=least_squares(g,x0,bounds=([-1.6,-1.3,.02],[2.6,1.3,2.55]))
        c=r.cost*1e6+abs(r.x[1])*.02
        if best is None or c<best[0]: best=(c,r.x)
    p=best[1]; rot['Thigh_'+s]=R.from_rotvec([p[0],0,p[1]]); rot['LowerLeg_'+s]=R.from_euler('x',-p[2])
    QS=W*rot['Thigh_'+s]*rot['LowerLeg_'+s]; rel=QS.inv()*E(*F); v=rel.as_rotvec(degrees=True)
    n=np.linalg.norm(v); rel=R.from_rotvec(v*min(1,62/max(n,1e-6)),degrees=True); rot['Foot_'+s]=rel
    return np.sqrt(best[0]/1e6*2)*100,np.degrees(p),n
def solve(p):
    rot={}; H,z=p['at'][0],p['at'][1]; x=p['at'][2] if len(p['at'])>2 else 0
    W=E(*p['W']); C=E(*p['C']); T=E(*p['T']) if 'T' in p else W*R.from_rotvec((W.inv()*C).as_rotvec()*.5)
    w=np.array([x,H-POS['Waist'][1],-POS['Waist'][2]])
    rot['Waist']=W; rot['Torso']=W.inv()*T; rot['Chest']=T.inv()*C
    Hd=E(*p['H']); h=(C.inv()*Hd).as_rotvec(); n=np.degrees(np.linalg.norm(h)); h=h*min(1,80/max(n,1e-6)); rot['Neck']=R.from_rotvec(h*.45); rot['Head']=R.from_rotvec(h*.55)
    for j in J:
        if j not in rot: rot[j]=R.identity()
    P,Q=fk(rot,w); note=[]
    for s in 'RL':
        a=p[s]; b=arm(rot,P,Q,s,a['u'],a['f'],a.get('tip'),a.get('face'),a.get('local',True),a.get('twist')); note.append('wrist%s %.0f'%(s,b))
    for s in 'LR':
        a=p['F'+s]; e,q,n=leg(rot,P,Q,s,[a[0]+x,a[1],a[2]],a[3]); note.append('leg%s err%.1fcm swing%.0f/%.0f knee%.0f ankle%.0f'%(s,e,*q,n))
    return dict(rot={j:list(map(float,rot[j].as_quat())) for j in J},w=[float(w[0]),float(H-POS['Waist'][1]-FLOOR),float(z)]),note

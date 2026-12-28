"""片手剣ノーマルの3段目（一回転切り Melee3）と、その戻り（ComboRecovery3）の表を作る。
使い方: python3 tools/one_hand_spin/make.py [出力する表.gd]
土台は v719 の原本を1/60秒ごとに書き出した v719.json。形、速さ、当たる時刻は変えず、崩れる所だけを直す（README_ja.md）。"""
import re,sys,base64,json,numpy as np
from pathlib import Path
from scipy.spatial.transform import Rotation as R
HERE=Path(__file__).resolve().parent
KEYS=str(HERE.parents[1]/'assets/sera_normal_n04_keys.gd')
D=json.load(open(HERE/'v719.json'))
J=["Waist","Torso","Chest","Neck","Head","Shoulder_R","UpperArm_R","Forearm_R","Hand_R","Shoulder_L","UpperArm_L","Forearm_L","Hand_L","Thigh_R","LowerLeg_R","Foot_R","Thigh_L","LowerLeg_L","Foot_L"]
PAR={"Torso":"Waist","Chest":"Torso","Neck":"Chest","Head":"Neck"}
for s in "LR": PAR.update({"Shoulder_"+s:"Chest","UpperArm_"+s:"Shoulder_"+s,"Forearm_"+s:"UpperArm_"+s,"Hand_"+s:"Forearm_"+s,"Thigh_"+s:"Waist","LowerLeg_"+s:"Thigh_"+s,"Foot_"+s:"LowerLeg_"+s})
def table(path):
    out={};cur=None
    for m in re.finditer(r'^\s*"([^"]+)":\s*(\{|"([^"]*)")',open(path).read(),re.M):
        if m.group(2)=='{': cur=m.group(1); out[cur]={}
        else:
            f=np.frombuffer(base64.b64decode(m.group(3)),'<f4'); st=4 if ':' in m.group(1) else 5
            out[cur][m.group(1)]=f.reshape(-1,st).astype(float)
    return out
def put(p,clip,rw):
    t=open(p).read()
    a=t.index(f'"{clip}": {{'); z=t.index('\n    },',a); blk=t[a:z]
    for k,v in rw.items():
        s=base64.b64encode(v.tobytes()).decode()
        blk,c=re.subn(rf'("{re.escape(k)}": )"[^"]*"',lambda m:m.group(1)+f'"{s}"',blk); assert c==1,(k,c)
    open(p,'w').write(t[:a]+blk+t[z:])
def raw(clip,times):
    L=D[clip];o={}
    for j in J:
        a=np.array(L[j]);q=a[:,:4].copy()
        for i in range(1,len(q)):
            if np.dot(q[i],q[i-1])<0: q[i]=-q[i]
        t=np.clip(np.asarray(times)*60,0,len(q)-1);i=np.floor(t).astype(int).clip(0,len(q)-2);f=(t-i)[:,None]
        s=q[i]*(1-f)+q[i+1]*f; s/=np.linalg.norm(s,axis=1,keepdims=True)
        o[j]=s
        if j in('Waist','Shoulder_R','Shoulder_L'): p=a[:,4:7]; o[j+':position']=p[i]*(1-f)+p[i+1]*f
    return o
def pack(o,times): return {k:np.column_stack([times,v]).astype('<f4') for k,v in o.items()}
CAP=.17
NUDGE=D['nudge']   # 着いた足がゲームの中で1点に止まるまで、足の行き先を測って足し引きした量(m)
PLANT=dict(L=(6,20),R=(14,24))
TRAIL=( [-0.12693, 0.15683, 0.00061, 0.97944] , [-0.2434, -0.938, -1.2696] , [4.0656, 1.0, 4.5024] )
UP,FO=.244,.269
un=lambda v:v/np.linalg.norm(v)
sm=lambda x:np.clip(x,0,1)**2*(3-2*np.clip(x,0,1))
def world(o,i):
    W={}
    for j in J[:]:
        q=R.from_quat(o[j][i]); W[j]=W[PAR[j]]*q if j in PAR else q
    return W
def setw(o,i,W,js):
    for j in js: o[j][i]=(W[PAR[j]].inv()*W[j]).as_quat()
def turn(a,b,w=1.):
    a,b=un(a),un(b); v=np.cross(a,b); s=np.linalg.norm(v)
    return R.identity() if s<1e-9 else R.from_rotvec(v/s*np.arctan2(s,np.dot(a,b))*w)
def elbow(o,w):
    for i in range(len(w)):
        if w[i]<=0: continue
        W=world(o,i); u=W['UpperArm_R'].apply([1,0,0]); f=W['Forearm_R'].apply([1,0,0]); d=un(u*UP+f*FO)
        W['UpperArm_R']=turn(u,d,w[i])*W['UpperArm_R']; W['Forearm_R']=turn(f,d,w[i])*W['Forearm_R']
        setw(o,i,W,['UpperArm_R','Forearm_R','Hand_R'])
def left(o,top=-.10,soft=.05):
    hs=[]
    for i in range(len(o['Waist'])):
        W=world(o,i); v=W['UpperArm_L'].apply([-UP,0,0])+W['Forearm_L'].apply([-FO,0,0]); h=v[1]
        g=top-soft*np.log1p(np.exp(np.clip(-(h-top)/soft,-50,50)))  # なめらかな上限
        hs.append((h,g))
        if h-g<1e-3 or h<-.3: continue
        n=np.linalg.norm(v); flat=un(v*[1,0,1]); goal=flat*np.sqrt(n*n-g*g)+np.array([0,g,0]); r=turn(v,goal)
        for j in ('UpperArm_L','Forearm_L','Hand_L'): W[j]=r*W[j]
        o['UpperArm_L'][i]=(W['Shoulder_L'].inv()*W['UpperArm_L']).as_quat()
    return hs
def join(o,n=5):
    T0=table(KEYS)['Melee2']
    for k,v in o.items():
        a=T0[k][20,1:]
        for i in range(n):
            w=.5*sm(i/n)+.5*i/n
            if ':' in k: v[i]=(1-w)*a+w*v[i]
            else: q=R.from_quat(a); v[i]=(q*R.from_rotvec((q.inv()*R.from_quat(v[i])).as_rotvec()*w)).as_quat()
W0=D['wait']
def pad(o,top=38.,soft=8.,w=None,sides=(('R',1),('L',-1))):
    '''肩当てを上腕に従わせる。待機の時の肩と上腕の向きを0度として、離れた分をtop度までに抑える。上腕より先は動かさない。'''
    for s,x in sides:
        d0=R.from_quat(W0['UpperArm_'+s]).apply([x,0,0])
        for i in range(len(o['Waist'])):
            W=world(o,i); a=W['UpperArm_'+s].apply([x,0,0]); b=W['Shoulder_'+s].apply(d0); th=np.degrees(np.arccos(np.clip(a@b,-1,1)))
            g=th-soft*np.log1p(np.exp((th-top)/soft)); cut=(th-max(g,0))*(1 if w is None else w[i])
            if cut<.05: continue
            W['Shoulder_'+s]=turn(b,a,cut/th)*W['Shoulder_'+s]; setw(o,i,W,['Shoulder_'+s,'UpperArm_'+s])
LEG=dict(L=(-.174,-.005,0),R=(.174,-.005,0)); KN=np.array([0,-.244,.035]); AN=np.array([0,-.568,.033])
def ankle(o,i,s):
    W=R.from_quat(o['Waist'][i]); T=W*R.from_quat(o['Thigh_'+s][i]); K=T*R.from_quat(o['LowerLeg_'+s][i])
    return o['Waist:position'][i]+W.apply(LEG[s])+T.apply(KN)+K.apply(AN), K*R.from_quat(o['Foot_'+s][i])
def plant(o,t,when):
    '''戻りで足を床の1点に置く。着くコマまでに最後の場所へ運び、着いた後は横へ動かさない。太もものひねりは足さず、膝は1軸のまま。'''
    from scipy.optimize import least_squares
    for s,(a,b) in when.items():
        end,_=ankle(o,len(t)-1,s); x0=np.zeros(3)
        for i in range(len(t)):
            w=sm((t[i]*60-a)/(b-a)); 
            if w<=0 and not any(NUDGE[s][i]): continue
            p,F=ankle(o,i,s); g=p+(end-p)*[w,0,w]; g+=NUDGE[s][i]; g[1]-=max(p[1]-(end[1]+CAP),0)*w*.85   # 膝が曲がり切らない高さまで下げる
            W=R.from_quat(o['Waist'][i]); T0=R.from_quat(o['Thigh_'+s][i]); k0=R.from_quat(o['LowerLeg_'+s][i]).as_rotvec()[0]
            hip=o['Waist:position'][i]+W.apply(LEG[s])
            def f(x):
                T=W*T0*R.from_rotvec([x[0],0,x[1]]); K=T*R.from_rotvec([k0+x[2],0,0]); return np.r_[(hip+T.apply(KN)+K.apply(AN)-g)*100,(x-x0)*.3]
            x=least_squares(f,x0,bounds=([-2,-1,min(np.radians(-108)-k0,x0[2]-1e-3)],[2,1,max(np.radians(-3)-k0,x0[2]+1e-3)])).x; x0=x
            T=T0*R.from_rotvec([x[0],0,x[1]]); K=R.from_rotvec([k0+x[2],0,0])
            o['Thigh_'+s][i]=T.as_quat(); o['LowerLeg_'+s][i]=K.as_quat(); o['Foot_'+s][i]=((W*T*K).inv()*F).as_quat()
def cont(o):
    for k,v in o.items():
        if ':' in k: continue
        for i in range(1,len(v)):
            if np.dot(v[i],v[i-1])<0: v[i]=-v[i]
def make(off=()):
    t=np.arange(51)/60; o={k:v.copy() for k,v in raw('Melee3',t).items()}; f=np.arange(51)
    if 'elbow' not in off: elbow(o,sm((f-13)/4)*(1-sm((f-41)/6))*.75)
    if 'left' not in off: left(o)
    if 'pad' not in off: pad(o)
    if 'join' not in off: join(o)
    cont(o)
    return o,t
if __name__=='__main__':
    dst=sys.argv[1] if len(sys.argv)>1 else KEYS
    if dst!=KEYS: open(dst,'w').write(open(KEYS).read())
    o,t=make(); put(dst,'Melee3',pack(o,t))
    tt=table(KEYS)['ComboRecovery3']['Waist'][:,0]; r=raw('ComboRecovery3',tt); pad(r); plant(r,tt,PLANT); cont(r); put(dst,'ComboRecovery3',pack(r,tt))
    q,p_,s=TRAIL
    put(dst,'Melee3',{'Swordeffect':np.array([[0,*q]],'<f4'),'Swordeffect:position':np.array([[0,*p_]],'<f4'),'Swordeffect:scale':np.array([[0,*s]],'<f4')})

"""大きい斬り(フロウ・ヘヴィ)へ肩を入れる: lean_flow.py 元の arms/poses.gd 出力.gd"""
from ret import *
def fore(P): m=(P['UpperArm_L']+P['UpperArm_R'])/2; return -(P['UpperArm_R']-m)[2]*100
import os
KN=[tuple(k) for k in json.load(open('K.json'))]; KN[0:0]=[]
def near(h,a,b): return [(round(t-h,2),*r) for t,*r in KN if a<=t<=b]
KF=json.load(open('KF.json')) if os.path.exists('KF.json') else {}
A1=near(20,8,35); A3=near(134,122,146); C2=near(61,54,68)     # 右上から左下 / 左から右
U=[(-10,0,0,0),(-4,0,-.02,.03),(0,0,.035,.01),(5,0,.05,-.02),(14,0,.035,-.02)]   # 切り上げ。胸はもう深く回っているので、肩だけ
D=[(-9,0,0,0),(-6,0,-.03,.02),(-3,-6,-.01,.035),(0,-17,.045,.02),(3,-19,.06,0),(12,-14,.06,-.015)]   # 真下
KIND={'GHEAVY_A1':('A1',),'GHEAVY_A2':('C0',),'GHEAVY_A3':('D',),'FLOW_1':('A1',),'FLOW_A':('A3',),'FLOW_M':('A3',)}
SEED={'A1':A1,'A3':A3,'C0':C2,'C1':C2,'C2':C2,'D':D,'U':U,'U2':U}
def kinds(c): return KIND.get(c) or (('U',) if c.startswith('FLOW_U') else ('C1','C2') if c.startswith('FLOW_SR') else ('A1','U2'))
def keysfor(c,I,SET=None):
    h=I['hits']; k=[(0,0,0,0)]; last=I['cancel']; SET=SET or {**SEED,**KF}
    for i,(x,t) in enumerate(zip(h,kinds(c))):
        nxt=h[i+1]-12 if i+1<len(h) else 1e9
        if x+SET[t][0][0]-3>k[-1][0]+1 and any(SET[t][0][1:]): k.append((x+SET[t][0][0]-3,0,0,0))
        k+=[(x+q[0],*q[1:]) for q in SET[t] if x+q[0]>k[-1][0]+.8 and x+q[0]<nxt]
        if i+1<len(h): k.append((max(nxt,k[-1][0]+3),0,0,0))
    k+=[(last-5 if last-5>k[-1][0]+5 else k[-1][0]+6,0,0,0),(I['total'],0,0,0)]
    return k
def edit(F,I,K,mv=None):
    """1つの技の行を書き換える。返り値=(行, 剣の移動cm, 左の届かなさcm, 右ひじ)"""
    s,n=I['start'],I['total']+1; k=keys(K,n) if n<=len(keys(K,n)) else None; info=[]
    lh=F[s:s+n,86]/1000; hold=F[s:s+n,83]/1000
    # 剣を持つ手: 右から左へ替わったら4コマで左肩に付ける。左手を離す所と握り直す所は9コマで
    lf=np.zeros(n); run=0
    for i in range(n):
        run=min(4,run+1) if lh[i]>0 else max(0,run-1); lf[i]=SM(run/4)
    on=[i for i in range(n) if hold[i]>.5 or lh[i]>0]; st=[1-SM(min(abs(i-x) for x in on)/9) for i in range(n)]
    for i in range(n):
        dy,fr,fl=k[i]
        if abs(dy)+abs(fr)+abs(fl)<1e-6: continue
        f=F[s+i]; rot,P,Q,S,o=flow_pose(f,None); r2=dict(rot); g=np.deg2rad(-dy); w=f[76:79]/32767.
        T=R.from_rotvec([0,g*.4,0])*Q['Torso']; C=R.from_rotvec([0,g,0])*Q['Chest']; r2['Torso']=Q['Waist'].inv()*T; r2['Chest']=T.inv()*C
        nk=R.from_rotvec([0,g*.5,0])*Q['Neck']; r2['Neck']=C.inv()*nk; r2['Head']=nk.inv()*Q['Head']
        s2={'L':np.array([0,0,-fl]),'R':np.array([0,0,-fr])}; P2,Q2=fk(r2,w,s2)
        dR=P2['UpperArm_R']-P['UpperArm_R']; dL=P2['UpperArm_L']-P['UpperArm_L']; d=dR*(1-lf[i])+dL*lf[i]; short=0
        r2['UpperArm_R']=Q2['Shoulder_R'].inv()*Q['UpperArm_R']; P2,Q2=fk(r2,w,s2)
        if lh[i]<=0: short=reach(r2,P2,Q2,'R',P['Hand_R']+d,Q['Hand_R']); P2,Q2=fk(r2,w,s2)
        l=reach(r2,P2,Q2,'L',P['Hand_L']+d*st[i]+dL*(1-st[i]),Q['Hand_L']); P2,Q2=fk(r2,w,s2)
        for j,b in enumerate(J):
            q=r2[b].as_quat(); f[j*4:j*4+4]=(q if q@f[j*4:j*4+4]>=0 else -q)*32767
        f[82],f[88]=fr*1000,fl*1000; info.append((i,np.linalg.norm(d)*100,l*100,short*100,elbow(P2,'R')))
    return info
def jm(F,I):
    f=F[I['start']:I['start']+I['total']+1,:76].reshape(-1,19,4); a,b=f[:-1],f[1:]; return np.degrees(2*np.arccos(np.clip(np.abs((a*b).sum(2))/np.linalg.norm(a,axis=2)/np.linalg.norm(b,axis=2),0,1)))
def save(src,F,out):
    t=open(src).read(); b=base64.b64encode(gzip.compress(np.round(F).astype('<i2').tobytes(),9,mtime=0)).decode(); t=re.sub(r'const FRAMES = "[^"]+"',lambda m:'const FRAMES = "'+b+'"',t); open(out,'w').write(t)
if __name__=='__main__':
    import sys
    F0,C=arms_table(sys.argv[1]); F=F0.copy()
    for c in C:
        if not c.startswith(('FLOW','GHEAVY')) or not C[c]['hits']: continue
        K=keysfor(c,C[c]); inf=edit(F,C[c],K); a,b=jm(F0,C[c]),jm(F,C[c]); w=[(i+1,J[j],round(a[i,j]),round(b[i,j])) for i,j in zip(*np.where((b>34)&(b>a+10)))]
        at=[round(x[4]) for x in inf if x[0] in C[c]['hits']]
        def rs(FF,h): q=flow_pose(FF[C[c]['start']+h],None); f=FF[C[c]['start']+h]; P=fk(q[0],f[76:79]/32767.,{'L':np.array([0,0,-f[88]/1000]),'R':np.array([0,0,-f[82]/1000])})[0]; return round(fore(P))
        print('%-10s 左の届かなさ最大%.1f 右%.1f 当たり右ひじ%s 右肩 %s→%s 跳ね増 %s'%(c,max(x[2] for x in inf),max(x[3] for x in inf),at,[rs(F0,h) for h in C[c]['hits']],[rs(F,h) for h in C[c]['hits']],w[:6]))
    save(sys.argv[1],F,sys.argv[2])

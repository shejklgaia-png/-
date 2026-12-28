"""ノーマル3段へ肩を入れる: lean.py 元の表.gd 出力.gd"""
from lib import *; import sys,os
HERE=os.path.dirname(os.path.abspath(__file__))
def apply(N,K,LEFT,FREE=()):
    """K: [(行, 胸の追加の回り(度・負=左), 右肩の前(m), 左肩の前(m))]  LEFT: [(行, 左手が剣を持つ割合)]"""
    n=len(N.F); k=keys(K,n); lf=keys(LEFT,n)[:,0]; info=[]; on=[i for i in range(n) if N.off[i]>.5]; stick=[1-SM(min(abs(i-x) for x in on)/9) for i in range(n)]   # 左手が離れている間は、剣から左肩へ少しずつ付く相手を替える
    for i in range(n):
        dy,fr,fl=k[i]
        rot,so,P,Q,S,o=N.pose(i)
        if abs(dy)+abs(fr)+abs(fl)<1e-6: continue
        r2=dict(rot); g=np.deg2rad(-dy)
        # 縦の軸で、腹に4割、胸に全部。首で打ち消して、頭の向きは変えない
        T=R.from_rotvec([0,g*.4,0])*Q['Torso']; C=R.from_rotvec([0,g,0])*Q['Chest']; r2['Torso']=Q['Waist'].inv()*T; r2['Chest']=T.inv()*C
        nk=R.from_rotvec([0,g*.5,0])*Q['Neck']; r2['Neck']=C.inv()*nk; r2['Head']=nk.inv()*Q['Head']
        s2={'L':so['L']+[0,0,-fl],'R':so['R']+[0,0,-fr]}; P2,Q2=fk(r2,N.F[i,86:89]/32767.,s2)
        dR=P2['UpperArm_R']-P['UpperArm_R']; dL=P2['UpperArm_L']-P['UpperArm_L']; d=dR*(1-lf[i])+dL*lf[i]; o2=o+d
        # 右腕: 世界での向きを保つ。剣を持つ間は剣と一緒に動く
        r2['UpperArm_R']=Q2['Shoulder_R'].inv()*Q['UpperArm_R']; P2,Q2=fk(r2,N.F[i,86:89]/32767.,s2)
        held=np.linalg.norm(P['Hand_R']+Q['Hand_R'].apply(GR)-o)<.2
        if held: short=reach(r2,P2,Q2,'R',P['Hand_R']+d,Q['Hand_R'])
        P2,Q2=fk(r2,N.F[i,86:89]/32767.,s2)
        l=0
        l=reach(r2,P2,Q2,'L',P['Hand_L']+d*stick[i]+dL*(1-stick[i]),Q['Hand_L'])
        P2,Q2=fk(r2,N.F[i,86:89]/32767.,s2); N.put(i,r2,s2,S,o2)
        info.append((i,np.linalg.norm(d)*100,l*100,elbow(P2,'R'),elbow(P2,'L')))
    arm=('UpperArm_R','Forearm_R','Hand_R','Shoulder_R')
    for a,b in FREE:
        A0=[N.pose(a)[0][x] for x in arm]
        for i in range(a+1,b):
            rot,so,P,Q,S,o=N.pose(i); u=SM((i-a)/(b-a))
            for x,q in zip(arm,A0): rot[x]=q*R.from_rotvec((q.inv()*rot[x]).as_rotvec()*u)
            N.put(i,rot,so,S,o)
    return info
# 手で置いた最初の鍵。使うのは、これを opt.py で詰めた K.json
K=[(0,0,0,0),(8,0,-.04,.03),(13,0,-.035,.05),(15,-1,-.02,.07),(18.6,-21,.03,.075),(20,-24,.06,.06),(22,-26,.07,.035),(24,-25,.075,.0),(29,-9,.07,-.03),(35,0,.05,-.03),   # 1段目
   (43,0,.02,.01),(54,0,.02,.01),(55,1,.02,.02),(60.5,21,.01,.045),(63,24,-.01,.055),(68,11,-.03,.06),(75,0,-.045,.06),                  # 2段目(右への横なぎ)
   (122,0,-.045,.06),(127,0,-.035,.05),(129.5,-1,-.02,.07),(133,-19,.04,.075),(134.5,-22,.065,.05),(136,-26,.075,.02),(138,-22,.075,-.01),(143,-6,.07,-.03),(148,0,.07,-.03)]
FREE=[(21,30),(135,144)]   # 右手が剣を離した後、伸ばした右腕を残して体ごと打ち込み、この間に前の形へ
LEFT=[(0,0),(21,0),(25,1),(36,1),(42,0),(134,0),(139,1),(148,1)]
if __name__=='__main__':
    K=[tuple(k) for k in json.load(open(HERE+'/K.json'))]; N=Normal(sys.argv[1]); inf=apply(N,K,LEFT,FREE)
    for q in inf: 
        if q[2]>.5 or q[0] in (19,20,21,60,61,62,133,134,135,136): print('行%d 剣の移動%.1fcm 左の届かなさ%.1fcm ひじR%.0f L%.0f'%q)
    N.save(sys.argv[2])

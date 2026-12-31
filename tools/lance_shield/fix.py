"""片手槍: 突く瞬間に胸が回る間、盾の腕が2〜3コマで裏返るのを、肘を下げて脇を通る形を挟んでなめらかにする。
python3 fix.py 元のsera_lance_keys.gd 出力   (元は v942 の表。直した表に2度かけない)"""
import re,sys,base64,json,numpy as np
from scipy.spatial.transform import Rotation as R, Slerp, RotationSpline
# 技, 始めのコマ, 途中の形(元の手の向きを取るコマ, 置くコマ, 胸から見た上腕の向き), 終わりのコマ
WIN=[('melee1',3,(7.5,8.,(-.75,-.62,.05)),13),('Melee2',4,(8.,8.5,(-.75,-.62,.05)),14),('Melee3',13,(19.,19.,(-.75,-.62,.05)),26),('Melee3',38,(41.5,42.,None),47)]
L=('Shoulder_L','UpperArm_L','Forearm_L','Hand_L'); E,W=np.array([-.239228,0,-.021641]),np.array([-.269089,0,0])
def turn(a,b):
    a,b=a/np.linalg.norm(a),b/np.linalg.norm(b); v=np.cross(a,b); s=np.linalg.norm(v); return R.from_rotvec(v/max(s,1e-9)*np.arctan2(s,a@b))
def main(src,dst,win=WIN):
    s=open(src).read(); m=re.search(r'const CLIPS\s*:?=\s*(\{.*?\n\}|\{.*\})\n',s,re.S)[1]; D=json.loads(re.sub(r',\s*([}\]])',r'\1',m))
    for c,a,(f,at,aim),b in win:
        K={j:np.frombuffer(base64.b64decode(D[c][j]),'<f4').reshape(-1,5).astype(float) for j in L}; G={}
        for j,k in K.items(): G[j]=lambda x,k=k:Slerp(k[:,0],R.from_quat(k[:,1:]))(min(max(x/60,0),k[-1,0]))
        mid={j:G[j](f) for j in L}
        if aim:
            sh=mid['Shoulder_L']; u=sh*mid['UpperArm_L']; fo=u*mid['Forearm_L']; h=fo*mid['Hand_L']; u2=turn(u.apply(E),np.array(aim))*u
            mid['UpperArm_L']=sh.inv()*u2; mid['Forearm_L']=u2.inv()*fo; mid['Hand_L']=fo.inv()*h
        for j in L:
            old=D[c][j]; k=K[j]; g=G[j]; sp=RotationSpline([a-1,a,at,b,b+1],R.concatenate([g(a-1),g(a),mid[j],g(b),g(b+1)]))
            r=np.array([x for x in k if x[0]*60<a-.01]+[np.r_[i/60,sp(i).as_quat()] for i in range(a,b+1)]+[x for x in k if x[0]*60>b+.01])
            for i in range(1,len(r)):
                if r[i,1:]@r[i-1,1:]<0: r[i,1:]*=-1
            if s.count(old)!=1: sys.exit('同じ列が2つある '+c+j)
            new=base64.b64encode(r.astype('<f4').tobytes()).decode(); s=s.replace(old,new,1); D[c][j]=new
    open(dst,'w').write(s)
if __name__=='__main__': main(sys.argv[1],sys.argv[2])

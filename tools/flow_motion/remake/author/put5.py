"""ノーマル3段: normal.py で解いた1本の動きを、ノーマルの表(assets/wr05)の形へ直して入れる。put5.py 解いた結果.pkl ゲームのフォルダ [元の表のフォルダ]
行0は構え(元のまま)、行1からが動き(解いた0コマ目=行1)。時計は60分の1秒と行が1対1"""
import sys,re,base64,os,pickle as pk,numpy as np
from scipy.spatial.transform import Rotation as R
from make import SEAT
src,game,old=sys.argv[1],sys.argv[2],(sys.argv[3:] or ['../out'])[0]
r=pk.load(open(src,'rb'))['NORMAL_S'][0].astype(float); n=len(r); b64=lambda a:base64.b64encode(a.astype('<i2').tobytes()).decode()
t=open(old+'/wr05_before.gd').read(); g=lambda s,k:np.frombuffer(base64.b64decode(re.search(r'const %s = "([^"]+)"'%k,s)[1]),'<i2')
F=g(t,'FRAMES').reshape(-1,89); G=g(t,'GRASPS').reshape(-1,9); H=eval(re.search(r'const HEIGHT_MM = (\[.*?\])',t)[1])
RIGHT,LEFT=np.array([.110,-.061,0]),np.array([-.110,-.061,0]); SWR=R.from_quat([-0.69411471,0.69411472,-0.13492503,0.13492503]); ax=SWR.apply([0,0,1.])   # 剣の刃先の向き(右手から見て)
f=np.zeros((n,89)); f[:,:76]=r[:,:76]; f[:,76:80]=SWR.as_quat()*32767; f[:,86:89]=r[:,76:79]
sl=-r[:,80]/1000; p=np.zeros((n,9)); p[:,:3]=RIGHT+ax*sl[:,None]; p[:,3:6]=LEFT; p[:,8]=r[:,81]/1000   # 右手を柄の端へ滑らせた分だけ、剣は刃先の方へ出る
fo=open(old+'/fingers_before.gd').read(); D=g(fo,'FRAMES').reshape(-1,210)
d=np.array([D[0]]+[D[min(i+1,40)] for i in range(n)])
new=np.concatenate([F[:1],np.clip(np.round(f),-32768,32767)]); gr=np.concatenate([G[:1],np.round(p*32767)]); hs=[H[0]]+[int(round(max(0,x))) for x in r[:,79]]
HIT=[20,61,134]; END=[28,67,138]
t=re.sub(r'^# .*\n# .*\n','# ノーマル3段: 構え1行 + 148行(60分の1秒ごと)。tools/flow_motion の normal.py と put5.py で作る。\n# 3段目は、当たりの4コマ後から戻りに入り、残りの振り抜き(139〜148行)は戻りの止めの間に見せる(sera_wr05.gd の FOLLOW_ROWS)。\n',t,count=1,flags=re.M)
for k,v in (('START',[1,28,67]),('END',[28,67,n]),('HIT',HIT),('FOLLOW',END),('HEIGHT_MM',hs)): t,c=re.subn(r'const %s = \[.*?\]'%k,'const %s = %s'%(k,v),t); assert c==1,k
for k,v in (('FRAMES',new),('GRASPS',gr)): t=re.sub(r'const %s = "[^"]+"'%k,lambda m:'const %s = "%s"'%(k,b64(v)),t)
open(game+'/assets/wr05/poses.gd','w').write(t); open(game+'/assets/wr05/fingers.gd','w').write(re.sub(r'"[^"]+"',lambda m:'"'+b64(d)+'"',fo.replace('# Approved 60 Hz','# 60 Hz'),count=1))
print('行',len(new),'高さmm 最小',min(hs[1:]),'始め',hs[1:3],'当たり',[hs[h] for h in HIT],'終わり',hs[-1],'| 前の構え',H[0],H[1])

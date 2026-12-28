"""ノーマル3段の表(assets/wr05/poses.gd)を、見る道具の形へ直す"""
import re,base64,sys,json,numpy as np
import view
from view import J,R,GR,SEAT,fk
from rig import POS
def load5(p):
    t=open(p).read(); g=lambda n:base64.b64decode(re.search(r'const %s = "([^"]+)"'%n,t)[1])
    F=np.frombuffer(g('FRAMES'),'<i2').reshape(-1,89).astype(float); G=np.frombuffer(g('GRASPS'),'<i2').reshape(-1,9)/32767.; return t,F,G
# 手から見た剣の形の置き方: 描く道具の剣は、右手の座標。表の剣は、剣の座標(手から位置と向き)
d=json.load(open('/home/user/flowwork/out/mesh0.json')); s=d['frames'][0]; k=[k for k in d['mesh'] if k.endswith('/WR05')][0]
A,a=view._T(s['t'][k]); B,b=view._T(s['j']['Hand_R']); Bi=np.linalg.inv(B); SWR=R.from_matrix(Bi@A); SWP=Bi@(a-b)
if __name__=='__main__':
    print('剣の座', SWR.as_quat(), SWP, '大きさ',np.linalg.det(Bi@A))
    t,F,G=load5('/home/user/-/assets/wr05/poses.gd'); print(F.shape,G.shape); 
    for i in (0,1,10,30,45,70,115): print(i,'剣の向き',np.round(F[i,76:80]/32767,3),'剣の位置',np.round(G[i,:3],3),'左手の点',np.round(G[i,3:6],3),'剣の点',np.round(G[i,6:9],3),'肩ずれ',np.round(F[i,80:86]/32767,3),'腰',np.round(F[i,86:89]/32767,3))
def torow(f,g):
    """見る道具の96列へ。剣の向きは右手から"""
    r=np.zeros(96); r[:76]=f[:76]; r[76:79]=f[86:89]; q=R.from_quat(f[76:80]); r[81]=-250; r[92:96]=[0,-6106,0,31412]; return r,q,g[:3]

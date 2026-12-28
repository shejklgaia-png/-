from still import *
import itertools
sys.path.insert(0,'/home/user/flowwork/view'); import view
from st3 import grab
FA={b:np.unique(np.concatenate([t.reshape(-1,3) for q,t,c in view.MESH if q==b]).round(3),axis=0) for b in ('Forearm_R','Forearm_L','UpperArm_R','UpperArm_L','Hand_R','Hand_L')}
def into(r,i,b,skip=0):
    """柄(握りの中心から後ろ .44m、前 .15m)が、腕の部品へどれだけ入るか(m)。0なら触れていない"""
    rot={x:R.from_quat(np.array(r[j*4:j*4+4],float)) for j,x in enumerate(J)}; P,Q=fk(rot,np.array(r[76:79])/32767.); B,g=M.swordpose(r,P,Q); d=-B.as_matrix()[:,2]; X=Q[b].apply(FA[b])+P[b]; g=g+B.apply([0,0,0]); 
    s=(X-g)@d+r[80]/1000.; off=B.apply([-.024,.009,0]); w=np.linalg.norm(X-g-off-np.outer((X-g)@d,d),axis=1); m=(s>-.48)&(s<.12)
    if not m.any(): return 0.
    # 部品の中心が柄の軸に近いか: 軸の両側に頂点があれば貫いている
    n=(X-g-off)-np.outer((X-g)@d,d); n=n[m]; a=np.sort(np.arctan2(n@B.apply([0,1,0]),n@B.apply([1,0,0]))); gap=np.max(np.diff(np.r_[a,a[0]+2*np.pi])); return round(float(np.degrees(gap)),0)
E3_=E3
def f(a):
    G,cy,cx,oy,ox,LG=a; TS=-.04; th=45; hd=PLN(4,th); eh=tangent(4,th); C=R.from_euler('YXZ',(cy,cx,-4),degrees=True); d=V(*hd); side=unit(np.cross(d,[0,1.,0])); ff=unit(d+np.tan(np.radians(oy))*np.array([0,1.,0])+np.tan(np.radians(ox))*side)
    p=((cy*.35+18,-27,0),(.06,-.09),(cy,cx,-4),grab(C,ff,d,eh,TS),hd,AIR_R); r,i=one(p,eh,SL=TS,line=0.,az=np.radians(G),LG=LG); o=palm.rowinfo(r); L,Rr=o['L'],o['R']; dd=np.array(i['d']); A=lambda a,b:np.degrees(np.arccos(np.clip(a@b,-1,1)))
    return a,A(L['f'],L['x']),L['bend'],Rr['bend'],A(Rr['f'],dd),A(Rr['f'],Rr['x']),L['palm'].round(1),i['om'],np.degrees(np.arctan2(dd[0],-dd[2])),into(r,i,'Forearm_R'),into(r,i,'Forearm_L'),r,i
if __name__=='__main__':
    n=int(sys.argv[1]); X=list(itertools.product((205,),(-20,0,20,40),(-12,-30),(0,15,30),(0,12),(.19,)))
    Q=pmap(f,X)
    for q in sorted(Q,key=lambda q:2*max(0,q[3]-5)+3*max(0,q[7]-3)+q[4]+.3*max(0,q[1]-70))[:n]: a,wl,bl,br,ar,wr,pl,om,az,ir,il,r,i=q; print(a,'左手首%4d 左ひじ%3d | 右ひじ%3d 前腕と刃%3d 右手首%3d 傾け%2d 方位%3d | 柄のすき間 右腕%3d度 左腕%3d度'%(wl,bl,br,ar,wr,om,az,ir,il),pl)

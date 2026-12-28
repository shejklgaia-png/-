from still import *
import itertools
from resid import resid
th=45; hd=PLN(4,th); eh=tangent(4,th); TS=-.04
def grab(C,f,d,e,SL):
    """右腕を f の向きへまっすぐ伸ばし、刃を d へ向けた時の、剣の握りの位置(胸から見た)"""
    B=R.from_matrix(np.c_[e,np.cross(-d,e),-d]); Q=B*M.SEAT.inv(); return tuple(C.inv().apply(C.apply(M.POS['Shoulder_R'])+unit(f)*M.RLR+Q.apply(M.GR)))
def f(a):
    G,cy,oy,ox,LG=a; C=R.from_euler('YXZ',(cy,-22,-4),degrees=True); d=V(*hd); side=np.cross(d,[0,1.,0]); ff=unit(d+np.tan(np.radians(oy))*np.array([0,1.,0])+np.tan(np.radians(ox))*unit(side))
    p=((cy*.35+18,-27,0),(.06,-.09),(cy,-22,-4),grab(C,ff,d,eh,TS),hd,AIR_R); r,i=one(p,eh,SL=TS,line=0.,az=np.radians(G),LG=LG); o=palm.rowinfo(r); L,Rr=o['L'],o['R']; dd=np.array(i['d']); A=lambda a,b:np.degrees(np.arccos(np.clip(a@b,-1,1)))
    return a,A(L['f'],L['x']),L['bend'],Rr['bend'],A(Rr['f'],dd),A(Rr['f'],Rr['x']),L['palm'].round(1),i['om'],np.degrees(np.arctan2(dd[0],-dd[2])),r,i
if __name__=='__main__':
    X=list(itertools.product((205,),(-5,10,25),(-20,0,20,35),(-25,0,25),(.25,.36)))
    for q in sorted(pmap(f,X),key=lambda q:q[4]+.3*q[1]): a,wl,bl,br,ar,wr,pl,om,az,r,i=q; print(a,'左手首%4d 左ひじ%3d | 右ひじ%3d 前腕と刃%3d 右手首%3d 傾け%2d 方位%3d'%(wl,bl,br,ar,wr,om,az),pl)

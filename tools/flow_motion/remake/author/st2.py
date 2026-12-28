from still import *
import itertools
th=45; hd=PLN(4,th); eh=tangent(4,th)
def f(a):
    G,cy,cx,gy=a; C=R.from_euler('YXZ',(cy,cx,-4),degrees=True); d=V(*hd); B=R.from_matrix(np.c_[eh,np.cross(-d,eh),-d]); w=C.apply(M.POS['Shoulder_R'])+unit(d+np.array([0,gy,0]))*M.RLR; Q=B*M.SEAT.inv(); g=tuple(C.inv().apply(w+Q.apply(M.GR)))
    p=((cy*.35+18,-27,0),(.06,-.09),(cy,cx,-4),g,hd,AIR_R); r,i=one(p,eh,SL=.26,line=1.,az=np.radians(G)); o=palm.rowinfo(r); L,Rr=o['L'],o['R']; dd=np.array(i['d']); A=lambda a,b:np.degrees(np.arccos(np.clip(a@b,-1,1)))
    return a,A(L['f'],L['x']),L['bend'],Rr['bend'],A(Rr['f'],dd),A(Rr['f'],Rr['x']),L['palm'].round(1),i['om'],np.degrees(np.arctan2(dd[0],-dd[2]))
if __name__=='__main__':
    X=list(itertools.product((195,215,235),(-30,-5,20,40),(-19,-32),(0,)))
    for a,wl,bl,br,ar,wr,pl,om,az in sorted(pmap(f,X),key=lambda q:q[1]): print(a,'左手首%4d 左ひじ%3d | 右ひじ%3d 前腕と刃%3d 右手首%3d 傾け%2d 方位%3d'%(wl,bl,br,ar,wr,om,az),pl)

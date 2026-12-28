from st4 import *
def f(a):
    G,cy,cx,cz,LG,SL=a; th=45; hd=PLN(4,th); eh=tangent(4,th); C=R.from_euler('YXZ',(cy,cx,cz),degrees=True)
    p=((cy*.35+18,-27,0),(.06,-.09),(cy,cx,cz),grab(C,V(*hd),V(*hd),eh,SL),hd,AIR_R); r,i=one(p,eh,SL=SL,line=1.,az=np.radians(G),LG=LG); o=palm.rowinfo(r); L,Rr=o['L'],o['R']; dd=np.array(i['d']); A=lambda a,b:np.degrees(np.arccos(np.clip(a@b,-1,1)))
    return a,A(L['f'],L['x']),L['bend'],Rr['bend'],A(Rr['f'],dd),A(Rr['f'],Rr['x']),L['palm'].round(1),i['om'],np.degrees(np.arctan2(dd[0],-dd[2])),into(r,i,'Forearm_R'),into(r,i,'Forearm_L'),r,i
def pr(q): a,wl,bl,br,ar,wr,pl,om,az,ir,il,r,i=q; print(a,'左手首%4d 左ひじ%3d | 右ひじ%3d 前腕と刃%3d 右手首%3d 傾け%2d 方位%3d | 柄のすき間 右腕%3d度 左腕%3d度'%(wl,bl,br,ar,wr,om,az,ir,il),pl)
if __name__=='__main__':
    X=list(itertools.product((205,),(-10,0,10,20),(-22,),(-4,14),(.17,.21,.30),(-.04,)))+[(205,2,-22,-4,.159,.26)]
    for q in pmap(f,X): pr(q)

from st6 import *
TR_={b:np.concatenate([t for q,t,c in view.MESH if q==b]) for b in ('Forearm_R','Forearm_L','UpperArm_R','UpperArm_L','Chest')}
def cross(r,b):
    """柄の芯と4つの角の線が、部品の面を何m分通り抜けるか(部品の中にある長さの最大)"""
    rot={x:R.from_quat(np.array(r[j*4:j*4+4],float)) for j,x in enumerate(J)}; P,Q=fk(rot,np.array(r[76:79])/32767.); B,g=M.swordpose(r,P,Q); d=-B.as_matrix()[:,2]; k=(r[81] if r[86]>0 else r[80])/1000.
    g=(P['Hand_L']+Q['Hand_L'].apply(M.GL)) if r[86]>0 else (P['Hand_R']+Q['Hand_R'].apply(M.GR)); T=Q[b].apply(TR_[b].reshape(-1,3)).reshape(-1,3,3)+P[b]; best=0
    for x,y in ((-.024,.009),(-.055,-.022),(.007,.04),(-.055,.04),(.007,-.022)):
        o=g+B.apply([x,y,0])-d*(.48+k); e1=T[:,1]-T[:,0]; e2=T[:,2]-T[:,0]; h=np.cross(np.broadcast_to(d,e2.shape),e2); a=(e1*h).sum(1); ok=np.abs(a)>1e-12; a=np.where(ok,a,1); s=o-T[:,0]; u=(s*h).sum(1)/a; q=np.cross(s,e1); v=(q@d)/a; t=(e2*q).sum(1)/a
        t=np.sort(t[ok&(u>=0)&(v>=0)&(u+v<=1)]); t=t[t<.56]
        if len(t) and t[-1]>0: best=max(best,float(t[-1]-max(t[0],0)))
    return round(best*100)
def body(row):
    rot={b:R.from_quat(np.array(row[j*4:j*4+4],float)) for j,b in enumerate(J)}; P_,Q_=fk(rot,np.array(row[76:79])/32767); X=M.swordpts(row,P_,Q_); o={}
    for b,n,of,ce,rad in M.HULL:
        Y=Q_[b].inv().apply(X-P_[b]); m=np.abs(Y-ce).max(1)<rad
        if m.any():
            dd=(-(Y[m]@n.T+of)).min(1).max()
            if dd>.005: o[b]=max(o.get(b,0),round(float(dd)*100))
    return o
def fh(a):
    G,ph,cy,cx,cz,LG=a; hd_=PLN(ph,th); eh_=carry([PLN(4,th),hd_],eh); C=R.from_euler('YXZ',(cy,cx,cz),degrees=True)
    p=((cy*.4+18,-27,0),(.06,-.09),(cy,cx,cz),grab(C,V(*hd_),V(*hd_),eh_,TS),hd_,AIR_R); r,i=one(p,eh_,SL=TS,line=1.,az=np.radians(G),LG=LG); o=palm.rowinfo(r); L,Rr=o['L'],o['R']; dd=np.array(i['d']); A=lambda a,b:np.degrees(np.arccos(np.clip(a@b,-1,1)))
    return a,A(L['f'],L['x']),L['bend'],Rr['bend'],A(Rr['f'],dd),A(Rr['f'],Rr['x']),i['om'],np.degrees(np.arctan2(dd[0],-dd[2])),[cross(r,b) for b in ('Forearm_R','UpperArm_R','Forearm_L')],body(r),r,i
def ph(q): a,wl,bl,br,ar,wr,om,az,cr,bd,r,i=q; print(a,'左手首%4d 左ひじ%3d | 右ひじ%3d 前腕と刃%3d 右手首%3d 傾け%2d 方位%3d | 柄が通る 右前腕%d 右上腕%d 左前腕%d cm'%(wl,bl,br,ar,wr,om,az,*cr),bd)
if __name__=='__main__':
    import st7
    for k in ('wind','A','B','C','mid'):
        r=st7.solved()[k][0]; print(k,[cross(r,b) for b in ('Forearm_R','UpperArm_R','Forearm_L','UpperArm_L')],body(r))
    X=list(itertools.product((205,),(4,-8,-18),(-12,4,18),(-6,-22,-36),(-10,8,24),(.22,.29)))
    Q=pmap(fh,X); sc=lambda q:3*max(0,sum(q[9].values())-4)+2*max(0,q[3]-5)+2*max(0,q[4]-10)+.5*max(0,q[1]-88)+2*max(0,max(q[8])-1)+q[6]
    for q in sorted(Q,key=sc)[:14]: ph(q)

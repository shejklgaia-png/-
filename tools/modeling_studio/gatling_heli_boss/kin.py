import numpy as np, itertools, json
def R(x=0,y=0,z=0):
    x,y,z=np.radians([x,y,z]);c,s=np.cos,np.sin
    X=np.array([[1,0,0],[0,c(x),-s(x)],[0,s(x),c(x)]]);Y=np.array([[c(y),0,s(y)],[0,1,0],[-s(y),0,c(y)]]);Z=np.array([[c(z),-s(z),0],[s(z),c(z),0],[0,0,1]]);return Y@X@Z
S=np.array([.95,0,-.253]);E=np.array([.90,-.46,-.573]);G=np.array([1.2,-.88,-.10]);B=np.array([.56,-.24,-.36])
# 砲の外形の代表点(砲ローカル)
P=[(sx*.25,y,z) for sx in(-1,1) for y in(.13,-.56) for z in(-.3,.45)]+[(sx*.2,-.18+sy*.2,1.9) for sx in(-1,1) for sy in(-1,1)]+[(.4,-.2,z) for z in(-.2,.2)]
P=np.array(P)
F=np.array([1.13,-.54,-.27])
DS=[(.17,-.19),(.255,-.15),(.305,-.08),(.315,-.05),(.315,.04),(.285,.09)]
def extra(f,A):
    q=A.T@(f-S);dx=max(abs(q[0]+.05)-.14,0);dr=max(np.hypot(q[1],q[2])-.315,0);n=A[:,0];m=A[:,2]
    x=min(S[0]+h*n[0]-r*np.sqrt(max(0,1-n[0]**2)) for r,h in DS)      # 樽形の実断面
    for z in(-.285,.285): x=min(x,S[0]+.04*n[0]+z*m[0]-.235*np.sqrt(max(0,1-m[0]**2)))   # 前後の円盤
    return np.hypot(dx,dr)-.21,x
def pose(sx,sy,sz,ex,gx,gy):
    A=R(sx,sy,sz);Q=A@R(ex);H=Q@R(14,4,12)@R(gx,gy)
    e=S+A@(E-S);g=e+Q@(G-E);return e,g+(H@P.T).T,e+Q@(F-E),A
def scan(L):
    rows=[]
    for q in itertools.product(*L):
        e,p,f,A=pose(*q);rows.append((*q,np.linalg.norm(e-B),p[:,1].max(),p[:,1].min(),min(p[:,0].min(),f[0]-.21),*extra(f,A)))
    return np.array(rows)
if __name__=='__main__':
    L=[np.linspace(-45,30,6),[-8,0,15],[0,15,30],np.linspace(0,30,5),np.linspace(-30,30,6),[-14,0,21]]
    r=scan(L);ok=(r[:,7]<=.85)&(r[:,9]>=.62)&(r[:,10]>=0)&(r[:,11]>=.68)
    print('n',len(r),'top>.85',(r[:,7]>.85).sum(),'inner<.62',(r[:,9]<.62).sum(),'forearm hit',(r[:,10]<0).sum(),'drum<.68',(r[:,11]<.68).sum(),'ok',ok.sum())
    print('strut rest',np.linalg.norm(E-B).round(3),'range all',r[:,6].min().round(3),r[:,6].max().round(3),'min y',r[:,8].min().round(2),'ok min y',r[ok,8].min().round(2))
    for lim in(-45,-35,-30):
        k=r[r[:,0]>=lim];print(lim,k[:,6].min().round(3),k[:,6].max().round(3))
    # 予定する動作の代表姿勢
    for n,q in {'rest':(0,0,0,0,0,0),'gatling':(-12,0,0,5,-14,-4),'sweep':(-10,0,22,0,-5,8),'slam_up':(-40,0,17,0,-9,0),'slam_hit':(-30,0,3,17,11,0),'forward':(24,0,5,5,-28,-4),'fold':(30,0,0,28,17,0)}.items():
        e,p,f,A=pose(*q);print(n,'strut',np.linalg.norm(e-B).round(3),'ytop',p[:,1].max().round(2),'ymin',p[:,1].min().round(2),'xmin',p[:,0].min().round(2),'forearm/drum',[round(float(k),3) for k in extra(f,A)])

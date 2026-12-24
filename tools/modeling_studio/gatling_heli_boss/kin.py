"""設計票R10の可動の計算。肩は 開閉(Z)→前後振り(X) の直列2軸"""
import numpy as np, itertools
def R(x=0,y=0,z=0):
    x,y,z=np.radians([x,y,z]);c,s=np.cos,np.sin
    X=np.array([[1,0,0],[0,c(x),-s(x)],[0,s(x),c(x)]]);Y=np.array([[c(y),0,s(y)],[0,1,0],[-s(y),0,c(y)]]);Z=np.array([[c(z),-s(z),0],[s(z),c(z),0],[0,0,1]]);return Y@X@Z
S=np.array([.90,0,-.253]);T=np.array([1.15,0,-.253]);E=np.array([.90,-.46,-.573]);G=np.array([1.2,-.88,-.10]);B=np.array([.56,-.30,-.36]);F=np.array([1.13,-.54,-.27])
P=np.array([(sx*.25,y,z) for sx in(-1,1) for y in(.13,-.56) for z in(-.3,.45)]+[(sx*.2,-.18+sy*.2,1.9) for sx in(-1,1) for sy in(-1,1)]+[(.4,-.2,z) for z in(-.2,.2)]+[(sx*.11,y,z) for sx in(-1,1) for z,y in((.35,.225),(.60,.18))])
def pose(sx,sz,ex,gx,gy):
    H=R(0,0,sz);A=H@R(sx);Q=A@R(ex);U=Q@R(14,4,12)@R(gx,gy);t=S+H@(T-S)
    e=t+A@(E-T);return e,(e+Q@(G-E))+(U@P.T).T,e+Q@(F-E),H,t
def bearing(f,H,t):                                # 前腕塊(r0.21)と軸受け(r0.305 x1.11..1.265)の隙間
    q=H.T@(f-t);return np.hypot(max(abs(q[0]-.0375)-.0775,0),max(np.hypot(q[1],q[2])-.305,0))-.21
POSES={'rest':(0,0,0,0,0),'gatling':(-12,0,5,-14,-4),'sweep':(-10,22,0,-5,8),'slam_up':(-40,17,0,-9,0),'slam_hit':(-30,3,17,11,0),'forward':(24,5,5,-28,-4),'fold':(30,0,28,17,0)}
if __name__=='__main__':
    r=[]
    for q in itertools.product(np.linspace(-45,30,6),[0,10,20,30],np.linspace(0,30,5),np.linspace(-28,30,6),[-14,0,21]):
        e,p,f,H,t=pose(*q);r.append((np.linalg.norm(e-B),p[:,1].max(),p[:,1].min(),min(p[:,0].min(),f[0]-.21),bearing(f,H,t)))
    r=np.array(r);ok=(r[:,1]<=.85)&(r[:,3]>=.72)&(r[:,4]>=0)
    print('n',len(r),'top',(r[:,1]>.85).sum(),'inner',(r[:,3]<.72).sum(),'bearing',(r[:,4]<0).sum(),'ok',ok.sum(),'strut',r[:,0].min().round(3),r[:,0].max().round(3))
    for n,q in POSES.items():
        e,p,f,H,t=pose(*q);print(n,'strut',np.linalg.norm(e-B).round(3),'top',p[:,1].max().round(2),'bottom',p[:,1].min().round(2),'inner',p[:,0].min().round(2),'bearing',round(float(bearing(f,H,t)),3))
    for n,p,d,s,w in(('main',(-.46,1.01),(-.75,.72),(-.25,None),.145),('tail',(-.19,-2.45),(-.46,-2.74),(-.06,None),.10)):
        p,d=np.array(p),np.array(d);l=np.linalg.norm(d-p);dy=s[0]-p[0];dz=np.sqrt(l*l-dy*dy)*(-1 if n=='main' else 1)
        a0=np.degrees(np.arctan2(d[0]-p[0],d[1]-p[1]));a1=np.degrees(np.arctan2(dy,dz));print(n,'leg',l.round(3),'stow z',(p[1]+dz).round(3),'reach z',(p[1]+(-1 if n=='main' else 1)*(l+w)).round(3),'turn',((a0-a1)+180)%360-180)

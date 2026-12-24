"""四角面だけの閉じた部品を作る小さな道具。座標は設計軸 x=左 y=上 z=前。"""
import math
from math import cos, sin, pi
def sub(a,b): return [x-y for x,y in zip(a,b)]
def add(a,b): return [x+y for x,y in zip(a,b)]
def mul(a,k): return [x*k for x in a]
def dot(a,b): return sum(x*y for x,y in zip(a,b))
def cross(a,b): return [a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]
def norm(a):
    l=math.sqrt(dot(a,a)); return [x/l for x in a]
class Mesh:
    def __init__(s,v,f): s.v=[list(p) for p in v]; s.f=[list(q) for q in f]
    def map(s,fn): return Mesh([fn(p) for p in s.v],s.f)
    def at(s,x,y,z): return s.map(lambda p:[p[0]+x,p[1]+y,p[2]+z])
    def scale(s,x,y,z): return s.map(lambda p:[p[0]*x,p[1]*y,p[2]*z])
    def rx(s,d):
        c,n=cos(math.radians(d)),sin(math.radians(d)); return s.map(lambda p:[p[0],p[1]*c-p[2]*n,p[1]*n+p[2]*c])
    def ry(s,d):
        c,n=cos(math.radians(d)),sin(math.radians(d)); return s.map(lambda p:[p[0]*c+p[2]*n,p[1],-p[0]*n+p[2]*c])
    def rz(s,d):
        c,n=cos(math.radians(d)),sin(math.radians(d)); return s.map(lambda p:[p[0]*c-p[1]*n,p[0]*n+p[1]*c,p[2]])
    def flip(s): return Mesh(s.v,[q[::-1] for q in s.f])
    def mirror(s): return Mesh([[-p[0],p[1],p[2]] for p in s.v],[q[::-1] for q in s.f])
    def volume(s):
        t=0
        for q in s.f:
            a,b,c,d=(s.v[i] for i in q); t+=dot(a,cross(b,c))+dot(a,cross(c,d))
        return t/6
    def out(s): return s if s.volume()>0 else s.flip()
def cap(ids):                       # 偶数角の凸多角形を帯状の四角面で閉じる
    n=len(ids); return [[ids[i],ids[i+1],ids[n-2-i],ids[n-1-i]] for i in range(n//2-1)]
def loft(rings):                    # rings: 同数・偶数個の点の輪
    n=len(rings[0]); assert n%2==0 and all(len(r)==n for r in rings)
    f=[q[::-1] for q in cap(list(range(n)))]
    for j in range(len(rings)-1):
        for i in range(n):
            a,b=j*n+i,j*n+(i+1)%n; f.append([a,b,b+n,a+n])
    k=(len(rings)-1)*n; f+=cap(list(range(k,k+n)))
    return Mesh([p for r in rings for p in r],f).out()
def octo(w,h,c): return [[w,-h+c],[w,h-c],[w-c,h],[-w+c,h],[-w,h-c],[-w,-h+c],[-w+c,-h],[w-c,-h]]
def box(w,h,d,c=.02,fw=1,fh=1,fx=0,fy=0,ce=None):
    """面取り箱。f*: 前端の絞りとずれ、ce: 前後端の面取り"""
    w,h,d=w/2,h/2,d/2; ce=c if ce is None else ce
    c=min(c,w*.45,h*.45,w*fw*.45,h*fh*.45); ce=min(ce,d*.45,w*fw*.3,h*fh*.3)
    R=[(-d,-ce,1,1,0,0),(-d+ce,0,1,1,0,0),(d-ce,0,fw,fh,fx,fy),(d,-ce,fw,fh,fx,fy)]
    return loft([[[x+ox,y+oy,z] for x,y in octo(w*a+e,h*b+e,c+e*.59*0)] for z,e,a,b,ox,oy in R])
def lathe(prof,n=16,phase=0):       # prof: [半径,z]。両端の輪を平らに閉じる
    return loft([[[r*cos(2*pi*(i+phase)/n),r*sin(2*pi*(i+phase)/n),z] for i in range(n)] for r,z in prof])
def torus(prof,n=16,phase=.5):       # 穴の開いた輪。断面(半径,z)は閉じた偶数点
    k=len(prof); v=[[r*cos(2*pi*(i+phase)/n),r*sin(2*pi*(i+phase)/n),z] for i in range(n) for r,z in prof]
    return Mesh(v,[[i*k+j,i*k+(j+1)%k,(i+1)%n*k+(j+1)%k,(i+1)%n*k+j] for i in range(n) for j in range(k)]).out()
def cyl(r,l,n=16,c=.012,r2=None):
    r2=r if r2 is None else r2; c=min(c,r*.4,r2*.4,l*.3); h=l/2
    return lathe([[r-c,-h],[r,-h+c],[r2,h-c],[r2-c,h]],n,.5)
def frame(a,b,up=(0,1,0)):
    z=norm(sub(b,a)); up=up if abs(dot(z,up))<.97 else (0,0,1); x=norm(cross(up,z)); return x,cross(z,x),z
def place(m,a,b,up=(0,1,0)):        # 中心0・Z軸の部品を a-b の中点へ向ける
    x,y,z=frame(a,b,up); o=mul(add(a,b),.5)
    return m.map(lambda p:[o[i]+x[i]*p[0]+y[i]*p[1]+z[i]*p[2] for i in range(3)])
def dist(a,b): return math.dist(a,b)
def rod(a,b,r,n=10,c=.008): return place(cyl(r,dist(a,b),n,c),a,b)
def beam(a,b,w,h,c=.01,up=(0,1,0),**k): return place(box(w,h,dist(a,b),c,**k),a,b,up)
def plate(pts,t,bev=.015):          # XY平面の凸多角形(偶数角)の板
    A=sum(p[0]*q[1]-q[0]*p[1] for p,q in zip(pts,pts[1:]+pts[:1]))
    if A<0: pts=pts[::-1]
    n=len(pts); ins=[]
    for i in range(n):              # 辺を等幅で内側へ寄せる
        p,q,r=pts[i-1],pts[i],pts[(i+1)%n]; u=norm([q[0]-p[0],q[1]-p[1]]); w=norm([r[0]-q[0],r[1]-q[1]])
        k=bev/(1+u[0]*w[0]+u[1]*w[1]); ins.append([q[0]+k*(-u[1]-w[1]),q[1]+k*(u[0]+w[0])])
    h=t/2; b=min(bev,h*.6)
    return loft([[[x,y,z] for x,y in P] for P,z in ((ins,-h),(pts,-h+b),(pts,h-b),(ins,h))])
def plate_zy(pts,t,b=.015): return plate([[-z,y] for z,y in pts],t,b).ry(90).out() if 0 else Mesh([[p[2],p[1],p[0]] for p in plate(pts,t,b).v],plate(pts,t,b).f).out()
def plate_xz(pts,t,b=.015): m=plate(pts,t,b); return Mesh([[p[0],p[2],p[1]] for p in m.v],m.f).out()
def catmull(P,n):                   # 等間隔の点列
    Q=[sub(mul(P[0],2),P[1])]+P+[sub(mul(P[-1],2),P[-2])]; o=[]
    for i in range(1,len(Q)-2):
        a,b,c,d=Q[i-1:i+3]
        for k in range(40):
            t=k/40; o.append([.5*(2*b[j]+(c[j]-a[j])*t+(2*a[j]-5*b[j]+4*c[j]-d[j])*t*t+(3*b[j]-a[j]-3*c[j]+d[j])*t**3) for j in range(3)])
    o.append(P[-1]); L=[0]
    for p,q in zip(o,o[1:]): L.append(L[-1]+dist(p,q))
    r=[]; j=0
    for i in range(n+1):
        s=L[-1]*i/n
        while j<len(L)-2 and L[j+1]<s: j+=1
        t=(s-L[j])/(L[j+1]-L[j]); r.append(add(mul(o[j],1-t),mul(o[j+1],t)))
    return r
def check(m,tol=1e-9):
    e={}
    for q in m.f:
        assert len(set(q))==4,'quad'
        a,b,c,d=(m.v[i] for i in q); assert math.sqrt(sum(x*x for x in add(cross(sub(b,a),sub(c,a)),cross(sub(c,a),sub(d,a)))))>tol,'area'
        for i,j in zip(q,q[1:]+q[:1]): e[(i,j)]=e.get((i,j),0)+1
    assert all(v==1 and e.get((j,i))==1 for (i,j),v in e.items()),'manifold'; assert m.volume()>0,'volume'
def warp(m):                        # 面の対角の折れ(度)の最大
    w=0
    for q in m.f:
        a,b,c,d=(m.v[i] for i in q)
        for A,B in ((cross(sub(b,a),sub(c,a)),cross(sub(c,a),sub(d,a))),):
            if dot(A,A)>1e-18 and dot(B,B)>1e-18: w=max(w,math.degrees(math.acos(max(-1,min(1,dot(norm(A),norm(B)))))))
    return w

def flatten(rings,limit=.03,it=600):   # zと左右対称を保ち、各四角面を平面へ近づける(移動量の上限つき)
    R=[[list(p) for p in r] for r in rings]; n=len(R[0]); O=[[list(p) for p in r] for r in rings]
    for _ in range(it):
        acc=[[[0,0,0] for _ in r] for r in R]
        for j in range(len(R)-1):
            for i in range(n):
                if n==len(R[0]) and i==n-1 and False: continue
                ids=[(j,i),(j,(i+1)%n),(j+1,(i+1)%n),(j+1,i)]; q=[R[a][b] for a,b in ids]
                c=mul(add(add(q[0],q[1]),add(q[2],q[3])),.25); m=cross(sub(q[2],q[0]),sub(q[3],q[1]))
                if dot(m,m)<1e-16: continue
                m=norm(m)
                for (a,b),p in zip(ids,q):
                    d=dot(sub(p,c),m); k=max(m[0]**2+m[1]**2,.15); acc[a][b][0]-=.4*d*m[0]/k; acc[a][b][1]-=.4*d*m[1]/k
        for j in range(len(R)):
            for i in range(n):
                for k in (0,1):
                    R[j][i][k]=min(O[j][i][k]+limit,max(O[j][i][k]-limit,R[j][i][k]+acc[j][i][k]))
    return R

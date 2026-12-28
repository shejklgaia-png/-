"""3回目の倒れ込みの体の回り。角速度の変わり方がいちばん小さくなるように、立った姿からうつ伏せまでを1つの回転でつなぐ"""
import numpy as np, json
from scipy.optimize import least_squares
from scipy.interpolate import CubicSpline
from scipy.spatial.transform import Rotation as R
def U(v): v=np.asarray(v,float); return v/np.linalg.norm(v)
def look(u,f): u=U(u); b=np.asarray(f,float); b=U(b-u*(b@u)); return R.from_matrix(np.c_[np.cross(b,u),u,-b])
def path(w,S,T,K):
    ws=CubicSpline(np.linspace(0,T,K),w.reshape(K,3))(np.arange(0,T)+.5); q=S; out=[S]
    for v in ws: q=R.from_rotvec(v)*q; out.append(q)
    return R.concatenate(out),ws
S0=look((-.05,1,.25),(.05,.2,-1)); P0=look((0,.02,-1),(0,-1,0))
def solve(T=31,K=9,beta=40,near=11,ww=1.2,ease=.35,tws=(-1,1),S=None,P=None,last=.12):
    S0=globals()['S0'] if S is None else S; P0=globals()['P0'] if P is None else P
    """頭が手前(near コマ)から、左の斜め上(beta 度)を通って敵の側へ、同じ軸のまわりを半周する。その前は、立った姿からなめらかに入る"""
    b=np.radians(beta); a=np.array([np.sin(b),np.cos(b),0]); a=a if (R.from_rotvec(a*.1).apply([0,0,1]))[0]<0 else -a
    # near から T までの角度の進み。終わりへ向けてゆるめる
    m=T-near; v=np.ones(m); k=int(m*ease); v[-k:]=np.linspace(1,last,k); g=np.r_[0,np.cumsum(v)]; g=np.pi*(1-g/g[-1])
    goal={near+i:R.from_rotvec(-a*g[i])*P0 for i in range(m+1)}
    def cost(x):
        q,ws=path(x,S0,T,K); r=list((np.diff(ws,2,axis=0)*24).ravel())+list((np.diff(ws,axis=0)*4).ravel())
        for t in range(near,T+1): r+=list((ww if t<T else 8)*.5*(goal[t].inv()*q[t]).as_rotvec())
        return np.array(r)
    best=None
    for tw in tws:
        n=goal[near]; d=(n*S0.inv()).as_rotvec(); L=np.linalg.norm(d); d=d if tw==1 else d*(1-2*np.pi/L)
        x0=[]
        for t in np.linspace(0,T,K): x0+=list(d/near if t<near else a*np.pi/m)
        s=least_squares(cost,x0)
        if best is None or s.cost<best.cost: best=s
    q,ws=path(best.x,S0,T,K); return q,ws,best.cost
if __name__=='__main__':
    for beta in (30,40,50):
        for near in (10,12):
            q,ws,c=solve(beta=beta,near=near); T=len(ws)
            print(beta,near,'cost %.2f'%c,'速',np.degrees(np.linalg.norm(ws,axis=1)).round(0).astype(int).tolist(),'残り%.1f'%np.degrees((P0.inv()*q[-1]).magnitude())); print('  頭',[q[i].apply([0,1,0]).round(1).tolist() for i in range(0,T+1,4)]); print('  胸',[q[i].apply([0,0,-1]).round(1).tolist() for i in range(0,T+1,4)])

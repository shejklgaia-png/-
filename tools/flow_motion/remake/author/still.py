"""決めポーズを1つずつ解く。握りの角度は左手も一定(手のひらは下・内向き)"""
import os,sys; os.environ.setdefault('NECK','115'); os.environ.setdefault('HTURN','125')
import flow
from flow import *
import make as M, palm
GRIP=np.radians(float(os.environ.get('GRIP','195')))
def tangent(p,th,m=1):
    f=PLN if m>0 else PLM; a,b=V(*f(p-2,th)),V(*f(p+2,th)); d=V(*f(p,th)); e=a-b; return unit(e-d*(e@d))
def carry(dirs,e):
    """刃の面を、道に沿って運ぶ(軸のまわりに回さない)"""
    for a,b in zip(dirs,dirs[1:]):
        a,b=V(*a),V(*b); ax=np.cross(a,b); m=np.linalg.norm(ax); e=e if m<1e-9 else R.from_rotvec(ax/m*np.arctan2(m,a@b)).apply(e); e=unit(e-b*(e@b))
    return e
def handL(p,e,LG,SL,ext=.985,lift=(0,0,0)):
    """左腕を伸ばし、前腕の延長に刃が来る握りの位置(胸から見た)"""
    d=V(*p[4]); C=R.from_euler('YXZ',p[2],degrees=True); B=R.from_matrix(np.c_[e,np.cross(-d,e),-d]); Q=B*R.from_euler('z',GRIP)*M.SEAT
    w=C.apply(M.POS['Shoulder_L'])+unit(d+np.array(lift))*(M.RLL-.002); return tuple(C.inv().apply(w+Q.apply(M.GL)+d*LG))
def one(p,e,H=1.,HR=1.,SL=0.,LG=None,line=0.,LL=0.,az=GRIP):
    LG=.25-.07*SL/.20 if LG is None else LG; c=build([P(0,p),P(6,p)],6,e,e,[]); f=np.ones(7); c['H']=f*H; c['HR']=f*HR; c['SL']=f*SL; c['LG']=f*LG; c['AZV']=f*az; c['LL']=f*LL
    c['e']=np.repeat(e[None],7,0); r,i=solve(c,f*line); return r[3],i[3]
def show(n,r,i):
    o=palm.rowinfo(r); d=np.array(i['d']); A=lambda a,b:np.degrees(np.arccos(np.clip(a@b,-1,1))); L,Rr=o['L'],o['R']
    print('%-10s 剣(%4d,%3d) 傾け%2d | 左 手のひら%s 前腕と刃%3d ひじ%3d 手首%3d ひねり%4d | 右 手のひら%s 前腕と刃%3d ひじ%3d 手首%3d ひねり%4d | 剣先高 %.2f'%(n,np.degrees(np.arctan2(d[0],-d[2])),np.degrees(np.arcsin(d[1])),i['om'],L['palm'].round(1),A(L['f'],d),L['bend'],A(L['f'],L['x']),i['tL'],Rr['palm'].round(1),A(Rr['f'],d),Rr['bend'],A(Rr['f'],Rr['x']),i['tR'],i['tip'][1]))

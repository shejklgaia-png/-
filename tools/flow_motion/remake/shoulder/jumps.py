"""film.tscn の log= の記録から、1コマごとに関節が動いた角度(度)と、剣の向き(標的を0とした左右、上下)を出す: jumps.py 記録.json [動作の名前|all] [始まりのコマ]"""
import json,sys,numpy as np
def q2m(q):
    x,y,z,w=q; return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
def ang(a,b): return np.degrees(2*np.arccos(min(1,abs(np.dot(a,b)))))
def load(f): return json.load(open(f))
B=['Waist','Torso','Chest','Neck','Head','Shoulder_L','UpperArm_L','Forearm_L','Hand_L','Shoulder_R','UpperArm_R','Forearm_R','Hand_R','Thigh_L','LowerLeg_L','Foot_L','Thigh_R','LowerLeg_R','Foot_R','Sword']
if __name__=='__main__':
    d=load(sys.argv[1]); cl=sys.argv[2] if len(sys.argv)>2 else 'Heavy_Return_03'
    names=[b for b in B if b in d[0]]
    print('tick clip '+' '.join(n[:3]+n[-2:] for n in names)+' swd yaw pit')
    lo=int(sys.argv[3]) if len(sys.argv)>3 else 0
    for i in range(1,len(d)):
        if cl!='all' and d[i]['clip']!=cl and d[i-1]['clip']!=cl: continue
        if i<lo: continue
        r=d[i];p=d[i-1]; s=''
        for n in names: s+='%5.0f '%ang(np.array(r[n][3:]),np.array(p[n][3:]))
        if 'seg' in r and 'seg' in p:
            a=np.array(r['seg']);b=np.array(p['seg']); u=a[3:]-a[:3];v=b[3:]-b[:3]
            u/=np.linalg.norm(u);v/=np.linalg.norm(v)
            ax,az=r['aim']; f=np.array([ax,0,az])/np.hypot(ax,az); rt=np.cross(f,[0,1,0])
            s+='%4.0f %5.0f %4.0f'%(np.degrees(np.arccos(np.clip(u@v,-1,1))),np.degrees(np.arctan2(u@rt,u@f)),np.degrees(np.arcsin(u[1])))
        print('%3d %s %s'%(i,r['clip'][-9:],s))

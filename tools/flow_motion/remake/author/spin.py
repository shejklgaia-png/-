"""振り抜きの剣の回り: 軌道に沿って運んだ面からの刃の回り(度)、握る左手の中での回り(度)、刃の向きと進む向きのずれ、左手首"""
import sys,pickle as pk,numpy as np
def roll(d,e):
    ref=e[0]; o=[0.]
    for i in range(1,len(d)):
        ax=np.cross(d[i-1],d[i]); m=np.linalg.norm(ax)
        from scipy.spatial.transform import Rotation as R
        ref=ref if m<1e-9 else R.from_rotvec(ax/m*np.arcsin(min(1,m))).apply(ref); ref=ref-d[i]*(ref@d[i]); ref/=np.linalg.norm(ref); o.append(np.degrees(np.arctan2(np.cross(ref,e[i])@d[i],ref@e[i])))
    return np.degrees(np.unwrap(np.radians(o)))
if __name__=='__main__':
    r,i,c=pk.load(open(sys.argv[1],'rb'))[sys.argv[2]][:3]; a,b=int(sys.argv[3]),int(sys.argv[4]); d=np.array([q['d'] for q in i]); e=np.array([q['e'] for q in i])
    ro=roll(d[a:b+1],e[a:b+1]); az=np.degrees((r[a:b+1,87]-float(r[a,87]))/1000); v=d[a+1:b+2]-d[a-1:b]; v-=d[a:b+1]*(v*d[a:b+1]).sum(1)[:,None]; sp=np.degrees(np.linalg.norm(v,axis=1)/2); lead=np.degrees(np.arccos(np.clip((v*e[a:b+1]).sum(1)/np.linalg.norm(v,axis=1),-1,1)))
    print('コマ    ',*['%4d'%k for k in range(a,b+1)]); 
    for n,x in (('刃の回り',ro),('手の中  ',az),('速さ    ',sp),('刃の先行',np.where(sp>2,lead,0)),('左手首  ',[q['wL'] for q in i[a:b+1]]),('左ひねり',[q['tL'] for q in i[a:b+1]]),('方位    ',np.degrees(np.arctan2(d[a:b+1,0],-d[a:b+1,2]))),('仰角    ',np.degrees(np.arcsin(d[a:b+1,1]))),('剣先高cm',[q['tip'][1]*100 for q in i[a:b+1]])): print(n,*['%4d'%round(k) for k in x])
    print('刃の回り 幅%.0f度  手の中の回り 幅%.0f度'%(np.ptp(ro),np.ptp(az)))

"""1コマずつの実測: fr.py 名前 技 [始め 終わり 刻み]"""
import sys,pickle as pk; from gap import *; import flow
D=pk.load(open(f'../out/{sys.argv[1]}.pkl','rb')); n=sys.argv[2]; r,i,c=D[n][:3]; a,b,s=([int(x) for x in sys.argv[3:6]]+[1])[:3] if len(sys.argv)>4 else (0,c['cancel']+1,1)
def f(t):
    o=palm.rowinfo(r[t]); B_=view.world(np.asarray(r[t],float))[2]; d=-B_.as_matrix()[:,2]; d0=-view.world(np.asarray(r[max(t-1,0)],float))[2].as_matrix()[:,2]; A=lambda a,b:np.degrees(np.arccos(np.clip(a@b,-1,1))); g=gaps(r[t]); L,Rr=o['L'],o['R']
    q=r[max(t-1,0):t+1,:76].reshape(-1,19,4)/32767.; dq=np.degrees(2*np.arccos(np.clip(np.abs((q[-1]*q[0]).sum(-1)),0,1))); j=dq.argmax()
    return t,g,[max(cross(r[t],p+x) for p in ('Forearm_','UpperArm_')) for x in 'RL'],Rr['bend'],A(Rr['f'],d),L['bend'],A(L['f'],d),A(L['f'],L['x']),i[t]['om'],i[t]['shift']*100,c['H'][t],c['HR'][t],d,i[t]['tip'][1],flow.J[j] if hasattr(flow,'J') else j,dq[j],A(d,d0)
if __name__=='__main__':
    print('コマ| 腰 腹 胸 首 頭 左もも 右もも |柄:右腕 左腕|右ひじ 刃|左ひじ 刃 手首|傾け ずれ|左 右の握り|剣(方位,仰角) 1コマの動き 剣先の高さ|一番動いた関節')
    for t,g,x,rb,rd,lb,ld,lw,om,sh,H,HR,d,ty,jn,jq,st in flow.pmap(f,range(a,b,s)): print('%3d|'%t+' '.join('%3.0f'%g[k] for k in ('Waist','Torso','Chest','Neck','Head','Thigh_L','Thigh_R')),'| %2.0f %2.0f |%3.0f %3.0f |%3.0f %3.0f %3.0f |%2.0f %3.0f| %.1f %.1f |%4.0f %3.0f %4.1f %5.2f|%s %.0f'%(*x,rb,rd,lb,ld,lw,om,sh,H,HR,np.degrees(np.arctan2(d[0],-d[2])),np.degrees(np.arcsin(d[1])),st,ty,jn,jq))

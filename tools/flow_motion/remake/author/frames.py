"""1コマずつの実測: frames.py 名前 [始め 終わり 刻み] = 剣と胴体のすき間(cm)、柄が腕を通る長さ、ひじ、前腕と刃、左手首"""
import sys,pickle as pk; from gap import *; import flow
D=pk.load(open(f'../out/{sys.argv[1]}.pkl','rb')); n='FLOW_1'; r,i,c=D[n][:3]; a,b,s=[int(x) for x in (sys.argv[2:5] or (0,108,1))]
def f(t):
    o=palm.rowinfo(r[t]); d=np.array(i[t]['d']); A=lambda a,b:np.degrees(np.arccos(np.clip(a@b,-1,1))); g=gaps(r[t]); L,Rr=o['L'],o['R']
    P,Q,B,G=view.world(np.asarray(r[t],float)); ln=A(Rr['f'],unit(G+d*1.88-P['Hand_R']))
    return t,g,[max(cross(r[t],p+x) for p in ('Forearm_','UpperArm_')) for x in 'RL'],Rr['bend'],A(Rr['f'],d),ln,L['bend'],A(L['f'],d),A(L['f'],L['x']),i[t]['om'],c['H'][t],c['HR'][t],d
if __name__=='__main__':
    print('コマ| 腰 腹 胸 首 頭 左もも 右もも |柄:右腕 左腕|右ひじ 刃 線|左ひじ 刃 手首|傾け|左 右の握り|剣(方位,仰角)')
    for t,g,x,rb,rd,ln,lb,ld,lw,om,H,HR,d in flow.pmap(f,range(a,b,s)): print('%3d|'%t+' '.join('%3.0f'%g[k] for k in ('Waist','Torso','Chest','Neck','Head','Thigh_L','Thigh_R')),'| %2.0f %2.0f |%3.0f %3.0f %3.0f |%3.0f %3.0f %3.0f |%2.0f| %.1f %.1f |%4.0f %3.0f'%(*x,rb,rd,ln,lb,ld,lw,om,H,HR,np.degrees(np.arctan2(d[0],-d[2])),np.degrees(np.arcsin(d[1]))))

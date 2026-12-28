import sys,pickle as pk,numpy as np; from make import *
D=pk.load(open(f'../out/{sys.argv[1]}.pkl','rb')); r,i,c=D['FLOW_1'][:3]; az=lambda d:(round(np.degrees(np.arctan2(d[0],-d[2]))),round(np.degrees(np.arcsin(d[1]))))
print({k:np.shape(v) for k,v in c.items()}); print(i[45].keys())
for t in range(int(sys.argv[2]),int(sys.argv[3])):
    q=i[t]; C=R.from_euler('YXZ',c['C'][t],degrees=True); g=C.inv().apply(q['g']-q['chest'])
    print(t,'腰',c['W'][t].round(),'胸',c['C'][t].round(),'鍵の剣',az(c['d'][t]),'結果',az(q['d']),'鍵の握り',c['g'][t].round(2),'結果',g.round(2),'LG%.2f SL%.2f'%(c['LG'][t],c['SL'][t]),'H%.1f HR%.1f'%(c['H'][t],c['HR'][t]),'LL%.1f'%c['LL'][t],'om',q['om'],'shift',round(float(q['shift'])*100),'左az',round(np.degrees(c['AZV'][t])))

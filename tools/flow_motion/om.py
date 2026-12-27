import pickle as pk,numpy as np,sys,flow
D=pk.load(open(sys.argv[1],'rb'))
for n in sys.argv[2:]:
    i=D[n][1]; h=flow.CL[n][1]['hits']; yp=lambda v:f'{int(np.degrees(np.arctan2(v[0],-v[2]))):4d},{int(np.degrees(np.arcsin(np.clip(v[1],-1,1)))):3d}'
    print(n,h,'傾け',[(t,round(i[t]['om'])) for t in range(0,len(i)-44,3) if i[t]['om']>12]); print('   ',' '.join(f'{t}:{yp(i[t]["d"])}' for t in range(0,len(i)-44,2)))

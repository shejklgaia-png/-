import pickle as pk,numpy as np,sys,flow
D=pk.load(open(sys.argv[1],'rb')); J=flow.J
q=lambda r,t:r[t,:76].reshape(19,4)/32767.
def df(a,b): return np.degrees(2*np.arccos(np.clip(np.abs((a*b).sum(1)),0,1)))
for n in D:
    r,i,c=D[n][:3]; f=flow.CL[n][1]; o=[]
    for s in f['frm']:
        d=df(q(D[s][0],flow.CL[s][1]['cancel']),q(r,0)); o.append('%s:%.0f %s'%(s[5:],d.max(),J[d.argmax()]))
    v=[df(q(r,t+1),q(r,t)) for t in range(6)]; j=J.index('Hand_L')
    print(n,' '.join(o),'| 左手',' '.join('%.0f'%x[j] for x in v), '| 巻き',' '.join('%.0f'%i[t]['wL'] for t in range(6)))

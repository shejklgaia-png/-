import pickle as pk,numpy as np,sys,flow
# 当たりの前後で、剣先の道が正面から見てどれだけ真っすぐか
D=pk.load(open(sys.argv[1],'rb'))
for n in sys.argv[2:]:
    i=D[n][1]
    for h in flow.CL[n][1]['hits']:
        T=np.array([np.array(q['g'])+1.88*np.array(q['d']) for q in i]); print(n,h,' '.join(f'{t-h}:({T[t][0]:.2f},{T[t][1]:.2f},{-T[t][2]:.2f})' for t in range(h-8,h+13,1)))
        for a,b in ((5,1),(5,5),(8,8)):
            d=np.array([i[t]['d'] for t in range(h-a,h+b+1)]); u,s_,v=np.linalg.svd(d); m=v[2]; print('   面のずれ -%d..+%d 最大%.0f度  面の傾き%.0f度'%(a,b,np.degrees(np.arcsin(np.abs(d@m).max())),np.degrees(np.arccos(abs(m[1])))))

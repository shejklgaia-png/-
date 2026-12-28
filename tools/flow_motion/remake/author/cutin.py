"""割り込みの前後の、剣の1コマごとの向きの変わりと、手の動き"""
import json,sys,numpy as np
A=lambda a,b:np.degrees(np.arccos(np.clip((a*b).sum(-1)/np.linalg.norm(a,axis=-1)/np.linalg.norm(b,axis=-1),-1,1)))
for f in sys.argv[1:]:
    L=[q for q in json.load(open(f)) if len(q.get('seg',[]))==6]; S=np.array([q['seg'] for q in L]); d=S[:,3:]-S[:,:3]; print(f.split('/')[-1])
    for i in range(1,len(L)):
        if L[i]['clip']!=L[i-1]['clip']: print('  %s f%s → %s  '%(L[i-1]['clip'],L[i-1].get('f','?'),L[i]['clip']),[int(A(d[k],d[k-1])) for k in range(max(1,i-3),min(len(L),i+10))],'剣の元 cm',[int(100*np.linalg.norm(S[k,:3]-S[k-1,:3])) for k in range(max(1,i-3),min(len(L),i+10))])

import check
from kite2_clips import *
def g(n, w, pairs, r=.24, dist=(1.2,2,2.8,3.6,4.4,5.2), bear=(-90,-60,-40,-20,0,20,40,60,90)):
    A=S.build(n); print(n, w); check.grid(A, segs(S,A,*pairs), w, dist, bear, r)
    for a,b in pairs:
        for k in (a,b):
            p=tip(S,A,k); i0,i1=int(w[0]*60),int(w[1]*60); q=p[i0:i1+1:max(1,(i1-i0)//5)]+0; print('    ',k,' '.join(f'({x:.1f},{y+0:.1f},{z:.1f})' for x,y,z in q))
import sys
if len(sys.argv)<2: g('翼薙ぎ',(.80,1.16),[('wing_l','root_l')])

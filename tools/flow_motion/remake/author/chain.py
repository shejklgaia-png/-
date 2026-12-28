"""当たり(0)→左下(5)の間の4コマを、静止の候補から、手の動きが滑らかにつながる並びで選ぶ"""
from mid6 import *
import pickle as pk, itertools
AZ={1:PLN(-16,th),2:PLN(-34,th),3:PLN(-52,th),4:(-61,-31)}; LGS={0:.41,1:.41,2:.33,3:.23,4:.12,5:0.}; HRS={1:1.,2:.8,3:.4,4:.1}
gA,gB=np.array([.204,.108,-.52]),np.array([-.493,-.187,-.402])
CEN={2:(.08,-.03,-.58),3:(-.12,-.09,-.57),4:(-.33,-.15,-.50)}
def cand(t):
    u=t/5; o=[]
    for dx,dy,dz,dC in itertools.product((-.09,.03),(-.09,0,.09),(-.07,.04),((0,0,0),(14,0,0),(0,10,0),(0,0,-14))): o.append((u,AZ[t],LGS[t],HRS[t],tuple(np.array(CEN[t])+[dx,dy,dz]),dC,AIR_L))
    return o
if __name__=='__main__':
    T=[int(x) for x in sys.argv[1].split(',')]; X=[(t,a) for t in T for a in cand(t)]; Q_=pmap(lambda x:(x[0],st(x[1])),X)
    for t in T: pk.dump([dict({k:v for k,v in q.items()},cost=sc(q)) for s,q in Q_ if s==t],open(f'../out/ch{t}.pkl','wb')); print(t,len(cand(t)))

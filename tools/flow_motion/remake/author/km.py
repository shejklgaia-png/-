"""了承済みの当たりから、斬る面を少しずつ変えながら追いかける: km.py 目標の面 刻み 種"""
from ks import *
B0=dict(cy=-5.,cx=-10.,cz=-32.,LG=.41,oa=90.,od=11.,wy=8.,wx=-26.,wz=-30.,da=7.,de=5.,az=205.)
WD=dict(cy=12,cx=7,cz=12,LG=.05,oa=40,od=2,wy=6,wx=4,wz=6,da=4,de=4,az=0)
def solve1(v,th): d=PLN(4,th); return hit2(th,(v['wy'],v['wx'],v['wz']),(.05,-.085),(v['cy'],v['cx'],v['cz']),min(.41,max(.1,v['LG'])),AIR_R,v['oa'],min(12,v['od']),ph=(v['da'],v['de']),az=v['az'])
def one_(a):
    v,th=a
    try: r,i=solve1(v,th); q=meas(r,i); return s_hit(q)+hi(abs(v['cz']),40,1)+hi(abs(v['cy']),45,.5)+hi(abs(v['cx']),30,1),v,q,r,i
    except Exception: return 1e9,v,{},None,None
def walk(a):
    path,seed,n=a; g=np.random.default_rng(seed); b=one_((B0,path[0])); out=[]
    for th_ in path:
        b=one_((b[1],th_))
        for w in (1.,.6,.35):
            for _ in range(n):
                c=one_(({k:x+g.normal()*WD[k]*w for k,x in b[1].items()},th_)); b=min(b,c,key=lambda q:q[0])
        out.append((th_,b))
    return out
if __name__=='__main__':
    for sd,o in enumerate(pmap(walk,[(eval(sys.argv[1]),s,int(sys.argv[2])) for s in range(4)])):
        for th_,b in o: print(sd,th_,'%.0f'%b[0],{k:round(x,2) for k,x in b[1].items()}); 
        info('  ',b[3],b[4]); pk.dump(b,open(f'../out/kf/km_{sys.argv[3]}_{sd}.pkl','wb'))

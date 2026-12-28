from km import *
def s2(q,v): return base(q)-lo(q['core'],3,4)+lo(q['core'],2,3)+hi(q['br'],5,4)+hi(q['ln'],10,float(LW))+lo(q['bl'],60,.35)+hi(q['wl'],90,.6)+hi(q['wr'],85,.6)+hi(q['sh'],.05,200)+hi(abs(v['cz']),RL_,1.6)+hi(abs(v['cx']),22,1.6)+hi(abs(v['cy']),55,.8)+hi(abs(v['wy']-v['cy']),45,.5)+hi(abs(q['az']-6),8,1.5)+hi(abs(q['el']+1),4,2)+hi(-v['wx'],32,1.5)+hi(v['wx'],2,1.5)+hi(abs(v['wz']),22,1.5)
def ev2(v,th):
    try: d=(v['da'],v['de']); r,i=hit2(th,(v['wy'],v['wx'],v['wz']*.7),(.07,-.09),(v['cy'],v['cx'],v['cz']),min(.41,max(.1,v['LG'])),LUN,v['oa'],min(30,abs(v['od'])),ph=d,az=v['az']); q=meas(r,i); return s2(q,v),v,q,r,i
    except Exception: return 1e9,v,{},None,None
def loc(a):
    v,th_,seed,n=a; g=np.random.default_rng(seed); b=ev2(v,th_)
    for w in (1.6,1.,.6,.35,.2):
        for _ in range(n): c=ev2({k:x+g.normal()*WD[k]*w for k,x in b[1].items()},th_); b=min(b,c,key=lambda q:q[0])
    return a,b
if __name__=='__main__':
    RL_=float(sys.argv[2]); LW=sys.argv[3]; th_=float(sys.argv[1]); X=[]
    for f_ in sys.argv[5].split(','): v=dict(pk.load(open(f'../out/kf/{f_}.pkl','rb'))[1]); v['wx']=max(v['wx'],-30); v['wz']=max(v['wz'],-22); v['cz']=max(v['cz'],-RL_); X.append((v,th_,len(X),16))
    if 0: X.append((dict(cy=40.,cx=10.,cz=20.,LG=.3,oa=180.,od=18.,wy=30.,wx=-10.,wz=5.,da=8.,de=0.,az=205.),th_,9,16))
    for a,b in sorted(pmap(loc,X),key=lambda z:z[1][0]): print('%.0f'%b[0],{k:round(x,2) for k,x in b[1].items()}); info('  ',b[3],b[4]); pk.dump(b,open(f'../out/kf/kn_{sys.argv[4]}_{a[2]}.pkl','wb'))

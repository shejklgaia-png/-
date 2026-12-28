from still import *
sys.path.insert(0,'/home/user/flowwork/view'); import view
th=45; hd=PLN(4,th); eh=tangent(4,th); path=[PLN(p,th) for p in (4,-20,-45,-70)]
S={}
S['wind']=(LRX,upedge(LRX),dict())
hit=((9,-27,0),(.06,-.09),(-30,-19,-4),(.30,.28,-.46),hd,AIR_R)
S['hit']=(hit,eh,dict(SL=.26,line=1.))
def fol(W,w,C,d,feet,mid=(),lift=(0,0,0)):
    e=carry(path+list(mid)+[d],eh); p=(W,w,C,(0,0,0),d,feet); LG=.25-.07*.26/.2; return ((W,w,C,handL(p,e,LG,.26,lift=lift),d,feet),e,dict(SL=.26,HR=0.,LL=1.))
S['mid']=fol((47,-34,0),(.03,-.14),(48,-29,-13),(-75,-32),AIR_L)
S['A']=fol((80,-38,0),(.02,-.16),(100,-36,-24),(-140,-10),AIR_L,[(-110,-24)])
S['B']=fol((66,-34,0),(.04,-.14),(82,-30,-20),(-112,-14),AIR_L)
S['C']=fol((88,-30,0),(.06,-.12),(116,-26,-20),(-160,8),AIR_L,[(-110,-20)])
def f(k): p,e,q=S[k]; return (k,)+one(p,e,**q)
if __name__=='__main__':
    R_=pmap(f,list(S)); cells=[]
    for k,r,i in R_: show(k,r,i); cells+=[view.label(view.draw(r,c,300,dist=7.),k+' '+c) for c in ('game','left','top','front')]
    view.sheet(cells,8,'/tmp/claude-0/s/293457622661/scratchpad/st1.png')

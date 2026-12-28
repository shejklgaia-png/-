from st5 import *
TS=-.04; th=45; hd=PLN(4,th); eh=tangent(4,th); path=[PLN(p,th) for p in (4,-20,-45,-70)]
D0=pk.load(open('../out/r24s.pkl','rb')) if 'pk' in globals() else __import__('pickle').load(open('../out/r24s.pkl','rb'))
S={}
def left(W,w,C,d,feet,mid=(),lift=(0,0,0),ext=.985):
    e=carry(path+list(mid)+[d],eh); p=(W,w,C,(0,0,0),d,feet); return ((W,w,C,handL(p,e,0.,TS,ext=ext,lift=lift),d,feet),e,dict(SL=TS,LG=0.,HR=0.,LL=1.))
def both(W,w,C,g,d,feet,mid=(),LG=.24): return ((W,w,C,g,d,feet),carry(path+list(mid)+[d],eh),dict(SL=TS,LG=LG))
_C=R.from_euler('YXZ',(16,-22,-4),degrees=True)
S['hit']=(((23,-27,0),(.06,-.09),(16,-22,-4),grab(_C,V(*hd),V(*hd),eh,TS),hd,AIR_R),eh,dict(SL=TS,LG=.29,line=1.))
S['mid']=left((47,-34,0),(.03,-.14),(56,-29,-13),(-75,-32),AIR_L)
S['A']=left((80,-38,0),(.02,-.16),(100,-36,-24),(-140,-10),AIR_L,[(-110,-24)])
S['B']=left((64,-34,0),(.04,-.14),(78,-28,-18),(-106,-8),AIR_L,[(-90,-20)])
if os.environ.get('SCAN'):
    for k,(cy,g,d,LG) in enumerate(itertools.product((95,115),((-.10,.02,-.46),(-.22,.06,-.40),(-.05,.12,-.48)),((-125,-14),(-150,-8)),(.22,.30))): S['C%d'%k]=both((cy*.75,-36,0),(.02,-.16),(cy,-34,-22),g,d,AIR_L,[(-100,-24)],LG)
else: S['C']=both((80,-36,0),(.02,-.16),(106,-34,-22),(-.12,.05,-.45),(-135,-12),AIR_L,[(-100,-24)],.24)
def f6(k): p,e,q=S[k]; return (k,)+one(p,e,**q)
def solved():
    o={k:(r,i) for k,r,i in pmap(f6,list(S))}; r=D0['FLOW_1'][0][28].copy(); r[80]+=40; r[81]+=40; o['wind']=(r,D0['FLOW_1'][1][28]); return o
if __name__=='__main__':
    O=solved(); cells=[]
    for k in ['wind']+list(S):
        r,i=O[k]; show(k,r,i); print('    柄のすき間 右%d 左%d 80=%d 81=%d 86=%d 87=%d'%(into(r,i,'Forearm_R'),into(r,i,'Forearm_L'),r[80],r[81],r[86],r[87])); cells+=[view.label(view.draw(r,c,300,dist=6.2),k+' '+c) for c in ('game','left','top','front')]
    view.sheet(cells,8,'/tmp/claude-0/s/293457622661/scratchpad/st6.png')

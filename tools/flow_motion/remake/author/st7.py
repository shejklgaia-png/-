from st6 import *
import json
S.pop('C',None); [S.pop(k) for k in list(S) if k[0]=='C']
S['A']=left((80,-38,0),(.02,-.16),(100,-36,-24),(-140,-10),AIR_L,[(-110,-24)],ext=.99)
S['B']=left((64,-34,0),(.04,-.14),(78,-28,-18),(-106,-8),AIR_L,[(-90,-20)],ext=.99)
S['C']=left((90,-28,0),(.06,-.12),(118,-22,-18),(-162,14),AIR_L,[(-110,-20)],ext=.99)
S['mid']=left((47,-34,0),(.03,-.14),(56,-29,-13),(-75,-32),AIR_L,ext=.99)
if __name__=='__main__':
    O=solved(); T=dict(wind=46,hit=62,mid=66,A=84,B=84,C=84); cells=[]
    for k in ('wind','hit','mid','A','B','C'):
        r,i=O[k]; show(k,r,i); print('    柄のすき間 右%d 左%d'%(into(r,i,'Forearm_R'),into(r,i,'Forearm_L'))); cells+=[view.label(view.draw(r,c,300,dist=6.2),k+' '+c) for c in ('game','left','top','front')]
    view.sheet(cells,8,'/tmp/claude-0/s/293457622661/scratchpad/st7.png'); json.dump([dict(name=k,row=[int(x) for x in O[k][0]],tick=T[k]) for k in T],open('../out/stills.json','w'))
    # 胴体などへの刺さり(m)
    from resid import HULL,swordpts
    for k in T:
        row=O[k][0]; rot={b:R.from_quat(np.array(row[j*4:j*4+4],float)) for j,b in enumerate(J)}; P_,Q_=fk(rot,np.array(row[76:79])/32767); X=swordpts(row,P_,Q_); o={}
        for b,n,of,ce,rad in HULL:
            Y=Q_[b].inv().apply(X-P_[b]); m=np.abs(Y-ce).max(1)<rad
            if m.any(): dd=(-(Y[m]@n.T+of)).min(1).max(); 
            if m.any() and dd>.005: o[b]=max(o.get(b,0),round(float(dd),3))
        print(k,'刺さり',o or 'なし')

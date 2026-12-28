"""袈裟斬りの決めポーズ。直したポーズの名前だけを引数に渡すと、その分だけ書き出す(ほかは前の絵のまま)"""
from path5 import *
import json
def lf(W,w,C,d,feet,mid=(),up=.17,side=-.17):
    e=carry(path+list(mid)+[d],eh); D=V(*d); return left(W,w,C,d,feet,mid,lift=tuple(e*up+np.cross(D,e)*side))
K_=dict(mid=lambda:lf((47,-34,0),(.03,-.14),(56,-29,-13),(-75,-32),AIR_L),
 A=lambda:lf((80,-38,0),(.02,-.16),(100,-36,-24),(-140,-10),AIR_L,[(-110,-24)]),
 B=lambda:lf((64,-34,0),(.04,-.14),(78,-28,-18),(-106,-8),AIR_L,[(-90,-20)]),
 C=lambda:lf((74,-26,0),(.08,-.11),(92,-20,-14),(-124,30),AIR_L,[(-95,-18),(-112,8)]))
TICK=dict(out=59,out_b=59,wind=46,hit=62,mid=66,A=84,B=84,C=84); OUT='/home/user/flowwork/out/kf'
NEAR_=dict(out=dict(hand='R',eye=(.55,.75,-.75),far=2.6),out_b=dict(hand='R',eye=(.35,.35,1),far=2.8),wind=dict(hand='R',eye=(-.2,.5,-1),far=2.),hit=dict(hand='R',eye=(1,1.1,.1),far=2.6),mid=dict(hand='L',eye=(1,.9,.3),far=2.),A=dict(hand='L',eye=(1,.9,.3),far=2.),B=dict(hand='L',eye=(1,.9,.5),far=2.),C=dict(hand='L',eye=(1,.9,.4),far=2.))
OUTS=dict(out=(134,(-18,-17,0),(.12,-.01),(-56,-4,-6),(.33,.49,-.36),.34),out_b=(134,(-24,-17,0),(.12,-.01),(-62,-2,-14),(.36,.50,-.34),.36))
def go(k):
    if k=='wind': r=D0['FLOW_1'][0][28].copy(); r[80]+=40; r[81]+=40; return k,r,D0['FLOW_1'][1][28]
    if k=='hit': q=hh((205,-5,-10,-32,.41,90,11,(8,-26,-30),4)); return k,q['r'],q['i']
    if k in OUTS: return (k,)+free(*OUTS[k])
    p,e,q=K_[k](); return (k,)+one(p,e,**q)
if __name__=='__main__':
    os.makedirs(OUT,exist_ok=True); cells=[]
    for k,r,i in pmap(go,sys.argv[1:] or list(TICK)):
        show(k,r,i); print('    柄が通る(cm)',{b:cross(r,b) for b in ('Forearm_R','UpperArm_R','Forearm_L','UpperArm_L')},'すき間',gaps(r)); json.dump([dict(name=k,row=[int(x) for x in r],tick=TICK[k],near=NEAR_[k],clear=k in ('hit','out'))],open(f'{OUT}/{k}.json','w')); cells+=[view.label(view.draw(r,c,300,dist=6.2),k+' '+c) for c in ('game','left','top','front')]
    view.sheet(cells,8,OUT+'/check.png')

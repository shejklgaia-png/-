from hit3 import *
def fc(a):
    k,gr,ls,lu=a; T=dict(A=((80,-38,0),(.02,-.16),(100,-36,-24),(-140,-10),[(-110,-24)]),B=((64,-34,0),(.04,-.14),(78,-28,-18),(-106,-8),[(-90,-20)]))[k]; W,w,C,d,mid=T
    e=carry(path+mid+[d],eh); D=V(*d); s=np.cross(D,e); p,e,q=left(W,w,C,d,AIR_L,mid,lift=tuple(e*ls+s*lu)); r,i=one(p,e,**dict(q,LG=gr)); o=palm.rowinfo(r); L=o['L']; dd=np.array(i['d']); A=lambda a,b:np.degrees(np.arccos(np.clip(a@b,-1,1)))
    return a,L['palm'].round(1),A(L['f'],dd),L['bend'],A(L['f'],L['x']),[cross(r,b) for b in ('Forearm_L','UpperArm_L')],body(r),i['om'],r,i
if __name__=='__main__':
    X=list(itertools.product('AB',(0.,),(-.35,-.17,0,.17,.35),(-.35,-.17,0,.17,.35)))
    for q in sorted(pmap(fc,X),key=lambda q:(q[0][0],sum(q[5])+q[2]*.3+sum(q[6].values())))[:60]:
        if sum(q[5])<12: print(q[0],'手のひら',q[1],'前腕と刃%3d ひじ%3d 手首%3d 柄が通る 前腕%d 上腕%d'%(q[2],q[3],q[4],*q[5]),q[6],'傾け%d'%q[7])

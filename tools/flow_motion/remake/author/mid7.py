"""左腕を伸ばして剣を流し始めた後の途中の姿勢: 左の手首を、肩から刃の向き(少しずらす)へ置いて解く"""
from mid6 import *
def sl(a):
    u,ph,LG,HR,up,side,ext,dC=a; W=W0+(W1-W0)*u; C=C0+(C1-C0)*u+np.array(dC); w=w0+(w1-w0)*u; d=PLN(ph,th) if np.isscalar(ph) else ph; D=V(*d)
    e=carry([PLN(x,th) for x in np.linspace(4,min(ph,3) if np.isscalar(ph) else -45,8)]+[d],eh); lift=e*up+np.cross(D,e)*side
    Cq=R.from_euler('YXZ',C,degrees=True); B=R.from_matrix(np.c_[e,np.cross(-D,e),-D]); Q=B*R.from_euler('z',205,degrees=True)*M.SEAT; h=Cq.apply(M.POS['Shoulder_L'])+unit(D+lift)*ext; g=Cq.inv().apply(h+Q.apply(M.GL)+D*LG)
    q=st((u,ph,LG,HR,tuple(g),dC,AIR_L)); q['b']=a; return q
if __name__=='__main__':
    import itertools; X=eval(sys.argv[1]); Q_=sorted(pmap(sl,X),key=sc)
    for q in Q_[:int(sys.argv[2])]: print(q['b'][4:7],end=' '); pr(q)

"""決めポーズを、間の動きを作る時の鍵(腰・胸・握り・刃先・足・刃の向き・手の持ち方)に直して out/kf/ktab.pkl へ置く"""
import kp
from ka import *
ONE=kp.one
def cap(k):
    import ks,ka,km2
    got={}
    def one2(p,e,**q): got.update(p=p,e=np.array(e),kw=q,off=np.array(M.OFF)); return ONE(p,e,**q)
    for m_ in (kp,ks,ka,km2): m_.one=one2
    f=pk.load(open('../out/kf/found.pkl','rb'))
    if k=='u1': v=pk.load(open('../out/kf/kn_c_0.pkl','rb'))[1]; km2.RL_=25; km2.LW='1.2'; km2.ev2(v,-38.)
    elif k=='h2': kp.endR([-30,-60,(75,-32),(110,-24),(140,-10)],135,(-80,-38,0),(.02,-.16),(-100,-36,24),MF(AIR_L),90,8)
    elif k in f: SPEC[k][2](f[k][1])
    else: final(k)
    d=V(*got['p'][4]); e=got['e']; o=got['off']/1.88; got['oa']=float(np.degrees(np.arctan2(o@np.cross(-d,e),o@e))) if np.linalg.norm(o)>1e-6 else 90.; got['od']=float(np.degrees(np.arctan(np.linalg.norm(o)))); return k,got
if __name__=='__main__':
    T=dict(cap(k) for k in ORDER)
    K=pk.load(open('../out/kf/keys.pkl','rb'))
    for k,g in T.items(): p=g['p']; print(k,'腰',np.round(p[0]).tolist(),np.round(p[1],2).tolist(),'胸',np.round(p[2]).tolist(),'握り',np.round(p[3],2).tolist(),'刃先',np.round(p[4]).tolist(),{a:(round(float(b),2)) for a,b in g['kw'].items()},'ずらし %d %.0f'%(g['oa'],g['od']))
    pk.dump(T,open('../out/kf/ktab.pkl','wb'))

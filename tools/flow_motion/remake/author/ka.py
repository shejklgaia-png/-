"""残りの技の決めポーズをまとめて書き出す(out/kf/keys.pkl)。ka.py 絵 [名前…]"""
from ks import *
def final(k):
    f=pk.load(open('../out/kf/found.pkl','rb')); d=lambda ds,th_,W,w,C,ft,oa,od=8:endR(ds,th_,W,w,C,ft,oa,od)
    if k=='u1': b=pk.load(open('../out/kf/kn_c_0.pkl','rb')); return k,b[3],b[4]
    if k in f: return k,f[k][3],f[k][4]
    if k=='r2': return (k,)+d([-30,-60,(75,-32)],135,(-47,-34,0),(.03,-.14),(-56,-29,13),MF(AIR_L),90)
    if k=='r5': return (k,)+d([-30,-60,(100,40),(138,36)],225,(-66,8,0),(.30,.06),(-86,14,6),STR,0)
    if k=='h2': return k,*pk.load(open('../out/kf/e90.pkl','rb'))
    return (k,)+POSES[k]()
ORDER=['u0','u1','u2','r0','r1','r2','r3','r4','r5','s3','c0','c1','c2','c3','h1','h2']
if __name__=='__main__':
    p='../out/kf/keys.pkl'; K=pk.load(open(p,'rb')) if os.path.exists(p) else {}
    for k,r,i in pmap(final,sys.argv[2:] or ORDER): K[k]=(r,i); info(k,r,i)
    pk.dump(K,open(p,'wb')); cells=[]
    for k in ORDER: cells+=[view.label(view.draw(K[k][0],c,330,dist=6.0),k+' '+c) for c in ('game','left','front')]
    view.sheet(cells,6,sys.argv[1])

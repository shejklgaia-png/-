"""決めポーズを、ゲームで撮るためのファイルにする: kw.py 名前…"""
from ks import *
T=dict(u0=46,u1=62,u2=84,r0=46,r1=62,r2=66,r3=59,r4=62,r5=84,s3=59,c0=46,c1=57,c2=62,c3=84,h1=62,h2=84); K=pk.load(open('../out/kf/keys.pkl','rb'))
for k in sys.argv[1:] or T:
    r,i=K[k]; t=T[k]; json.dump([dict(name=k,row=[int(x) for x in r],tick=t,near=dict(hand='L' if r[86]>500 else 'R',eye=[1,.9,.3] if k in('u1','r1','r4','c2','h1') else [-.3,.6,-1],far=2.6),clear=t in(59,62))],open(f'../out/kf/{k}.json','w'))

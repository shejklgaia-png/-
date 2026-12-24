"""ゲーム用の組み直し。原本R05の形の定義はそのまま使い、丸の角数と小さな面取りだけを減らす。
   python3 generate_game.py 出力.json   (見えない面は visible.py が探し、cull.py が除く)"""
import sys,os,types
H=os.path.dirname(os.path.dirname(os.path.abspath(__file__)));sys.path.insert(0,H)
import quadlib as q
_lathe,_box,_plate,_torus=q.lathe,q.box,q.plate,q.torus
SEG=((.42,24),(.24,20),(.15,16),(.08,12),(.045,10),(.03,8),(0,6))      # 半径(U)ごとの角数の上限
def seg(r,n): m=next(k for a,k in SEG if r>=a); return min(n,m)
def rdp(P,t):
    if len(P)<3: return P
    a,b=P[0],P[-1];l=q.math.dist(a,b) or 1e-9;d=[abs((b[0]-a[0])*(a[1]-p[1])-(a[0]-p[0])*(b[1]-a[1]))/l for p in P[1:-1]];i=max(range(len(d)),key=d.__getitem__)
    return rdp(P[:i+2],t)[:-1]+rdp(P[i+1:],t) if d[i]>t else [a,b]
def lathe(prof,n=16,phase=0):
    P=[list(p) for p in prof]; r=max(p[0] for p in P); lim=.03 if r<.075 else .009 if r<.2 else 0
    for i,j in ((0,1),(-1,-2)):                                 # 小さい端の面取りを、角まで伸ばして省く
        if len(P)>2 and 0<P[j][0]-P[i][0]<=lim and abs(P[j][1]-P[i][1])<=lim: P[i]=[P[j][0],P[i][1]]; del P[j]
    return _lathe(rdp(P,.004),seg(r,n),phase)
def box(w,h,d,c=.02,fw=1,fh=1,fx=0,fy=0,ce=None):
    m=max(w,h,d); s=sorted((w,h,d))
    if m>.22 and s[1]>.10: return _box(w,h,d,c,fw,fh,fx,fy,ce)    # 大きな装甲は原本のまま
    a,b=w/2,h/2; R=((-d/2,1,1,0,0),(d/2,fw,fh,fx,fy))
    if m<.12 or s[0]<.026: return q.loft([[[x*A+X,y*B+Y_,z] for x,y in ((a,-b),(a,b),(-a,b),(-a,-b))] for z,A,B,X,Y_ in R])
    c=min(c,w*.225,h*.225,w*fw*.225,h*fh*.225); return q.loft([[[x+X,y+Y_,z] for x,y in q.octo(a*A,b*B,c)] for z,A,B,X,Y_ in R])
q.lathe,q.box=lathe,box
src=open(os.path.join(H,'generate.py'),encoding='utf-8').read()
for x,y in (("X(cyl(.05,.025,6,.005)).at(.405,0,0)","X(cyl(.058,.025,6,.005)).at(.405,0,0)"),   # 肘のナット: 角数を減らした軸と面が重ならない太さ
            ("[r*.8,l/2]],12,.5)","[r*.8,l/2]],10,.5)"),("R05_ORIGINAL","R05_GAME"),                 # ホースの節: 12角→10角
            ("\nTHIN=0 ","\nTHIN=.0165 "),(",.026),True)   # D10",",.026,0),True)   # D10"),(",.02),True)   # D11",",.02,0),True)   # D11")):   # 薄い板の面取りの段を省く
    assert src.count(x)==1,x; src=src.replace(x,y)
g=types.ModuleType('generate'); g.__file__=os.path.join(H,'generate.py'); exec(compile(src,g.__file__,'exec'),g.__dict__)
if __name__=='__main__': g.main(sys.argv[1])

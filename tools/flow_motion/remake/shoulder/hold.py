"""3段目の溜めを止めない: hold.py 元の表.gd 出力.gd  (続けて 沈み(mm) ひねり(度) 97行目で見せる元の行 傾き(度) を足すと試せる)
溜めの長さ、当たりの行(134)、125行目より後は変えない。
1) 溜めの形へ入る動きの最後(91〜98行)を、97→115行まで引きのばす。剣先が最後まで少しずつ引かれ続ける
2) 腰を少しずつ深く沈め(115行で一番深い)、振り出しで戻す
3) 胸を、振る直前まで絞り続ける(回す＋刃の側へ傾ける)。最後の数コマが一番深い"""
import re,sys,base64,json,numpy as np
from lib import *
A,B,END=88,98,115                       # 引きのばし始める行、形が決まっていた行、一番深くする行
SINK=int(sys.argv[3]) if len(sys.argv)>3 else 100      # mm
TWIST=float(sys.argv[4]) if len(sys.argv)>4 else 12.0  # 度
CREEP=float(sys.argv[5]) if len(sys.argv)>5 else 93.4 # 97行目で見せる元の行
LEAN=float(sys.argv[6]) if len(sys.argv)>6 else 9.0   # 度
def h(r):
    """行 r で見せる、元の行。88行までは同じ速さ、そこから減速して、115行で98行に着く"""
    if r<=A: return float(r)
    if r>=END: return float(B)
    K=97.; 
    def herm(x,x0,x1,y0,y1,m0,m1):
        d=x1-x0; t=(x-x0)/d; return (2*t**3-3*t*t+1)*y0+(t**3-2*t*t+t)*d*m0+(-2*t**3+3*t*t)*y1+(t**3-t*t)*d*m1
    m=(B-CREEP)/(END-K)*1.15
    return herm(r,A,K,A,CREEP,1.,m) if r<K else herm(r,K,END,CREEP,B,m,m*.45)
def mix(F,x,quats,lin):
    i=int(np.floor(x)); u=x-i; a,b=F[i],F[min(i+1,len(F)-1)]; o=a.copy()
    for c in quats:
        p,q=a[c:c+4],b[c:c+4]; q=q if p@q>=0 else -q; v=p*(1-u)+q*u; o[c:c+4]=v/np.linalg.norm(v)*np.linalg.norm(p)
    for c in lin: o[c]=a[c]*(1-u)+b[c]*u
    return o
Q80=[c*4 for c in range(20)]; L80=list(range(80,89))
def carried(F,r,quats,lin):
    """元の行 r の形に、h(r) と r(か98行) の差を足す"""
    x=h(r); base=min(r,B)
    if abs(x-base)<1e-9 and r<=B: return F[r].copy()
    a=mix(F,x,quats,lin); b=F[base]; o=F[r].copy()
    for c in quats:
        ra,rb,ro=(R.from_quat(v[c:c+4]) for v in (a,b,o)); q=(ro*(rb.inv()*ra)).as_quat(); n=np.linalg.norm(o[c:c+4]); q=q if q@o[c:c+4]>=0 else -q; o[c:c+4]=q*n
    for c in lin: o[c]=o[c]+a[c]-b[c]
    return o
if __name__=='__main__':
    N=Normal(sys.argv[1]); F0,G0,O0,H0=N.F.copy(),N.G.copy(),list(N.off),list(N.H); H1=list(H0)
    lerp=lambda V,x:V[int(x)]*(1-x%1)+V[min(int(x)+1,len(V)-1)]*(x%1)
    for r in range(A+1,END):
        N.F[r]=carried(F0,r,Q80,L80); x=h(r); b=min(r,B); N.G[r]=G0[r]+lerp(G0,x)-G0[b]
        N.off[r]=float(np.clip(O0[r]+lerp(O0,x)-O0[b],0,1)); H1[r]=H0[r]+lerp(H0,x)-H0[b]
    # 沈み: 92行から始めて115行で一番深く、126行で0
    for r in range(92,126):
        u=SM((r-92)/(END-92)) if r<=END else 1-SM((r-END)/(126-END)); H1[r]-=SINK*u
    # 絞り: 98行から116行まで、胸を振りかぶりの側へ回し続け、刃の側へ傾けて剣先を下げる。124行で0。腹4割、胸に全部、頭は敵を向いたまま
    # (ゲームの狙いの補正が、この間に体を逆へ少しずつ回すので、その分を足した量)
    def coil(r):
        x=(r-96)/(116-96)
        return x*x*(1.6-.6*x) if r<=116 else 1-SM((r-116)/(125-116))
    for r in range(97,125):
        u=coil(r); rot,so,P,Q,S,o=N.pose(r); d=S.apply([0,0,1.]); d[1]=0; d/=np.linalg.norm(d); ax=np.cross([0,1.,0],d)
        E=lambda k:R.from_rotvec(ax*np.deg2rad(LEAN*u*k))*R.from_rotvec([0,np.deg2rad(-TWIST*u*k),0])
        T=E(.4)*Q['Torso']; C=E(1.)*Q['Chest']; nk=E(.5)*Q['Neck']
        new={'Torso':Q['Waist'].inv()*T,'Chest':T.inv()*C,'Neck':C.inv()*nk,'Head':nk.inv()*Q['Head']}
        for j,q in new.items():
            c=J.index(j)*4; f=N.F[r]; v=q.as_quat(); f[c:c+4]=(v if v@f[c:c+4]>=0 else -v)*32767
    N.H=[int(round(x)) for x in H1]; N.save(sys.argv[2]); t=open(sys.argv[2]).read()
    t=re.sub(r'const HEIGHT_MM = \[.*?\]',lambda m:'const HEIGHT_MM = '+json.dumps(N.H),t); open(sys.argv[2],'w').write(t)

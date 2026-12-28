"""ビットタラン戦の土煙と床のひびの絵を作る。使い方: python3 tools/bittaran_ground_fx_atlas.py
書き出し先: assets/bittaran_fx/dust.png, cracks.png。必要な物: numpy, Pillow。"""
from pathlib import Path
import numpy as np
from PIL import Image
from numpy.random import default_rng
OUT=Path(__file__).resolve().parents[1]/'assets/bittaran_fx'; OUT.mkdir(exist_ok=True)
# 2x2 の煙の形。RG=面の向き、B=消えていく順(0が先)、A=形
S=128; out=np.zeros((S*2,S*2,4),np.float32)
def noise(rng,n,o):
    r=np.zeros((n,n),np.float32); a=1.;t=0
    for f in o:
        g=rng.random((f+1,f+1)); g[-1]=g[0]; g[:,-1]=g[:,0]
        x=np.linspace(0,f,n,endpoint=False); i=x.astype(int); u=x-i; u=u*u*(3-2*u)
        q=(g[i][:,i]*(1-u)[None]+g[i][:,i+1]*u[None])*(1-u)[:,None]+(g[i+1][:,i]*(1-u)[None]+g[i+1][:,i+1]*u[None])*u[:,None]
        r+=a*q; t+=a; a*=.5
    return r/t
y,x=np.mgrid[0:S,0:S]; x=(x+.5)/S*2-1; y=(y+.5)/S*2-1
for c in range(4):
    rng=default_rng(40+c); z=np.full((S,S),-1.,np.float32)
    L=[(0,0,.60)]
    for k in range(6):
        a=k/6*2*np.pi+rng.uniform(-.3,.3); d=rng.uniform(.36,.50); L.append((np.cos(a)*d,np.sin(a)*d*.9,rng.uniform(.32,.45)))
    for k in range(1):
        a=rng.uniform(0,6.28); L.append((np.cos(a)*.12,np.sin(a)*.12+-.1,.40))
    nx=np.zeros((S,S));ny=np.zeros((S,S))
    for i,(cx,cy,r) in enumerate(L):
        h=r*r-(x-cx)**2-(y-cy)**2; ok=h>0; zz=np.sqrt(np.maximum(h,0))+ (0 if i==0 else .22+.1*rng.random())
        m=ok&(zz>z); z[m]=zz[m]; nx[m]=((x-cx)/r)[m]; ny[m]=(-(y-cy)/r)[m]
    a=(z>-1).astype(np.float32)
    # 大きな丸みも少し混ぜる
    nx=nx*.55+x*.6; ny=ny*.55-y*.6
    from PIL import ImageFilter
    al=np.asarray(Image.fromarray((a*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)),np.float32)/255
    d=1-np.sqrt(x*x+y*y); er=np.clip(.55*np.clip(d/.75,0,1)+.6*noise(rng,S,[5,10,20])-.08,0,1)
    t=np.dstack([np.clip(nx*.5+.5,0,1),np.clip(ny*.5+.5,0,1),er,al]); out[(c//2)*S:(c//2+1)*S,(c%2)*S:(c%2+1)*S]=t
Image.fromarray((out*255).round().astype(np.uint8),'RGBA').save(OUT/'dust.png',optimize=True)
# 床のひび。白い所が割れ目。まん中(足の下)は見えないので描かない
N=512; rng=default_rng(5)
from PIL import ImageDraw
im=Image.new('L',(N*2,N*2),0); d=ImageDraw.Draw(im)
def crack(p,a,l,w):
    while l>0 and w>1.2:
        s=rng.uniform(30,70); q=(p[0]+np.cos(a)*s,p[1]+np.sin(a)*s); d.line([p,q],fill=255,width=int(w)); 
        if rng.random()<.42: crack(q,a+rng.choice([-1,1])*rng.uniform(.5,1.1),l*.45,w*.6)
        p=q;a+=rng.uniform(-.38,.38);l-=s;w*=.86
for k in range(15):
    a=k/15*6.283+rng.uniform(-.15,.15); crack((N+np.cos(a)*250,N+np.sin(a)*250),a,rng.uniform(170,300),rng.uniform(16,28))
im.resize((256,256),Image.LANCZOS).save(OUT/'cracks.png',optimize=True)

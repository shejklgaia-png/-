#!/usr/bin/env python3
"""核の凹凸の絵(mega/heart_relief.bin = WebP)と、割れ口の細かい肌(mega/heart_grain.bin = WebP)を作る。先に bake_heart_map.py を動かす(同じ場所の /tmp/heart_fields.npz を読む)。
relief: RGB=面の向きのずれ(地図の向きの座標、0.5=なし) A=白く濁る度合い。大きなひびの縁から貝殻のように欠けたくぼみ、斬られた所の砕けた粒、細いひびの段差
grain: 繰り返して貼れる。RG=面の向きのずれ B=明るい粒"""
import sys,numpy as np
from PIL import Image
from scipy.spatial import cKDTree
from scipy.ndimage import map_coordinates,gaussian_filter,zoom
F=np.load('/tmp/heart_fields.npz'); N=1024; r=np.random.default_rng(5)
y,x=np.mgrid[0:N,0:N]; u=(x+.5)/N*2-1; v=(y+.5)/N*2-1; z=1-abs(u)-abs(v); fx=np.where(z<0,(1-abs(v))*np.where(u>=0,1,-1),u); fy=np.where(z<0,(1-abs(u))*np.where(v>=0,1,-1),v)
D=np.stack([fx,fy,z],-1); D/=np.linalg.norm(D,axis=-1,keepdims=True); P=D*(.992/np.sqrt((D[...,0]/1.5)**2+(D[...,1]/1.72)**2+(D[...,2]/1.5)**2))[...,None]; TH=np.degrees(np.arccos(np.clip(D[...,2],-1,1)))
up=lambda a,o=1:map_coordinates(a,[(y+.5)/2-.5,(x+.5)/2-.5],order=o,mode='nearest')
best=up(F['best']); hd=up(np.minimum(F['hd'],.2)); cell=up(F['i1'].astype(float),0).astype(int); arr=up(F['arr'])
H=np.zeros((N,N)); W=np.zeros((N,N)); Pf=P.reshape(-1,3); T=cKDTree(Pf)
# 1) 縁の欠け: ひびの線の上を中心に、片側のかけらだけが、丸く浅くはがれる。割れ始めた所から同心の波が残る
on=np.argwhere((best<.012)&(TH<172)); r.shuffle(on); C=[];
for yy,xx in on:
    p=P[yy,xx]; th=TH[yy,xx]; rho=float(np.clip(r.lognormal(np.log(.066),.55),.026,.20))
    if C and np.any(np.linalg.norm(np.array([c[0] for c in C])-p,axis=1)<np.array([c[1] for c in C])*.72+rho*.55): continue
    C.append((p,rho)); ii=np.array(T.query_ball_point(p,rho*1.6))
    if len(ii)<6: continue
    c=cell.ravel()[ii]; k=np.bincount(c); side=r.choice(np.nonzero(k>.15*len(ii))[0]); n=p/np.linalg.norm(p); t1=np.cross(n,[0.31,.9,.2]); t1/=np.linalg.norm(t1); t2=np.cross(n,t1); q=Pf[ii]-p; a,b=q@t1,q@t2; ph=r.uniform(0,2*np.pi); e=r.uniform(.6,1.0); a,b=a*np.cos(ph)+b*np.sin(ph),(-a*np.sin(ph)+b*np.cos(ph))/e; ang=np.arctan2(b,a); d=np.hypot(a,b)/(rho*(1+.13*np.sin(3*ang+ph*5)+.09*np.sin(7*ang+ph*9)))
    m=(c==side)&(d<1); dep=rho*r.uniform(.17,.32); w=dep*(1-d**2)+dep*.11*np.sin(2*np.pi*(d*r.uniform(2.6,4.2)+.2))*d**1.3; H.ravel()[ii[m]]=np.minimum(H.ravel()[ii[m]],-w[m]); W.ravel()[ii[m]]=np.maximum(W.ravel()[ii[m]],np.clip((d[m]-.80)/.2,0,1)*.7+.10)
print('欠け',len(C))
# 2) 斬られた所: 砕けた粒。粒ごとに向きがばらばら
g=r.normal(size=(1500,3)); g/=np.linalg.norm(g,axis=1)[:,None]; g=g[g[:,2]>.86]; g=np.concatenate([g,g*[.55,.55,1]]); g/=np.linalg.norm(g,axis=1)[:,None]; g*=1.5; dd,ii=cKDTree(g).query(Pf,k=2); tl=r.normal(size=(len(g),3))*.30; ed=(dd[:,1]-dd[:,0]).reshape(N,N); nz=np.sin(D[...,0]*17+2.1*np.sin(D[...,1]*13+.4))+np.sin(D[...,1]*19+1.7*np.sin(D[...,0]*11+2)); cr=np.clip(1-(TH-7*np.exp(-best/.05)+3.2*nz)/15,0,1)**.7; ht=((Pf-g[ii[:,0]])*tl[ii[:,0]]).sum(1).reshape(N,N)-.004*np.exp(-ed/.004); H+=ht*np.minimum(1,cr*1.6); W=np.maximum(W,cr*(.22+.45*np.exp(-ed/.006)))
# 3) 細いひび: 片側がわずかに持ち上がる
H-=.0035*np.exp(-(hd/.010)**2)
# 4) 面全体のゆるいうねり
q=P*2.2; H+=.006*np.sin(q[...,0]*3.1+1.3*np.sin(q[...,1]*2.3))*np.sin(q[...,1]*2.7+1.1*np.sin(q[...,2]*3.3))
# 高さから、面に沿った傾き(3次元)
def grad(H):
    hu=(np.roll(H,-1,1)-np.roll(H,1,1)); hv=(np.roll(H,-1,0)-np.roll(H,1,0)); pu=np.roll(P,-1,1)-np.roll(P,1,1); pv=np.roll(P,-1,0)-np.roll(P,1,0)
    a=(pu*pu).sum(-1); b=(pu*pv).sum(-1); c=(pv*pv).sum(-1); d=a*c-b*b+1e-14; g=((c*hu-b*hv)/d)[...,None]*pu+((a*hv-b*hu)/d)[...,None]*pv; bad=(np.sqrt(np.maximum(a,c))>.05)|(np.minimum(np.minimum(x,y),np.minimum(N-1-x,N-1-y))<2); g[bad]=0; return g
G=-grad(H); l=np.linalg.norm(G,axis=-1,keepdims=True); G=G/np.maximum(1,l/.95); W=np.clip(W,0,1)
im=np.concatenate([G*.5+.5,W[...,None]],-1); I=Image.fromarray((np.clip(im,0,1)*255+.5).astype(np.uint8),'RGBA'); I.save(sys.argv[1],format='WEBP',quality=96,method=6,exact=True,alpha_quality=92); np.save('/tmp/heart_G.npy',G)
# ---- 割れ口の肌(繰り返し)
M=512; f=np.fft.fftfreq(M)*M; k=np.hypot(*np.meshgrid(f,f))+1e-6
def noise(lo,hi,p,s): s=np.random.default_rng(s); n=np.fft.ifft2(np.fft.fft2(s.normal(size=(M,M)))*((k>lo)&(k<hi))*k**-p).real; return n/n.std()
pt=np.random.default_rng(9).random((90,2))*M; al=np.concatenate([pt+[a*M,b*M] for a in(-1,0,1) for b in(-1,0,1)]); yy,xx=np.mgrid[0:M,0:M]; dd,ii=cKDTree(al).query(np.stack([yy,xx],-1).reshape(-1,2),k=2); ph=np.random.default_rng(3).random((90,3)); i0=ii[:,0]%90; off=np.stack([yy,xx],-1).reshape(-1,2)-al[ii[:,0]]; step=((off*(ph[i0,:2]-.5)*2).sum(1)).reshape(M,M)*.55      # 細かい段。粒ごとに傾きが違う
h=step+noise(3,14,1.6,1)*2.2+noise(14,70,1.3,2)*.55; gy=(np.roll(h,-1,0)-np.roll(h,1,0))/2; gx=(np.roll(h,-1,1)-np.roll(h,1,1))/2; s=2.6*np.percentile(np.hypot(gx,gy),90); ed=(dd[:,1]-dd[:,0]).reshape(M,M); sp=np.exp(-ed/1.6)*(noise(3,14,1,4)>.1)
Image.fromarray((np.clip(np.stack([-gx/s+.5,-gy/s+.5,sp],-1),0,1)*255).astype(np.uint8)).save(sys.argv[2],format='WEBP',quality=88,method=6)
if len(sys.argv)>3:
    c=N//2; s=300; L=np.array([-.45,.55,.7]); L/=np.linalg.norm(L); n=D+G; n/=np.linalg.norm(n,axis=-1,keepdims=True); sh=np.clip((n@L),0,1); sh=(sh*.8+W*.2)[c-s:c+s,c-s:c+s]; Image.fromarray(np.hstack([(np.clip(sh,0,1)*255).astype(np.uint8),(W[c-s:c+s,c-s:c+s]*255).astype(np.uint8)])[::-1]).save(sys.argv[3])

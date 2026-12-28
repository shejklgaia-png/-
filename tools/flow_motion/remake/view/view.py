"""実際の機体と剣の形で、動きの表の1コマを描く(ゲームを起動しない確認用)。"""
import json,sys,os,numpy as np,numba as nb,pickle as pk
sys.path.insert(0,'/home/user/flowwork/author'); _c=os.getcwd(); os.chdir('/home/user/flowwork/author')
from make import swordpose,fk,J,R,GR,GL,SEAT
os.chdir(_c)
def _T(a): a=np.array(a,float); return a[:9].reshape(3,3).T,a[9:]
def _load():
    d=json.load(open('/home/user/flowwork/out/mesh0.json')); s=d['frames'][FR]; o=[]
    for k,m in d['mesh'].items():
        if 'Exhaust' in k.split('/')[-1] or 'Ribbon' in k or k not in s['t']: continue
        v=np.array(m['v']).reshape(-1,3); bone=[b for b in k.split('/') if b in s['j']][-1]; A,a=_T(s['t'][k]); B,b=_T(s['j'][bone])
        w=(v@A.T+a-b)@np.linalg.inv(B).T; n=k.split('/')[-1]; sw=n=='WR05'
        if sw:   # 剣は、右手の姿勢から剣の座へ直す
            Q=R.from_matrix(np.linalg.qr(B)[0]*np.sign(np.diag(np.linalg.qr(B)[1]))); 
        c=(.92,.93,.95)
        if sw: c=(.45,.62,.95)
        elif 'Obsidian' in n: c=(.15,.2,.3)
        elif 'Amber' in n: c=(1,.7,.2)
        elif bone.endswith('_R') and ('Hand' in bone or 'Forearm' in bone or 'Upper' in bone): c=(.98,.72,.62)
        elif bone.endswith('_L') and ('Hand' in bone or 'Forearm' in bone or 'Upper' in bone): c=(.66,.90,.70)
        elif bone=='Head': c=(1.,.9,.55)
        elif 'BOOSTER' in k: c=(.55,.58,.64)
        o.append(('SWORD' if sw else bone,w.reshape(-1,3,3),np.array(c)))
    return o
FR=int(os.environ.get('FR','0'))
MESH=_load()
@nb.njit(cache=True,fastmath=True)
def ras(tri,col,W,H,img,zb,idb):
    for t in range(len(tri)):
        x0,y0,z0=tri[t,0]; x1,y1,z1=tri[t,1]; x2,y2,z2=tri[t,2]
        a=(x1-x0)*(y2-y0)-(x2-x0)*(y1-y0)
        if abs(a)<1e-9 or min(z0,z1,z2)<.1: continue
        for y in range(max(0,int(min(y0,y1,y2))),min(H-1,int(max(y0,y1,y2))+1)+1):
            for x in range(max(0,int(min(x0,x1,x2))),min(W-1,int(max(x0,x1,x2))+1)+1):
                u=((x1-x)*(y2-y)-(x2-x)*(y1-y))/a; v=((x2-x)*(y0-y)-(x0-x)*(y2-y))/a; w=1-u-v
                if u<0 or v<0 or w<0: continue
                z=1/(u/z0+v/z1+w/z2)
                if z<zb[y,x]: zb[y,x]=z; idb[y,x]=t; img[y,x,0]=col[t,0]; img[y,x,1]=col[t,1]; img[y,x,2]=col[t,2]
CAMS=dict(back=(180,12),front=(0,8),left=(-90,4),right=(90,4),game=(180,14),qb=(150,14),qf=(-35,10),top=(180,80),qbl=(-145,14),rf=(40,10))
def world(row):
    rot={b:R.from_quat(row[j*4:j*4+4]/32767.) for j,b in enumerate(J)}; P,Q=fk(rot,row[76:79]/32767.); B,g=swordpose(row,P,Q)
    return P,Q,B,g
def draw(row,cam='back',S=300,extra=None,cy=None,fov=36,dist=6.2):
    row=np.asarray(row,float); P,Q,B,g=world(row); tris=[];cols=[]
    sq=B*SEAT.inv()
    hp,hq=P['Hand_R'],Q['Hand_R']
    # 右手で持つ間は手に付いたまま。左手だけで持つ間は、剣だけ別の姿勢
    for bone,t,c in MESH:
        if bone=='SWORD':
            # 握り(GR)から見た剣の形を、いまの剣の姿勢へ
            v=(t.reshape(-1,3)-GR); 
            v=sq.apply(v)+g+B.apply([0,0,row[80]/1000])-B.apply([0,0,MESHSL])
        else: v=Q[bone].apply(t.reshape(-1,3))+P[bone]
        tris.append(v.reshape(-1,3,3)); cols.append(np.repeat(c[None],len(t),0))
    T=np.concatenate(tris); C=np.concatenate(cols); n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); n/=np.linalg.norm(n,axis=1)[:,None]+1e-12
    az,el=np.radians(CAMS[cam] if isinstance(cam,str) else cam); f=np.array([np.sin(az)*np.cos(el),np.sin(el),-np.cos(az)*np.cos(el)])  # カメラの居る向き
    at=np.array([0,1.45 if cy is None else cy,-.1]); eye=at+f*dist; z=-f; x=np.cross(z,[0,1,0.]); x/=np.linalg.norm(x); y=np.cross(x,z)
    L=np.array([.35,.85,.4])@np.array([x,y,-z]); sh=.62+.38*np.abs(n@L); C=C*sh[:,None]
    q=(T.reshape(-1,3)-eye)@np.array([x,y,z]).T; k=S/2/np.tan(np.radians(fov/2)); W=S; px=np.c_[W/2+q[:,0]/q[:,2]*k,S/2-q[:,1]/q[:,2]*k,q[:,2]].reshape(-1,3,3)
    img=np.full((S,W,3),.80); 
    # 床の線
    zb=np.full((S,W),1e9); idb=np.full((S,W),-1); ras(px.astype(np.float64),C,W,S,img,zb,idb)
    zz=np.where(zb>1e8,30,zb); e=np.zeros((S,W),bool); e[1:]|=np.abs(np.diff(zz,axis=0))>.10; e[:,1:]|=np.abs(np.diff(zz,axis=1))>.10; img[e]=.12
    fl=np.array([[xx,0,zz_] for xx in np.linspace(-2,2,60) for zz_ in (-1.5,-.5,.5,1.5)]); q=(fl-eye)@np.array([x,y,z]).T; X=(W/2+q[:,0]/q[:,2]*k).astype(int); Y=(S/2-q[:,1]/q[:,2]*k).astype(int); m=(X>=0)&(X<W)&(Y>=0)&(Y<S)&(q[:,2]>.1)
    for a,b,zq in zip(X[m],Y[m],q[m,2]):
        if zq<zb[b,a]: img[b,a]=.6
    return (np.clip(img,0,1)*255).astype(np.uint8)
MESHSL=0.
# 握りをずらして描き出した分(形を取り出したコマの滑り)を戻す
def label(im,s):
    from PIL import Image,ImageDraw,ImageFont
    p=Image.fromarray(im); d=ImageDraw.Draw(p); d.text((4,3),s,fill=(180,20,20),font=ImageFont.load_default(16)); return np.array(p)
def sheet(cells,wide,out):
    from PIL import Image
    S=cells[0].shape; n=len(cells); H=-(-n//wide); o=np.full((H*S[0],wide*S[1],3),255,np.uint8)
    for i,c in enumerate(cells): o[i//wide*S[0]:i//wide*S[0]+S[0],i%wide*S[1]:i%wide*S[1]+S[1]]=c
    Image.fromarray(o).save(out)
def table(p):
    import re,gzip,base64
    t=open(p).read(); F=np.frombuffer(gzip.decompress(base64.b64decode(re.search(r'const FRAMES = "([^"]+)"',t)[1])),'<i2').reshape(-1,96)
    C={m[1]:json.loads(m[2]) for m in re.finditer(r'^    "(\w+)": (\{"start".*\}),?$',t,re.M)}; return F,C
def rows(src,name):
    if src.endswith('.pkl'): return pk.load(open(src,'rb'))[name][0]
    F,C=table(src); c=C[name]; return F[c['start']:c['start']+c['total']+1]
if __name__=='__main__':
    # view.py 表(.pkl/.gd) 技 コマ(a:b:c か 1,2,3) カメラ(,区切り) 出力 [大きさ] [列]
    src,name,fr,cams,out=sys.argv[1:6]; S=int(sys.argv[6]) if len(sys.argv)>6 else 260
    r=rows(src,name); f=range(*[int(x) for x in fr.split(':')]) if ':' in fr else [int(x) for x in fr.split(',')]; f=[x for x in f if x<len(r)]
    cs=cams.split(','); wide=int(sys.argv[7]) if len(sys.argv)>7 else len(f)
    sheet([label(draw(r[t],c,S),f'{t} {c}') for c in cs for t in f],wide,out)

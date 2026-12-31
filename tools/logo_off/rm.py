"""ロゴを外す。S04: 「04」の三角形を外す / S13: 「13」の画素を、まわりの塗りで埋める。 python rm.py 元のmodular 出力先"""
import sys,io,json,struct; sys.path.insert(0,__file__.rsplit('/',1)[0]); from glb import *
from PIL import Image
def save(j,B,p):
    s=json.dumps(j,ensure_ascii=False,separators=(',',':')).encode(); s+=b' '*(-len(s)%4); B=bytes(B)+b'\0'*(-len(B)%4); j['buffers'][0]['byteLength']=len(B)
    s=json.dumps(j,ensure_ascii=False,separators=(',',':')).encode(); s+=b' '*(-len(s)%4)
    open(p,'wb').write(struct.pack('<III',0x46546C67,2,28+len(s)+len(B))+struct.pack('<II',len(s),0x4E4F534A)+s+struct.pack('<II',len(B),0x004E4942)+B)
def fill(a,m,it=4000):
    """m の画素を、縁から滑らかにつないで埋め、まわりの細かいむらを足す"""
    a=a.astype(float); y,x=np.where(m); y0,y1,x0,x1=y.min()-40,y.max()+41,x.min()-40,x.max()+41; s=a[y0:y1,x0:x1].copy(); q=m[y0:y1,x0:x1]; ring=~q
    s[q]=np.median(s[ring],0)
    for _ in range(it): s[q]=((np.roll(s,1,0)+np.roll(s,-1,0)+np.roll(s,1,1)+np.roll(s,-1,1))/4)[q]
    return s,(y0,y1,x0,x1),q
def grain(src,shape):
    """印の無い所の細かいむら(低い波を引いた残り)を、鏡写しで敷く"""
    k=src.astype(float); b=k.copy()
    for _ in range(60): b=(np.roll(b,1,0)+np.roll(b,-1,0)+np.roll(b,1,1)+np.roll(b,-1,1)+b)/5
    r=(k-b)[4:-4,4:-4]; r=np.r_[r,r[::-1]]; r=np.concatenate([r,r[:,::-1]],1); return np.tile(r,(shape[0]//r.shape[0]+1,shape[1]//r.shape[1]+1,1))[:shape[0],:shape[1]]
if __name__=='__main__':
    src,out=sys.argv[1:3]
    j,B=load(src+'/s04_r5.glb'); im=np.asarray(Image.open(io.BytesIO(bytes(B[j['bufferViews'][j['images'][0]['bufferView']].get('byteOffset',0):][:j['bufferViews'][j['images'][0]['bufferView']]['byteLength']]))).convert('RGB')).astype(int)
    for i,n,k,p,A,I,W in prims(j,B):
        if n!='arms__UpperArm_L__Enamel': continue
        u=A['TEXCOORD_0'][I].mean(1); c=im[(u[:,1]*2048).astype(int),(u[:,0]*2048).astype(int)]; y=A['POSITION'][I][:,:,1].min(1)
        m=(np.abs(c-[228,222,210]).sum(1)==0)&(y>.16); print('S04 04 三角形',m.sum()); a=j['accessors'][p['indices']]; v=j['bufferViews'][a['bufferView']]; o=v.get('byteOffset',0)+a.get('byteOffset',0)
        d=I[~m].reshape(-1).astype(CT[a['componentType']][0]).tobytes(); B[o:o+len(d)]=d; a['count']=int((~m).sum()*3); a.pop('min',0); a.pop('max',0)
    save(j,B,out+'/s04_r5.glb')
    j,B=load(src+'/s13_heavy_r06.glb'); iv=j['images'][0]['bufferView']; v=j['bufferViews'][iv]; o=v.get('byteOffset',0); I0=Image.open(io.BytesIO(bytes(B[o:o+v['byteLength']]))); a=np.asarray(I0.convert('RGB')).copy()
    m=np.zeros(a.shape[:2],bool); m[165:262,455:528]=a[165:262,455:528].max(2)<196; g=m.copy()
    for _ in range(3): g|=np.roll(g,1,0)|np.roll(g,-1,0)|np.roll(g,1,1)|np.roll(g,-1,1)
    print('S13 13 画素',m.sum(),'広げた後',g.sum(),'まわりの明るさ',np.median(a[165:262,455:528][~g[165:262,455:528]],0))
    s,(y0,y1,x0,x1),q=fill(a,g); gr=grain(a[180:250,380:440],s.shape[:2]); s[q]+=gr[q]; a[y0:y1,x0:x1][q]=np.clip(np.round(s[q]),0,255); f=io.BytesIO(); Image.fromarray(a).save(f,'PNG',optimize=True); d=f.getvalue(); Image.fromarray(a).save(out+'/s13_atlas.png')
    # 絵は最後の場所に置き直す(元の場所は切り詰める)
    if o+v['byteLength']+4>=len(B): B=B[:o]
    v['byteOffset']=len(B); v['byteLength']=len(d); B+=d; save(j,B,out+'/s13_heavy_r06.glb')

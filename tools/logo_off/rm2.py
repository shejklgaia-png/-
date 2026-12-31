"""迷う印のうち消すと決まった物を外す。 python rm2.py 元のゲームのフォルダ 出力先 zone_org.png(任意)
スカベンジャー、ネオン、オレンジ、クアッド、クアッド type_2。元のファイルは書き換えない"""
import sys,io,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from rm import *
from collections import Counter
def keep(j,B,p,m):
    """三角形 m だけを残す"""
    a=j['accessors'][p['indices']]; I=acc(j,B,p['indices'])[:,0].reshape(-1,3); v=j['bufferViews'][a['bufferView']]; o=v.get('byteOffset',0)+a.get('byteOffset',0)
    d=I[m].reshape(-1).astype(CT[a['componentType']][0]).tobytes(); B[o:o+len(d)]=d; a['count']=int(m.sum()*3); a.pop('min',0); a.pop('max',0)
def comps(P,I):
    """つながった三角形のかたまりの番号"""
    _,v=np.unique(np.round(P,4),axis=0,return_inverse=True); v=v.ravel(); f=list(range(v.max()+1))
    def r(x):
        while f[x]!=x: x=f[x]
        return x
    for a,b,c in v[I]: f[r(a)]=r(b); f[r(b)]=r(c)
    return np.array([r(v[t[0]]) for t in I])
def drop(j,names):
    """部品を丸ごと外す(番号を詰める)"""
    bad=[i for i,n in enumerate(j['nodes']) if n.get('name') in names]; assert len(bad)==len(names) and not any(j['nodes'][i].get('children') for i in bad) and not j.get('skins') and not j.get('animations'),(bad,names)
    mp={}; [mp.setdefault(i,len(mp)) for i in range(len(j['nodes'])) if i not in bad]
    for n in j['nodes']+j['scenes']:
        k='children' if 'children' in n else 'nodes' if 'nodes' in n else None
        if k: n[k]=[mp[c] for c in n[k] if c in mp]
    j['nodes']=[n for i,n in enumerate(j['nodes']) if i not in bad]; us=sorted({n['mesh'] for n in j['nodes'] if 'mesh' in n}); mm={k:i for i,k in enumerate(us)}; j['meshes']=[j['meshes'][k] for k in us]
    for n in j['nodes']:
        if 'mesh' in n: n['mesh']=mm[n['mesh']]
def pack(j,B):
    """使われなくなった中身を捨てて詰める"""
    ua=sorted({x for m in j['meshes'] for p in m['primitives'] for x in [p.get('indices'),*p['attributes'].values()] if x is not None}); uv=sorted({j['accessors'][x]['bufferView'] for x in ua}|{x['bufferView'] for x in j.get('images',[])})
    O=bytearray(); nv=[]
    for k in uv: v=j['bufferViews'][k]; o=v.get('byteOffset',0); O+=b'\0'*(-len(O)%4); nv.append({**v,'byteOffset':len(O)}); O+=B[o:o+v['byteLength']]
    j['bufferViews']=nv; mv={k:i for i,k in enumerate(uv)}
    for x in j.get('images',[]): x['bufferView']=mv[x['bufferView']]
    j['accessors']=[{**j['accessors'][x],'bufferView':mv[j['accessors'][x]['bufferView']]} for x in ua]; ma={k:i for i,k in enumerate(ua)}
    for m in j['meshes']:
        for p in m['primitives']:
            if 'indices' in p: p['indices']=ma[p['indices']]
            p['attributes']={k:ma[x] for k,x in p['attributes'].items()}
    return j,O
def image(j,B,i=0):
    v=j['bufferViews'][j['images'][i]['bufferView']]; o=v.get('byteOffset',0); return Image.open(io.BytesIO(bytes(B[o:o+v['byteLength']]))),v,o
if __name__=='__main__':
    src,out=sys.argv[1:3]
    # スカベンジャー: 腿の上に貼った板(橙のひし形と白い形)。下の装甲は切れ目なくつながっている
    j,B=load(src+'/models/modular/pak_r02.glb')
    for i,n,k,p,A,I,W in prims(j,B):
        if n in('legs__Thigh_L__Armor','legs__Thigh_R__Armor'):
            P=A['POSITION'][I]; q=P.reshape(-1,3); s=1 if '_L_' in n else -1; x=P[:,:,0]*s; m=(x.min(1)>-.023)&(x.max(1)<.026)&(P[:,:,1].min(1)>-.113)&(P[:,:,1].max(1)<-.084)&(P[:,:,2].max(1)<-.107); print('PAK',n,m.sum()); assert m.sum()==19; keep(j,B,p,~m)
    drop(j,['legs__Thigh_L__ArmorSub','legs__Thigh_R__ArmorSub']); save(*pack(j,B),out+'/pak_r02.glb')
    # ネオン: 額のひし形(枠2つと橙の芯)、左右の爪跡
    j,B=load(src+'/models/modular/neon_r19.glb')
    for i,n,k,p,A,I,W in prims(j,B):
        if n=='head__Head__Gem_Amber': P=A['POSITION'][I]; m=(P[:,:,1].min(1)>.2); print('NEON 芯',m.sum()); assert m.sum()==24; keep(j,B,p,~m)
    drop(j,['head__Head__GemFrame_Lemon','head__Head__ClawMark_Lemon']); save(*pack(j,B),out+'/neon_r19.glb')
    # オレンジ: 背中の箱の2本の板は部品ごと、前腕の橙の印は絵の塗り直し
    j,B=load(src+'/models/modular/orange_r06.glb'); im,v,o=image(j,B); a=np.asarray(im.convert('RGB')).copy()
    x0,y0,x1,y1=786,80,868,130; s=a[y0:y1,x0:x1].astype(int); m=np.zeros(a.shape[:2],bool); m[y0:y1,x0:x1]=(s[...,0]-s[...,2]>40); g=m.copy()
    for _ in range(3): g|=np.roll(g,1,0)|np.roll(g,-1,0)|np.roll(g,1,1)|np.roll(g,-1,1)
    z=np.asarray(Image.open(sys.argv[3])).copy() if len(sys.argv)>3 else None; print('ORG 前腕 画素',m.sum(),g.sum()); q,(b0,b1,c0,c1),w=fill(a,g); a[b0:b1,c0:c1][w]=np.clip(np.round(q[w]),0,255)
    for y0_,y1_,x0_,x1_ in [(436,448,1623,1648),(453,463,1639,1652)]:      # 板が落としていた影の焼き込み(背中の箱)
        h=np.zeros(a.shape[:2],bool); h[y0_:y1_,x0_:x1_]=True; q,(b0,b1,c0,c1),w=fill(a,h); a[b0:b1,c0:c1][w]=np.clip(np.round(q[w]),0,255)
    if z is not None: print('塗り分けの区分 前',Counter(z[g].tolist())); z[y0-4:y1+4,x0-4:x1+4][g[y0-4:y1+4,x0-4:x1+4]&(z[y0-4:y1+4,x0-4:x1+4]!=0)]=1; Image.fromarray(z).save(out+'/zone_org.png')
    f=io.BytesIO(); Image.fromarray(a).save(f,'JPEG',quality=95,subsampling=0); d=f.getvalue(); Image.fromarray(a).save(out+'/org_atlas.png'); v['byteOffset']=len(B)+(-len(B)%4); B+=b'\0'*(-len(B)%4)+d; v['byteLength']=len(d); drop(j,['torso__Chest__Metal']); save(*pack(j,B),out+'/orange_r06.glb')
    # クアッド2体: 紋章と丸の白い面は、まわりの板の色へ。番号と文字は、絵のますを下地の色で塗る
    for f,cells in [('QUAD',[]),('QUAD_TYPE2',[(0,256,208,392),(208,256,416,392),(416,256,624,328)])]:
        j,B=load(f'{src}/quad_gate/{f}.glb'); im,v,o=image(j,B); rgb=np.asarray(im.convert('RGB')).astype(int)
        for i,n,k,p,A,I,W in prims(j,B):
            if not n.startswith(('T_Emblem','T_Disc')): continue
            u=A['TEXCOORD_0'][I].mean(1); c=rgb[(u[:,1]*1024).astype(int),(u[:,0]*1024).astype(int)]; q=comps(A['POSITION'],I); m=np.isin(q,np.unique(q[c.min(1)>222])); print(f,n,'白い板',len(np.unique(q[m])),'枚',m.sum()); assert m.sum()<70; keep(j,B,p,~m)
        if cells:
            b=np.asarray(im).copy()
            for x0,y0,x1,y1 in cells: b[y0:y1,x0:x1][b[y0:y1,x0:x1]!=b[y0+4,x0+4]]=b[y0+4,x0+4]
            q=Image.fromarray(b,'P'); q.putpalette(im.getpalette()); e=io.BytesIO(); q.save(e,'PNG',optimize=True); d=e.getvalue(); assert len(d)<=v['byteLength']; B[o:o+len(d)]=d; B[o+len(d):o+v['byteLength']]=b'\0'*(v['byteLength']-len(d)); v['byteLength']=len(d); q.convert('RGB').save(out+'/'+f+'_atlas.png')
        save(j,B,f'{out}/{f}.glb')

"""モノリスの胸の前の板に、点検口のふたの形の細い溝を1本足す。帯は共通の溝の塗りが、影と縁の光を付けて彫って見せる。 python s13_groove.py 元.glb 出力.glb [幅mm]"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from rm2 import *; from cast import make
W_=float(sys.argv[3]) if len(sys.argv)>3 else 7.   # 8.6未満は細い線。本編の sera_groove_width.gd が読み込む時に11mmへそろえる
PATH=[(-50,178),(-42,74),(-30,58),(30,58),(42,74),(50,178)]      # 横mm、板の上の縁からの距離mm(下の縁まで届かせる)
LIFT=.8; u=lambda v:v/(np.linalg.norm(v)+1e-12)
def add(j,B,X,comp,typ):
    B+=b'\0'*(-len(B)%4); o=len(B); d=X.tobytes(); B+=d; j['bufferViews'].append({'buffer':0,'byteOffset':o,'byteLength':len(d)}); a={'bufferView':len(j['bufferViews'])-1,'componentType':comp,'count':len(X) if typ!='SCALAR' else X.size,'type':typ}
    if typ=='VEC3': a['min'],a['max']=X.min(0).tolist(),X.max(0).tolist()
    j['accessors'].append(a); return len(j['accessors'])-1
j,B=load(sys.argv[1])
for i,n,k,p,A,I,_ in prims(j,B):
    if n!='torso__Chest__Armor': continue
    P=A['POSITION'].astype(float)*1000; N=A['NORMAL'].astype(float); U0=A['TEXCOORD_0']; f=make(P,I,np.ones(len(I),bool),(0,0,1))
    # 板の真ん中を上から下へたどり、上の縁からの距離 -> 高さ の表を作る
    ys=np.arange(362.5,120,-.5); h=[f((0,y,0),900) for y in ys]; L=[(0.,363.)]; q0=np.array([0,363.,-271.])
    for y,z in zip(ys,h):
        if z is None or abs(z[0][2]-q0[2])>4: break
        L.append((L[-1][0]+np.linalg.norm(z[0]-q0),y)); q0=z[0]
    L=np.array(L); print('板の長さ(mm)',L[-1].round(1)); Y=lambda s:np.interp(s,L[:,0],L[:,1]); end=L[-1][0]
    fn=np.cross(P[I[:,1]]-P[I[:,0]],P[I[:,2]]-P[I[:,0]]); fn*=np.where((fn*N[I].mean(1)).sum(1)<0,-1,1)[:,None]
    def low(x):                                  # 白い縁の下の端(その下の黒い面取りへは回り込ませない)
        z=80.
        while fn[f((x,Y(z),0),900)[1]][1]>0: z+=.2
        return z-.3
    c=[np.array([x,min(s,low(x))],float) for x,s in PATH]
    def hit(x,s): r=f((x,Y(s),0),900); t=I[r[1]]; return r[0],u(r[2]@N[t]),r[2]@U0[t]
    rows=[]
    for a_,b_ in zip(c,c[1:]): m=max(round(np.linalg.norm(b_-a_)/6),1); rows+=[(a_+(b_-a_)*z/m,z>0) for z in range(m)]
    rows.append((c[-1],False)); row=[]
    for z,(x,free) in enumerate(rows):
        d0=u(x-rows[z-1][0]) if z else u(rows[1][0]-x); d1=u(rows[z+1][0]-x) if z<len(rows)-1 else d0; t=u(d0+d1); nr=np.array([-t[1],t[0]]); hh=W_/2/(d0@t); e=[]
        for v in(1,0,-1):
            q=x+nr*hh*v; q[1]=min(q[1],low(q[0])); r=hit(*q); e.append((r[0]+r[1]*LIFT,r[1],r[2]))
        row.append((e,free))
    G=lambda r:np.array([z[0] for z in r[0]]); keep_=[0]; s=0
    while s<len(row)-1:
        nx=s+1
        for q in range(s+2,len(row)):
            if not row[q-1][1] or any(np.linalg.norm(np.cross(G(row[m])-G(row[s]),G(row[q])-G(row[s])),axis=1).max()/np.linalg.norm(G(row[q])-G(row[s]),axis=1).min()>.2 for m in range(s+1,q)): break
            nx=q
        keep_.append(nx); s=nx
    V=[];NN=[];Q0=[];Q1=[];T=[]
    for ra,rb in zip(keep_,keep_[1:]):
        a_,b_=row[ra][0],row[rb][0]
        for q in(0,1):
            g=[a_[q],a_[q+1],b_[q+1],b_[q]]; uv=np.array([z[2] for z in g]); uv=uv if np.ptp(uv,0).max()<.12 else np.repeat(uv[:1],4,0); o=len(P)+len(V)
            for z,m,w in zip(g,(q,q+1,q+1,q),uv): V.append(z[0]); NN.append(z[1]); Q0.append(w); Q1.append((1.,1.004+.496*m))
            for x,y,z in((0,1,2),(0,2,3)):
                k_=np.cross(V[o+y-len(P)]-V[o+x-len(P)],V[o+z-len(P)]-V[o+x-len(P)]); T.append([o+x,o+y,o+z] if k_@NN[o-len(P)]>0 else [o+x,o+z,o+y])
    F=np.float32; at=p['attributes']
    for nm,old,new,ty in(('POSITION',P/1000,np.array(V)/1000,'VEC3'),('NORMAL',N,np.array(NN),'VEC3'),('TEXCOORD_0',U0,np.array(Q0),'VEC2'),('TEXCOORD_1',A['TEXCOORD_1'],np.array(Q1),'VEC2')): at[nm]=add(j,B,np.concatenate([old,new]).astype(F),5126,ty)
    p['indices']=add(j,B,np.concatenate([I.reshape(-1),np.array(T).reshape(-1)]).astype(np.uint16),5123,'SCALAR'); print('足した三角形',len(T))
j,B=pack(j,B); save(j,B,sys.argv[2])

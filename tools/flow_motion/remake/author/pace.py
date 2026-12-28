"""緩急を測る: 溜めの静けさ、体(胸)と剣の動き出しの差、振りの長さ、当たりの後に剣と体が止まる時刻。pace.py pkl 技"""
import pickle as pk,sys,numpy as np,flow
D=pk.load(open(sys.argv[1],'rb'))
for n in sys.argv[2:]:
    r,i,c=D[n][:3]; f=flow.CL[n][1]; h=f['hits'][0]; e=f['cancel']; d=np.array([q['d'] for q in i]); v=np.degrees(np.arccos(np.clip((d[1:]*d[:-1]).sum(1),-1,1))); C=np.degrees(np.unwrap(np.radians(c['C'][:,0]))); w=np.abs(np.diff(C)); W=np.abs(np.diff(np.degrees(np.unwrap(np.radians(c['W'][:,0])))))
    pk_=v[h-12:h+12].argmax()+h-12; hot=np.where(v[h-20:e]>v[pk_]/3)[0]+h-20; still=[t for t in range(8,h-2) if v[t]<1 and w[t]<1]
    dn=np.cumsum(v[h-20:h+20]); 
    a=[next((t for t in range(h-16,h) if x[t]>x[h-16:h+8].max()*.25),0) for x in (W,w,v)]; b=[next((t for t in range(h+3,e) if x[t:t+3].max()<1),e) for x in (v,w)]
    print(f'{n}: 溜めで静止 {len(still)/60:.2f}秒 | 動き出し 腰{a[0]-h} 胸{a[1]-h} 剣{a[2]-h}コマ | 振り(山の1/3より速い間) {(hot[-1]-hot[0]+1)/60:.2f}秒 山{v[pk_]:.0f}度/コマ | 剣が止まる 当たりから{(b[0]-h)/60:.2f}秒 体{(b[1]-h)/60:.2f}秒 | 止め {(e-b[0])/60:.2f}秒')

import numpy as np,glob
Z=[np.load(p) for p in glob.glob('m/seen_*.npz')]; U=[np.load(p) for p in glob.glob('m/sun*.npz')]; T={}
for k in sorted({k for z in Z for k in z.files}):
    a=sum(z[k] for z in Z if k in z.files)>0; b=a|(sum((u[k] for u in U if k in u.files),np.zeros(len(a),int))>0)
    kind=k.split('|')[0]; T[kind]=T.get(kind,np.zeros(3,int))+[len(a),a.sum(),b.sum()]
    if kind in('yard','prop'):
        if kind=='prop' and b.sum()<30: print('全部残す',k,len(a),b.sum()); continue
        b.astype('u1').tofile('m/keep/'+k.replace('/','_').replace('|','_'))
    if len(a)>14000: print(k,len(a),a.sum(),b.sum())
print(T)

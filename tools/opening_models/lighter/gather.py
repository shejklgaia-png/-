import numpy as np,sys,json,glob,os
from concurrent.futures import ProcessPoolExecutor as X
F=864*1536*3
V=[12, 15, 17, 19, 21, 23, 25, 28, 30, 32, 34, 36, 38, 40, 42, 44, 46, 48, 50, 52, 54, 56, 58, 60, 62, 64, 65, 67, 69, 71, 73, 75, 77, 79, 81, 83, 85, 86, 88, 90, 92, 94, 96, 98, 100, 101, 103, 105, 107, 109, 111, 113, 115, 117, 118, 120, 122, 124, 126, 128, 130, 132, 133, 135, 137, 139, 141, 143, 145, 146, 148, 150, 152, 154, 156, 158, 160, 161, 163, 165, 167, 169, 171, 172, 174, 176, 178, 180, 182, 184, 186, 187, 189, 191, 193, 195, 197, 199, 201, 202, 204, 206, 208, 210, 212, 214, 216, 217, 219, 221, 223, 225, 227, 229, 231, 233, 234, 236, 238, 240, 242, 244, 246, 248, 250, 251, 253, 255]
L=np.full(256,0,np.int32)
for k in range(256):
    if k>=V[0]-1:L[k]=int(np.argmin([abs(k-z) for z in V]))
def one(p):
    f=open(p,'rb');acc=np.zeros(1<<21,np.int32)
    while True:
        b=f.read(F)
        if len(b)<F:break
        a=np.frombuffer(b,np.uint8).reshape(-1,3); q=L[a]; acc+=np.bincount(q[:,0]|q[:,1]<<7|q[:,2]<<14,minlength=1<<21)>0
    return acc
m=sys.argv[1]
with X(4) as x: R=sum(x.map(one,sorted(glob.glob(f'/dev/shm/see_{m}_*.raw'))))
T=json.load(open(f'm/see_{m}.json'));out={}
for kind,name,at in T:
    s=[R[int(a)+1:int(a)+1+int(n)] for a,n in at]; k=kind+'|'+name
    out[k]=out[k]+np.concatenate(s) if k in out else np.concatenate(s)
np.savez_compressed(f'm/seen_{m}.npz',**out)
for k,v in out.items(): print(k,len(v),(v>0).sum(),(v>1).sum(),(v>3).sum())

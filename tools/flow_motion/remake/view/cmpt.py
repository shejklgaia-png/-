import sys,numpy as np; from view import table
A,CA=table(sys.argv[1]); B,CB=table(sys.argv[2]); print(A.shape,B.shape,{k for k in CA if CA[k]!=CB.get(k)})
if A.shape==B.shape:
    d=np.abs(A.astype(int)-B); print('違う行',(d.max(1)>0).sum(),'関節の最大差',d[:,:76].max()/32767*57.3*2,'度 腰',d[:,76:79].max(),'他',d[:,79:].max(0))
    for k,c in CA.items():
        q=d[c['start']:c['start']+c['total']+1]; 
        if q[:,:76].max()>40: print(k,q[:,:76].max()/32767*114.6,q[:,:76].max(1).argmax())

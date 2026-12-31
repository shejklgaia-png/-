import numpy as np
def make(P,I,sel,D):
    """sel の三角形へ、向き D に線を飛ばす。 返り値の関数: 点 -> (場所, 重み付きの向き用の (三角形, 重み))"""
    T=P[I[sel]].astype(float); idx=np.where(sel)[0]; a=T[:,0]; e1=T[:,1]-a; e2=T[:,2]-a; D=np.asarray(D,float); h=np.cross(D,e2); det=(e1*h).sum(1)
    def f(q,start=300.):
        o=np.asarray(q,float)-D*start; s=o-a; 
        with np.errstate(all='ignore'):
            u=(s*h).sum(1)/det; k=np.cross(s,e1); v=(k@D)/det; t=(e2*k).sum(1)/det
        ok=(np.abs(det)>1e-9)&(u>-1e-6)&(v>-1e-6)&(u+v<1+1e-6)&(t>0)
        if not ok.any(): return None
        i=np.where(ok)[0][np.argmin(t[ok])]; return o+D*t[i],idx[i],np.array([1-u[i]-v[i],u[i],v[i]])
    return f

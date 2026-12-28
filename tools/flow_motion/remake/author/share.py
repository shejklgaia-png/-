"""切り上げの後半を共通にする: 一番きれいな FLOW_U_K の動きへ、なめらかに乗り換える"""
import pickle as pk,numpy as np,flow
from scipy.spatial.transform import Rotation as R
def share(D,src='FLOW_U_K',to=dict(FLOW_U_V=-14,FLOW_U_SL=-14,FLOW_U_SR=6,FLOW_U_U=6),w=14):
    rs,is_,cs=D[src]; hs=flow.CL[src][1]['hits'][0]
    for n,a in to.items():
        r,i,c=D[n]; r=r.copy(); i=list(i); h=flow.CL[n][1]['hits'][0]; m0=0
        for t in range(h+a,len(r)):
            s=t-h+hs
            if s>=len(rs): break
            u=min(1,(t-h-a+1)/w); u=u*u*(3-2*u); A=r[t,:76].reshape(19,4)/32767.; B=rs[s,:76].reshape(19,4)/32767.; dif=np.degrees(2*np.arccos(np.clip(np.abs((A*B).sum(1)),0,1)))
            if t==h+a: print(n,'乗り換え時の差 最大%.0f度'%dif.max())
            z=2000*np.pi; r2=rs[s,76:].astype(float); r2[11]+=z*np.round((r[t,87]-r2[11])/z)
            B=B*np.where((A*B).sum(1)<0,-1,1)[:,None]; q=A*(1-u)+B*u; q/=np.linalg.norm(q,axis=1)[:,None]; r[t,:76]=np.round(q*32767).reshape(-1); r[t,76:]=np.round(r[t,76:]*(1-u)+r2*u)
            if u>=1: i[t]=is_[s]
        D[n]=(r,i,c)
    return D
def easein(D,T0=16):
    """技の出だし: 止まった姿勢から急に全速で動かず、なめらかに加速する(当たるコマは変えない)"""
    for n in D:
        if not flow.CL[n][1].get('src'): continue
        h=(flow.CL[n][1]['hits'] or [40])[0]; T=min(T0,h-9); r,i,c=D[n]; r0=r.copy(); r=r.copy(); i0=list(i); i=list(i)
        for t in range(1,T):
            u=t/T; s=T*(2*u*u-u**3); a=int(s); f=s-a; A=r0[a,:76].reshape(19,4)/32767.; B=r0[a+1,:76].reshape(19,4)/32767.; B=B*np.where((A*B).sum(1)<0,-1,1)[:,None]
            q=A*(1-f)+B*f; q/=np.linalg.norm(q,axis=1)[:,None]; r[t,:76]=np.round(q*32767).reshape(-1); r[t,76:]=np.round(r0[a,76:]*(1-f)+r0[a+1,76:].astype(float)*f); i[t]=i0[int(round(s))]
        D[n]=(r,i,c)
    return D
def joins(D,w=14):
    """技の出だしを、前の技の最後の姿勢にぴったり合わせ、差を w コマかけて消す"""
    Q=lambda x:x[:76].reshape(19,4)/32767.; z=2000*np.pi; REF={n:D[n][0].copy() for n in D}
    def fix(n,want,at,sgn):
        r,i,c=D[n]; r=r.copy(); src=r.copy(); w_=want.astype(float).copy(); w_[87]-=z*np.round((w_[87]-src[at,87])/z)
        dq=R.from_quat(Q(want))*R.from_quat(Q(src[at])).inv(); dp=w_[76:]-src[at,76:]
        for k in range(w):
            t=at+sgn*k
            if not 0<=t<len(r): break
            u=k/w; u=1-u*u*u*(u*(6*u-15)+10); q=(R.from_rotvec(dq.as_rotvec()*u)*R.from_quat(Q(src[t]))).as_quat(); q*=np.where((q*Q(src[t])).sum(1)<0,-1,1)[:,None]
            r[t,:76]=np.round(q*32767).reshape(-1); r[t,76:]=np.round(src[t,76:]+dp*u)
        D[n]=(r,i,c)
    def both(n,want,at):   # 途中の1コマを合わせ、前後になじませる
        r0=D[n][0].copy(); fix(n,want,at,-1); a=D[n][0].copy(); D[n]=(r0,)+tuple(D[n][1:]); fix(n,want,at,1); b=D[n][0]; b[:at+1]=a[:at+1]; D[n]=(b,)+tuple(D[n][1:])
    for n in D:   # 溜めへの入りは、どれも同じ溜めの姿勢で終わる
        if n.startswith('FLOW_V_') or n=='GHEAVY_3':
            at=flow.CL[n][1]['cancel']; fix(n,REF['FLOW_H' if n[0]=='F' else 'GHEAVY_H'][0],at,-1); r=D[n][0]
            if n[0]=='F': r[at+1:]=r[at]
            else: both(n,REF['GHEAVY_H'][0],at)
        if flow.CL[n][1].get('derive'): both(n,REF[flow.CL[n][1]['frm'][0]][flow.CL[flow.CL[n][1]['frm'][0]][1]['cancel']],flow.CL[n][1]['cancel'])   # 回り込みの終わりは、前の段の終わりと同じ姿勢
        if n[0]=='G': fix(n,flow._F0[flow.GST['idle']],flow.CL[n][1]['total'],-1)   # 戻りの最後は、ヘヴィの構え
    fix('GHEAVY_1',flow._F0[flow.GST['approach']],0,1)
    for n in D:
        f=flow.CL[n][1]['frm']
        if n in ('FLOW_1','FLOW_H','GHEAVY_1','GHEAVY_H'): continue
        p='FLOW_H' if n in ('FLOW_A','FLOW_M') else 'GHEAVY_H' if n in ('GHEAVY_A','GHEAVY_M') else f[0]; at=0 if n in ('FLOW_A','GHEAVY_A') else flow.CL[p][1]['cancel']; fix(n,REF[p][at],0,1)
    return D
if __name__=='__main__':
    D=pk.load(open('../out/r24.pkl','rb'))
    for g,src,a in (('U','U',3),('SR','SL',3),('SL','SL',2)): D=share(D,f'FLOW_{g}_{src}',{f'FLOW_{g}_{p}':a for p in ('K','V','U','SR','SL') if p!=src})
    D=joins(easein(D)); pk.dump(D,open('../out/r24s.pkl','wb')); import resid
    for n in D:
        if n[5] in 'US': print(n,resid.resid(n,*D[n]))
    flow.report({n:v for n,v in D.items() if n[5] in 'US'})

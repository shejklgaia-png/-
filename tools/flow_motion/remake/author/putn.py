"""解いた技を、つなぎ目をぴったり合わせてから試しの場所の表へ入れる: putn.py 出力.gd 名前.pkl …   (元の表は gbase。袈裟斬りは r2)"""
import re,sys,os,json,gzip,base64,numpy as np,pickle as pk
from scipy.spatial.transform import Rotation as R
Q=lambda x:x[:76].reshape(19,4)/32767.; Z=2000*np.pi
def deg(a,b): return np.degrees(2*np.arccos(np.clip(np.abs((Q(a.astype(float))*Q(b.astype(float))).sum(1)),0,1)))
def fix(r,want,at=0,w=14):
    """at コマ目を want の姿勢にぴったり合わせ、差を w コマかけて消す"""
    src=r.copy(); r=r.copy(); w_=want.astype(float).copy(); w_[87]-=Z*np.round((w_[87]-src[at,87])/Z); dq=R.from_quat(Q(want.astype(float)))*R.from_quat(Q(src[at].astype(float))).inv(); dp=w_[76:]-src[at,76:]
    for k in range(w):
        t=at+k; u=k/w; u=1-u*u*u*(u*(6*u-15)+10); q=(R.from_rotvec(dq.as_rotvec()*u)*R.from_quat(Q(src[t].astype(float)))).as_quat(); q*=np.where((q*Q(src[t].astype(float))).sum(1)<0,-1,1)[:,None]
        r[t,:76]=np.round(q*32767).reshape(-1); r[t,76:]=np.round(src[t,76:]+dp*u)
    return r
def gather(ps):
    D={'FLOW_1':pk.load(open('../out/r2.pkl','rb'))['FLOW_1'][:3]}
    for p in ps:
        for n,v in pk.load(open(f'../out/{p}.pkl','rb')).items(): D[n]=v[:3]
    for n in list(D):   # 前の技ちがい: 終わりの形と戻りは、了承済みの K の版とぴったり同じにする
        m=re.match(r'(FLOW_(?:U|SR|SL|V)_)(V|U|SR|SL)$',n)
        if m and m[1]+'K' in D:
            K=np.asarray(D[m[1]+'K'][0]); ck=len(K)-81; r,i,c=D[n]; r=np.asarray(r).copy(); cn=len(r)-81; d0=deg(r[cn],K[ck]).max(); w=16; r[:cn+1]=fix(r[:cn+1][::-1],K[ck],0,w)[::-1]; r[cn:]=K[ck:]
            for x in range(max(0,cn-w),cn+1): r[x,87]=r[x,87]
            D[n]=(r,i,c); print(n,'終わりを K にそろえた 差%.1f度'%d0,'その間の1コマの最大 %.0f度'%max(deg(r[x],r[x+1]).max() for x in range(cn-w,cn)))
    return D
def hold(r):
    """握る強さを、手が柄のそばに来てから効くようにする(3cmで全部、W0 mで0)。遠いうちから効くと、ゲームが腕を無理に柄へ寄せて前腕がはね回る"""
    from nh import _pose
    W0=float(os.environ.get('W0','.22')); r=np.asarray(r).astype(float).copy(); w=lambda d:(lambda u:u*u*(3-2*u))(float(np.clip((W0-d)/(W0-.03),0,1)))
    for x in range(len(r)):
        if r[x,83]>=1000 and r[x,86]<=0: continue
        _,P,Q_,B,g=_pose(r[x]); f=lambda s_,z:B.inv().apply(P['Hand_'+s_]+Q_['Hand_'+s_].apply([z,-.058,0])-g)
        if r[x,86]>0: r[x,86]=max(1,round(1000*(1-w(np.linalg.norm(f('R',.168))))))
        else: r[x,83]=round(1000*w(np.linalg.norm(f('L',-.168)-[0,0,(r[x,80]-r[x,81])/1000])))
    return r
def main(out,ps):
    D=gather(ps); t=open('../gbase/assets/arms/poses.gd').read(); a=np.frombuffer(gzip.decompress(base64.b64decode(re.search(r'const FRAMES = "([^"]+)"',t)[1])),'<i2').reshape(-1,96).copy()
    J={m[1]:json.loads(m[2]) for m in re.finditer(r'^    "(\w+)": (\{"start".*\}),?$',t,re.M) if m[1] in D}
    for n,(r,i,c) in D.items():
        r=np.asarray(r); j=J[n]
        if n!='FLOW_1' and j['from']:
            f=j['from'][0]
            if f in D: w=np.asarray(D[f][0][J[f]['cancel']]); print(n,'前の技',f,'とのつなぎ目の差 %.1f度'%deg(w,r[0]).max(),end=' → '); r=fix(r,w); print('%.1f度'%deg(w,r[0]).max(),'出だし20コマの1コマの最大 %.0f度'%max(deg(r[k],r[k+1]).max() for k in range(20)))
        r=hold(r) if os.environ.get('HOLD','1')=='1' else r
        assert len(r)==j['total']+1,(n,len(r),j['total']); a[j['start']:j['start']+len(r)]=r
        L=j['length']; st=[round(float(i[h]['g'][1]+c['d'][h][1]*1.0),3) for h in j['hits']]; low=round(float(r[:L,79].min())/1000,3)
        old=re.search(r'^    "%s": (\{"start".*\}),?$'%n,t,re.M)[0]; new=re.sub(r'"strike": \[[^\]]*\]','"strike": '+json.dumps(st or j['strike']),old,count=1); new=re.sub(r'"low": [0-9.]+','"low": '+str(low),new,count=1); assert t.count(old)==1; t=t.replace(old,new); print(n,'入れた 当たりの高さ',j['strike'],'→',st,'足',j['low'],'→',low)
    t=re.sub(r'const FRAMES = "[^"]+"',lambda m:'const FRAMES = "'+base64.b64encode(gzip.compress(a.astype('<i2').tobytes(),9,mtime=0)).decode()+'"',t)
    tmp=out+'.new'; open(tmp,'w').write(t); os.replace(tmp,out)   # 置き換え(元のファイルとつながっていても、もう片方は変わらない)
if __name__=='__main__': main(sys.argv[1],sys.argv[2:])

"""ret.py 肩を入れた表.gd assets/arms/poses.gd 出力.gd 元の表.gd
戻りを表で作る: 了承済みの大きい剣の戻り(FLOW_A・FLOW_1 の、振った道を逆にたどって正面の高い所を通し、右手が握り直す動き)を、ノーマルの構えへつなぐ。
腰と脚は今のゲームの混ぜ方のまま(行の終わり→行0)。ここで作るのは、腹から上と剣だけ"""
from lib import *
def arms_table(path):
    t=open(path).read(); F=np.frombuffer(gzip.decompress(base64.b64decode(re.search(r'const FRAMES = "([^"]+)"',t)[1])),'<i2').reshape(-1,96).astype(float)
    return F,{m[1]:json.loads(m[2]) for m in re.finditer(r'^    "(\w+)": (\{"start".*\}),?$',t,re.M)}
SG=R.from_matrix(np.array([[0,-1,0],[-1,0,0],[0,0,-1.]]).T); SGo=np.array([0,0,-.04])
smooth=lambda a,b,x:(lambda u:u*u*(3-2*u))(np.clip((x-a)/(b-a),0,1))
def flow_pose(f,ST):
    rot={b:R.from_quat(f[k*4:k*4+4]) for k,b in enumerate(J)}; P,Q=fk(rot,f[76:79]/32767.); st=R.from_quat(f[92:96])
    if f[86]>0: B=Q['Hand_L']*st.inv()*R.from_euler('z',-f[87]/1000); g=P['Hand_L']+Q['Hand_L'].apply(GL)-B.apply([0,0,(f[80]-f[81])/1000])
    else: B=Q['Hand_R']*st; g=P['Hand_R']+Q['Hand_R'].apply(GR)
    return rot,P,Q,B*SG,g+B.apply(np.array([0,0,f[80]/1000])+SGo)
def lerpq(a,b,u): return R.from_rotvec((b*a.inv()).as_rotvec()*u)*a
def build(N,A,last,clip,G,HOLD,TOTAL,n,ease=(.17,.91),blend=(20,42),sh=(0,26),join=12,grab=None):
    """N: ノーマルの表 A:(F,C) last: 振り抜きの最後の行 clip: 戻りの手本 G:[(作る行, 手本の行)] n: 作る行の数。返り値=足す行"""
    F,C=A; base=C[clip]['start']; rots,sos,P0,Q0,S0,o0=N.pose(last); r0,_,Pz,Qz,Sz,oz=N.pose(0); f0,fe=N.F[last],N.F[0]; out=[]
    UP=[b for b in J if not b.startswith(('Waist','Thigh','LowerLeg','Foot'))]; g_=np.array(G,float)
    def src(x):
        a=int(np.floor(x)); u=x-a; p,q=flow_pose(F[base+a],None),flow_pose(F[base+min(a+1,C[clip]['total'])],None)
        w={b:lerpq(p[2][b],q[2][b],u) for b in J}; pos={b:p[1][b]*(1-u)+q[1][b]*u for b in J}; return w,pos,lerpq(p[3],q[3],u),p[4]*(1-u)+q[4]*u,F[base+a][86]*(1-u)+F[base+min(a+1,C[clip]['total'])][86]*u
    from scipy.interpolate import PchipInterpolator as PI
    gx=PI(g_[:,0],g_[:,1]); s0=src(gx(0)); sz=src(gx(n))
    def local(w): return {b:w[PAR[b]].inv()*w[b] for b in UP if b!='Torso'}
    L0,Lz=local(s0[0]),local(sz[0]); Ln={b:Q0[PAR[b]].inv()*Q0[b] for b in UP if b!='Torso'}; Lr={b:Qz[PAR[b]].inv()*Qz[b] for b in UP if b!='Torso'}
    rR=lambda q,S,o,p:(q['Hand_R'].inv()*S,q['Hand_R'].inv().apply(o-p['Hand_R']))
    rL=lambda q,S,o,p:(S.inv()*q['Hand_L'],S.inv().apply(p['Hand_L']-o))
    for t in range(1,n+1):
        s=ease[0]+(ease[1]-ease[0])*t/n; w_=smooth(ease[0],ease[1],s) if True else 0
        a=1-SM(t/join); z=SM((t-blend[0])/(blend[1]-blend[0]))
        w,pos,S,o,lh=src(float(gx(t))); W=lerpq(rots['Waist'],r0['Waist'],w_); row=np.zeros(89); row[86:89]=f0[86:89]*(1-w_)+fe[86:89]*w_
        # 腹と胸は世界での向きで、始めと終わりの差を足す
        dq=lambda now,e0,e1,sr0,srz:R.from_rotvec((e0*sr0.inv()).as_rotvec()*a)*R.from_rotvec((e1*srz.inv()).as_rotvec()*z)*now
        T=dq(w['Torso'],Q0['Torso'],Qz['Torso'],s0[0]['Torso'],sz[0]['Torso']); Cq=dq(w['Chest'],Q0['Chest'],Qz['Chest'],s0[0]['Chest'],sz[0]['Chest'])
        rot={b:r0[b] for b in J}; rot['Waist']=W; rot['Torso']=W.inv()*T; rot['Chest']=T.inv()*Cq
        for b in ('Thigh_L','LowerLeg_L','Foot_L','Thigh_R','LowerLeg_R','Foot_R'): rot[b]=lerpq(rots[b],r0[b],w_)
        now=local(w)
        for b in UP:
            if b in ('Torso','Chest'): continue
            rot[b]=now[b]*R.from_rotvec((L0[b].inv()*Ln[b]).as_rotvec()*a)*R.from_rotvec((Lz[b].inv()*Lr[b]).as_rotvec()*z)
        k=1-smooth(sh[0],sh[1],t); so={x:np.array(sos[x])*k for x in 'LR'}
        P,Q=fk(rot,row[86:89]/32767.,so)
        # 剣: 左手だけの間は左手から、右手が握った後は右手から決める。始めと終わりの握りの差を足す
        lq,lp=rL(w,S,o,pos); lq0,lp0=rL(s0[0],s0[2],s0[3],s0[1]); a0,b0=rL(Q0,S0,o0,P0); lqz,lpz=rL(sz[0],sz[2],sz[3],sz[1]); a1,b1=rL(Qz,Sz,oz,Pz)
        lq=R.from_rotvec((a0*lq0.inv()).as_rotvec()*a)*R.from_rotvec((a1*lqz.inv()).as_rotvec()*z)*lq; lp=lp+(b0-lp0)*a+(b1-lpz)*z
        if lh>0:
            S2=Q['Hand_L']*lq.inv(); o2=P['Hand_L']-S2.apply(lp); m=1-smooth(0,1000,lh)
            if m>0: # 右手が握り直す間
                pass
        else:
            q,p=rR(w,S,o,pos); q0,p0=rR(sz[0],sz[2],sz[3],sz[1]); q1,p1=rR(Qz,Sz,oz,Pz); q=R.from_rotvec((q1*q0.inv()).as_rotvec()*z)*q; p=p+(p1-p0)*z
            S2=Q['Hand_R']*q; o2=P['Hand_R']+Q['Hand_R'].apply(p)
            miss=reach(rot,P,Q,'L',o2+S2.apply(lp),S2*lq); P,Q=fk(rot,row[86:89]/32767.,so)
        out.append((row,rot,so,S2,o2,lh))
    return out
def append(N,out,last,s0rel=None):
    N.F=np.concatenate([N.F,N.F[last:last+1]]); N.G=np.concatenate([N.G,N.G[last:last+1]]); N.off.append(N.off[last])
    s=len(N.F); N.F=np.concatenate([N.F,np.zeros((len(out),89))]); N.G=np.concatenate([N.G,np.zeros((len(out),9))]); N.G[s:,3:6]=GL*N.ONE
    for i,(row,rot,so,S,o,lh) in enumerate(out):
        N.F[s+i]=row; N.F[s+i,:80]=N.F[s+i-1,:80]; N.put(s+i,rot,so,S,o); N.off.append(1.0 if lh<=0 or s0rel is None else s0rel(lh))
    for i in range(len(out)): # 左手の握る点を、終わりへ向けて構えの行の値へ
        z=SM((i+1-(len(out)-18))/18); N.G[s+i,3:9]=N.G[s+i,3:9]*(1-z)+N.G[0,3:9]*z
    return s
def direct(N,last,n,ease=(.0,1.),sh=(0,20),take=(3,20),bow=(0,0,0)):
    """2段目の後: 剣はもう右側にある。腕と胸を構えまでまっすぐ運び、離していた左手を柄へ戻す"""
    rots,sos,P0,Q0,S0,o0=N.pose(last); r0,_,Pz,Qz,Sz,oz=N.pose(0); f0,fe=N.F[last],N.F[0]; out=[]
    gr=lambda Q,S,P,o:(Q['Hand_R'].inv()*S,Q['Hand_R'].inv().apply(o-P['Hand_R'])); q0,p0=gr(Q0,S0,P0,o0); q1,p1=gr(Qz,Sz,Pz,oz)
    lq,lp=Sz.inv()*Qz['Hand_L'],Sz.inv().apply(Pz['Hand_L']-oz)
    for t in range(1,n+1):
        u=SM(t/n); w_=smooth(0,1,t/n); row=np.zeros(89); row[86:89]=f0[86:89]*(1-w_)+fe[86:89]*w_
        rot={b:lerpq(rots[b],r0[b],w_ if b.startswith(('Waist','Thigh','LowerLeg','Foot')) else u) for b in J}
        k=1-smooth(sh[0],sh[1],t); so={x:np.array(sos[x])*k for x in 'LR'}; P,Q=fk(rot,row[86:89]/32767.,so)
        # 剣の向きと柄の場所を体から見てまっすぐ運び、右手をそこへ届かせる(手首だけを回すと、剣先が下を向いて足を払う)
        S=Q['Waist']*lerpq(Q0['Waist'].inv()*S0,Qz['Waist'].inv()*Sz,u); o=P['Waist']+Q['Waist'].apply(Q0['Waist'].inv().apply(o0-P0['Waist'])*(1-u)+Qz['Waist'].inv().apply(oz-Pz['Waist'])*u+np.array(bow)*np.sin(np.pi*u))
        q=lerpq(q0,q1,u); H=S*q.inv(); reach(rot,P,Q,'R',o-H.apply(p0*(1-u)+p1*u),H); P,Q=fk(rot,row[86:89]/32767.,so); S=Q['Hand_R']*q; o=P['Hand_R']+Q['Hand_R'].apply(p0*(1-u)+p1*u); m=SM((t-take[0])/(take[1]-take[0]))
        if m>0:
            T=P['Hand_L']*(1-m)+(o+S.apply(lp))*m; reach(rot,P,Q,'L',T,lerpq(Q['Hand_L'],S*lq,m))
        out.append((row,rot,so,S,o,1000*(1-m)))
    return out
if __name__=='__main__':
    import sys,os
    BOW=json.loads(os.environ.get('BOW','[0.2,-0.1,0]')); TAKE=json.loads(os.environ.get('TAKE','[12,30]'))
    N=Normal(sys.argv[1]); N0=Normal(sys.argv[4]); N.F[0]=N0.F[0]; N.G[0]=N0.G[0]; A=arms_table(sys.argv[2])
    # 2段目の振り抜きで左手を離す所。2コマで離すと、腕の長い機体でひじが裏返って見えるので、少しずつ離す
    for i,o in ((62,.85),(63,.6),(64,.35),(65,.15),(66,.04)): N.off[i]=o
    first=[]; count=[]
    for last,out in ((28,build(N,A,28,'FLOW_1',[(0,68),(5,74),(34,104),(39,108)],None,None,39,blend=(18,38))),(67,direct(N,67,32,bow=BOW,take=TAKE)),(148,build(N,A,148,'FLOW_A',[(0,60),(5,66),(39,103),(44,106)],None,None,44))):
        first.append(append(N,out,last,lambda lh:1-lh/1000 if last==67 else 1.0)-1); count.append(len(out))
    N.t=re.sub(r'const OFFHAND = ','# 戻りの表(腹から上と剣だけを使う)。段ごとの始まりの行と、進む行の数。tools/flow_motion/remake/shoulder/ で作る\nconst RETURN_ROW = %s\nconst RETURN_ROWS = %s\nconst OFFHAND = '%(first,count),N.t,count=1)
    N.save(sys.argv[3]); print('足した行',first,count,len(N.F))

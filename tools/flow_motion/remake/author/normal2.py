"""ノーマル3段: 了承済みの動き(基本の振り FLOW_1・横なぎ GHEAVY_2・溜め GHEAVY_3・溜め斬り FLOW_A)を、今のノーマルの時計に合わせてつなぎ、assets/wr05 の表の形へ直す。
  normal2.py ゲームのフォルダ    行0は構え(元のまま)、行1からが動き。1行=60分の1秒"""
import sys,re,base64,json,numpy as np,pickle as pk; import nh; from nh import *; from nh import retime,_pose,rel,mixrel,regrip; from putn import fix,deg,hold
OUT=sys.argv[1]; ONE=16384.
SG=R.from_matrix(np.array([[0,-1,0],[-1,0,0],[0,0,-1.]]).T); SGo=np.array([0,0,-.04]); GR_,GL_=np.array([.168,-.058,0]),np.array([-.168,-.058,0])
old=open('../gbase/assets/wr05/poses.gd').read(); g=lambda s,k:np.frombuffer(base64.b64decode(re.search(r'const %s = "([^"]+)"'%k,s)[1]),'<i2')
F=g(old,'FRAMES').reshape(-1,89).astype(float); G=g(old,'GRASPS').reshape(-1,9).astype(float); HM=eval(re.search(r'const HEIGHT_MM = (\[.*?\])',old)[1])
W=pk.load(open('../out/w_heavy.pkl','rb')); F1=pk.load(open('../out/r2.pkl','rb'))['FLOW_1'][:3]; FA=pk.load(open('../out/ok/w_a.pkl','rb'))['FLOW_A'][:3]
def seg(v,pts,hit=None):
    nh.HK_=(hit,) if hit else (); n=len(v[0])-1; r,_,_=retime((np.asarray(v[0])[:pts[-1][1]+1],v[1][:pts[-1][1]+1],{'d':np.asarray(v[2]['d'])[:pts[-1][1]+1],'e':np.asarray(v[2]['e'])[:pts[-1][1]+1]}),pts); return r
# 1段目: 当たり19・終わり27 / 2段目: 27〜66(当たり60) / 3段目: 66〜147(当たり133。操作を受け付けるのは137、残りの10コマは戻りの止めの間に見せる)
A=seg(F1,[(0,0),(8,14),(10,33),(19,42),(27,50)],19)
B=seg(W['GHEAVY_2'],[(0,0),(18,19),(24,37),(33,46),(39,52)],33); C1=seg(W['GHEAVY_3'],[(0,0),(32,32),(50,44)]); C2=seg(FA,[(0,0),(17,17),(31,31)],17)
r=A
def join(a,b,w):
    b=np.asarray(b,float).copy(); print('つなぎ目の差 %.0f度'%deg(a[-1],b[0]).max(),end=' '); s=[rel(q) for q in b]; ra=rel(a[-1]); c=fix(b,a[-1],0,w); c=np.asarray(c)
    if a[-1][83]>900 and b[0][83]>900: c=np.array([regrip(c[x],mixrel(s[x],s[0],ra,1-(lambda u:u*u*u*(u*(6*u-15)+10))(x/w))) if x<w else c[x] for x in range(len(c))])
    return np.concatenate([a,c[1:]])
r=join(r,B,14); r=join(r,C1,14); r=join(r,C2,8); n=len(r); assert n==148,n
# 始め: ノーマルの構え(行0)から。剣の向きと左手も一緒に混ぜる
row=np.zeros(96); row[:76]=F[0,:76]; row[76:79]=F[0,86:89]; rot={b:R.from_quat(F[0,j*4:j*4+4]) for j,b in enumerate(J)}; P0,Q0=fk(rot,F[0,86:89]/32767.); S0=Q0['Hand_R']*R.from_quat(F[0,76:80]); o0=P0['Hand_R']+Q0['Hand_R'].apply(G[0,:3]/32767.)
Bn=S0*SG.inv(); gn=o0-Bn.apply(SGo); z=Bn.inv().apply(gn-(P0['Hand_R']+Q0['Hand_R'].apply(GR_))); print('構えの握り 剣から見たずれ',z.round(3))
def sword(rw):
    """剣(絵)の世界での向きと原点"""
    _,P,Q,B_,g_=_pose(rw); return P,Q,B_*SG,g_+B_.apply(np.array([0,0,rw[80]/1000])+SGo)
def rs(P,Q,S,o): return Q['Hand_R'].inv()*S,Q['Hand_R'].inv().apply(o-P['Hand_R'])
def rl(P,Q,S,o): return S.inv()*Q['Hand_L'],S.inv().apply(P['Hand_L']-o)
w0=12; want=np.zeros(96); want[:76]=row[:76]; want[76:79]=row[76:79]; want[79:]=r[0][79:]; src=r.copy(); r=fix(r,want,0,w0).astype(float)
q0,p0=rs(P0,Q0,S0,o0); l0,lp0=rl(P0,Q0,S0,o0); out=np.zeros((n,89)); gr=np.zeros((n,9)); off=[1.]; H=hold(r)
for t in range(n):
    u=max(0,1-t/w0); u=u*u*u*(u*(6*u-15)+10); P,Q,S,o=sword(src[t]); q,p=rs(P,Q,S,o); l,lp=rl(P,Q,S,o); rw=r[t].copy()
    rot={b:R.from_quat(rw[j*4:j*4+4]) for j,b in enumerate(J)}; P,Q=fk(rot,rw[76:79]/32767.)
    if u>0:
        q=R.from_rotvec((q0*q.inv()).as_rotvec()*u)*q; p=p+(p0-p)*u; l=R.from_rotvec((l0*l.inv()).as_rotvec()*u)*l; lp=lp+(lp0-lp)*u; S=Q['Hand_R']*q; o=P['Hand_R']+Q['Hand_R'].apply(p)
        # 左手を剣へ付け直す
        import nh as N; keep=N._pose; B_=S*SG.inv(); g_=o-B_.apply(np.array([0,0,rw[80]/1000])+SGo); N._pose=lambda x:(rot,P,Q,B_,g_); rw=regrip(rw,(B_.inv().apply(S.apply(lp)+o-g_),B_.inv()*(S*l))); N._pose=keep; rot={b:R.from_quat(rw[j*4:j*4+4]) for j,b in enumerate(J)}; P,Q=fk(rot,rw[76:79]/32767.)
    else: P,Q,S,o=sword(rw); q,p=rs(P,Q,S,o)
    out[t,:76]=rw[:76]; out[t,76:80]=q.as_quat()*32767; out[t,86:89]=rw[76:79]; gr[t,:3]=p*ONE; gr[t,3:6]=GL_*ONE; gr[t,6:9]=S.inv().apply(P['Hand_L']+Q['Hand_L'].apply(GL_)-o)*ONE; off.append(1. if H[t,83]>=999 else round(H[t,83]/1000,3)); r[t]=rw
for t in range(1,n):
    for j in range(20):
        if out[t,j*4:j*4+4]@out[t-1,j*4:j*4+4]<0: out[t,j*4:j*4+4]*=-1
sm=lambda t,a_,b_:(lambda u:u*u*(3-2*u))(min(1,max(0,(t-a_)/(b_-a_))))
for t in range(n): r[t,79]+=120*sm(t,18,23)*(1-sm(t,28,40))+130*sm(t,133,138)   # 当たりの後、腕の短い機体でも剣先が床に入らない高さへ浮く
g0=G[0]/32767.*ONE; allr=np.concatenate([F[:1],out]); allg=np.concatenate([g0[None],gr]); assert np.abs(allg).max()<32767; hs=[HM[0]]+[int(round(max(0,x))) for x in r[:,79]]
b64=lambda a:base64.b64encode(np.round(a).astype('<i2').tobytes()).decode(); t=re.sub(r'^# .*\n# .*\n','# ノーマル3段: 構え1行 + 148行(60分の1秒ごと)。tools/flow_motion/remake/author/normal2.py で作る。\n# 3段目は、当たりの4コマ後から戻りに入り、残りの振り抜き(139〜148行)は戻りの止めの間に見せる(sera_wr05.gd の FOLLOW_ROWS)。\n',old,count=1,flags=re.M)
for k,v in (('START',[1,28,67]),('END',[28,67,n]),('HIT',[20,61,134]),('FOLLOW',[28,67,138]),('HEIGHT_MM',hs)): t,c=re.subn(r'const %s = \[.*?\]'%k,'const %s = %s'%(k,v),t); assert c==1,k
for k,v in (('FRAMES',allr),('GRASPS',allg)): t=re.sub(r'const %s = "[^"]+"'%k,lambda m:'const %s = "%s"'%(k,b64(v)),t)
t=t.replace('const GRASP_STRIDE = 18\n','const GRASP_STRIDE = 18\n# GRASPS の1mの大きさ。手を離して振り抜く間は1mを超えるので、32767より小さくしている\nconst GRASP_ONE = 16384.0\n# 左手が柄を握る強さ(行ごと)。0の間は左手を剣へ寄せない\nconst OFFHAND = %s\n'%json.dumps(off)); open(OUT+'/assets/wr05/poses.gd','w').write(t)
pk.dump(r,open('../out/w_normal.pkl','wb')); print('行',len(allr),'1コマの最大',sorted([(round(deg(allr[x,:80].reshape(-1,4)[:19].reshape(-1),allr[x+1,:80].reshape(-1,4)[:19].reshape(-1)).max()),x) for x in range(1,n)])[-6:])

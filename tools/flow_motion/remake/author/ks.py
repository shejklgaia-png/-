"""残りの技の決めポーズを、条件を付けて探す: ks.py 種類 回数 [種]。種類は SPEC の名前"""
from kp import *
def meas(r,i):
    g=gaps(r); o=palm.rowinfo(r); L,Rr=o['L'],o['R']; D=np.array(i['d']); A=lambda a,b:np.degrees(np.arccos(np.clip(a@b/np.linalg.norm(a)/np.linalg.norm(b),-1,1)))
    P_,Q_,B_,g_=view.world(np.asarray(r,float)); lh=P_['Hand_L']+Q_['Hand_L'].apply(M.GL); ax=(lh-g_)-(-B_.as_matrix()[:,2])*((lh-g_)@(-B_.as_matrix()[:,2]))
    f=Q_['Chest'].inv().apply(P_['Hand_R']+Q_['Hand_R'].apply(M.GR)-P_['Chest'])
    return dict(core=min(g[b] for b in ('Waist','Torso','Chest')),head=min(g['Head'],g['Neck']),th=min(g['Thigh_L'],g['Thigh_R']),cr=max(cross(r,'Forearm_R'),cross(r,'UpperArm_R')),cl=max(cross(r,'Forearm_L'),cross(r,'UpperArm_L')),
      br=Rr['bend'],bl=L['bend'],wr=A(Rr['f'],Rr['x']),wl=A(L['f'],L['x']),fr=A(Rr['f'],D),ln=A(Rr['f'],g_-B_.as_matrix()[:,2]*1.88-P_['Hand_R']),om=i['om'],sh=i['shift'],off=np.linalg.norm(ax),fa=np.degrees(np.arctan2(f[0],-f[2])),az=np.degrees(np.arctan2(D[0],-D[2])),el=np.degrees(np.arcsin(D[1])))
hi=lambda x,a,w=1.:w*max(0,x-a); lo=lambda x,a,w=1.:w*max(0,a-x)
base=lambda q:lo(q['core'],3,4)+lo(q['head'],4,3)+lo(q['th'],4,2)+hi(q['cr'],0,3)+hi(q['cl'],0,3)+hi(q['om'],2,3)
def s_hit(q): return base(q)+hi(q['br'],5,4)+hi(q['ln'],10,3)+lo(q['bl'],100,.35)+hi(q['wl'],90,.6)+hi(q['wr'],85,.6)+hi(abs(q['fa']),35,.4)+hi(q['sh'],.05,200)-.3*min(q['core'],8)
def s_wind(q): return base(q)+hi(q['wl'],90,.4)+hi(q['wr'],80,.4)+hi(q['sh'],.02,250)+lo(q['bl'],15,.8)-.4*min(q['core'],6)
def s_free(q): return base(q)+hi(q['wr'],70,.4)+hi(q['sh'],.02,250)-.4*min(q['core'],8)
MID=dict(u=[40,90,130,(180,-22),(-130,-16)],r=[40,90,130,(170,12),(130,4)],c=[40,90,130,(180,10),(-130,-10)])
TH_=dict(u=-45,r=135,s=225,c=56)
# 名前:(採点, 変える数字の 中心と幅, 作り方)
s_out=s_out2=None
s_r4=lambda q:s_hit(q)+hi(abs(q['el']),6,1.5)+hi(abs(q['az']),12,1)
SPEC=dict(
 u1=(s_hit,dict(cy=(45,45),cx=(8,22),cz=(0,35),LG=(.26,.14),oa=(90,180),od=(9,3),wy=(20,25),da=(6,12),de=(-3,9),wz=(0,16),th=(-40,7)),lambda v:hit2(v['th'],(v['wy'],-10,v['wz']),(.04,-.08),(v['cy'],v['cx'],v['cz']),v['LG'],LUN,v['oa'],v['od'],ph=(v['da'],v['de']))),
 r1=(s_hit,dict(cy=(15,35),cx=(-12,16),cz=(10,30),LG=(.26,.14),oa=(90,180),od=(8,4),wy=(-6,14),ph=(10,10),az=(205,100)),lambda v:hit2(135,(v['wy'],-24,v['cz']*.6),(.06,-.09),(v['cy'],v['cx'],v['cz']),v['LG'],MF(AIR_R),v['oa'],v['od'],ph=v['ph'],az=v['az'])),
 h1=(s_r4,dict(cy=(15,35),cx=(-12,16),cz=(10,30),LG=(.26,.14),oa=(90,180),od=(8,4),wy=(-6,14),ph=(10,10),az=(205,100)),lambda v:hit2(155,(v['wy'],-24,v['cz']*.6),(.06,-.09),(v['cy'],v['cx'],v['cz']),v['LG'],MF(AIR_R),v['oa'],v['od'],ph=v['ph'],az=v['az'])),
 r4=(s_r4,dict(cy=(15,35),cx=(-5,18),cz=(-5,30),LG=(.26,.14),oa=(90,180),od=(8,4),wy=(-6,14),ph=(10,10),az=(205,100)),lambda v:hit2(210,(v['wy'],-14,v['cz']*.6),(.14,-.06),(v['cy'],v['cx'],v['cz']),v['LG'],LUN,v['oa'],v['od'],ph=v['ph'],az=v['az'])),
 c2=(s_hit,dict(cy=(-5,14),cx=(-16,12),cz=(-26,12),LG=(.40,.02),oa=(90,60),od=(9,3),wy=(8,8)),lambda v:hit2(56,(v['wy'],-32,v['cz']*.8),(.06,-.14),(v['cy'],v['cx'],v['cz']),v['LG'],AIR_R,v['oa'],v['od'])),
 u0=(s_wind,dict(cy=(-160,16),cx=(-20,10),cz=(8,6),gx=(.14,.10),gy=(.12,.12),gz=(-.42,.07),LG=(.33,.07),daz=(-98,10),de=(-11,4)),lambda v:hold2(MID['u']+[(v['daz'],v['de'])],-45,(-94,-34,3),(-.02,.02),(v['cy'],v['cx'],v['cz']),(v['gx'],v['gy'],v['gz']),v['LG'],LOW)),
 r0=(s_wind,dict(cy=(145,30),cx=(4,12),cz=(-4,8),gx=(-.02,.16),gy=(.24,.16),gz=(-.42,.08),LG=(.20,.10),daz=(104,16),de=(2,5),az=(205,100)),lambda v:hold2(MID['r']+[(v['daz'],v['de'])],135,(94,-2,-3),(.17,.10),(v['cy'],v['cx'],v['cz']),(v['gx'],v['gy'],v['gz']),v['LG'],MF(AIR_R),az=v['az'])),
 c0=(s_wind,dict(cy=(-118,18),cx=(12,10),cz=(10,8),gx=(.34,.10),gy=(.36,.10),gz=(-.36,.10),LG=(.34,.07),daz=(-95,10),de=(-16,8)),lambda v:hold2(MID['c']+[(v['daz'],v['de'])],56,(-72,-6,5),(.10,.10),(v['cy'],v['cx'],v['cz']),(v['gx'],v['gy'],v['gz']),v['LG'],FT(-46,-.42,-.52))),
 c1=(s_wind,dict(cy=(-134,14),cx=(14,8),cz=(8,8),gx=(.26,.10),gy=(.40,.12),gz=(-.34,.08),LG=(.34,.07),daz=(-160,14),de=(16,8)),lambda v:hold2([40,90,130,(v['daz'],v['de'])],56,(-76,2,4),(.20,.13),(v['cy'],v['cx'],v['cz']),(v['gx'],v['gy'],v['gz']),v['LG'],AIR_R)),
 r3=(lambda q:s_out(q),dict(cy=(5,30),cx=(-22,12),cz=(0,14),gx=(-.02,.16),gy=(.10,.16),gz=(-.46,.08),da=(-140,14),de=(-17,3)),lambda v:hold2([40,90,(v['da'],v['de'])],210,(v['cy']*.5-14,-30,0),(.28,-.02),(v['cy'],v['cx'],v['cz']),(v['gx'],v['gy'],v['gz']),.2,FOLD,HL=0.)),
 s3=(lambda q:s_out2(q),dict(cy=(-45,25),cx=(-20,12),cz=(0,14),gx=(.32,.10),gy=(.05,.16),gz=(-.46,.08),LG=(.32,.08),da=(140,14),de=(-17,3)),lambda v:hold2([40,90,(v['da'],v['de'])],-32,(v['cy']*.5+10,-30,0),(.28,-.02),(v['cy'],v['cx'],v['cz']),(v['gx'],v['gy'],v['gz']),v['LG'],MF(FOLD))))
s_out=lambda q:s_free(q)+hi(q['br'],45,.5)
s_out2=lambda q:s_wind(q)-lo(q['bl'],15,.8)+hi(q['br'],40,.6)
def ev(a):
    k,v=a
    try: r,i=SPEC[k][2](v); q=meas(r,i); return SPEC[k][0](q),v,q,r,i
    except Exception as e: return 1e9,v,{},None,None
def find(k,n,seed=0):
    S=SPEC[k][1]; g=np.random.default_rng(seed); best=[]; draw=lambda c,w:{x:float(np.clip(c[x]+g.uniform(-1,1)*S[x][1]*w,S[x][0]-S[x][1],S[x][0]+S[x][1])) for x in S}
    pool=[draw({x:S[x][0] for x in S},1.) for _ in range(n)]
    for w in (.35,.15,None):
        best=sorted(best+[ev((k,v)) for v in pool],key=lambda q:q[0])[:4]
        if w: pool=[draw(b[1],w) for b in best for _ in range(max(1,n//8))]
    return best[0]
def fj(a): return a[0],find(*a)
if __name__=='__main__':
    n=int(sys.argv[2]); jobs=[(k,n,s) for k in sys.argv[1].split(',') for s in range(int(sys.argv[3]) if len(sys.argv)>3 else 2)]; o={}
    for k,b in pmap(fj,jobs):
        print(k,'%.0f'%b[0],{x:round(y,2) for x,y in b[1].items()}); info(k,b[3],b[4])
        if k not in o or b[0]<o[k][0]: o[k]=b
    p='../out/kf/found.pkl'; d=pk.load(open(p,'rb')) if os.path.exists(p) else {}
    for k,b in o.items():
        if k not in d or b[0]<d[k][0] or 'force' in sys.argv: d[k]=b
    pk.dump(d,open(p,'wb'))

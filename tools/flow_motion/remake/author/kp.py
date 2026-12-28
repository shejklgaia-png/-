"""残りの技の決めポーズ。斬る面の傾き th を変えて、基本の振りと同じ持ち方で解く。
面: 45=右上→左下 -45=右下→左上 135=左上→右下 225=左下→右上"""
from path5 import *
def tan_(p,th): a,b=V(*PLN(p+.5,th)),V(*PLN(p-.5,th)); d=V(*PLN(p,th)); t=b-a; return unit(t-d*(t@d))
def edge(ds,th):
    """当たり(面の上の4度)から、刃先の向きの並び ds をたどった時の、刃の向き"""
    return carry([PLN(4,th)]+[x if isinstance(x,tuple) else PLN(x,th) for x in ds],tan_(4,th))
def hold2(ds,th,W,w,C,g,LG,feet,line=0.,HR=1.,HL=1.,az=205):
    """両手(HR/HLで片手)。握り g=胸から見た位置"""
    e=edge(ds,th); d=ds[-1] if isinstance(ds[-1],tuple) else PLN(ds[-1],th); return one((W,w,C,g,d,feet),e,SL=TS,line=line,az=np.radians(az),LG=LG,HR=HR,H=HL)
def hit2(th,W,w,C,LG,feet,oa=90,od=11,ph=4,az=205):
    d=ph if isinstance(ph,tuple) else PLN(ph,th); e=edge([ph],th); C_=R.from_euler('YXZ',C,degrees=True); M.OFF=off(d,e,oa,od)
    try: return one((W,w,C,grab(C_,unit(V(*d)*1.88+M.OFF),V(*d),e,TS),d,feet),e,SL=TS,line=1.,az=np.radians(az),LG=LG)
    finally: M.OFF=np.zeros(3)
def endL(ds,th,W,w,C,feet,up=.17,side=-.17,ext=.985):
    """左手だけで持ち、左腕と刃を1本にして止める"""
    e=edge(ds,th); d=ds[-1]; D=V(*d); p=(W,w,C,(0,0,0),d,feet); return one((W,w,C,handL(p,e,0.,TS,ext=ext,lift=tuple(e*up+np.cross(D,e)*side)),d,feet),e,SL=TS,LG=0.,HR=0.,LL=1.)
def endR(ds,th,W,w,C,feet,oa=60,od=11):
    """右手だけで持ち、右腕と刃を1本にして止める"""
    e=edge(ds,th); d=ds[-1]; C_=R.from_euler('YXZ',C,degrees=True); M.OFF=off(d,e,oa,od)
    try: return one((W,w,C,grab(C_,unit(V(*d)*1.88+M.OFF),V(*d),e,TS),d,feet),e,SL=TS,line=1.,LG=.36,H=0.)
    finally: M.OFF=np.zeros(3)
def info(n,r,i):
    g=gaps(r); o=palm.rowinfo(r); L,Rr=o['L'],o['R']; D=np.array(i['d']); A=lambda a,b:np.degrees(np.arccos(np.clip(a@b,-1,1)))
    print('%-6s'%n,'右ひじ%3.0f 前腕と刃%3.0f 手首%3.0f | 左ひじ%3.0f 刃%3.0f 手首%3.0f'%(Rr['bend'],A(Rr['f'],D),A(Rr['f'],Rr['x']),L['bend'],A(L['f'],D),A(L['f'],L['x'])),'| すき間 腰%.0f 腹%.0f 胸%.0f 首%.0f 頭%.0f もも%.0f/%.0f'%tuple(g[b] for b in ('Waist','Torso','Chest','Neck','Head','Thigh_L','Thigh_R')),'| 柄が通る 右%d 左%d'%(max(cross(r,'Forearm_R'),cross(r,'UpperArm_R')),max(cross(r,'Forearm_L'),cross(r,'UpperArm_L'))),'傾け%.0f ずれ%.2f'%(i['om'],i['shift']),'刃先',tuple(int(round(float(x))) for x in (np.degrees(np.arctan2(D[0],-D[2])),np.degrees(np.arcsin(D[1])))),'握り87=%d'%r[87])

MF=lambda f:tuple((-x,y,z) for x,y,z in (f[1],f[0]))
U_HI=((-.22,-.52,.10),(.24,-.46,.42)); LOW=((-.26,-.40,-.36),(.26,-.34,.46))
POSES=dict(
 u0=lambda:hold2([40,90,130,(180,-22),(-130,-16),(-98,-12)],-45,(-92,-34,3),(-.04,.02),(-158,-24,8),(.14,.12,-.42),.34,LOW),
 u1=lambda:hit2(-45,(6,-20,0),(.04,-.08),(-8,-4,8),.36,LUN),
 u2=lambda:endL([-30,-60,(-100,40),(-138,36)],-45,(66,8,0),(.30,.06),(82,14,-6),STR),
 r0=lambda:hold2([40,90,130,(170,12),(130,4),(94,1)],135,(96,-2,-3),(.17,.10),(150,8,-6),(-.02,.28,-.40),.24,MF(AIR_R)),
 r1=lambda:hit2(135,(-6,-24,20),(.06,-.09),(16,-10,22),.36,MF(AIR_R)),
 r2=lambda:endR([-30,-60,(75,-32)],135,(-47,-34,0),(.03,-.14),(-56,-29,13),MF(AIR_L)),
 r3=lambda:hold2([40,90,(-150,-18)],225,(0,-30,0),(.30,-.02),(20,-24,0),(-.02,.12,-.44),.2,FOLD,HL=0.),
 r4=lambda:hit2(225,(-6,-14,0),(.14,-.06),(14,-4,-8),.36,LUN),
 r5=lambda:endR([-30,-60,(100,40),(138,36)],225,(-66,8,0),(.30,.06),(-86,14,6),STR,oa=60),
 c0=lambda:hold2([40,90,130,(180,10),(-130,-10),(-96,-21)],56,(-72,-6,5),(.10,.10),(-116,14,12),(.34,.34,-.33),.38,FT(-46,-.42,-.52)),
 c1=lambda:hold2([40,90,130,(-170,20)],56,(-76,2,4),(.20,.13),(-134,16,12),(.24,.42,-.32),.38,AIR_R),
 c2=lambda:hit2(56,(8,-32,-16),(.06,-.14),(-5,-20,-24),.41,AIR_R),
 c3=lambda:endL([-30,-60,(-100,-40),(-150,-18)],56,(86,-42,0),(-.02,-.24),(106,-42,-22),AIR_L))
def go(k): r,i=POSES[k](); return k,r,i
if __name__=='__main__':
    cells=[]; ks=sys.argv[2:] or list(POSES)
    for k,r,i in pmap(go,ks): info(k,r,i); cells+=[view.label(view.draw(r,c,300,dist=6.2),k+' '+c) for c in ('game','left','top','front')]
    view.sheet(cells,8,sys.argv[1])

"""合格した設計票 R05 から原本(全Quad)を作り、モデスタ入力JSONを書く。寸法の正本は設計票。"""
# R01 を作ったときの版。設計票R05用
import json,sys,math,hashlib,os
from quadlib import *
H=os.path.dirname(os.path.abspath(__file__))
raw=open(os.path.join(H,'design_sheet_r05.json'),'rb').read(); D=json.loads(raw)
assert hashlib.sha256(raw).hexdigest()=='f9ab1cc4fd958dbdf9955181eb07de495afb7dec69641edac7973b9a9a3e094d'
K=D['units']['K_m_per_U']; U={u['id']:u for u in D['units_of_structure']}
def rotm(m,rot):                                  # R=Ry*Rx*Rz (設計軸)
    x,y,z=rot if isinstance(rot,list) else (rot,0,0); return m.rz(z).rx(x).ry(y)
def euler(rot):                                   # Blender の XYZ オイラー角へ
    x,y,z=rot if isinstance(rot,list) else (rot,0,0)
    c=[rotm(Mesh([v],[]),rot).v[0] for v in ([1,0,0],[0,0,-1],[0,1,0])]   # Blender X,Y,Z 軸の行き先(設計軸)
    M=[[c[j][0] for j in range(3)],[-c[j][2] for j in range(3)],[c[j][1] for j in range(3)]]
    return [round(math.degrees(a),6) for a in (math.atan2(M[2][1],M[2][2]),-math.asin(max(-1,min(1,M[2][0]))),math.atan2(M[1][0],M[0][0]))]
# ---- 骨。値は [親, 親ローカル位置, X回転] ----
W={};PV={}
for n,p in D['pivots'].items():
    if n[0]=='_': continue
    par,pos,rot=p[:3]; local=len(p)>3
    PV[n]=[par,[0,0,0] if par is None else pos if local else sub(pos,W[par]),rot]; W[n]=pos if not local else W[par]
def gunpt(p): return add(rotm(Mesh([p],[]),PV['Gun_L'][2]).v[0],W['Gun_L'])
HI=U['hose']['gun_port_local']             # 砲の受け口
HP=[p for p in U['hose']['path_world'] if isinstance(p,list)]+[gunpt([HI[0],HI[1],HI[2]-.16]),gunpt(HI)]
HP=catmull(HP,15)
for i in range(15): PV[f'Hose_L_{i:02d}']=['Elbow_L',sub(mul(add(HP[i],HP[i+1]),.5),W['Elbow_L']),0]; W[f'Hose_L_{i:02d}']=mul(add(HP[i],HP[i+1]),.5)
SA,SB=U['body_strut']['ends']
for n,o in (('Strut_A_L',SA),('Strut_B_L',SA),('Strut_C_L',SB)): PV[n]=['Body',list(o),0]; W[n]=list(o)
P=[]                                             # (骨, 名前, 材質, メッシュ[骨ローカル])
def A(bone,name,mat,m,world=True,both=False):
    """world: Body座標で書いた形を骨ローカルへ直す(回転0の骨だけ)"""
    if world and bone in W: m=m.at(*mul(W[bone],-1))
    P.append((bone,name,mat,m))
    if both or bone.endswith('_L') or '_L_' in bone: P.append((bone.replace('_L','_R'),name.replace('_L','_R') if not both else name+'_R',mat,m.mirror()))
B=lambda n,mat,m,both=False: A('Body',n,mat,m,both=both)
G=lambda n,mat,m: A('Gun_L',n,mat,m,world=False)
X=lambda m: m.ry(90)                              # Z軸の回転体を +X 向きへ
Y=lambda m: m.rx(-90)
def hull(rows): return loft(flatten([[[wb,yb,z],[w,yl,z],[w,yu,z],[wt,yt,z],[-wt,yt,z],[-w,yu,z],[-w,yl,z],[-wb,yb,z]] for z,wt,yt,w,yu,yl,wb,yb in rows]))
def wing(S,axis):                                 # S:[span,z後,z前,厚] 八点の翼断面
    R=[]
    for s,a,b,t in S:
        c=b-a; r=[(a,-t*.2),(a+c*.22,-t/2),(a+c*.72,-t/2),(b,-t*.18),(b,t*.18),(a+c*.72,t/2),(a+c*.22,t/2),(a,t*.2)]
        R.append([[q,s,z] if axis=='y' else [s,q,z] for z,q in r])
    return loft(R)
# ---- 胴体 ----
HS=D['hull_sections']
B('tail_cone','armor_dark',hull(HS['tail_cone'])); B('tail_boom','armor',hull(HS['tail_boom'])); B('main','armor',hull(HS['main'])); B('front','armor',hull(HS['front']))
B('tail_joint','armor_dark',hull([[-1.03,.21,.375,.355,.16,-.275,.225,-.47],[-.95,.22,.40,.375,.18,-.285,.235,-.475]]))
B('tail_rib','armor_dark',hull([[-1.92,.12,.185,.185,.085,-.18,.12,-.285],[-1.85,.125,.19,.192,.09,-.183,.125,-.29]]))
B('tail_cap','armor_light',box(.2,.05,.62,.02,fw=1.35).rx(-9).at(0,.265,-1.38))
B('tail_flank','armor_light',box(.05,.13,.5,.015).ry(-10.5).at(.235,-.04,-1.36),True)
# 肩装甲・頬装甲
B('shoulder_block','armor_dark',box(.24,.68,1.06,.05).at(.48,-.12,-.13),True)
B('shoulder_block_plate','armor',box(.05,.2,.30,.02).at(.6,-.24,.22),True)
B('cheek','armor',loft(flatten([[[x,y,z] for x,y in ((.36,-.36),(o-.05,-.40),(o,-.34),(o,-.13),(o-.05,-.07),(.36,-.05))] for z,o in ((.40,.64),(.43,.66),(.95,.66),(1.0,.645))]+[[[.31,-.35,1.2],[.44,-.38,1.2],[.465,-.34,1.2],[.465,-.2,1.2],[.44,-.15,1.2],[.31,-.14,1.2]]],.03)),True)
B('cheek_back','frame',box(.2,.44,.1,.03).at(.52,-.2,.38),True)
B('jaw','armor_dark',box(.09,.12,.4,.02).ry(-19).at(.33,-.37,1.38),True)
B('brow','armor_light',beam([.425,.05,.72],[.265,-.075,1.62],.10,.07,.02),True)
B('door','armor',box(.04,.3,.24,.015).rz(12).at(.525,.27,.18),True)
B('hatch','armor_light',box(.03,.12,.13,.012).rz(28).at(.45,.47,.16),True)
B('hip','armor_dark',box(.05,.26,.3,.02).ry(-23).at(.44,-.06,-.80),True)
# 背のカウル
B('cowl_low','armor',box(.62,.16,1.12,.045,fw=.9).at(0,.665,-.16)); B('cowl_mid','armor_dark',box(.46,.11,.98,.035,fw=.9).at(0,.735,-.14)); B('cowl_top','armor',box(.34,.08,.54,.028).at(0,.78,-.02))
B('cowl_nose','armor_light',box(.4,.11,.24,.03,fh=.6,fy=-.02).rx(12).at(0,.70,.42)); B('cowl_side','frame',box(.14,.11,.34,.03).at(.24,.72,.1),True)
B('spine','armor_dark',box(.26,.16,.36,.04,fw=1.2).rx(-24).at(0,.52,-.80))
# 機首
B('nose_block','armor',box(.40,.33,.2,.055,fw=.92,fh=.94).at(0,-.28,1.75)); B('nose_ring','armor_dark',box(.35,.29,.16,.06,fw=.88,fh=.88).at(0,-.275,1.87)); B('nose_tip','armor_light',box(.25,.21,.10,.045,fw=.82,fh=.85).at(0,-.275,1.965)); B('nose_eye','frame',box(.13,.06,.03,.012).at(0,-.295,2.01))
B('nose_hood','armor',beam([0,-.085,1.52],[0,-.165,1.90],.36,.12,.04,fw=.72,fh=.7)); B('nose_hood2','armor_light',beam([0,-.03,1.60],[0,-.10,1.84],.20,.06,.02,fw=.7))
B('nose_side','armor_dark',box(.07,.2,.22,.02).ry(-14).at(.2,-.29,1.66),True); B('nose_under','frame',box(.18,.07,.16,.02).at(0,-.44,1.72))
# 底面
B('belly_main','armor_dark',box(.42,.05,.92,.02).at(0,-.495,-.1)); B('belly_panel','armor',box(.24,.05,.3,.015).at(0,-.52,.02)); B('belly_front','armor_dark',box(.34,.05,.52,.02,fw=.8).at(0,-.505,.78)); B('belly_grille','frame',box(.24,.04,.24,.012).at(0,-.53,.74))
for i in range(3): B(f'belly_slat{i}','armor_light',box(.18,.03,.035,.008).at(0,-.55,.67+.07*i))
B('belly_rear','armor_dark',box(.26,.05,.5,.02).rx(8).at(0,-.45,-.82)); B('belly_blade','frame',box(.07,.16,.16,.02).at(0,-.545,-1.05)); B('belly_foot','frame',box(.12,.03,.2,.01).at(0,-.60,-1.05)); B('belly_lug','frame',box(.08,.07,.13,.02).at(0,-.34,-1.72)); B('belly_lug2','frame',box(.07,.06,.09,.02).at(0,-.415,-1.36))
# ---- キャノピー ----
CR=[[[wb,yb,z],[wm,ym,z],[wt,yt,z],[-wt,yt,z],[-wm,ym,z],[-wb,yb,z]] for z,wt,yt,wm,ym,wb,yb in D['canopy_sections']['rows']]
CR=flatten(CR,.045)
yt,yb=CR[0][2][1],CR[0][0][1]
for p in CR[0]: p[2]=.42+.12*(yt-p[1])/(yt-yb)
B('canopy_rear','armor',loft([[[p[0]*1.05,p[1]+.012*(1 if p[1]>.4 else -1),.37] for p in CR[0]],[[p[0]*1.05,p[1]+.012*(1 if p[1]>.4 else -1),p[2]-.004] for p in CR[0]]]))
for s in range(3): B(f'glass{s}','glass_light' if s==1 else 'glass',loft([CR[s],CR[s+1]]))
def F(n,a,b,w=.045):                              # 中心軸から外側へ少し浮かせる
    B('cframe_'+n,'armor',beam(a,b,w,.05,.012))
for s,r in enumerate(CR):
    if s==2: continue
    for i in range(5): F(f'arch{s}_{i}',r[i],r[i+1],.06 if s!=1 else .05)
for s in range(3):
    for i in (0,2,3,5): F(f'rail{s}_{i}',CR[s][i],CR[s+1][i],.045 if i in(2,3) else .06)
# ---- エンジン ----
ex,ey=U['engine']['center']; E=lambda n,mat,m: B('engine_'+n,mat,m.scale(1.12,1.12,1).at(ex,ey,0),True)
E('exhaust','frame',lathe([[.09,-1.17],[.095,-1.27],[.13,-1.27],[.15,-1.24],[.15,-1.08]],12,.5)); E('rear','armor_dark',lathe([[.15,-1.16],[.185,-1.13],[.198,-1.04]],12,.5)); E('band','sand',lathe([[.19,-1.05],[.21,-1.04],[.21,-.90],[.19,-.89]],12,.5))
E('body','armor',lathe([[.185,-.90],[.205,-.88],[.205,-.53],[.19,-.51]],12,.5)); E('front','armor_light',lathe([[.19,-.52],[.215,-.50],[.215,-.24],[.17,-.19]],12,.5)); E('neck','frame',lathe([[.15,-.24],[.15,-.1]],12,.5))
E('lip','armor_dark',torus([[.118,-.12],[.118,-.03],[.13,-.018],[.152,-.02],[.168,-.04],[.168,-.11],[.15,-.125]][:6],12)); E('lip_ring','sand',torus([[.123,-.03],[.127,-.006],[.146,-.002],[.153,-.012],[.153,-.03],[.14,-.04]],12))
for k,z in (('f',-.075),('r',-1.185)):
    E('disc_'+k,'bore',cyl(.122 if k=='f' else .1,.012,12,.003).at(0,0,z+(-.01 if k=='f' else .01)))
    for i in range(6): E(f'fan_{k}{i}','steel',box(.045,.075 if k=='f' else .06,.014,.004).ry(28).at(0,.07 if k=='f' else .055,0).rz(60*i).at(0,0,z+(.01 if k=='f' else -.012)))
    E('hub_'+k,'armor_light',cyl(.032,.05,8,.01).at(0,0,z+(.02 if k=='f' else -.02)))
E('pylon','armor_dark',box(.26,.2,.56,.04).at(-.17,-.05,-.52)); E('fin','armor_dark',box(.12,.05,.3,.015).at(0,.205,-.34)); E('lug','frame',box(.09,.06,.1,.015).at(0,.215,-.1).at(0,-.03,-.1))
# ---- 尾部 ----
B('fin','armor',wing([[.02,-2.67,-2.18,.13],[.45,-2.85,-2.44,.115],[.80,-2.99,-2.66,.10]],'y')); B('fin_panel','armor_dark',wing([[.12,-2.60,-2.40,.145],[.62,-2.81,-2.66,.128]],'y')); B('fin_cap','armor_light',wing([[.73,-2.98,-2.60,.15],[.84,-3.05,-2.66,.15],[.90,-3.06,-2.80,.11]],'y'))
B('fin_root','armor_dark',box(.2,.12,.62,.035,fw=.7).rx(9).at(0,.17,-2.22)); B('fin_boss','steel',X(cyl(.09,.19,12,.015)).at(.105,.77,-2.6))
B('stab_root','frame',box(.36,.1,.4,.03).at(0,.02,-2.23)); B('stab','armor',wing([[.06,-2.40,-2.01,.075],[.38,-2.365,-2.06,.065],[.71,-2.34,-2.10,.05]],'x'),True); B('stab_trim','sand',wing([[.12,-2.475,-2.38,.05],[.38,-2.445,-2.35,.045],[.71,-2.41,-2.32,.038]],'x'),True)
tw=U['tail_wheel']['center']
B('tail_leg','frame',rod([0,-.16,-2.42],[0,tw[1]+.05,tw[2]+.04],.04,8)); B('tail_leg2','armor_dark',rod([0,-.12,-2.62],[0,tw[1]+.12,tw[2]+.09],.028,8)); B('tail_fork','steel',box(.12,.05,.14,.012).at(0,tw[1]+.06,tw[2]+.05).at(0,.06,0)); B('tail_tire','rubber',X(cyl(.10,.07,14,.022)).at(*tw)); B('tail_hub','armor_light',X(cyl(.04,.1,10,.01)).at(*tw))
TR=lambda n,mat,m: A('TailRotor',n,mat,m,world=False)
TR('hub','frame',X(cyl(.075,.09,12,.02))); TR('hubcap','armor_light',X(cyl(.035,.13,8,.01)))
for i in range(4):
    q=lambda m: m.rx(45+90*i).at(.025,0,0)
    TR(f'root{i}','steel',q(box(.05,.14,.06,.012).at(0,.12,0))); TR(f'blade{i}','armor_dark',q(plate_zy([[-.055,.15],[.055,.15],[.055,.43],[-.055,.43]],.03,.01))); TR(f'tip{i}','sand',q(plate_zy([[-.055,.43],[.055,.43],[.055,.515],[-.055,.515]],.03,.01)))
# ---- マストとメインローター ----
B('mast_base','frame',box(.4,.08,.4,.03).at(0,.83,0)); B('mast','frame',Y(cyl(.075,.28,12,.01)).at(0,.95,0)); B('swash','steel',Y(cyl(.17,.045,16,.012)).at(0,.89,0)); B('swash2','armor_dark',Y(cyl(.13,.05,16,.012)).at(0,.925,0))
R=lambda n,mat,m: A('MainRotor',n,mat,m,world=False)
R('hub','frame',Y(cyl(.13,.11,12,.02))); R('hub_neck','steel',Y(cyl(.085,.12,12,.01)).at(0,.08,0)); R('cap','armor_dark',Y(lathe([[.09,0],[.145,.03],[.15,.06],[.12,.08]],16)).at(0,.10,0)); R('cap_top','armor_light',Y(cyl(.05,.03,10,.008)).at(0,.185,0))
bl=U['blade'];c2=bl['chord']/2;tr=bl['tip_radius']
for i in range(4):
    q=lambda m: m.rx(-bl['coning_deg']).ry(45+90*i)
    R(f'arm{i}','steel',q(cyl(.05,.3,10,.01).at(0,0,.24))); R(f'grip{i}','frame',q(box(.14,.10,.17,.028).at(0,0,.35))); R(f'collar{i}','armor_dark',q(cyl(.066,.05,10,.012).at(0,0,.21))); R(f'pin{i}','armor_light',q(Y(cyl(.026,.125,8,.008)).at(0,0,.35)))
    R(f'link{i}','steel',rod([.13,-.16,0],[.115,-.01,0],.016,6).ry(45+90*i-90+18))
    R(f'root{i}','armor',q(plate_xz([[-.05,.40],[.05,.40],[c2,.60],[-c2,.60]],.045,.014)))
    R(f'blade{i}','armor',q(plate_xz([[-c2,.60],[c2,.60],[c2,1.76],[-c2,1.60]],.045,.014))); R(f'tip{i}','sand',q(plate_xz([[-c2,1.60],[c2,1.76],[c2,1.80],[-.06,tr-.01],[-.085,tr],[-c2,tr-.03]],.045,.014)))
# ---- 肩と腕 ----
S=W['Shoulder_L']; mr=U['shoulder']['mount_disc_radius']
B('mount','armor_dark',X(lathe([[mr-.03,-.05],[mr,-.03],[mr,.03],[mr-.03,.05],[.37,.05],[.36,.035]],24)).at(.61,0,S[2]),True); B('mount_step','armor',X(cyl(.25,.05,20,.012)).at(.645,0,S[2]),True)
B('axle','steel',X(cyl(.12,.24,12,.01)).at(.76,0,S[2]),True); B('axle_ring','frame',X(cyl(.15,.03,12,.01)).at(.715,0,S[2]),True)
SH=lambda n,mat,m: A('Shoulder_L',n,mat,m,world=False)
SH('drum','armor_dark',X(lathe([[.17,-.19],[.255,-.15],[.305,-.08],[.315,-.05],[.315,.04],[.285,.09]],20))); SH('ring1','steel',X(lathe([[.262,.05],[.262,.115],[.245,.13],[.215,.13],[.205,.105]],20))); SH('ring2','armor',X(lathe([[.19,.06],[.19,.15],[.175,.165],[.135,.165],[.125,.14]],16))); SH('ring3','armor_light',X(lathe([[.105,.1],[.105,.19],[.09,.205],[.06,.205],[.055,.185]],12)))
SH('ring_in','steel',X(cyl(.14,.04,16,.012)).at(-.19,0,0))
for i in range(8): SH(f'tab{i}','armor_light',box(.07,.03,.075,.01).at(-.005,.318,0).rx(45*i))
for k,sg in (('f',1),('r',-1)):
    q=(lambda m: m.at(.04,0,.0)) if sg>0 else (lambda m: m.ry(180).at(.04,0,0))
    SH('disc_'+k,'armor',q(lathe([[.13,.10],[.15,.232],[.225,.238],[.235,.248],[.235,.27],[.215,.285],[.185,.285],[.178,.27]],18))); SH('disc2_'+k,'steel',q(lathe([[.15,.2],[.15,.305],[.135,.32],[.11,.32],[.104,.30]],16))); SH('disc3_'+k,'armor_light',q(cyl(.075,.2,12,.015).at(0,0,.235)))
SH('motor_cap','armor_light',cyl(.06,.23,10,.012).at(-.04,.01,-.37)); SH('motor','armor_dark',cyl(.115,.2,12,.02).at(-.04,.01,-.37)); SH('motor_ring','steel',cyl(.135,.05,12,.012).at(-.04,.01,-.44))
el=sub(W['Elbow_L'],S)
SH('link_in','steel',beam([.0,-.10,-.10],[0,el[1],el[2]],.07,.085,.018)); SH('link_out','armor',beam([.19,-.03,-.02],[.17,el[1],el[2]],.055,.10,.02)); SH('link_pin','frame',X(cyl(.045,.32,10,.01)).at(.06,el[1],el[2]))
EL=lambda n,mat,m: A('Elbow_L',n,mat,m,world=False); e=W['Elbow_L']
EL('knob','steel',X(cyl(.092,.13,14,.018))); EL('knob_cap','armor_light',X(cyl(.05,.20,10,.012))); EL('knob_out','steel',X(cyl(.092,.06,14,.015)).at(.235,0,0)); EL('knob_out2','armor_light',X(cyl(.045,.09,10,.01)).at(.24,0,0))
f0=sub(U['forearm']['blocks'] and [1.13,-.54,-.27],e)
EL('ball','armor',X(lathe([[.10,-.17],[.175,-.12],[.205,-.03],[.205,.06],[.17,.14],[.10,.17]],10,.5)).at(*f0)); EL('ball_cap','armor_light',X(cyl(.11,.05,10,.02)).at(f0[0]+.19,f0[1],f0[2]))
EL('bridge','armor_dark',beam([.02,-.02,.03],f0,.20,.20,.04)); g0=sub([1.20,-.80,-.10],e)
UP=(-.25,.97,0); EL('neck','armor_dark',beam(f0,g0,.36,.32,.06,UP)); EL('sleeve','armor_dark',beam([f0[0]+.0,f0[1]-.06,f0[2]+.04],[g0[0]+.02,g0[1]-.02,g0[2]+.10],.31,.20,.05,UP)); EL('plate1','armor',beam([f0[0]+.02,f0[1]+.1,f0[2]+.08],[g0[0],g0[1]+.20,g0[2]+.20],.34,.15,.045,UP,fw=.92,fh=.9)); EL('plate1b','armor_light',beam([f0[0]+.02,f0[1]+.18,f0[2]+.13],[g0[0],g0[1]+.28,g0[2]+.15],.19,.06,.02,UP))
EL('hinge','steel',X(cyl(.10,.38,14,.02)).at(*sub(W['Gun_L'],e))); EL('hinge_cap','armor_light',X(cyl(.055,.51,10,.012)).at(*sub(W['Gun_L'],e))); EL('hose_socket','steel',place(cyl(.12,.08,12,.02),*[sub(p,e) for p in ([.98,-.51,-.55],[1.05,-.54,-.63])]))
# 支柱(三段)
sd=norm(sub(SB,SA)); L=.32
A('Strut_A_L','tube','armor_dark',rod([0,0,0],mul(sd,L),.05),False); A('Strut_B_L','tube','steel',rod(mul(sd,.09),mul(sd,.09+L),.038),False); A('Strut_C_L','rod','armor_light',rod([0,0,0],mul(sd,-L),.026),False)
B('strut_boss','frame',X(cyl(.075,.09,12,.015)).at(SA[0]+.02,SA[1],SA[2]),True)
# 砲
g=U['gun'];gy=g['center_y']
G('box','armor',loft([[[x,y+gy,z] for x,y in octo(w/2,h/2,c)] for z,w,h,c in ((-.20,.34,.44,.07),(-.15,.46,.60,.10),(.27,.46,.60,.10),(.36,.42,.52,.10))]))
G('rear','armor_dark',box(.36,.44,.2,.07).at(0,gy,-.27)); G('rear2','frame',box(.22,.26,.1,.04).at(0,gy,-.38)); G('top','armor_light',box(.30,.07,.36,.025).at(0,.115,.02)); G('top_panel','armor',box(.14,.05,.15,.012).at(0,.14,.0))
HD=lambda w,y0,y1:[[w,y0],[w+.015,y1-.07],[w-.045,y1],[-w+.045,y1],[-w-.015,y1-.07],[-w,y0]]
G('hood','armor_dark',loft(flatten([[[x,y,z] for x,y in HD(w,y0,y1)] for z,w,y0,y1 in ((.17,.14,-.02,.13),(.21,.155,-.03,.165),(.42,.145,-.04,.15),(.46,.135,-.05,.125))]))); G('hood2','armor',loft(flatten([[[x,y,z] for x,y in HD(w,y0,y1)] for z,w,y0,y1 in ((.40,.12,-.05,.115),(.43,.13,-.05,.135),(.60,.115,-.05,.095),(.63,.105,-.05,.065))])))
G('band','sand',loft([[[x,y+gy,z] for x,y in octo(w/2,h/2,.115)] for z,w,h in ((.345,.42,.52),(.36,.445,.545),(.42,.43,.52),(.435,.41,.50))]))
G('collar','armor',lathe([[.23,.42],[.27,.45],[.27,.52],[.25,.535]],14,.5).at(0,gy,0)); G('collar2','frame',lathe([[.23,.52],[.245,.53],[.245,.575],[.23,.585]],14,.5).at(0,gy,0))
G('ammo','armor_dark',box(.2,.40,.34,.045).at(.30,gy-.06,.0)); G('ammo_plate','armor_light',box(.04,.2,.2,.02).at(.39,gy-.02,.0)); G('ammo_step','frame',box(.12,.2,.14,.03).at(.27,gy+.02,.2)); G('inner','armor_dark',box(.08,.34,.4,.03).at(-.245,gy-.02,.02)); G('inner_plate','armor',box(.04,.18,.22,.015).at(-.285,gy-.02,.02))
G('under','armor_dark',box(.32,.08,.46,.03).at(0,-.50,.03)); G('under2','frame',box(.2,.06,.26,.02).at(0,-.545,.03)); G('hose_in','steel',cyl(.125,.09,12,.02).at(HI[0],HI[1],HI[2]-.10)); G('hose_in2','frame',cyl(.105,.12,12,.015).at(HI[0],HI[1],HI[2]-.04))
BA=lambda n,mat,m: A('Barrel_L',n,mat,m,world=False); b=U['barrels']
BA('base','frame',cyl(.205,.08,18,.015).at(0,0,.0)); BA('core','frame',cyl(.05,1.0,8,.01).at(0,0,.5)); BA('ring_a','steel',cyl(.19,.05,18,.012).at(0,0,b['rings_z'][0])); BA('ring_b','armor',cyl(.212,.07,18,.018).at(0,0,b['rings_z'][1]))
BA('block','armor',lathe([[.19,.95],[.21,.97],[.21,1.20],[.19,1.22]],12,.5))
BA('axis','steel',cyl(.03,.03,8,.008).at(0,0,1.225))
for i in range(6):
    x,y=.125*cos(pi*i/3),.125*sin(pi*i/3)
    BA(f'barrel{i}','armor_dark',lathe([[.048,.02],[.048,1.255],[.041,1.27],[.031,1.27],[.029,1.21]],10).at(x,y,0)); BA(f'bore{i}','bore',cyl(.028,.012,8,.003).at(x,y,1.22))
# ホース
for i in range(15):
    a,b_=HP[i],HP[i+1]; l=dist(a,b_)*1.12; r=U['hose']['radius']
    A(f'Hose_L_{i:02d}','ring','hose',place(lathe([[r*.8,-l/2],[r,-l*.28],[r,l*.28],[r*.8,l/2]],12,.5),a,b_))
# ---- 脚と顎センサー ----
GL=lambda n,mat,m: A('Gear_L',n,mat,m); w=U['gear']['wheel']; h=W['Gear_L']
GL('pivot','frame',X(cyl(.07,.16,12,.015)).at(*h)); GL('leg','armor_dark',beam(h,[.50,-.66,.76],.09,.11,.02)); GL('leg2','steel',rod([.44,-.58,.80],[.53,w[1],w[2]+.02],.042,10)); GL('brace','frame',rod([.36,-.46,.70],[.49,-.66,.73],.026,8)); GL('axle','steel',X(cyl(.05,.15,10,.01)).at(.545,w[1],w[2]))
GL('tire','rubber',X(lathe([[.135,-.065],[.165,-.04],[.165,-.012],[.158,0],[.165,.012],[.165,.04],[.135,.065]],16)).at(*w)); GL('rim','armor',X(cyl(.095,.145,12,.012)).at(*w)); GL('cap','armor_light',X(cyl(.045,.17,10,.012)).at(*w))
CS=lambda n,mat,m: A('ChinSensor',n,mat,m,world=False)
CS('mount','frame',box(.2,.08,.24,.02).at(0,-.02,.0)); CS('yoke','armor_dark',box(.24,.13,.2,.035).at(0,-.11,-.01)); CS('foot','frame',box(.14,.06,.2,.02).at(0,-.195,-.03)); CS('ear','steel',X(cyl(.05,.3,10,.012)).at(0,-.11,.02)); CS('eye','steel',lathe([[.06,-.05],[.075,-.03],[.075,.13],[.06,.145],[.05,.145],[.047,.12]],12,.5).at(0,-.11,.1)); CS('lens','lens',cyl(.045,.02,12,.005).at(0,-.11,.225))
# ---- 書き出し ----
def bl_(p): return [round(p[0]*K,6),round(-p[2]*K,6),round(p[1]*K,6)]
def main(out):
    parts=[];names={}
    def piv(n,par,pos,rot):
        d={"name":n,"shape":"pivot","location":bl_(pos),"rotation_deg":euler(rot)}
        if par: d["parent"]=par
        parts.append(d)
    for n,(par,pos,rot) in PV.items(): piv(n,par,pos,rot)
    for n,(par,pos,rot) in PV.items():
        if '_L' in n: piv(n.replace('_L','_R'),par.replace('_L','_R'),[-pos[0],pos[1],pos[2]],[rot[0],-rot[1],-rot[2]] if isinstance(rot,list) else rot)
    mw=(0,'');worst=[]
    for bone,n,mat,m in P:
        name=f'{bone}__{n}'; assert name not in names,name; names[name]=1
        try: check(m)
        except AssertionError as err: raise SystemExit(f'{name}: {err}')
        worst.append((round(warp(m),1),name))
        parts.append({"name":name,"shape":"mesh","parent":bone,"material":mat,"preserve_authored_winding":True,"vertices":[bl_(p) for p in m.v],"faces":m.f})
    def lin(h): return [round(((int(h[i:i+2],16)/255+.055)/1.055)**2.4,5) for i in (1,3,5)]
    mats={k:{"rgb":lin(v),"metallic":0.0,"roughness":.8} for k,v in D['materials_srgb'].items()}
    mats['lens'].update(emission=mats['lens']['rgb'],emission_strength=1.0)
    spec={"format":"SERA_MODELING_STUDIO_V1","name":"GATLING_HELI_BOSS_R01_ORIGINAL","review_resolution":1024,"clay_review":True,"grouped_export":True,
      "design_sheet":{"revision":D['revision'],"sha256":hashlib.sha256(raw).hexdigest()},
      "quad_authoring":{"format":"SERA_QUAD_AUTHORING_V1","asset_id":"GATLING_HELI_BOSS","stage":"silhouette","shape_hierarchy":"SERA_SHAPE_HIERARCHY_V1"},
      "materials":mats,"parts":parts}
    json.dump(spec,open(out,'w'),ensure_ascii=False,separators=(',',':'))
    q=sum(len(m.f) for *_,m in P); worst.sort(reverse=True)
    print('parts',len(P),'pivots',len(parts)-len(P),'quads',q,'tris',q*2,'warp>10:',[w for w in worst if w[0]>10][:20])
if __name__=='__main__': main(sys.argv[1])

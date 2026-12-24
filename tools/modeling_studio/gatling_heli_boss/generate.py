"""合格した設計票 R12 から原本(全Quad)を作り、モデスタ入力JSONを書く。寸法の正本は設計票。"""
import json,sys,math,hashlib,os
from quadlib import *
H=os.path.dirname(os.path.abspath(__file__))
raw=open(os.path.join(H,'design_sheet_r12.json'),'rb').read(); D=json.loads(raw)
assert hashlib.sha256(raw).hexdigest()=='c85f13fb2fb3253295977e8487aa37ff6cfdeed9caf0e101c370bf996bb0643b'
K=D['units']['K_m_per_U']; U={u['id']:u for u in D['units_of_structure']}; U['shoulder_mount_r']=.47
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
# ---- 面に沿う板(D01〜D16) ----
THIN=0                                            # これ以下の厚さは面取りの段を省く(ゲーム用だけ .0165)
def shell(quads,p,t,c=.008,base=-.012):           # p: 胴の面の上の点。縁を面取りした厚さtの板にする
    q=quads[0]; c0=mul(add(add(p[q[0]],p[q[1]]),add(p[q[2]],p[q[3]])),.25)
    if dot(cross(sub(p[q[2]],p[q[0]]),sub(p[q[3]],p[q[1]])),[c0[0],c0[1]+.3,0])<0: quads=[q[::-1] for q in quads]      # 必ず外向きに
    N=[[0,0,0] for _ in p]
    for q in quads:
        m=norm(cross(sub(p[q[2]],p[q[0]]),sub(p[q[3]],p[q[1]])))
        for i in q: N[i]=add(N[i],m)
    N=[norm(n) for n in N]; E={}
    for q in quads:
        for i,j in zip(q,q[1:]+q[:1]): E[i,j]=1
    nx={i:j for i,j in E if (j,i) not in E}; pv={j:i for i,j in nx.items()}; n=len(p); ins=[]
    for i in range(n):
        if i not in nx: ins.append([0,0,0]); continue
        a,b=norm(sub(p[i],p[pv[i]])),norm(sub(p[nx[i]],p[i])); u,w=norm(cross(N[i],a)),norm(cross(N[i],b)); ins.append(mul(add(u,w),c/(1+dot(u,w))))
    v=[add(p[i],mul(N[i],base)) for i in range(n)]+[add(p[i],mul(N[i],t-c)) for i in range(n)]+[add(add(p[i],mul(N[i],t)),ins[i]) for i in range(n)]
    f=[q[::-1] for q in quads]+[[i+2*n for i in q] for q in quads]
    if c==0 or t<=THIN: f+=[[i,nx[i],nx[i]+2*n,i+2*n] for i in nx]
    else: f+=[[i+k,nx[i]+k,nx[i]+k+n,i+k+n] for k in (0,n) for i in nx]
    k=sorted({i for q in f for i in q}); m={a:b for b,a in enumerate(k)}; return Mesh([v[i] for i in k],[[m[i] for i in q] for q in f])
def grid(n): return [[i,i+1,2*n-2-i,2*n-1-i] for i in range(n-1)]      # 下の列n点(前→後)+上の列n点(逆順)
def onside(ringfn,zy):                            # 胴の左側の断面線の上の点
    o=[]
    for z,y in zy:
        g=ringfn(z)[:4]
        for a,b in zip(g,g[1:]):
            if a[1]-1e-9<=y<=b[1]+1e-9: k=(y-a[1])/(b[1]-a[1]); o.append([a[0]+(b[0]-a[0])*k,y,z]); break
        else: raise ValueError((z,y,g))
    return o
# ---- 胴体 ----
HS=D['hull_sections']; HS['front'][0][4]=.07; HS['front'][2][2]=.065; HS['front'][3][2]=-.035      # 折れ線をなだらかにつなぐ(頬装甲の後ろに隠れる所)

TCR=flatten([[[wb,yb,z],[w,yl,z],[w,yu,z],[wt,yt,z],[-wt,yt,z],[-w,yu,z],[-w,yl,z],[-wb,yb,z]] for z,wt,yt,w,yu,yl,wb,yb in HS['tail_cone']]); TBR=flatten([[[wb,yb,z],[w,yl,z],[w,yu,z],[wt,yt,z],[-wt,yt,z],[-w,yu,z],[-w,yl,z],[-wb,yb,z]] for z,wt,yt,w,yu,yl,wb,yb in HS['tail_boom']])
TBR[3]=[list(p) for p in flatten([[[wb,yb,z],[w,yl,z],[w,yu,z],[wt,yt,z],[-wt,yt,z],[-w,yu,z],[-w,yl,z],[-wb,yb,z]] for z,wt,yt,w,yu,yl,wb,yb in HS['main']])[0]]; _k=TBR[3]; TBR=flatten(TBR,.02); TBR[3]=_k   # 胴と尾部の継ぎ目を同じ断面にする
def lr(R,z):
    for a,b in zip(R,R[1:]):
        if a[0][2]<=z<=b[0][2]: t=(z-a[0][2])/(b[0][2]-a[0][2]); return [add(mul(p,1-t),mul(q,t)) for p,q in zip(a,b)]
def halfr(g,x=.06): (wb,yb,z),a,b,(wt,yt,_)=g[:4]; return [[x,yb,z],[wb,yb,z],a,b,[wt,yt,z],[x,yt,z]]
def roof(g,y=.06): yt,z=g[3][1],g[3][2]; return [[.0605,y,z],[.0605,yt-.004,z],[-.0605,yt-.004,z],[-.0605,y,z]]
B('tail_cone','armor_dark',loft([TCR[0],TCR[1],lr(TCR,-2.47)])); SL=[lr(TCR,-2.47),TCR[2]]
B('tail_slot_a','armor_dark',loft([halfr(g,.064) for g in SL]),True); B('tail_slot_roof_a','armor_dark',loft([roof(g,.066) for g in SL]))
SL=[TBR[0],lr(TBR,-1.93)]; B('tail_slot_b','armor',loft([halfr(g) for g in SL]),True); B('tail_slot_roof_b','armor',loft([roof(g) for g in SL])); B('tail_boom','armor',loft([lr(TBR,-1.93)]+TBR[1:]))
MR=flatten([[[wb,yb,z],[w,yl,z],[w,yu,z],[wt,yt,z],[-wt,yt,z],[-w,yu,z],[-w,yl,z],[-wb,yb,z]] for z,wt,yt,w,yu,yl,wb,yb in HS['main']]); B('main','armor',loft(MR))
def hrows(rows): return flatten([[[wb,yb,z],[w,yl,z],[w,yu,z],[wt,yt,z],[-wt,yt,z],[-w,yu,z],[-w,yl,z],[-wb,yb,z]] for z,wt,yt,w,yu,yl,wb,yb in rows])
def lerp_ring(R,z):
    for a,b in zip(R,R[1:]):
        if a[0][2]<=z<=b[0][2]: t=(z-a[0][2])/(b[0][2]-a[0][2]); return [add(mul(p,1-t),mul(q,t)) for p,q in zip(a,b)]
FR=hrows(HS['front']); BZ=(.42,1.04)
def notch(ring):                                  # 下側面を x=0.40 まで内へくぼませる
    (wb,yb,z),(w,yl,_),(w2,yu,_),(wt,yt,_)=ring[:4]; x=.40; yb2=yb+(yl-yb)*max(0,(x-wb)/(w-wb)) if w>x>wb else yb+.012
    yo=min(yu,-.07+.04*(w2-.40)/.082); h=[[min(wb,x-.01),yb,z],[x,yb2,z],[x,yo-.488*(w2-x),z],[w2,yo,z],[wt,yt,z]]
    return h+[[-p[0],p[1],p[2]] for p in h[::-1]]
B('front_a','armor',loft([FR[0],lerp_ring(FR,BZ[0])])); B('front_b','armor',loft([notch(lerp_ring(FR,z)) for z in (BZ[0],.95,BZ[1])])); B('front_c','armor',loft([lerp_ring(FR,z) for z in (BZ[1],1.10,1.45,1.72)])); B('front_neck','frame',loft([[[p[0]*.905,-.3+(p[1]+.3)*.905,p[2]] for p in lerp_ring(FR,z)] for z in (1.715,1.80)]))
ST=lambda z: lr(MR,z) if z>=-1 else lr(TBR,z)      # 胴と尾部を通した断面
CV_=[-1.90,-1.98,-1.985,-1.90]; CV_+=CV_[::-1]      # D13 くの字の継ぎ目
_ap=[0,-.05,-1.92]; _q=[add(_ap,mul(sub(lr(TBR,z+d)[i],_ap),k)) for k,d in ((.97,0),(1.085,0),(1.085,.045),(.97,.045)) for i,z in enumerate(CV_)]
B('tail_seam','armor_dark',Mesh(_q,[[j*8+i,j*8+(i+1)%8,(j+1)%4*8+(i+1)%8,(j+1)%4*8+i] for j in range(4) for i in range(8)]).out())      # 尾輪の溝をふさがない中空の輪
q_=[-1.935,-1.80,-1.60,-1.34]; B('tail_facet','armor_light',shell(grid(4),[lr(TBR,z)[2] for z in q_]+onside(ST,[(-1.34,ST(-1.34)[2][1]+.03),(-1.50,.112),(-1.80,.098),(-1.90,.075)]),.016),True)   # D12
B('tail_panel','armor',shell(grid(3),onside(ST,[(-1.33,-.106),(-1.0,-.106),(-.885,-.106),(-.885,ST(-.885)[2][1]-.02),(-1.0,ST(-1.0)[2][1]-.02),(-1.33,ST(-1.33)[2][1]-.02)]),.02),True)   # D11

B('tail_cap','armor_light',loft([[[x*lr(TBR,z)[3][0],lr(TBR,z)[3][1]+y,z] for x,y in ((.78,-.012),(.78,.010),(.68,.016),(-.68,.016),(-.78,.010),(-.78,-.012))] for z in (-1.845,-1.45)]))   # D14

# 肩装甲・頬装甲
B('shoulder_block','armor_dark',box(.24,.68,1.06,.05).at(.48,-.12,-.13),True)
B('door','armor',shell(grid(3),[[.60,-.05,.228],[.60,-.05,.40],[.565,-.05,.465],[.565,.175,.465],[.60,.18,.40],[.60,.19,.228]],.03,.010,-.03),True); B('door_low','armor',shell([[0,1,2,3]],[[.60,-.40,.228],[.60,-.40,.385],[.60,-.06,.385],[.60,-.06,.228]],.03,.010),True)   # D09
B('bay_rim','armor_dark',shell([[0,1,4,5],[1,2,3,4]],onside(lambda z: lr(MR,z),[(-.67,.20),(-.76,.16),(-.82,.10),(-.82,-.19),(-.76,-.25),(-.67,-.26)]),.026),True)   # D10
CS_=lambda o,z: [[o,-.43,z],[o,-.155,z],[o-.04,-.06,z],[.40,-.06,z],[.40,-.085,z],[o-.0575,-.085,z],[o-.035,-.136,z],[o-.035,-.43,z]]
B('cheek_shell','armor',loft([CS_(.69,.42),CS_(.69,1.04)]),True)
CF=lambda o,yb,yt,z,i=.38: [[i,yb+.03,z],[o-.05,yb,z],[o,yb+.06,z],[o,yt-.095,z],[o-.04,yt,z],[i,yt,z]]
B('cheek_rear','armor_dark',loft([CF(.67,-.43,-.06,.385),CF(.69,-.43,-.06,.40),CF(.69,-.43,-.06,.417)]),True); _P=CF(.69,-.43,-.06,0); _z=lambda k,o,q:[[x,y,k+.35*(-y-o)] for x,y in q]
B('cheek_front','armor',loft([[[x,y,1.035] for x,y,_ in _P],_z(1.045,.06,((.38,-.33),(.64,-.36),(.69,-.30),(.69,-.155),(.65,-.06),(.38,-.06))),_z(1.10,.10,((.355,-.292),(.425,-.30),(.45,-.27),(.45,-.175),(.43,-.1275),(.355,-.1275)))]),True)   # D06
B('bay_wall','bore',box(.012,.33,.60,.003).at(.408,-.255,.73),True); B('bay_rib1','frame',box(.02,.30,.03,.005).at(.42,-.25,.87),True); B('bay_rib2','frame',box(.02,.30,.03,.005).at(.42,-.25,.55),True)
B('cheek_back','frame',box(.2,.43,.08,.025).at(.493,-.2,.345),True)
def FB(z):                                        # 実際の前胴の断面(格納庫のくぼみを含む)
    if z>=BZ[1]: return lerp_ring(FR,z)[:4]
    h=lerp_ring([notch(lerp_ring(FR,q)) for q in (BZ[0],.95,BZ[1])],z); return [h[2],h[2],h[3],h[4]]
q_=[.93,1.04,1.10,1.27,1.45,1.715]; B('chine','armor_light',shell(grid(6),[FB(z)[2] for z in q_]+[FB(z)[3] for z in q_[::-1]],.018),True)   # D01 装甲の肩の面
FS=lambda z: lerp_ring(FR,z); cr=lambda z,d: (z,FS(z)[2][1]-d)
B('side_recess','frame',shell(grid(3),onside(FS,[(1.06,-.33),(1.45,-.342),(1.54,-.345),(1.54,-.20),(1.45,-.17),(1.06,-.118)]),.006,.002),True)   # D05 くぼみの底
QZ=(1.05,1.52,1.70); QY=[(-.40,-.42,-.43),tuple(FS(z)[1][1] for z in QZ),(-.322,-.332,-.34),(-.132,-.213,-.25),tuple(FS(z)[2][1]-.010 for z in QZ)]
B('side_plate','armor',shell([[r_*3+c,r_*3+c+1,r_*3+c+4,r_*3+c+3] for r_ in range(4) for c in range(2) if (r_,c)!=(2,0)],onside(FS,[(z,y) for row in QY for z,y in zip(QZ,row)]),.03),True)   # D05 まわりの装甲
B('latch_slot','bore',shell([[0,1,2,3]],onside(FB,[(.74,.004),(.84,-.006),(.84,.046),(.74,.056)]),.012,.004),True); B('latch','armor_light',shell([[0,1,2,3]],onside(FB,[(.755,.018),(.825,.011),(.825,.029),(.755,.036)]),.026,.006,.0),True)   # D07

B('crown','armor_light',shell([[2,3,7,6],[3,4,8,7],[4,5,9,8],[0,1,5,4]],onside(lambda z: lr(MR,z),[(.37,.33),(.415,.33),(-.17,.575),(.30,.56),(.37,.555),(.415,.555),(-.17,.63),(.30,.63),(.37,.63),(.415,.63)]),.014),True)   # D19
B('hatch','armor_dark',shell([[0,1,2,3]],onside(lambda z: lr(MR,z),[(.163,.354),(.366,.312),(.304,.455),(.163,.50)]),.012,.006),True); B('hatch_knob','armor',shell([[0,1,2,3]],onside(lambda z: lr(MR,z),[(.205,.385),(.305,.365),(.285,.43),(.205,.452)]),.024,.006),True)   # D08

# 背のカウル
B('cowl_low','armor',box(.62,.16,1.12,.045,fw=.9).at(0,.665,-.16)); B('cowl_mid','armor_dark',box(.46,.11,.98,.035,fw=.9).at(0,.735,-.14)); B('cowl_top','armor',box(.34,.08,.54,.028).at(0,.78,-.02))
B('cowl_nose','armor_light',box(.4,.11,.24,.03,fh=.6,fy=-.02).rx(12).at(0,.70,.42)); B('cowl_side','frame',box(.14,.11,.34,.03).at(.24,.72,.1),True)
B('spine','armor_dark',box(.26,.16,.36,.04,fw=1.2).rx(-24).at(0,.52,-.80))
# 機首
HO=lambda z,w,yb,yt,c:[[w-c,yb,z],[w,yb+c,z],[w,yt-c*1.2,z],[w-c*1.3,yt,z],[-w+c*1.3,yt,z],[-w,yt-c*1.2,z],[-w,yb+c,z],[-w+c,yb,z]]
HR=flatten([HO(1.50,.20,-.30,.035,.05),HO(1.66,.225,-.36,.025,.06),HO(1.78,.225,-.395,-.065,.06),HO(1.82,.205,-.375,-.09,.06)]); B('nose_hood','armor_dark',loft(HR))
def cap_(z,o,i):                                  # D17 覆いの上面と肩の斜面に載る庇板
    g=lerp_ring(HR,z)[2:6]; k=[norm([1,.35,0]),norm([.42,1,0]),norm([-.42,1,0]),norm([-1,.35,0])]; return [add(p,mul(n,o)) for p,n in zip(g,k)]+[add(p,mul(n,i)) for p,n in zip(g,k)][::-1]
B('nose_cap','armor_light',loft([cap_(1.57,.012,-.01),cap_(1.66,.016,-.01),cap_(1.78,.016,-.01),cap_(1.812,.010,-.01)]))
B('nose_gasket','frame',box(.30,.29,.05,.05).at(0,-.275,1.83)); B('nose_ring','armor_dark',box(.26,.27,.12,.06,fw=.92,fh=.92).at(0,-.275,1.895)); B('nose_tip','armor_light',box(.18,.19,.09,.045,fw=.86,fh=.86).at(0,-.30,1.98))
B('nose_notch','bore',box(.10,.03,.04,.008).at(0,-.392,1.945)); B('nose_chin','armor_dark',box(.34,.10,.26,.03,fw=.86,fh=.8,fy=.01).at(0,-.43,1.68))
B('nose_under','frame',box(.2,.03,.14,.01).at(0,-.485,1.68))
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
def cn(g):                                        # 断面の各点の外向き(隣の面と留め継ぎになる長さ)
    e=[norm([b[1]-a[1],-(b[0]-a[0]),0]) for a,b in zip(g,g[1:])]
    return [e[0]]+[mul(add(x,y),1/(1+dot(x,y))) for x,y in zip(e,e[1:])]+[e[-1]]
def cp(i,f,s,t):                                  # 風防の面の上の点: 角iからi+1へf、前後の位置s(0..3)、外へt
    k=min(2,max(0,int(s))); u=s-k; g=[add(mul(a,1-u),mul(b,u)) for a,b in zip(CR[k],CR[k+1])]; n=cn(g); p=add(g[i],mul(n[i],t))
    return p if f==0 else add(mul(p,1-f),mul(add(g[i+1],mul(n[i+1],t)),f))
def seg(i,s): return dist(cp(i,0,s,0),cp(i+1,0,s,0))
def arch(n,sa,sb,t,ii=range(6)): B('cframe_'+n,'armor',loft([[cp(i,0,sa,-.01),cp(i,0,sa,t),cp(i,0,sb,t),cp(i,0,sb,-.01)] for i in ii]))
def patch(n,mat,i,fs,t,both=False): B(n,mat,shell([[0,1,2,3]],[cp(i,f,s,0) for f,s in fs],t,.006),both)
arch('arch0',-.05,.09,.030); arch('arch1',.90,1.09,.030); arch('arch2',2.20,2.34,.020,(2,3)); arch('arch3',2.86,3.03,.034)     # D02 D04
R_=[0,1,2,3]; B('cframe_rail','armor',loft([[cp(1,1-.030/seg(1,s),s,.026),cp(2,0,s,.026),cp(2,.024/seg(2,s),s,.026),cp(2,.024/seg(2,s),s,-.01),cp(2,0,s,-.01),cp(1,1-.030/seg(1,s),s,-.01)] for s in R_]),True)
def sill(z):                                      # 下枠: ガラスの下端から胴の斜面へ折れ、斜面より0.03外へ出す(帯D01は0.018)
    s=next(k+(z-CR[k][0][2])/(CR[k+1][0][2]-CR[k][0][2]) for k in range(3) if z<=CR[k+1][0][2]+1e-9); y=cp(0,0,s,0)[1]; c,t=FB(z)[2:4]; e=norm(sub(t,c)); n=[e[1],-e[0],0]
    p=add(t,add(mul(n,.030),mul(e,.012))); O_=[add(p,[-.075,.028,0]),p,add(add(c,mul(e,(y-.045-c[1])/e[1])),mul(n,.030))]
    return O_+[add(p,[-.05,-.03,0]) for p in O_[::-1]]
B('cframe_sill','armor',loft([sill(z) for z in (.46,.70,.93,1.10,1.30,1.45,1.62)]),True)
def seal(z,d):                                    # 枠と装甲の間の暗い継ぎ目材。胴の斜面の上の点
    c,t=FB(z)[2:4]; e=norm(sub(t,c)); k=next(k for k in range(3) if z<=CR[k+1][0][2]+1e-9); y=cp(0,0,k+(z-CR[k][0][2])/(CR[k+1][0][2]-CR[k][0][2]),0)[1]-.045-d; return add(c,mul(e,(y-c[1])/e[1]))
q_=(.46,.70,.93,1.10,1.30,1.45,1.60); B('cframe_seal','bore',shell(grid(7),[seal(z,.016) for z in q_]+[seal(z,-.012) for z in q_[::-1]],.027,0),True)
patch('cframe_gusset','armor',0,[(0,.08),(0,.55),(.24,.30),(.42,.08)],.022,True)
patch('roof_a','armor_dark',2,[(.02,.07),(.02,.60),(.98,.60),(.98,.07)],.036); patch('roof_b','armor_light',2,[(.02,.64),(.02,1.06),(.98,1.06),(.98,.64)],.036)   # D03
# ---- エンジン ----
ex,ey=U['engine']['center']; E=lambda n,mat,m: B('engine_'+n,mat,m.scale(1.19,1.19,1).at(ex,ey,0),True)
E('exhaust','frame',lathe([[.09,-1.17],[.095,-1.27],[.13,-1.27],[.15,-1.24],[.15,-1.08]],12,.5)); E('rear','armor_dark',lathe([[.15,-1.16],[.185,-1.13],[.198,-1.04]],12,.5)); E('band','sand',lathe([[.19,-1.05],[.21,-1.04],[.21,-.90],[.19,-.89]],12,.5))
E('body','armor',lathe([[.185,-.90],[.205,-.88],[.205,-.53],[.19,-.51]],12,.5)); E('front','armor_light',lathe([[.19,-.52],[.215,-.50],[.215,-.24],[.17,-.19]],12,.5)); E('neck','frame',lathe([[.15,-.24],[.15,-.1]],12,.5))
E('lip','armor_dark',torus([[.118,-.12],[.118,-.03],[.13,-.018],[.152,-.02],[.168,-.04],[.168,-.11],[.15,-.125]][:6],12)); E('lip_ring','sand',torus([[.123,-.03],[.127,-.006],[.146,-.002],[.153,-.012],[.153,-.03],[.14,-.04]],12))
for k,z in (('f',-.075),('r',-1.185)):
    E('disc_'+k,'bore',cyl(.122 if k=='f' else .1,.012,12,.003).at(0,0,z+(-.01 if k=='f' else .01)))
    for i in range(6): E(f'fan_{k}{i}','steel',box(.045,.075 if k=='f' else .06,.014,.004).ry(28).at(0,.07 if k=='f' else .055,0).rz(60*i).at(0,0,z+(.01 if k=='f' else -.012)))
    E('hub_'+k,'armor_light',cyl(.032,.05,8,.01).at(0,0,z+(.02 if k=='f' else -.02)))
E('pylon','armor_dark',box(.26,.2,.56,.04).at(-.17,-.05,-.52)); E('fin','armor_dark',box(.12,.05,.3,.015).at(0,.205,-.34)); E('lug','frame',box(.09,.06,.1,.015).at(0,.215,-.1).at(0,-.03,-.1))
# ---- 尾部 ----
FN=[[.02,-2.67,-2.19,.13],[.10,-2.704,-2.13,.128],[.19,-2.742,-2.28,.125],[.45,-2.85,-2.44,.115],[.80,-2.99,-2.66,.10]]; B('fin','armor',wing(FN,'y'))
def fr_(s): 
    for a,b in zip(FN,FN[1:]):
        if a[0]<=s<=b[0]: return [x+(y-x)*(s-a[0])/(b[0]-a[0]) for x,y in zip(a,b)]
def rud(s,zf): _,a,b,t=fr_(s); h=t/2+.008; e=t*.2+.006; m=a+(b-a)*.22; return [[-e,s,a-.004],[-h,s,m],[-h,s,zf],[h,s,zf],[h,s,m],[e,s,a-.004]]
B('fin_rudder','armor_dark',loft([rud(.05,-2.545),rud(.131,-2.51),rud(.45,-2.70),rud(.71,-2.852)]))      # D15
def led(s): _,a,b,t=fr_(s); m=a+(b-a)*.72; z=max(m,b-.075); h=lambda q: t/2-(q-m)/(b-m)*(t/2-t*.18)+.006; return [[-h(z),s,z],[-h(b),s,b+.008],[h(b),s,b+.008],[h(z),s,z]]
B('fin_lead','armor_light',loft([led(q) for q in (.10,.19,.45,.72)])); B('fin_cap','armor_light',wing([[.73,-2.98,-2.60,.15],[.84,-3.05,-2.66,.15],[.90,-3.06,-2.80,.11]],'y'))   # D16
B('fin_boss','steel',X(cyl(.09,.19,12,.015)).at(.105,.77,-2.6))
B('stab_root','frame',box(.09,.1,.4,.02).at(.135,.02,-2.23),True); B('stab','armor',wing([[.10,-2.395,-2.02,.073],[.38,-2.365,-2.06,.065],[.71,-2.34,-2.10,.05]],'x'),True); B('stab_trim','sand',wing([[.10,-2.473,-2.385,.064],[.38,-2.445,-2.355,.057],[.71,-2.41,-2.33,.046]],'x'),True)
tw=U['tail_wheel']['center']
TG=lambda n,mat,m: A('TailGear',n,mat,m)
TG('trunnion','steel',X(cyl(.032,.10,10,.008)).at(0,-.19,-2.45)); TG('leg','armor_dark',beam([0,-.19,-2.45],[0,-.355,-2.627],.05,.05,.012)); TG('fork','steel',box(.098,.03,.05,.006).rx(-47).at(0,-.352,-2.624)); 
for sg in (1,-1): TG(f'tine{sg}','steel',beam([sg*.045,-.345,-2.617],[sg*.045,tw[1],tw[2]],.012,.045,.004))
TG('tire','rubber',X(cyl(.10,.06,14,.02)).at(*tw)); TG('hub','armor_light',X(cyl(.035,.108,10,.006)).at(*tw))
A('TailDoor_L','door','armor',box(.058,.014,.425,.004).at(-.030,0,.0125),world=False)
B('tail_drag','frame',rod([0,-.10,-2.66],[0,-.16,-2.50],.022,8))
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
S=W['Shoulder_L']; T=W['ShoulderPitch_L']; mr=U['shoulder_mount_r']
px,pz=S[0],S[2]
B('mount','armor_dark',X(lathe([[mr-.03,-.05],[mr,-.03],[mr,.03],[mr-.03,.05],[.37,.05],[.36,.035]],24)).at(.61,0,pz),True)
B('hinge_base','steel',box(.05,.36,.60,.03).at(.675,0,pz),True)
for y in (-.13,.13):
    for z in (-.26,.0,.26): B(f'hinge_bolt{y}{z}','armor_light',X(cyl(.024,.03,6,.005)).at(.705,y,pz+z),True)
arc=[[px+.20*cos(math.radians(a)),.20*sin(math.radians(a))] for a in range(-90,91,20)]
ear=[[.68,-.15]]+arc+[[.68,.15]]
for k,sg in (('f',1),('r',-1)):
    q=(lambda m: m) if sg>0 else (lambda m: m.scale(1,1,-1).flip())
    Z=lambda m,x=px: q(m).at(x,0,pz)
    B('ear_'+k,'armor',Z(plate(ear,.07,.016).at(0,0,.195),0),True)
    B('ear_ring_'+k,'steel',Z(lathe([[.155,.225],[.155,.245],[.143,.257],[.118,.257],[.110,.243]],16)),True)
    B('pin_cap_'+k,'armor_light',Z(lathe([[.095,.24],[.095,.285],[.082,.30],[.055,.30],[.05,.285]],14)),True)
    B('ear_web_'+k,'armor_dark',Z(box(.13,.07,.05,.012).at(.745,-.175,.195),0),True)
B('hinge_pin','armor_light',cyl(.07,.56,14,.01).at(px,0,pz),True)
B('hinge_motor','frame',cyl(.115,.19,12,.02).at(px,0,pz-.395),True); B('hinge_motor_ring','steel',cyl(.128,.04,12,.01).at(px,0,pz-.45),True); B('hinge_motor_cap','armor_light',cyl(.055,.03,10,.008).at(px,0,pz-.50),True)
SH=lambda n,mat,m: A('Shoulder_L',n,mat,m,world=False)
SH('knuckle','steel',cyl(.14,.30,16,.015)); SH('knuckle_band','armor_dark',cyl(.147,.12,16,.012)); SH('knuckle_arm','armor_dark',box(.17,.22,.25,.03).at(.135,0,0))
SH('bearing_fixed','armor_dark',X(lathe([[.25,.205],[.285,.218],[.285,.242],[.27,.25]],24)))
for i in range(8): SH(f'bearing_bolt{i}','armor_light',X(cyl(.016,.012,6,.003)).at(.2085,.225,0).rx(22.5+45*i))
SP=lambda n,mat,m: A('ShoulderPitch_L',n,mat,m,world=False)
SP('rotor','armor_dark',X(cyl(.272,.03,24,.006)).at(.02,0,0)); SP('ring1','steel',X(lathe([[.27,.008],[.295,.012],[.305,.022],[.305,.05],[.29,.063],[.262,.063],[.252,.045]],24)))
SP('ring2','armor',X(lathe([[.215,.02],[.215,.07],[.2,.083],[.155,.083],[.145,.062]],20))); SP('ring3','armor_light',X(lathe([[.11,.04],[.11,.14],[.095,.155],[.065,.155],[.06,.147]],14)))
el=sub(W['Elbow_L'],T); lx=.115; rd=norm([0,el[1],el[2]]); rim=mul(rd,.285)
SP('link_main','armor',beam([lx,-.02,-.015],[lx,el[1],el[2]],.05,.10,.018)); SP('link_boss','steel',X(cyl(.088,.062,14,.012)).at(lx,el[1],el[2]))
SP('link_brace','steel',rod([.028,rim[1],rim[2]],[.95-T[0],el[1],el[2]],.026,8)); SP('brace_foot','frame',box(.04,.09,.09,.012).rx(-35).at(.034,rim[1]*.98,rim[2]*.98)); SP('brace_eye','steel',X(cyl(.068,.045,12,.01)).at(.965-T[0],el[1],el[2]))
EL=lambda n,mat,m: A('Elbow_L',n,mat,m,world=False); e=W['Elbow_L']
EL('shaft','armor_light',X(cyl(.045,.42,10,.01)).at(.20,0,0)); EL('knob','frame',X(cyl(.07,.05,12,.012)).at(-.005,0,0)); EL('sleeve_x','frame',X(cyl(.075,.20,12,.012)).at(.20,0,0)); EL('nut','armor_light',X(cyl(.05,.025,6,.005)).at(.405,0,0))
f0=sub(U['forearm']['blocks'] and [1.13,-.54,-.27],e)
EL('ball','armor',X(lathe([[.10,-.17],[.175,-.12],[.205,-.03],[.205,.06],[.17,.14],[.10,.17]],10,.5)).at(*f0)); EL('ball_cap','armor_light',X(cyl(.11,.05,10,.02)).at(f0[0]+.19,f0[1],f0[2]))
EL('bridge','armor_dark',beam([.20,-.01,.02],f0,.17,.17,.035)); g0=sub([1.20,-.80,-.10],e)
UP=(-.25,.97,0); EL('neck','armor_dark',beam(f0,g0,.36,.32,.06,UP)); EL('sleeve','armor_dark',beam([f0[0]+.0,f0[1]-.06,f0[2]+.04],[g0[0]+.02,g0[1]-.02,g0[2]+.10],.31,.20,.05,UP)); 
def arc(ri,ro,a0,a1,n,w,wl=None,c=.02,ec=None):           # X軸まわりの円弧板。角度は+Z=0、+Y=90
    R=[]; ec=c if ec is None else ec; W0=w
    for k in range(n+1):
        t=math.radians(a0+(a1-a0)*k/n); e=ec if k in(0,n) else 0; w=wl if wl and k==n else W0
        R.append([[x,q*math.sin(t),q*math.cos(t)] for x,q in ((-w,ri),(w,ri),(w,ro-c-e),(w-c,ro-e),(-w+c,ro-e),(-w,ro-c-e))])
    return loft(R).out()
FA=U['forearm']; CV=FA['cover']; ga=sub(W['Gun_L'],e); onG=lambda m: rotm(m,PV['Gun_L'][2]).at(*ga)
EL('cover','armor',onG(arc(CV['inner_r'],CV['outer_r'],70,CV['angle'][1],3,.235,.175,c=.022,ec=.012)))
SP_=[(.352,69),(.352,86),(.352,102),(.20,104),(.185,86),(.20,69)]
for sg in (1,-1): EL(f'cover_side{sg}','armor',onG(plate_zy([[q*math.cos(math.radians(a)),q*math.sin(math.radians(a))] for q,a in SP_],.045,.012).at(sg*.208,0,0)))
EL('cover_panel','armor_light',onG(arc(CV['outer_r']-.01,.40,73,104,2,.13,c=.012)))
EL('hinge','steel',X(cyl(.10,.38,14,.02)).at(*sub(W['Gun_L'],e))); EL('hinge_cap','armor_light',X(cyl(.055,.51,10,.012)).at(*sub(W['Gun_L'],e))); EL('hose_socket','steel',place(cyl(.12,.08,12,.02),*[sub(p,e) for p in ([.98,-.51,-.55],[1.05,-.54,-.63])]))
# 支柱(三段)
sd=norm(sub(SB,SA)); L=.32
A('Strut_A_L','tube','armor_dark',rod([0,0,0],mul(sd,L),.05),False); A('Strut_B_L','tube','steel',rod(mul(sd,.09),mul(sd,.09+L),.038),False); A('Strut_C_L','rod','armor_light',rod([0,0,0],mul(sd,-L),.026),False)
B('strut_boss','frame',X(cyl(.075,.09,12,.015)).at(SA[0]+.02,SA[1],SA[2]),True)
# 砲
g=U['gun'];gy=g['center_y']
G('box','armor',loft([[[x,y+gy,z] for x,y in octo(w/2,h/2,c)] for z,w,h,c in ((-.20,.34,.44,.07),(-.15,.46,.60,.10),(.27,.46,.60,.10),(.36,.42,.52,.10))]))
G('rear','armor_dark',box(.36,.44,.2,.07).at(0,gy,-.27)); G('rear2','frame',box(.22,.26,.1,.04).at(0,gy,-.38)); G('top','armor_light',box(.28,.07,.26,.025).at(0,.115,-.03)); G('top_panel','armor',box(.14,.05,.15,.012).at(0,.14,.0))
HD=lambda w,y0,y1:[[w,y0],[w+.015,y1-.07],[w-.045,y1],[-w+.045,y1],[-w-.015,y1-.07],[-w,y0]]
DR=FA['drum']; G('drum','armor',arc(.12,DR['r_center'],*DR['angle'],5,DR['half_width'],c=.015))
G('hood','armor_dark',loft(flatten([[[x,y,z] for x,y in HD(w,y0,y1)] for z,w,y0,y1 in ((.24,.150,-.02,.158),(.26,.155,-.02,.17),(.35,.155,-.03,.225),(.42,.145,-.04,.215),(.46,.13,-.05,.20))]))); G('hood2','armor',loft(flatten([[[x,y,z] for x,y in HD(w,y0,y1)] for z,w,y0,y1 in ((.44,.12,-.05,.175),(.47,.125,-.05,.198),(.60,.115,-.05,.18),(.63,.105,-.05,.15))])))
G('hood_sand','sand',loft([[[x,y,z] for x,y in HD(w,-.02,y1)] for z,w,y1 in ((.490,.1315,.203),(.575,.1255,.1915))])); G('band','sand',loft([[[x,y+gy,z] for x,y in octo(w/2,h/2,.115)] for z,w,h in ((.345,.42,.52),(.36,.445,.545),(.42,.43,.52),(.435,.41,.50))]))
G('collar','armor',lathe([[.23,.42],[.27,.45],[.27,.52],[.25,.535]],14,.5).at(0,gy,0)); G('collar2','frame',lathe([[.23,.52],[.245,.53],[.245,.575],[.23,.585]],14,.5).at(0,gy,0))
G('ammo','armor_dark',box(.2,.40,.34,.045).at(.30,gy-.06,.0)); G('ammo_plate','armor_light',box(.04,.2,.2,.02).at(.39,gy-.02,.0)); G('ammo_step','frame',box(.12,.2,.14,.03).at(.27,gy+.02,.2)); G('inner','armor_dark',box(.08,.34,.4,.03).at(-.245,gy-.02,.02)); G('inner_plate','armor',box(.04,.18,.22,.015).at(-.285,gy-.02,.02))
G('under','armor_dark',box(.32,.08,.46,.03).at(0,-.50,.03)); G('under2','frame',box(.2,.06,.26,.02).at(0,-.545,.03)); G('hose_in','steel',cyl(.125,.09,12,.02).at(HI[0],HI[1],HI[2]-.10)); G('hose_in2','frame',cyl(.088,.12,12,.015).at(HI[0],HI[1],HI[2]-.04))
BA=lambda n,mat,m: A('Barrel_L',n,mat,m,world=False); b=U['barrels']
BA('base','frame',cyl(.205,.08,18,.015).at(0,0,.0)); BA('core','frame',cyl(.05,1.0,8,.01).at(0,0,.5)); BA('ring_a','steel',cyl(.19,.05,18,.012).at(0,0,b['rings_z'][0])); BA('ring_b','armor',cyl(.212,.07,18,.018).at(0,0,b['rings_z'][1]))
BA('block','steel',lathe([[.19,.95],[.21,.97],[.21,1.20],[.19,1.22]],12,.5))
BA('axis','steel',cyl(.03,.03,8,.008).at(0,0,1.225))
for i in range(6):
    x,y=.125*cos(pi*i/3),.125*sin(pi*i/3)
    BA(f'barrel{i}','armor_dark',lathe([[.048,.02],[.048,1.255],[.041,1.27],[.037,1.27],[.035,1.21]],10).at(x,y,0)); BA(f'bore{i}','bore',cyl(.034,.012,10,.003).at(x,y,1.22))
# ホース
for i in range(15):
    a,b_=HP[i],HP[i+1]; l=dist(a,b_)*1.12; r=U['hose']['radius']
    A(f'Hose_L_{i:02d}','ring','hose',place(lathe([[r*.8,-l/2],[r,-l*.28],[r,l*.28],[r*.8,l/2]],12,.5),a,b_))
# ---- 脚と顎センサー ----
GL=lambda n,mat,m: A('Gear_L',n,mat,m); G_=U['gear']; w=G_['wheel_deployed']; h=W['Gear_L']; wr=G_['wheel_radius']
for x in (.413,.527): B(f'gear_mount{x}','frame',box(.026,.13,.11,.01).at(x,-.425,1.030),True)
GL('trunnion','steel',X(cyl(.042,.15,12,.01)).at(*h)); kd=norm(sub([h[0],w[1],w[2]],h)); kn=[h[0],w[1],w[2]]
GL('leg','armor_dark',beam(h,add(h,mul(kd,.27)),.07,.085,.018)); GL('piston','steel',rod(add(h,mul(kd,.2)),kn,.027,10)); GL('knuckle','frame',X(cyl(.045,.075,10,.01)).at(*kn)); GL('axle','steel',X(cyl(.026,.15,10,.006)).at(.545,w[1],w[2]))
def unstow(m,c):                                  # 格納位置で作った部品を展開姿勢へ戻す
    out=m.at(c[0]-h[0],c[1]-h[1],c[2]-h[2]).rx(-75.8); return out.at(*h)
GL('lid','armor',unstow(box(.124,.016,.13,.005),[.480,-.42,.895])); GL('lid_arm','frame',unstow(box(.05,.05,.07,.008),[.470,-.392,.905]))
GL('tire','rubber',X(lathe([[.118,-.055],[.145,-.034],[.145,-.010],[.138,0],[.145,.010],[.145,.034],[.118,.055]],16)).at(*w)); GL('rim','armor',X(cyl(.083,.12,12,.008)).at(w[0]-.003,w[1],w[2])); GL('cap','armor_light',X(cyl(.038,.132,10,.008)).at(w[0]-.005,w[1],w[2]))
A('GearDoorOut_L','door','armor',box(.124,.018,.59,.005).at(-.064,0,.05),world=False); A('GearDoorIn_L','door','armor',box(.124,.018,.37,.005).at(.064,0,.005),world=False)
for n in ('Out','In'):
    for z in (-.13,.13): A(f'GearDoor{n}_L',f'hinge{z}','frame',cyl(.0125,.05,8,.003).at(0,.006,z),world=False)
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
    spec={"format":"SERA_MODELING_STUDIO_V1","name":"GATLING_HELI_BOSS_R05_ORIGINAL","review_resolution":1024,"clay_review":True,"grouped_export":True,
      "design_sheet":{"revision":D['revision'],"sha256":hashlib.sha256(raw).hexdigest()},
      "quad_authoring":{"format":"SERA_QUAD_AUTHORING_V1","asset_id":"GATLING_HELI_BOSS","stage":"silhouette","shape_hierarchy":"SERA_SHAPE_HIERARCHY_V1"},
      "materials":mats,"parts":parts}
    json.dump(spec,open(out,'w'),ensure_ascii=False,separators=(',',':'))
    q=sum(len(m.f) for *_,m in P); worst.sort(reverse=True)
    print('parts',len(P),'pivots',len(parts)-len(P),'quads',q,'tris',q*2,'warp>10:',[w for w in worst if w[0]>10][:20])
if __name__=='__main__': main(sys.argv[1])

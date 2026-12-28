# ヘヴィ(GHEAVY)の動き。flow.py の中で読み込まれ、同じ計算で解く。当たり・長さ・威力は今の表のまま
def keyof(row):
    """今の表の1コマを、鍵の形(腰, 腰の移動, 胸, 握り, 刃先, 足)と、刃の向きに直す"""
    rot={b:R.from_quat(np.array(row[j*4:j*4+4],float)) for j,b in enumerate(J)}; P_,Q_=fk(rot,np.array(row[76:79])/32767.); B,g=swordpose(row,P_,Q_); C=Q_['Chest']; d=-B.as_matrix()[:,2]
    e3=lambda q:tuple(q.as_euler('YXZ',degrees=True)); w=row[76:79]/32767.
    return (e3(Q_['Waist']),(w[1],w[2]),e3(C),tuple(C.inv().apply(g-P_['Chest'])),(np.degrees(np.arctan2(d[0],-d[2])),np.degrees(np.arcsin(np.clip(d[1],-1,1)))),tuple(tuple(P_['Foot_'+s]-P_['Waist']) for s in 'LR')),B.as_matrix()[:,0]
_t0,_F0=load(); GINFO={m[1]:json.loads(m[2]) for m in re.finditer(r'^    "(GHEAVY_\w+)": (\{"start".*?\}),?$',_t0,re.M)}; GST=json.loads(re.search(r'const STANCES = (\{.*\})',_t0)[1])['GHEAVY']
HA,HAe=keyof(_F0[GST['approach']]); HI,HIe=keyof(_F0[GST['idle']])
AIR_B=((-.44,-.47,.62),(.46,-.52,-.10)); STEP=((-.22,-.40,.30),(.24,-.52,.44))
def _hset():
    return pmap(_settle,[(((90,-47,0),(-.04,-.26),(124,-43,-26),(-.15,.11,-.51),(-150,-12),AIR_L),'',-1.),
      (((-88,-16,0),(.0,-.14),(-138,-17,10),(.30,.20,-.42),(134,-6),TR),'',0.),
      (((92,-50,0),(-.08,-.28),(122,-46,-22),(-.26,.13,-.42),(-160,-20),AIR_L),'',-1.),
      (((-90,-46,0),(-.06,-.26),(-136,-42,20),(.31,.12,-.42),(146,-22),AIR_R),'',0.),
      (((-72,1,4),(.20,.12),(-138,16,12),(.24,.35,-.35),(-162,16),FT(-48,-.38,-.52)),'TOP',1.)])
HEK,HER,HEV,HEM,HT=kept('heavypose',_hset)
def hret(t0,end,key,n):
    mid={'HK':[(.30,(-78,14),(.16,.40,-.38)),(.52,(-8,48),(.22,.34,-.30)),(.76,(82,46),(.24,.20,-.30))],'HR':[(.5,(150,16),(.27,.24,-.38))],'HT':[(.5,(170,26),(.27,.34,-.34))]}[key]; o=[]
    for u,d,g in mid:
        e=u*u*(3-2*u); m=lambda a,b:tuple(np.array(a)*(1-e)+np.array(b)*e); o.append(K(t0+n*u,m(end[0],HA[0]),m(end[1],HA[1]),m(end[2],HA[2]),g,d,tuple(m(a,b) for a,b in zip(end[5],HA[5]))))
    return o+[P(t0+n,mixp(HA,HI,.25)),P(t0+n+18,shift(HI,w=(HI[1][0]-.04,HI[1][1]))),P(t0+n+44,HI)]
def hclip(name,keys,end,key,**q):
    """今の技の情報(当たり・長さ・威力・つながり)をそのまま使い、動きだけを差し替える"""
    o=GINFO[name]; info={k_:v for k_,v in o.items() if k_ not in ('start','low','strike','from','sides')}; info['frm']=o['from']; info.update(q); c=o['cancel']; assert abs(keys[-1]['t']-c)<1e-6,name
    if side(name)=='L' and (info['hits'] or info.get('derive')):
        h=info['hits'][-1] if info['hits'] else -99
        for x in keys:
            if h<x['t']<c: u=min(1,(x['t']-h)/12.); x['g']=tuple(np.array(x['g'])*(1-u)+np.array(end[3])*u); C=x['C']; x['C']=(C[0]*(1-(.16*u if info['hits'] else 0)),)+tuple(C[1:])
    CL[name]=(keys+hret(c,end,key,o['length']-c),info)
OVH=[(.30,(150,30),(.27,.32,-.36)),(.62,(178,36),(.26,.42,-.30))]
ov=lambda T,a,b,L_:[P(u*T,mixp(a,b,u*u*(3-2*u),d=d,g=g)) for u,d,g in L_]
# 1段目: 担ぎから浮かせた振りかぶりで長く溜め、低い袈裟で左へ振り抜く
hclip('GHEAVY_1',[P(0,HA),P(10,mixp(HA,LR,.6,d=(170,16),g=(.29,.34,-.33))),P(19,LR),P(35,deep(LR,1.5))]+swingL(45,38,4,(-138,-16))+[P(60,settle(HEK)),P(80,HEK)],HEK,'HK',edge0=HAe,cuts=[(40,53)],keep=[(18,35)])
# 2段目: 振り抜いた流れのまま左肩へ担ぎ、右へ薙ぎ払う
hclip('GHEAVY_2',[P(0,HEK),P(8,mixp(HEK,LL,.42,d=(-166,-1),g=(-.18,.20,-.49))),P(14,mixp(HEK,LL,.85,d=(174,8),g=(-.08,.32,-.38))),P(20,LL),P(36,deep(LL,1.5))]+swingR(46,24,[k(49.6,(-56,-22,2),(.05,-.16),(-88,-21,8),(.29,.17,-.45),PLM(-74,20),LUN),k(55,(-88,-18,0),(.0,-.15),(-142,-18,10),(.30,.20,-.42),(128,-8),TR)])+[P(61,settle(HER)),P(80,HER)],HER,'HR',src='HK',cuts=[(41,54)],keep=[(19,36)])
# 3段目: 剣を持ち上げて右肩の上へ。そのまま溜める
_a=ov(44*.8,HER,HT,OVH); hclip('GHEAVY_3',[P(0,HER)]+_a+[P(44*.8,shift(HT,w=(HT[1][0]+.015,HT[1][1]-.01))),P(44,HT)],HT,'HT',src='HR',edge1='HT')
_h=lambda t,y:P(t,shift(HT,w=(HT[1][0]+y,HT[1][1]),W=(HT[0][0]+y*50,HT[0][1],HT[0][2]),C=(HT[2][0]+y*70,HT[2][1]-y*20,HT[2][2])))
hclip('GHEAVY_H',[P(0,HT)]+[_h(t,y) for t,y in ((5,-.03),(12,-.05),(42,-.06),(48,-.045),(55,-.09),(86,-.10),(92,-.085),(99,-.13),(118,-.14))],_h(0,-.14) and shift(HT,w=(HT[1][0]-.14,HT[1][1]),W=(HT[0][0]-7,HT[0][1],HT[0][2]),C=(HT[2][0]-9.8,HT[2][1]+2.8,HT[2][2])),'HT',edge0='HT',edge1='HT')
HHE=shift(HT,w=(HT[1][0]-.14,HT[1][1]),W=(HT[0][0]-7,HT[0][1],HT[0][2]),C=(HT[2][0]-9.8,HT[2][1]+2.8,HT[2][2]))
_ks=[P(0,HT),P(5,deep(HT,0,w=(HT[1][0]+.03,HT[1][1]+.02)))]+swingL(17,56,6,(-140,-18),34)+[P(33,settle(HEV,8,3)),P(72,HEV)]; _ks[0]['stage']=(72,2.5,1.2)
hclip('GHEAVY_A',_ks,HEV,'HK',edge0='HT',cuts=[(12,25)],keep=[(0,8)])
_b=shift(HEK,C=(108,-42,-20),g=(.03,.15,-.47),d=(-146,-14))
_ks=[P(0,HHE),P(5,deep(HHE,0))]+swingL(17,42,3,(-134,-14))+[P(32,_b),P(37,mixp(_b,LL,.42,d=(-166,0),g=(.0,.22,-.46))),P(42,mixp(_b,LL,.85,d=(174,9),g=(-.04,.32,-.38))),P(47,shift(LL,W=(74,1,-4),w=(.20,.11))),P(63,deep(LL,2,W=(77,1,-4),w=(.15,.12),C=(142,16,-12)))]+swingR(74,54,[k(77.6,(-54,-32,2),(.02,-.18),(-84,-30,12),(.28,.15,-.45),PLM(-74,34),LUN),k(83,(-88,-46,0),(-.08,-.26),(-140,-43,20),(.31,.13,-.42),(142,-22),AIR_R)])+[P(91,settle(HEM,6,2)),P(120,HEM)]
_ks[0]['stage']=(60,2.5,1.2); hclip('GHEAVY_M',_ks,HEM,'HR',edge0='HT',cuts=[(12,25),(69,82)],keep=[(0,8),(47,63)])
# 回り込みの一歩: 振り抜いた形のまま、進む向きへ体を傾けて運ぶ
for _n,_e,_k,_s in (('GHEAVY_R1',HEK,'HK',1),('GHEAVY_L1',HEK,'HK',-1),('GHEAVY_R2',HER,'HR',1),('GHEAVY_L2',HER,'HR',-1)):
    _y=np.sign(_e[2][0]); _m=lambda q:shift(_e,W=(_e[0][0]-_y*8*q,_e[0][1]+14*q,-9*_s*q),w=(_e[1][0]+.12*q,_e[1][1]+.08*q),C=(_e[2][0]-_y*10*q,_e[2][1]+12*q,_e[2][2]-10*_s*q),d=(_e[4][0]+_y*12*q,_e[4][1]+14*q),feet=tuple(tuple(np.array(a)*(1-q)+np.array(b)*q) for a,b in zip(_e[5],STEP if _s>0 else (STEP[1][:0]+(-.24,-.52,.44),(.22,-.40,.30)))))
    hclip(_n,[P(0,_e),P(12,_m(1)),P(28,_m(.94)),P(44,shift(_e,w=(_e[1][0]-.03,_e[1][1]))),P(48,_e)],_e,_k,src=_k)

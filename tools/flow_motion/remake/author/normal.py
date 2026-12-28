# ノーマル3段(assets/wr05/poses.gd)。1本の続いた動きとして解き、put5.py がノーマルの表の形へ直す。両手で握ったまま
def _row5():
    t=open(os.path.join(_dir,'../out/wr05_before.gd')).read(); g=lambda n:base64.b64decode(re.search(r'const %s = "([^"]+)"'%n,t)[1]); f=np.frombuffer(g('FRAMES'),'<i2').reshape(-1,89).astype(float)[1]; p=np.frombuffer(g('GRASPS'),'<i2').reshape(-1,9)[1]/32767.
    r=np.zeros(96); r[:76]=f[:76]; r[76:79]=f[86:89]; k_,_=keyof(r); rot={b:R.from_quat(f[j*4:j*4+4]) for j,b in enumerate(J)}; P_,Q_=fk(rot,f[86:89]/32767.); S=Q_['Hand_R']*R.from_quat(f[76:80]); d=S.apply([0,0,1.]); C=Q_['Chest']
    g_=P_['Hand_R']+Q_['Hand_R'].apply(p[:3])+d*(-.03)
    return k_[:3]+(tuple(C.inv().apply(g_-P_['Chest'])),(np.degrees(np.arctan2(d[0],-d[2])),np.degrees(np.arcsin(d[1]))))+k_[5:],S.apply([0,-1.,0])
NS,NSe=_row5()
NHIT=[19,60,133]; NEND=[27,66,147]
NE1=((76,-38,0),(-.02,-.17),(100,-36,-20),(.05,.17,-.47),(-128,-14),AIR_L); NE2=((-74,-18,0),(.02,-.13),(-114,-18,9),(.30,.20,-.43),(112,-8),TR); NE3=((78,-44,0),(-.08,-.26),(104,-42,-22),(.04,.16,-.47),(-136,-20),AIR_L)
_fl=lambda h,th,e:[k(h+3.6,(54,-34,0),(.00,-.13),(60,-30,-15),(.15,.25,-.48),PLN(-76,th),AIR_L)]
_lr=shift(LR,W=(-68,-1,4),C=(-130,15,12)); _up=shift(LR,w=(.34,.12),W=(-72,1,4),C=(-138,17,12),feet=FT(-48,-.38,-.52))
_nk=[P(0,NS),P(4.5,mixp(NS,_lr,.55,d=(156,18))),P(9,_lr),P(11.5,deep(_lr))]+[dict(x,t=max(x['t'],12.2+i*.01)) for i,x in enumerate(swingL(19,45)[:1])]+swingL(19,45)[1:5]+_fl(19,40,NE1)+[P(27,NE1),
 # 2段目: 振り抜いた形で一瞬止まり、腕を交差して左肩の上へ。右へ薙ぎ払う
 P(32,settle(NE1)),P(38,mixp(NE1,LL,.5,d=(-166,0),g=(-.02,.24,-.46),w=(.10,-.02))),P(42,mixp(NE1,LL,.88,d=(174,9),g=(-.04,.33,-.37))),P(46,LL),P(51,deep(LL))]+swingR(60,26,[k(63.4,(-54,-22,2),(.05,-.15),(-82,-21,8),(.29,.17,-.45),PLM(-72,20),LUN)])+[P(66,NE2),
 # 3段目: 頭の上を越えて右肩の上へ担ぎ直し、浮き上がりながら長く溜めて、縦に近い袈裟で叩き落とす
 P(69,settle(NE2,4,-4))]+[P(69+23*u,shift(mixp(NE2,_up,e),W=W,C=C,d=d,g=g)) for u,e,W,C,d,g in [
   (.24,.2,(-62,-12,0),(-92,-10,6),(74,30),(.26,.32,-.43)),(.46,.5,(-46,-4,0),(-72,4,4),(18,66),(.20,.45,-.36)),(.68,.8,(-56,0,2),(-98,12,8),(178,62),(.24,.47,-.26)),(.86,.95,(-68,1,3),(-126,16,11),(-172,30),(.25,.41,-.31))]]+[P(92,shift(_up,w=(.28,.11))),P(122,deep(_up,0,w=(.38,.12),W=(-75,1,4),C=(-143,17,12)))]+swingL(133,58)[:5]+_fl(133,36,NE3)+[P(141,settle(NE3)),P(147,NE3)]
CL['NORMAL_S']=(_nk,dict(hits=NHIT,cancel=147,length=147,total=147,edge0=NSe,cuts=[(h-5,h+4) for h in NHIT],keep=[(9,11),(46,51),(91,122)],frm=[],next={},damage=[0]*3,heavy=[]))

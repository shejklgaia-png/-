from gap import *
def hh(a):
    G,cy,cx,cz,LG,oa,od=a[:7]; W=(20+.45*(cy-4),-27,0) if len(a)<8 else a[7]; C=R.from_euler('YXZ',(cy,cx,cz),degrees=True); dd_=PLN(a[8],th) if len(a)>8 else hd; ee_=carry([hd,dd_],eh); M.OFF=off(dd_,ee_,oa,od)
    p=(W,(.06,-.09),(cy,cx,cz),grab(C,unit(V(*dd_)*1.88+M.OFF),V(*dd_),ee_,TS),dd_,AIR_R)
    try: r,i=one(p,ee_,SL=TS,line=1.,az=np.radians(G),LG=LG)
    finally: M.OFF=np.zeros(3)
    o=palm.rowinfo(r); L,Rr=o['L'],o['R']; dd=np.array(i['d']); A=lambda a,b:np.degrees(np.arccos(np.clip(a@b/np.linalg.norm(a)/np.linalg.norm(b),-1,1)))
    g=gaps(r); core=min(g[b] for b in ('Waist','Torso','Chest')); cr=max(cross(r,b) for b in ('Forearm_R','UpperArm_R','Forearm_L','UpperArm_L'))
    P_,Q_,B_,g_=view.world(np.asarray(r,float)); ln=A(Rr['f'],g_-B_.as_matrix()[:,2]*1.88-P_['Hand_R'])
    return dict(ln=ln,a=a,core=core,g=g,wl=A(L['f'],L['x']),bl=L['bend'],br=Rr['bend'],fr=A(Rr['f'],dd),wr=A(Rr['f'],Rr['x']),om=i['om'],cr=cr,r=r,i=i)
def sc(q): return -min(q['core'],10)*1.+3*max(0,q['br']-5)+1.5*max(0,q['fr']-10)+.4*max(0,q['wl']-88)+3*max(0,q['cr']-1)+2*max(0,q['om']-2)+.02*abs(q['a'][1]-30)
def pr5(q): print('線の開き%2d'%q['ln'],q['a'],'胴体とのすき間 %5.1f (腰%.0f 腹%.0f 胸%.0f 頭%.0f)'%(q['core'],q['g']['Waist'],q['g']['Torso'],q['g']['Chest'],q['g']['Head']),'| 右ひじ%2d 前腕と刃%2d 右手首%3d | 左手首%3d 左ひじ%3d | 傾け%d 腕と柄%d'%(q['br'],q['fr'],q['wr'],q['wl'],q['bl'],q['om'],q['cr']))
if __name__=='__main__':
    X=[tuple(x) for x in eval(sys.argv[1])]
    for q in sorted(pmap(hh,X),key=sc)[:int(sys.argv[2])]: pr5(q)

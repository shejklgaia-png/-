from hit3 import *
def off(p,e,a,deg):
    d=V(*p); return (e*np.cos(np.radians(a))+np.cross(-d,e)*np.sin(np.radians(a)))*1.88*np.tan(np.radians(deg))
def gh(a):
    G,ph_,cy,cx,cz,LG,oa,od=a; hd_=PLN(ph_,th); eh_=carry([PLN(4,th),hd_],eh); C=R.from_euler('YXZ',(cy,cx,cz),degrees=True); M.OFF=off(hd_,eh_,oa,od)
    p=((cy*.4+18,-27,0),(.06,-.09),(cy,cx,cz),grab(C,unit(V(*hd_)*1.88+M.OFF),V(*hd_),eh_,TS),hd_,AIR_R); r,i=one(p,eh_,SL=TS,line=1.,az=np.radians(G),LG=LG); M.OFF=np.zeros(3); o=palm.rowinfo(r); L,Rr=o['L'],o['R']; dd=np.array(i['d']); A=lambda a,b:np.degrees(np.arccos(np.clip(a@b/np.linalg.norm(a)/np.linalg.norm(b),-1,1)))
    rot={b:R.from_quat(np.array(r[j*4:j*4+4],float)) for j,b in enumerate(J)}; P_,_=fk(rot,np.array(r[76:79])/32767); tip=A(Rr['f'],np.array(i['tip'])-P_['Hand_R'])
    return a,A(L['f'],L['x']),L['bend'],Rr['bend'],A(Rr['f'],dd),A(Rr['f'],Rr['x']),i['om'],np.degrees(np.arctan2(dd[0],-dd[2])),[cross(r,b) for b in ('Forearm_R','UpperArm_R','Forearm_L')],body(r),r,i,tip
sc=lambda q:3*max(0,sum(q[9].values())-4)+2*max(0,q[3]-5)+2*max(0,q[12]-12)+.5*max(0,q[1]-88)+2*max(0,max(q[8])-1)+q[6]
if __name__=='__main__':
    X=[tuple(eval(x)) for x in sys.argv[1].split(';')] if len(sys.argv)>1 else list(itertools.product((205,),(4,),(4,22),(-20,),(-4,),(.29,),(0,60,120,180,240,300),(9,16)))
    Q=pmap(gh,X)
    for q in sorted(Q,key=sc)[:16]: print('剣先への開き%2d'%q[12],end=' '); ph(q[:12])

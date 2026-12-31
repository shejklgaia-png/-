"""3段目の振り抜き→すぐ1段目の持ち替えを、ゲームを動かさずに見る: pickup.py 表(assets/wr05/poses.gd)
途中で剣を立てる形(刃の向き、剣のY軸、左の手首)を変えて、頭と胸からのすき間、腕の届かなさ、手首の曲がり、1コマの動きを出す。
ここで決めた値を scripts/sera_wr05.gd の PICKUP_* に書く"""
from lib import *; import sys
N=Normal(sys.argv[1])
def st(i):
    rot,so,P,Q,S,o=N.pose(i); q=Q['Chest'].inv(); c=P['Chest']; f=lambda v:q.apply(v-c); return dict(rot=rot,so=so,o=f(o),S=q*S,wl=(f(P['Hand_L']),q*Q['Hand_L']),wr=(f(P['Hand_R']),q*Q['Hand_R']),sl=f(P['UpperArm_L']),sr=f(P['UpperArm_R']),el=f(P['Forearm_L']),er=f(P['Forearm_R']),head=f(P['Head']+Q['Head'].apply([0,.12,-.02])))
def hold(s,k): return s['S'].inv().apply(s[k][0]-s['o']), s['S'].inv()*s[k][1]
sl=lambda a,b,t:a*R.from_rotvec((a.inv()*b).as_rotvec()*t)
def through(a,b,c,u,um,mix,w=.28):
    W=SM((u-um+w)/(2*w)); A=mix(a,b,u/um); B=mix(b,c,(u-um)/(1-um)); return mix(A,B,W)
lin=lambda a,b,t:a+(b-a)*t
def basis(z,yhint):
    z=np.array(z,float); z/=np.linalg.norm(z); y=np.array(yhint,float); y-=z*(y@z); y/=np.linalg.norm(y); return R.from_matrix(np.stack([np.cross(y,z),y,z],1))
def pt(p,a,b): t=np.clip((p-a)@(b-a)/((b-a)@(b-a)),0,1); return np.linalg.norm(p-a-t*(b-a))
def ik(root,wrist,pole,l1,l2):
    v=wrist-root; d=np.linalg.norm(v); n=v/d; D=min(d,l1+l2-.0005); p=pole-n*(pole@n); p/=np.linalg.norm(p); x=(D*D+l1*l1-l2*l2)/(2*D); return root+n*x+p*np.sqrt(max(0,l1*l1-x*x)),d-D
def sim(src,zm,ym,wm,um=.5,bow=(.05,.02,-.17),nearend=.72,polL=(-.75,-.25,-.6),polR=(.75,-.25,-.6),show=False,T=15):
    a,b=st(src),st(14); hl0,hl1=hold(a,'wl'),hold(b,'wl'); hr1=hold(b,'wr'); Qm=basis(zm,ym); wm=np.array(wm); out=[]; prev=None
    for k in range(T):
        ph=(k+1)/14.4; f=min(1,ph); f=f*f*(3-2*f); u=f
        S=through(a['S'],Qm,b['S'],u,um,sl); wl=through(a['wl'][0],wm,b['wl'][0],u,um,lin); s=SM((u-.15)/.8); h=hl0[0]*(1-s)+hl1[0]*s
        o=wl-S.apply(h); near=SM(u/nearend); wr_t=o+S.apply(hr1[0]); wr=a['wr'][0]*(1-near)+wr_t*near+np.array(bow)*np.sin(np.pi*near)
        sL,sR=[a[x]*(1-u)+b[x]*u for x in('sl','sr')]; eL0=lambda s,e,r,w:(lambda n:(s[e]-s[r])-n*((s[e]-s[r])@n))((s[w][0]-s[r])/np.linalg.norm(s[w][0]-s[r]))
        def pole(e,r,w,mid): 
            x,y=eL0(a,e,r,w),eL0(b,e,r,w); x/=np.linalg.norm(x);y/=np.linalg.norm(y); m=np.array(mid)/np.linalg.norm(mid); q=x+(m-x)*SM(u/.35); return q+(y-q)*SM((u-.6)/.4)
        EL,dL=ik(sL,wl,pole('el','sl','wl',polL),.2402,.2691); ER,dR=ik(sR,wr,pole('er','sr','wr',polR),.2434,.2691)
        d=S.apply([0,0,1]); tip=o+d*1.92; pom=o-d*.35; hd=a['head']*(1-u)+b['head']*u; cy=np.radians(-(-107+214*u)); tw=R.from_euler('y',cy).apply(tip)
        fl=(wl-EL)/np.linalg.norm(wl-EL); wb=np.degrees(np.arccos(np.clip(fl@(S*hl1[1]).apply([-1,0,0]),-1,1))); frr=(wr-ER)/np.linalg.norm(wr-ER); wbr=np.degrees(np.arccos(np.clip(frr@(S*hr1[1]).apply([1,0,0]),-1,1)))
        row=[pt(hd,pom,tip)*100,pt(np.array([0,.08,0]),pom,tip)*100,dL*100,dR*100,wb,wbr]
        if prev: row+= [np.degrees((prev[0].inv()*S).magnitude()),np.linalg.norm(tw-prev[1])*100,np.linalg.norm(wr-prev[2])*100]
        prev=(S,tw,wr); out.append(row)
        if show: print(k,'u%.2f'%u,'柄',np.round(o,2),'刃',np.round(d,2),'頭%.0f 胸%.0f 届かなさL%.0f R%.0f 手首L%.0f R%.0f'%tuple(row[:6]),('剣の回り%.0f 剣先%.0fcm 右手%.0f'%tuple(row[6:]) if len(row)>6 else ''),'世界の刃',np.round(R.from_euler('y',cy).apply(d),2))
    return out
if __name__=='__main__':
    for s in (148,230,240): print('元の行',s); sim(s,(.25,.93,.1),(.3,-.1,.95),(-.12,.34,-.32),show=True)

from hit5 import *
def two(ph_,Wv,w,Cv,LG,oa,od,feet=AIR_R):
    """右腕を伸ばしたまま、斬る面の上の位相 ph_ に刃がある両手の姿勢"""
    d=PLN(ph_,th); e=carry([PLN(x,th) for x in np.linspace(4,ph_,8)],eh); C=R.from_euler('YXZ',Cv,degrees=True); M.OFF=off(d,e,oa,od); p=(Wv,w,Cv,grab(C,unit(V(*d)*1.88+M.OFF),V(*d),e,TS),d,feet)
    try: r,i=one(p,e,SL=TS,line=1.,az=np.radians(205),LG=LG)
    finally: M.OFF=np.zeros(3)
    return r,i
def free(ph_,Wv,w,Cv,g,LG,feet=AIR_R):
    d=PLN(ph_,th); e=carry([PLN(x,th) for x in np.linspace(4,ph_,12)],eh); return one((Wv,w,Cv,g,d,feet),e,SL=TS,line=0.,az=np.radians(205),LG=LG)
def job(a): n,f,q=a; r,i=globals()[f](*q); return n,r,i
def rep5(n,r,i):
    g=gaps(r); show(n,r,i); print('   すき間 腰%.0f 腹%.0f 胸%.0f 頭%.0f 首%.0f ももL%.0f ももR%.0f'%tuple(g[b] for b in ('Waist','Torso','Chest','Head','Neck','Thigh_L','Thigh_R')),'腕と柄',max(cross(r,b) for b in ('Forearm_R','UpperArm_R','Forearm_L','UpperArm_L')))
if __name__=='__main__':
    X=[('pre1','free',(60,(-22,-30,-6),(.09,-.03),(-36,-10,-30),(.22,.32,-.52),.41)),('pre2','free',(60,(-22,-30,-6),(.09,-.03),(-28,-10,-30),(.28,.30,-.50),.36)),
       ('out3','free',(134,(-36,-17,0),(.12,-.01),(-72,-4,-8),(.32,.47,-.36),.33)),
       ('aft1','two',(-28,(6,-42,-10),(.05,-.11),(14,-22,-40),.41,94,12)),('aft2','two',(-28,(10,-42,-10),(.05,-.11),(26,-22,-38),.38,94,12)),('aft3','two',(-50,(22,-40,-6),(.04,-.13),(36,-24,-32),.38,94,12))]
    o=pmap(job,X); cells=[]
    for n,r,i in o: rep5(n,r,i); cells+=[view.label(view.draw(r,c,300,dist=6.2),n+' '+c) for c in ('game','left','top','front')]
    view.sheet(cells,8,'/tmp/claude-0/s/293457622661/scratchpad/p5.png')

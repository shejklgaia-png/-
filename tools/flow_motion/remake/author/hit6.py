from hit5 import *
def front(q):
    """握り(右手)が、胸の正面からどれだけ横へずれているか(度。0=真正面、右が正)と、前へ出た量"""
    rot={b:R.from_quat(np.array(q['r'][j*4:j*4+4],float)) for j,b in enumerate(J)}; P,Q=fk(rot,np.array(q['r'][76:79])/32767.); g=Q['Chest'].inv().apply(P['Hand_R']+Q['Hand_R'].apply(M.GR)-P['Chest']); return np.degrees(np.arctan2(g[0],-g[2])),-g[2]
def sc6(q): f=front(q)[0]; return -.5*min(q['bl'],100)-4*min(q['core'],4)+4*max(0,q['br']-5)+4*max(0,q['ln']-10)+.5*max(0,q['wl']-90)+3*max(0,q['cr']-1)+3*max(0,q['om']-2)+.5*max(0,abs(f)-20)+1.*max(0,-q['a'][3]-24)
if __name__=='__main__':
    X=[tuple(x) for x in eval(sys.argv[1])]; Q_=sorted(pmap(hh,X),key=sc6)[:int(sys.argv[2])]
    for q in Q_: print('正面から%3.0f度 前へ%.2f'%front(q),end=' '); pr5(q)

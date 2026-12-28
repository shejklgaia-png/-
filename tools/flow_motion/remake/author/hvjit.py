"""表の中の、腕と体の1コマの回り(胸から見た向き)を並べる: hvjit.py poses.gd"""
import sys,re,json,gzip,base64; import numpy as np; from rig import J,fk,unrow
def load(p):
    t=open(p).read(); F=np.frombuffer(gzip.decompress(base64.b64decode(re.search(r'const FRAMES = "([^"]+)"',t)[1])),'<i2').reshape(-1,96).copy()
    return t,F,{m[1]:json.loads(m[2]) for m in re.finditer(r'^    "(\w+)": (\{"start".*\}),?$',t,re.M)}
def local(F):
    out={}
    P=[fk(unrow(r)[0],unrow(r)[1]) for r in F.astype(float)]
    for k in ('Torso','Chest'): out[k]=[q[k] for p,q in P]
    for k in ('Shoulder_L','UpperArm_L','Forearm_L','Hand_L','Shoulder_R','UpperArm_R','Forearm_R','Hand_R'): out[k]=[q['Chest'].inv()*q[k] for p,q in P]
    for k in ('Thigh_L','LowerLeg_L','Thigh_R','LowerLeg_R'): out[k]=[q['Waist'].inv()*q[k] for p,q in P]
    return {k:np.array([0]+[np.degrees((a.inv()*b).magnitude()) for a,b in zip(v,v[1:])]) for k,v in out.items()}
if __name__=='__main__':
    t,F,C=load(sys.argv[1])
    for n in sys.argv[2:]:
        c=C[n]; w=local(F[c['start']:c['start']+min(c['length'],int(60))+1]); print(n,'当',c['hits'],'cancel',c['cancel'])
        for k in ('Chest','UpperArm_L','Forearm_L','Hand_L','UpperArm_R','Forearm_R','Hand_R','Thigh_R'): print('  %-10s'%k,' '.join('%2.0f'%x for x in w[k][1:46]))

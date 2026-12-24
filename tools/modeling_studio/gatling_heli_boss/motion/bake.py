"""ガトリングヘリの動作を作り、ゲーム用GLBに焼き込む(30fps)。python3 bake.py 元.glb 出力.glb
動きの設計は moves.py。ここは骨の計算: 腕と砲の角度から、支柱の伸縮とホースのたわみを毎フレーム求める。"""
import json,struct,sys,os,math
import numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
FPS=30; U=1.2; r=math.radians
def load(p):
    b=open(p,'rb').read();n=struct.unpack('<I',b[12:16])[0];return json.loads(b[20:20+n]),bytearray(b[28+n:])
def save(p,j,d):
    d+=b'\0'*(-len(d)%4);j['buffers'][0]['byteLength']=len(d);s=json.dumps(j,ensure_ascii=False,separators=(',',':')).encode();s+=b' '*(-len(s)%4)
    open(p,'wb').write(struct.pack('<4sIII4s',b'glTF',2,12+8+len(s)+8+len(d),len(s),b'JSON')+s+struct.pack('<I4s',len(d),b'BIN\0')+bytes(d))
def ax(a,d): h=r(d)/2;q=[0,0,0,math.cos(h)];q[a]=math.sin(h);return np.array(q)
def qm(a,b): x,y,z,w=a;X,Y,Z,V=b;return np.array([w*X+x*V+y*Z-z*Y,w*Y-x*Z+y*V+z*X,w*Z+x*Y-y*X+z*V,w*V-x*X-y*Y-z*Z])
def qv(q,v): u=q[:3];t=2*np.cross(u,v);return v+q[3]*t+np.cross(u,t)
def eul(x,y,z): return qm(qm(ax(1,y),ax(0,x)),ax(2,z))       # 設計の順 Y・X・Z
def arc(a,b):
    a=a/np.linalg.norm(a);b=b/np.linalg.norm(b);q=np.append(np.cross(a,b),1+a@b);return q/np.linalg.norm(q)
class Rig:
    def __init__(s,j):
        s.j=j;s.N={n['name']:(i,n) for i,n in enumerate(j['nodes']) if 'mesh' not in n and n.get('name')!='Scene'}
        s.T={k:np.array(n.get('translation',[0,0,0]),float) for k,(i,n) in s.N.items()};s.Q={k:np.array(n.get('rotation',[0,0,0,1]),float) for k,(i,n) in s.N.items()}
        s.hose={}
        for k in 'LR':
            m=1 if k=='L' else -1;c=[s.T[f'Hose_{k}_{i:02d}'] for i in range(15)]
            P=[None]*16; HP=np.array(json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'hose_path.json'))))*U   # 静止時の16点(左・設計座標)
            HP=HP*[m,1,1]-(s.T['Shoulder_'+k]+s.T['ShoulderPitch_'+k]+s.T['Elbow_'+k]); s.hose[k]=HP
            assert np.abs((HP[:-1]+HP[1:])/2-np.array(c)).max()<1e-4
    def frame(s,c):
        """c: 動きの値(度・m)。左右は L/R の添え字。戻り値 骨名→(位置,回転)"""
        g=lambda k,d=0: float(c.get(k,d)); o={k:[s.T[k].copy(),s.Q[k].copy()] for k in s.N}
        def rot(n,x=0,y=0,z=0): o[n][1]=qm(s.Q[n],eul(x,y,z))
        o['Body'][0]+=[g('bx'),g('by'),g('bz')];rot('Body',g('pitch'),g('yaw'),g('roll'))
        rot('MainRotor',y=g('main'));rot('TailRotor',x=g('tail'));rot('ChinSensor',g('chx'),g('chy'));rot('TailGear',-156.2*g('gt'))
        for k,m in(('L',1),('R',-1)):
            v=lambda n:g(n+k)
            rot('Shoulder_'+k,z=v('sz')*m);rot('ShoulderPitch_'+k,x=v('sx'));rot('Elbow_'+k,x=v('ex'));rot('Gun_'+k,v('gx'),v('gy')*m);rot('Barrel_'+k,z=v('spin'))
            rot('Gear_'+k,x=75.8*v('g'));rot('GearDoorOut_'+k,z=-90*m*v('d'));rot('GearDoorIn_'+k,z=90*m*v('d'));rot('TailDoor_'+k,z=-90*m*g('dt'))
            # 支柱: 胴の付け根から肘の軸へ向け、3段を均等に伸ばす
            q1=o['Shoulder_'+k][1];q2=qm(q1,o['ShoulderPitch_'+k][1]);e=s.T['Shoulder_'+k]+qv(q1,s.T['ShoulderPitch_'+k])+qv(q2,s.T['Elbow_'+k])
            a=s.T['Strut_A_'+k];d0=s.T['Strut_C_'+k]-a;d1=e-a;q=arc(d0,d1);l0,l1=np.linalg.norm(d0),np.linalg.norm(d1);u=d1/l1
            for n in 'ABC': o[f'Strut_{n}_{k}'][1]=q
            o['Strut_B_'+k][0]=a+u*(l1-l0)/2; o['Strut_C_'+k][0]=e
            # ホース: 肘側の口は固定、砲側の口は砲と一緒に動く。間は節の長さを保って曲げる
            P=s.hose[k];gt,gq=s.T['Gun_'+k],qm(o['Gun_'+k][1],s.Q['Gun_'+k]*[-1,-1,-1,1]);moved=np.array([gt+qv(gq,p-gt) for p in P]);L=np.linalg.norm(np.diff(P,axis=0),axis=1)
            w=np.clip((np.arange(16)-1)/13,0,1);w=(w*w*(3-2*w))[:,None];p=P*(1-w)+moved*w;fix=np.array([1,1]+[0]*12+[1,1],bool)
            for _ in range(60):
                for st in (0,1):
                    i=np.arange(st,15,2);d=p[i+1]-p[i];n=np.linalg.norm(d,axis=1);c_=(d*((n-L[i])/n)[:,None]);wa,wb=~fix[i],~fix[i+1];t=np.maximum(wa.astype(int)+wb,1)[:,None]
                    p[i]+=c_*wa[:,None]/t;p[i+1]-=c_*wb[:,None]/t
            s.stretch=max(getattr(s,'stretch',0),np.abs(np.linalg.norm(np.diff(p,axis=0),axis=1)/L-1).max())
            for i in range(15): o[f'Hose_{k}_{i:02d}']=[(p[i]+p[i+1])/2,arc(P[i+1]-P[i],p[i+1]-p[i])]
        return o
    def world(s,o):
        W={};ch={}
        def go(i,t,q):
            n=s.j['nodes'][i];nm=n.get('name')
            if nm in o: a,b=o[nm];t=t+qv(q,a);q=qm(q,b)
            if 'mesh' in n: W[i]=(t,q)
            else: W[nm]=(t,q)
            for c in n.get('children',[]): go(c,t,q)
        go(s.j['scenes'][0]['nodes'][0],np.zeros(3),np.array([0,0,0,1.]));return W
    def points(s,d):                                       # 部品ごとの頂点(骨ローカル)
        j=s.j;R={}
        for i,n in enumerate(j['nodes']):
            if 'mesh' in n: R[i]=np.unique(np.concatenate([acc(j,d,p['attributes']['POSITION']) for p in j['meshes'][n['mesh']]['primitives']]).round(4),axis=0)
        return R
def acc(j,d,i):
    a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];k={'SCALAR':1,'VEC3':3,'VEC4':4}[a['type']];return np.frombuffer(d,np.float32,a['count']*k,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,k)
def rotv(q,V): u=q[:3];t=2*np.cross(u,V);return V+q[3]*t+np.cross(u,t)
def put(j,d,A,ty):
    d+=b'\0'*(-len(d)%4);A=np.asarray(A,np.float32);j['bufferViews'].append({'buffer':0,'byteOffset':len(d),'byteLength':A.nbytes});d+=A.tobytes();a={'bufferView':len(j['bufferViews'])-1,'componentType':5126,'count':len(A),'type':ty}
    if ty=='SCALAR': a['min'],a['max']=[float(A.min())],[float(A.max())]
    j['accessors'].append(a);return len(j['accessors'])-1
def bake(j,d,rig,clip):
    F=round(clip['T']*FPS);O=[rig.frame(clip['at'](f/FPS)) for f in range(F+1)];ti=put(j,d,[f/FPS for f in range(F+1)],'SCALAR');te=put(j,d,[0,clip['T']],'SCALAR')
    A={'name':clip['name'],'samplers':[],'channels':[],'extras':{'label':clip['label'],'note':clip['note'],'thumb':clip['thumb'],'events':clip.get('events',{})}}
    for n,(i,_) in rig.N.items():
        if n=='Root' or n.startswith('Muzzle'): continue
        for w,path,ty in((0,'translation','VEC3'),(1,'rotation','VEC4')):
            V=np.array([o[n][w] for o in O])
            if w:
                for f in range(1,len(V)):
                    if V[f]@V[f-1]<0: V[f]*=-1
            flat=np.abs(V-V[0]).max()<1e-6
            if flat and w==0 and np.abs(V[0]-rig.T[n]).max()<1e-6 and not n.startswith(('Body','Hose','Strut')): continue
            A['samplers'].append({'input':te if flat else ti,'output':put(j,d,V[[0,-1]] if flat else V,ty),'interpolation':'LINEAR'});A['channels'].append({'sampler':len(A['samplers'])-1,'target':{'node':i,'path':path}})
    j.setdefault('animations',[]).append(A);return O
if __name__=='__main__':
    import moves
    j,d=load(sys.argv[1]);rig=Rig(j);moves.prepare(rig,d)
    for c in moves.CLIPS: bake(j,d,rig,c);print(c['name'],c['T'],'秒','ホースの節の伸び',round(rig.stretch*100,2),'%')
    save(sys.argv[2],j,d);print(os.path.getsize(sys.argv[2]))

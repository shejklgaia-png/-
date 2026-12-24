"""動作の全区間を0.1秒おきに実形状で接触検査する。静止姿勢で既にある接触は除く。
python3 clash_motion.py frames 元.glb 書き出し.json  →  blender -b --python clash_motion.py -- model.blend 書き出し.json 分担 総数"""
import sys,json,os
if 'bpy' not in sys.modules and len(sys.argv)>1 and sys.argv[1]=='frames':
    sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)));import moves;from bake import *
    j,d=load(sys.argv[2]);rig=Rig(j);moves.prepare(rig,d);R=[['rest',0,{k:[list(rig.T[k]),list(rig.Q[k])] for k in rig.N}]]
    for c in moves.CLIPS:
        for f in range(0,round(c['T']*30)+1,3): R.append([c['name'],f/30,{k:[list(map(float,v[0])),list(map(float,v[1]))] for k,v in rig.frame(c['at'](f/30)).items()}])
    json.dump(R,open(sys.argv[3],'w'));print(len(R));sys.exit()
import bpy
from mathutils import Quaternion,Vector
from mathutils.bvhtree import BVHTree
a=sys.argv[sys.argv.index('--')+1:];bpy.ops.wm.open_mainfile(filepath=a[0]);O=bpy.data.objects;M=[o for o in O if o.type=='MESH'];R=json.load(open(a[1]));k,n=int(a[2]),int(a[3])
def grp(o):
    p=o.parent.name
    if p in('MainRotor','TailRotor'): return p
    for h,g in(('Hose','hose'),('Strut','strut'),('Shoulder_','hinge'),('ShoulderPitch','arm'),('Elbow','elbow'),('Gun','gun'),('Barrel','gun')):
        if p.startswith(h): return g+'_'+('L' if '_L' in p else 'R')
    return 'door' if 'Door' in p else 'gear' if 'Gear' in p else 'body'
G={}
for o in M: G.setdefault(grp(o),[]).append(o)
# 動かない組(同じ剛体どうし)は見ない。支柱は軸受けと、ホースは口金とつながっている
PAIR=[('hinge_L','body'),('arm_L','hinge_L'),('arm_L','body'),('elbow_L','arm_L'),('elbow_L','hinge_L'),('elbow_L','body'),('gun_L','elbow_L'),('gun_L','arm_L'),('gun_L','hinge_L'),('gun_L','body'),('hose_L','body'),('hose_L','arm_L'),('hose_L','hinge_L'),('hose_L','elbow_L'),('hose_L','gun_L'),('strut_L','body'),('strut_L','gun_L'),('strut_L','hinge_L'),('strut_L','hose_L'),('gear','gun_L'),('gear','elbow_L'),('gear','body'),('gear','door'),('door','body'),('door','gun_L'),('door','elbow_L'),('MainRotor','gun_L'),('MainRotor','body'),('TailRotor','body')]
PAIR+=[tuple(x.replace('_L','_R') for x in p) for p in PAIR if any('_L' in x for x in p)]+[('gun_L','gun_R')]
def pose(f):
    for nm,(t,q) in f.items():
        o=O.get(nm)
        if o: o.rotation_mode='QUATERNION';o.location=(t[0],-t[2],t[1]);o.rotation_quaternion=Quaternion((q[3],q[0],-q[2],q[1]))
    bpy.context.view_layer.update()
def tree(g):
    V=[];F=[];N=[]
    for o in G[g]:
        b=len(V);m=o.matrix_world;V+=[m@v.co for v in o.data.vertices]
        for p in o.data.polygons: q=[b+i for i in p.vertices];F+=[(q[0],q[i],q[i+1]) for i in range(1,len(q)-1)];N+=[o.name]*(len(q)-2)
    return BVHTree.FromPolygons(V,F,all_triangles=True),N
def hits(f):
    pose(f);T={g:tree(g) for g in G};return {(T[x][1][i],T[y][1][j]) for x,y in PAIR for i,j in T[x][0].overlap(T[y][0])}
base=hits(R[0][2]);out={}
for c,t,f in R[1:][k::n]:
    for h in hits(f)-base: out.setdefault('|'.join(h),[]).append([c,round(t,2)])
print('MCLASH '+json.dumps(out))

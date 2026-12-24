"""各面から光線を飛ばし、どの姿勢でも外へ抜けない面(=見えない面)を探す。分割実行用
   blender --python visible.py -- model.blend 出力.json 分割番号 分割数"""
import bpy,bmesh,sys,math,json,random,time
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
src,out,part,num=sys.argv[-4],sys.argv[-3],int(sys.argv[-2]),int(sys.argv[-1]);bpy.ops.wm.open_mainfile(filepath=src)
O=bpy.data.objects;M=sorted((o for o in O if o.type=='MESH'),key=lambda o:o.name);R={o.name:o.matrix_basis.copy() for o in O if o.type=='EMPTY'};up=bpy.context.view_layer.update;r=math.radians
def turn(n,x=0,y=0,z=0): O[n].matrix_basis=R[n]@Matrix.Rotation(-r(z),4,'Y')@Matrix.Rotation(r(y),4,'Z')@Matrix.Rotation(r(x),4,'X')
#      肩開,肩振,肘,砲上下,砲左右, 脚,扉, 回転(ロータ,銃身)
POSE=[(0,0,0,0,0,0,0,0),(0,-12,5,-14,-4,1,1,20),(30,-45,0,0,0,1,0,45),(30,30,0,-28,8,.5,0,10),(0,30,30,30,0,0,0,30),(17,-40,0,-9,0,1,1,70),(5,24,5,-28,-8,0,0,15),(0,-45,28,17,0,.75,.5,55),(22,-10,0,30,20,.25,0,5)]
def pose(sz,sx,ex,gx,gy,f,d,ro):
    for s,k in(('L',1),('R',-1)):
        turn('Shoulder_'+s,z=sz*k);turn('ShoulderPitch_'+s,x=sx);turn('Elbow_'+s,x=ex);turn('Gun_'+s,x=gx,y=gy*k);turn('Barrel_'+s,z=0);O['Barrel_'+s].matrix_basis=R['Barrel_'+s]@Matrix.Rotation(r(ro),4,'Y')
        turn('Gear_'+s,x=75.8*f);turn('GearDoorOut_'+s,z=-90*k*d);turn('GearDoorIn_'+s,z=90*k*d);turn('TailDoor_'+s,z=-90*k*d)
    turn('TailGear',x=-156.2*f);turn('MainRotor',y=ro);O['TailRotor'].matrix_basis=R['TailRotor']@Matrix.Rotation(r(ro),4,'X');turn('ChinSensor',y=ro*.6-20);up()
random.seed(7);DIR=[]
for i in range(48):                                            # 余弦重みの半球(層化)
    u=(i+.5)/48;a=i*2.399963;s=math.sqrt(u);DIR.append((s*math.cos(a),s*math.sin(a),math.sqrt(1-u)))
for o in M:                                                     # 判定も削除も三角形ごと(cull.pyと同じ分割)
    if o.data.users>1: o.data=o.data.copy()
    b=bmesh.new();b.from_mesh(o.data);bmesh.ops.triangulate(b,faces=b.faces[:],quad_method='FIXED');b.to_mesh(o.data);b.free()
def samples(area,edge):                                             # 面積に応じて6〜40点。角の近くも見る
    n=min(60,max(8,int(area/.0012),int(edge/.012)));L=[(.96,.02,.02),(.02,.96,.02),(.02,.02,.96)]
    for i in range(n-3):
        u,v=(.5+i*.7548777)%1,(.5+i*.5698403)%1
        if u+v>1: u,v=1-u,1-v
        L.append((1-u-v,u,v))
    return L
F=[(o,p.index,[o.data.vertices[i].co.copy() for i in p.vertices]) for o in M for p in o.data.polygons]
todo=[i for i in range(len(F)) if i%num==part and not F[i][0].parent.name.startswith(('Hose','Strut'))];hits=dict.fromkeys(todo,0);NEED=1;t=time.time()
for q in POSE:
    pose(*q);V=[];I=[]
    for o in M:
        if o.parent.name.startswith(('Hose','Strut')): continue  # 動作で向きが変わるので、隠す側に数えない
        k=len(V);V+=[o.matrix_world@v.co for v in o.data.vertices];I+=[[k+i for i in p.vertices] for p in o.data.polygons]
    T=BVHTree.FromPolygons(V,I);left=[]
    for i in todo:
        o,_,c=F[i];w=[o.matrix_world@v for v in c];n=(w[1]-w[0]).cross(w[2]-w[0]);area=n.length/2;n.normalize();edge=max((w[1]-w[0]).length,(w[2]-w[1]).length,(w[0]-w[2]).length);x=n.orthogonal().normalized();y=n.cross(x);h=0
        for s in samples(area,edge):
            p=w[0]*s[0]+w[1]*s[1]+w[2]*s[2]+n*3e-4
            for d in DIR:
                if T.ray_cast(p,x*d[0]+y*d[1]+n*d[2])[0] is None:
                    h+=1
                    if h>=NEED: break
            if h>=NEED: break
        if h<NEED: left.append(i)
    todo=left
json.dump([[F[i][0].name,F[i][1]] for i in todo],open(f'{out}.{part}','w'));print('hidden',len(todo),'time',round(time.time()-t,1))

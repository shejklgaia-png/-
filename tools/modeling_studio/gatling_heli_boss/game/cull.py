"""見えない面を取り除き、三角形にして、関節×材質でまとめたゲーム用GLBを書き出す
   blender --python cull.py -- model.blend 見えない面.json(分割の接頭辞) 出力フォルダ [確認用の姿勢も出す=1]"""
import bpy,bmesh,sys,json,glob,os,math
from mathutils import Matrix
src,hid,out,extra=sys.argv[-4],sys.argv[-3],sys.argv[-2],sys.argv[-1]=='1';bpy.ops.wm.open_mainfile(filepath=src);os.makedirs(out,exist_ok=True)
O=bpy.data.objects;H={}
for f in glob.glob(hid+'.[0-9]'):
    for n,i in json.load(open(f)): H.setdefault(n,set()).add(i)
R={o.name:o.matrix_basis.copy() for o in O if o.type=='EMPTY'};r=math.radians
def turn(n,x=0,y=0,z=0): O[n].matrix_basis=R[n]@Matrix.Rotation(-r(z),4,'Y')@Matrix.Rotation(r(y),4,'Z')@Matrix.Rotation(r(x),4,'X')
POSE={'rest': None, 'p1': (11.4, -27.7, 5.0, 25.0, 8.2, 0.69, 0.82, 138), 'p2': (21.9, -1.8, 23.4, 10.4, 15.5, 0.44, 0.66, 54), 'p3': (21.7, -32.4, 19.6, 8.0, -6.3, 0.78, 0.61, 312), 'p4': (25.2, -28.8, 21.8, 14.5, -4.5, 0.67, 0.65, 329), 'p5': (20.7, 28.5, 1.6, -9.6, 9.4, 0.61, 0.67, 320)}   # 判定に使っていない無作為の姿勢
def pose(sz,sx,ex,gx,gy,f,d,ro):
    for s,k in(('L',1),('R',-1)):
        turn('Shoulder_'+s,z=sz*k);turn('ShoulderPitch_'+s,x=sx);turn('Elbow_'+s,x=ex);turn('Gun_'+s,x=gx,y=gy*k)
        turn('Gear_'+s,x=75.8*f);turn('GearDoorOut_'+s,z=-90*k*d);turn('GearDoorIn_'+s,z=90*k*d);turn('TailDoor_'+s,z=-90*k*d)
    turn('TailGear',x=-156.2*f);turn('MainRotor',y=ro)
    for s in 'LR': O['Barrel_'+s].matrix_basis=R['Barrel_'+s]@Matrix.Rotation(r(ro*3),4,'Y')
def export(path):
    bpy.ops.object.select_all(action='DESELECT')
    for o in O:
        if o.type in('EMPTY','MESH'): o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path,export_format='GLB',use_selection=True,export_yup=True,export_animations=False)
def poses(tag):
    for k,q in POSE.items():
        if q: pose(*q)
        bpy.context.view_layer.update();export(f'{out}/{tag}_{k}.glb')
        for n,m in R.items(): O[n].matrix_basis=m
def join():
    G={}
    for o in [o for o in O if o.type=='MESH']: G.setdefault((o.parent.name,o.data.materials[0].name),[]).append(o)
    for (p,m),L in G.items():
        bpy.ops.object.select_all(action='DESELECT')
        for o in L: o.select_set(True)
        bpy.context.view_layer.objects.active=L[0]
        if len(L)>1: bpy.ops.object.join()
        L[0].name=f'{p}_{m}'
    return len(G)
for o in O:
    if o.type=='MESH' and o.data.users>1: o.data=o.data.copy()
tri=0;area0=0
for o in [o for o in O if o.type=='MESH']:
    b=bmesh.new();b.from_mesh(o.data);bmesh.ops.triangulate(b,faces=b.faces[:],quad_method='FIXED');b.to_mesh(o.data);b.free();b=bmesh.new();b.from_mesh(o.data);b.faces.ensure_lookup_table()
    bmesh.ops.delete(b,geom=[b.faces[i] for i in H.get(o.name,())],context='FACES');area0+=sum(f.calc_area()<1e-10 for f in b.faces);tri+=len(b.faces);b.to_mesh(o.data);b.free()
    if not len(o.data.polygons): bpy.data.objects.remove(o)
for m in bpy.data.materials: m.use_backface_culling=True
bpy.ops.wm.save_as_mainfile(filepath=out+'/GATLING_HELI_game.blend')
n=join();export(out+'/GATLING_HELI.glb')
if extra: poses('pose')
print('GAME tris',tri,'zero-area',area0,'meshes',n)

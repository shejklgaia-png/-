"""各関節を可動域の端まで動かし、装甲どうしの新しい食い込みを調べる: python sweep.py bone ..."""
import sys, os, math; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import bpy, numpy as np
from mathutils.bvhtree import BVHTree
from mathutils import Vector
bpy.ops.wm.open_mainfile(filepath=os.path.join(H,'..','SeraBoss.blend'))
arm=bpy.data.objects['SeraBoss']; arm.animation_data_clear()
meshes=[o for o in bpy.data.objects if o.type=='MESH']
def reset():
    for p in arm.pose.bones: p.rotation_euler=(0,0,0); p.location=(0,0,0)
def tree(names):
    dg=bpy.context.evaluated_depsgraph_get(); mv,st=[],[]; mf,sf=[],[]; nm,ns=0,0
    for o in meshes:
        me=o.evaluated_get(dg).to_mesh(); gi={g.index:g.name for g in o.vertex_groups}
        M=o.matrix_world; co=[M@v.co for v in me.vertices]
        for grp,(V,F) in (('m',(mv,mf)),('s',(st,sf))):
            base=len(V); V.extend(co)
            for p in me.polygons:
                if me.materials[p.material_index].name.startswith('Cable'): continue
                g=me.vertices[p.vertices[0]].groups
                if not g: continue
                b=gi[max(g,key=lambda x:x.weight).group]
                if (b in names)==(grp=='m'): F.append([base+i for i in p.vertices])
        o.evaluated_get(dg).to_mesh_clear()
    return BVHTree.FromPolygons(mv,mf),BVHTree.FromPolygons(st,sf),mf,sf,mv,st
def desc(b): 
    r={b.name}
    for c in b.children: r|=desc(c)
    return r
def hits(names):
    a,b,mf,sf,mv,st=tree(names); return {(i,j) for i,j in a.overlap(b)},mf,mv
for bn in sys.argv[1:]:
    pb=arm.pose.bones[bn]; names=desc(pb); reset(); bpy.context.view_layer.update(); h0,_,_=hits(names); base_m={i for i,_ in h0}; L=list(pb['limit_deg'])
    for ax in range(3):
        lo,hi=L[ax*2],L[ax*2+1]
        if hi-lo<1 or abs(hi-lo)>=360: continue
        out=[]
        for t in sorted({lo,lo/2,hi/3,hi*2/3,hi}):
            reset(); pb.rotation_euler[ax]=math.radians(t); bpy.context.view_layer.update(); h,mf,mv=hits(names); new={i for i,_ in h}-base_m
            c=sum((mv[mf[i][0]] for i in new),Vector())/max(len(new),1); out.append(f'{t:.0f}:{len(new)}'+(f'@({c.x:.1f},{-c.y:.1f},{c.z:.1f})' if len(new)>8 else ''))
        print(bn,'XYZ'[ax],'base',len(base_m),' '.join(out),flush=True)

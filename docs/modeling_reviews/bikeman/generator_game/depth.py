"""手が腰の外装へ沈む深さ(cm): python depth.py Action L|R step"""
import sys, os; H=os.path.dirname(os.path.abspath(__file__))
import bpy
from mathutils.bvhtree import BVHTree
bpy.ops.wm.open_mainfile(filepath=os.path.join(H,'..','SeraBoss.blend')); arm=bpy.data.objects['SeraBoss']; sc=bpy.context.scene
an,sd,st=sys.argv[1],sys.argv[2],int(sys.argv[3]); a=bpy.data.actions[an]; arm.animation_data_create(); arm.animation_data.action=a; arm.animation_data.action_slot=a.slots[0]
h=bpy.data.objects['Sera_Hull']; o=bpy.data.objects['Sera_Arm_'+sd]; gi={g.index:g.name for g in o.vertex_groups}; own=[gi[v.groups[0].group] for v in o.data.vertices]; out=[]
for f in range(0,int(a.frame_range[1])+1,st):
    sc.frame_set(f); dg=bpy.context.evaluated_depsgraph_get(); B=BVHTree.FromObject(h,dg); me=o.evaluated_get(dg).data; w=(0,'')
    for v,b in zip(me.vertices,own):
        l,n,i,d=B.find_nearest(v.co,.25)
        if l and (v.co-l).dot(n)<0 and d>w[0]: w=(d,b)
    out.append((f,round(w[0]*100,1),w[1]))
print('DEPTH',an,sd,out if len(out)<6 else (max(out,key=lambda q:q[1]),[q[:2] for q in out if q[1]>.5][:40]))

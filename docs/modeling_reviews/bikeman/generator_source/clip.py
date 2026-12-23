"""動作中に腕・指の外装が腰/脚/頭へ食い込む量を調べる: python clip.py Action ..."""
import sys, os; H=os.path.dirname(os.path.abspath(__file__))
import bpy
from mathutils.bvhtree import BVHTree
bpy.ops.wm.open_mainfile(filepath=os.path.join(H,'..','SeraBoss.blend')); arm=bpy.data.objects['SeraBoss']; sc=bpy.context.scene
O={o.name[5:]:o for o in bpy.data.objects if o.type=='MESH'}
for an in sys.argv[1:]:
    a=bpy.data.actions[an]; arm.animation_data_create(); arm.animation_data.action=a; arm.animation_data.action_slot=a.slots[0]; r={}
    for f in range(0,int(a.frame_range[1])+1,6 if 'Idle' in an else 3):
        sc.frame_set(f); dg=bpy.context.evaluated_depsgraph_get(); T={n:BVHTree.FromObject(O[n],dg) for n in O if n!='Torso'}
        for x,y in (('Arm_L','Hull'),('Arm_R','Hull'),('Arm_L','Head'),('Arm_R','Head'),('Arm_L','Leg_Side_L'),('Arm_R','Leg_Side_R'),('Arm_L','Leg_Main'),('Arm_R','Leg_Main'),('Arm_L','Arm_R'),('Leg_Side_L','Leg_Main'),('Leg_Side_R','Leg_Main')):
            n=len({i for i,_ in T[x].overlap(T[y])})
            if n: r.setdefault(x+'x'+y,[]).append((f,n))
    print('CLIP',an,{k:f'{v[0][0]}-{v[-1][0]} max{max(n for _,n in v)}@{max(v,key=lambda q:q[1])[0]} n{len(v)}' for k,v in r.items()},flush=True)

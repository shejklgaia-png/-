"""全動作の最低点(m)と最大の沈み込みフレーム"""
import bpy, os, numpy as np
H=os.path.dirname(os.path.abspath(__file__)); bpy.ops.wm.open_mainfile(filepath=os.path.join(H,'..','SeraBoss.blend'))
arm=bpy.data.objects['SeraBoss']; sc=bpy.context.scene; ms=[o for o in bpy.data.objects if o.type=='MESH']
for a in bpy.data.actions:
    arm.animation_data_create(); arm.animation_data.action=a; arm.animation_data.action_slot=a.slots[0]; r=[]
    for f in range(int(a.frame_range[0]),int(a.frame_range[1])+1,3):
        sc.frame_set(f); dg=bpy.context.evaluated_depsgraph_get(); best=(9,'')
        for o in ms:
            e=o.evaluated_get(dg).data; co=np.empty(len(e.vertices)*3,'f'); e.vertices.foreach_get('co',co); z=co.reshape(-1,3)[:,2].min(); best=min(best,(float(z),o.name))
        r.append((round(best[0],2),f,best[1]))
    print('ACT',a.name,'min',min(r),'| end',r[-1])

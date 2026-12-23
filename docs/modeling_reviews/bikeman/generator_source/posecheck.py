"""idle_pose.json を当てて描画: python posecheck.py out.png"""
import sys,os,json,math; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import bpy, warnings; warnings.filterwarnings('ignore')
from PIL import Image
H=os.path.dirname(os.path.abspath(__file__)); bpy.ops.wm.open_mainfile(filepath=H+'/../SeraBoss.blend')
from preview import *
arm=bpy.data.objects['SeraBoss']; arm.animation_data_clear()
for b,v in json.load(open(H+'/idle_pose.json'))['joints'].items():
    pb=arm.pose.bones[b]; pb.rotation_euler=[math.radians(a) for a in v]; L=list(pb['limit_deg'])
    at=[('XYZ'[i],v[i]) for i in range(3) if L[2*i+1]-L[2*i]>1 and (v[i]<=L[2*i] or v[i]>=L[2*i+1])]
    if at: print('LIMIT',b,at,L)
sc=scene_setup((560,620),14)
bpy.ops.mesh.primitive_plane_add(size=60); g=bpy.context.object; m=bpy.data.materials.new('g'); m.use_nodes=True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.45,.45,.47,1); g.data.materials.append(m)
bpy.context.view_layer.update()
for n in('hand_L','hand_R','head','leg_main'): print('POS',n,[round(x,2) for x in arm.pose.bones[n].tail])
ims=[]
for i,(l,t,L) in enumerate([((-10,-15,6.5),(0,0,4.8),46),((0,-18,5),(0,0,4.8),46),((-18,0,5),(0,0,4.8),46),((10,-14,6),(0,0,4.8),46),((-4,-8,8.5),(0,0,7.4),55),((5,-7,7.6),(.3,0,7),55)]):
    cam(sc,l,t,lens=L); p=f'{sys.argv[1]}.{i}.png'; shot(sc,p); ims.append(Image.open(p).convert('RGB')); os.remove(p)
W=Image.new('RGB',(560*3,620*2)); [W.paste(q,((i%3)*560,(i//3)*620)) for i,q in enumerate(ims)]; W.save(sys.argv[1])

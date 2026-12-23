"""書き出したGLBを読み直して描画: python sheet.py out.png WxH spp threads cam Action:frame ..."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, warnings; warnings.filterwarnings('ignore')
from PIL import Image
out,res,spp,th,camn=sys.argv[1:6]; jobs=sys.argv[6:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.render.fps=30
bpy.ops.import_scene.gltf(filepath=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','SeraBoss.glb'))
from preview import *
r=tuple(map(int,res.split('x'))); sc=scene_setup(r,int(spp)); sc.render.threads_mode='FIXED'; sc.render.threads=int(th)
arm=next(o for o in bpy.data.objects if o.type=='ARMATURE')
bpy.ops.mesh.primitive_plane_add(size=60); g=bpy.context.object; m=bpy.data.materials.new('g'); m.use_nodes=True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.45,.45,.47,1); g.data.materials.append(m)
CAMS={'rh':((-5.5,-8,7.6),(-.9,-.2,6.7),None,62),'lh':((4.6,-4.6,8.2),(1.25,-1.0,6.95),None,95),'i':((-3.5,-13,6.9),(0,0,5.6),None,52),'il':((6.5,-10.5,7.6),(.2,0,6.0),None,58),'q':((-10,-15,6.5),(0,0,4.6),None,48),'s':((-30,0,5),(0,0,5),12.5,0),'f':((0,-30,5),(0,0,5),12.5,0),'b':((9,14,7),(0,0,4.6),None,48),'hull':((-6,-6.5,6.6),(0,-.6,5.1),None,60),'head':((-3.2,-4.2,9.3),(0,-.2,8.2),None,70),'torso':((-3.5,-6,8.2),(0,0,7.3),None,60),'back':((-3,6,8.8),(0,0,7.5),None,60)}
ims=[]
for i,j in enumerate(jobs):
    a,_,f=j.partition(':'); c=camn
    if '@' in a: a,c=a.split('@')
    if a=='rest':
        arm.animation_data_clear()
        for pb in arm.pose.bones: pb.rotation_mode='QUATERNION'; pb.rotation_quaternion=(1,0,0,0); pb.location=(0,0,0); pb.scale=(1,1,1)
    else:
        act=next(x for x in bpy.data.actions if x.name.startswith(a)); arm.animation_data_create(); arm.animation_data.action=act
        if act.slots: arm.animation_data.action_slot=act.slots[0]
        sc.frame_set(int(f or 0))
    l,t,o,L=CAMS[c]; l=tuple(a*SC for a in l); t=tuple(a*SC for a in t); o=o and o*SC; cam(sc,l,t,o,L or 50); p=f'{out}.{i}.png'; shot(sc,p); ims.append(Image.open(p).convert('RGB'))
n=len(ims); cols=min(6,n) if n!=4 else 2; rows=-(-n//cols); W=Image.new('RGB',(cols*r[0],rows*r[1]))
for i,q in enumerate(ims): W.paste(q,((i%cols)*r[0],(i//cols)*r[1])); os.remove(f'{out}.{i}.png')
W.save(out)

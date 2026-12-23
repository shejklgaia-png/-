"""原画三面図とGLBの並置: python compare.py 参考画像 出力.png"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, warnings; warnings.filterwarnings('ignore')
from PIL import Image, ImageDraw
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','SeraBoss.glb'))
from preview import *
sc=scene_setup((920,1840),16); arm=next(o for o in bpy.data.objects if o.type=='ARMATURE'); arm.animation_data_clear()
for pb in arm.pose.bones: pb.matrix_basis.identity()
ref=Image.open(sys.argv[1]).convert('RGB'); W=Image.new('RGB',(920*6+50,1840),'white'); x=0
for n,l,cx in (('f',(0,-30,4.3),246),('r',(-30,0,4.3),727+38),('b',(0,30,4.3),1289)):
    off=-.38 if n=='r' else 0
    cam(sc,(l[0],l[1]+off*SC,4.45*SC),(0,off*SC,4.45*SC),9.2*SC); p=sys.argv[2]+n+'.png'; shot(sc,p)
    a=ref.crop((cx-230,32,cx+230,952)).resize((920,1840),3); W.paste(a,(x,0)); W.paste(Image.open(p).convert('RGB'),(x+920,0)); x+=1860; os.remove(p)
W.resize((W.width//2,W.height//2),1).save(sys.argv[2])

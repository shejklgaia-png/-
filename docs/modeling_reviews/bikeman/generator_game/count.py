import sys,os;sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import bpy;bpy.ops.wm.read_factory_settings(use_empty=True)
import lib,lod
if len(sys.argv)>1:lod.BEVEL_MIN=float(sys.argv[1]);lod.install()
import model
from collections import defaultdict
P=model.build_all();d=defaultdict(int);t=0
for p in P:
    c=sum(len(f)-2 for f in p['faces'])*(2 if p['side']=='L' else 1);t+=c;d[''.join(x for x in p['name'] if not x.isdigit())]+=c
print('合計',t,sorted(d.items(),key=lambda x:-x[1])[:45])

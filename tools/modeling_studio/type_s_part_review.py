"""Read saved authoring BLEND, isolate each reference-critical mesh, render three views.
Does not change the saved model or game assets.
"""
import bpy, sys, json
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from build import render_views
root=Path(sys.argv[sys.argv.index("--")+1]).resolve()
bpy.ops.wm.open_mainfile(filepath=str(root/"model.blend"))
meshes=[o for o in bpy.context.scene.objects if o.type=="MESH"]
names=["Head_Crown","Head_Visor","Head_RearTop","Shoulder_R","Forearm_Plate_R","Chest_Plate","Back_Plate","Shin_Front_R","Shin_Heel_R"]
dest=root/"part_review"
dest.mkdir(exist_ok=False)
report={}
for name in names:
    part=bpy.data.objects.get(name)
    if part is None or part.type!="MESH":
        raise ValueError("Missing saved mesh "+name)
    for obj in meshes:
        obj.hide_render=obj!=part
    folder=dest/name
    folder.mkdir()
    render_views([part],folder,256,{}, {}, {},selected_views=["front","right","back"])
    counts={}
    for face in part.data.polygons:
        n=str(len(face.vertices))
        counts[n]=counts.get(n,0)+1
    report[name]={"saved_face_arity":counts,"views":["front","right","back"],"source":"saved model.blend"}
    if set(counts)!={"4"}:
        raise ValueError("Nonquad source "+name)
(dest/"report.json").write_text(json.dumps(report,indent=2)+"\n")

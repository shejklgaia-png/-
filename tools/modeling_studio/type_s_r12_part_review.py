"""R12 independent part evidence, no modification to saved BLEND."""
import bpy, sys, json
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from build import render_views
root=Path(sys.argv[sys.argv.index("--")+1]).resolve()
bpy.ops.wm.open_mainfile(filepath=str(root/"model.blend"))
meshes=[o for o in bpy.context.scene.objects if o.type=="MESH"]
dest=root/"part_review"
dest.mkdir(exist_ok=False)
report={}
for part in meshes:
    if part.name.endswith("_L"):
        continue
    for obj in meshes:
        obj.hide_render=obj!=part
    folder=dest/part.name
    folder.mkdir()
    render_views([part],folder,256,{}, {}, {},selected_views=["front","right","back"])
    counts={}
    for face in part.data.polygons:
        n=str(len(face.vertices))
        counts[n]=counts.get(n,0)+1
    report[part.name]={"saved_face_arity":counts,"views":["front","right","back"],"source":"saved model.blend","stage":"independent silhouette draft"}
    if set(counts)!={"4"}:
        raise ValueError("Nonquad source "+part.name)
(dest/"report.json").write_text(json.dumps(report,indent=2)+"\n")

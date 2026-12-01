"""Isolate R14 priority module surfaces from the saved Blender original."""
import bpy, sys, json
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from build import render_views
root=Path(sys.argv[sys.argv.index("--")+1]).resolve()
meta=json.loads((Path(__file__).parent/"reviews/type_s_r14_connected_primary.json").read_text())
bpy.ops.wm.open_mainfile(filepath=str(root/"model.blend"))
meshes=[o for o in bpy.context.scene.objects if o.type=="MESH"]
dest=root/"part_review"
dest.mkdir(exist_ok=False)
report={}
for name, names in meta["groups"].items():
    parts=[bpy.data.objects.get(n) for n in names]
    if not parts or any(o is None or o.type!="MESH" for o in parts):
        raise ValueError("missing primary panel "+name)
    for obj in meshes:
        obj.hide_render=obj not in parts
    folder=dest/name
    folder.mkdir()
    render_views(parts,folder,512,{}, {}, {},selected_views=["front","right","back","front_3q"])
    counts={}
    for obj in parts:
        for face in obj.data.polygons:
            n=str(len(face.vertices))
            counts[n]=counts.get(n,0)+1
    report[name]={"saved_face_arity":counts,"views":["front","right","back","front_3q"],"source":"saved model.blend","stage":"primary module only","patches":names}
    if set(counts)!={"4"}:
        raise ValueError("Nonquad source "+name)
for obj in meshes:
    if any(len(f.vertices)!=4 for f in obj.data.polygons):
        raise ValueError("Nonquad mesh "+obj.name)
(dest/"report.json").write_text(json.dumps(report,indent=2)+"\n")
(dest/"reference_trace.json").write_text(json.dumps(meta,indent=2)+"\n")

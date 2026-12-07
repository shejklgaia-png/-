"""Run in Blender on a freshly produced Modesta BLEND; export actual world mesh data."""
import bpy, hashlib, json, sys
from pathlib import Path
args=sys.argv[sys.argv.index("--")+1:]
if len(args)!=2:raise SystemExit("capture_actual.py -- model.blend actual.json")
source,out=map(Path,args)
if out.exists() or not source.is_file():raise ValueError("new output and existing BLEND required")
def sha(p):
    with p.open("rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()
before=sha(source)
bpy.ops.wm.open_mainfile(filepath=str(source.resolve()))
parts=[]
for o in bpy.context.scene.objects:
    if o.type!="MESH":continue
    attr=o.data.attributes.get("sfm_face_id");table=json.loads(o.get("sfm_face_id_table","[]"))
    ids=[table[x.value-1] for x in attr.data] if attr is not None and attr.domain=="FACE" and all(1<=x.value<=len(table) for x in attr.data) else None
    parts.append({"sfm_face_ids":ids,"name":o.name,"vertices":[list(o.matrix_world@v.co) for v in o.data.vertices],"faces":[list(p.vertices) for p in o.data.polygons],"face_materials":[o.material_slots[p.material_index].material.name if p.material_index<len(o.material_slots) and o.material_slots[p.material_index].material else None for p in o.data.polygons]})
if not parts or sha(source)!=before:raise ValueError("empty/modified original")
with out.open("x",encoding="utf-8") as f:json.dump({"format":"SERA_SWM_ACTUAL_MESH_V1","blend_sha256":before,"parts":parts},f,allow_nan=False)

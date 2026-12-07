"""Import a verified triangle reference as a separate Modesta Blender scene.
Never treat the reference as the quad authoring source or save over another file.
"""
import argparse,hashlib,json,sys
from pathlib import Path
import bpy
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
    p=argparse.ArgumentParser();p.add_argument("source",type=Path);p.add_argument("output",type=Path)
    a=p.parse_args(sys.argv[sys.argv.index("--")+1:])
    source=a.source.resolve(strict=True);out=a.output.resolve();before=sha(source)
    if out.exists() or source.suffix.lower()!=".glb":raise ValueError("Fresh GLB reference output required")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    meshes=[o for o in bpy.context.scene.objects if o.type=="MESH"]
    if not meshes or any(o.modifiers or o.data.shape_keys for o in meshes):raise ValueError("Static reference only")
    counts={}
    for o in meshes:
        for f in o.data.polygons:counts[len(f.vertices)]=counts.get(len(f.vertices),0)+1
        o["sera_reference_only"]=True
        o["sera_source_sha256"]=before
        o.hide_select=True
    bpy.context.scene["sera_reference_only"]=True
    bpy.context.scene["sera_quad_authoring_approved"]=False
    out.mkdir(parents=True,exist_ok=False)
    target=out/"reference.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(target))
    if sha(source)!=before:raise RuntimeError("Source changed")
    r={"format":"SERA_MODESTA_REFERENCE_V9","source_sha256":before,"blend_sha256":sha(target),"mesh_count":len(meshes),"face_arity_counts":counts,"reference_only":True,"quality_approved":False,"status":"reference_pending_visual"}
    (out/"receipt.json").write_text(json.dumps(r,indent=2));print(json.dumps(r))
if __name__=="__main__":main()

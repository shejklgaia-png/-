"""Render an OPEN surface in real Blender. Does not bypass closed production gates."""
import bpy,sys,json,hashlib
from pathlib import Path
from mathutils import Vector
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
from build import render_views
def main():
    out=Path(sys.argv[sys.argv.index("--")+1])
    doc=json.loads((out/"open_surface.json").read_text())
    assert doc["format"]=="SERA_SFM_OPEN_SURFACE_PREVIEW_V1" and doc["thickness_m"]==0 and not doc["approved"]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ids=list(doc["vertices"]);fids=list(doc["faces"])
    verts=[doc["vertices"][k] for k in ids];faces=[[ids.index(p) for p in doc["faces"][f]] for f in fids]
    mesh=bpy.data.meshes.new("FrontY_OpenSurface");mesh.from_pydata(verts,[],faces);mesh.update()
    if mesh.validate(verbose=True):raise ValueError("Blender changed authored topology")
    obj=bpy.data.objects.new("FrontY_OpenSurface_UNAPPROVED",mesh);bpy.context.collection.objects.link(obj)
    obj["stage"]="open_surface_only";obj["approved"]=False
    obj["vertex_id_table"]=json.dumps(ids);obj["face_id_table"]=json.dumps(fids)
    va=mesh.attributes.new(name="sfm_vertex_id",type="INT",domain="POINT")
    fa=mesh.attributes.new(name="sfm_face_id",type="INT",domain="FACE")
    for i,x in enumerate(va.data):x.value=i+1
    for i,x in enumerate(fa.data):x.value=i+1
    mat=bpy.data.materials.new("IvoryPreview");mat.diffuse_color=(.83,.83,.81,1);mat.use_nodes=True
    bs=mat.node_tree.nodes.get("Principled BSDF");bs.inputs["Base Color"].default_value=(.83,.83,.81,1);bs.inputs["Roughness"].default_value=.48
    mesh.materials.append(mat)
    for p in mesh.polygons:p.use_smooth=False
    bpy.context.view_layer.objects.active=obj;obj.select_set(True);bpy.context.view_layer.update()
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"open_surface.blend"))
    bpy.ops.export_scene.gltf(filepath=str(out/"open_surface.glb"),export_format="GLB",use_selection=True,export_yup=True,export_extras=True)
    # Reload original from disk, recover IDs from actual mesh, not source arrays.
    bpy.ops.wm.open_mainfile(filepath=str(out/"open_surface.blend"))
    obj=bpy.data.objects["FrontY_OpenSurface_UNAPPROVED"];mesh=obj.data;mesh.calc_loop_triangles()
    ids=json.loads(obj["vertex_id_table"]);fids=json.loads(obj["face_id_table"])
    actual={"vertex_ids":[ids[x.value-1] for x in mesh.attributes["sfm_vertex_id"].data],"face_ids":[fids[x.value-1] for x in mesh.attributes["sfm_face_id"].data],"vertices":[list(obj.matrix_world@v.co) for v in mesh.vertices],"faces":[list(p.vertices) for p in mesh.polygons],"triangles":[{"vertices":list(t.vertices),"polygon_index":t.polygon_index} for t in mesh.loop_triangles],"blend_sha256":hashlib.sha256((out/"open_surface.blend").read_bytes()).hexdigest()}
    (out/"actual_surface.json").write_text(json.dumps(actual,indent=2))
    render_views([obj],out,640,{},{},{},selected_views={"front","right","left","front_3q","back_3q"})
if __name__=="__main__":main()

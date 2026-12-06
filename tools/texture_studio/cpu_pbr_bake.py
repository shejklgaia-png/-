"""CPU-only UV material/geometry bake. Reviewed .blend copy, no UV rewrite or file save."""
import argparse,hashlib,json,sys
from pathlib import Path
import bpy,numpy as np
from mathutils import Vector

def sha(p):
    with p.open("rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()
def geom(obj):
    data={"v":[list(v.co) for v in obj.data.vertices],"p":[list(p.vertices) for p in obj.data.polygons],
          "uv":[list(v.uv) for v in obj.data.uv_layers.active.data],"world":[list(r) for r in obj.matrix_world]}
    return hashlib.sha256(json.dumps(data,separators=(",",":")).encode()).hexdigest()
def diagnostic():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.mesh.primitive_plane_add(size=2);obj=bpy.context.object;obj.name="BakeTarget"
    mat=bpy.data.materials.new("DiagnosticMaterial");mat.use_nodes=True
    nt=mat.node_tree;pr=nt.nodes.get("Principled BSDF")
    pr.inputs["Metallic"].default_value=.6
    tex=nt.nodes.new("ShaderNodeTexChecker");tex.inputs["Scale"].default_value=4
    tex.inputs["Color1"].default_value=(.2,.2,.2,1);tex.inputs["Color2"].default_value=(.8,.8,.8,1)
    uv=nt.nodes.new("ShaderNodeTexCoord");nt.links.new(uv.outputs["UV"],tex.inputs["Vector"])
    nt.links.new(tex.outputs["Color"],pr.inputs["Roughness"])
    obj.data.materials.append(mat)
    bpy.ops.mesh.primitive_cube_add(size=.6,location=(0,0,.4));bpy.context.object.name="Occluder"
    return obj,["Occluder"]
def rgb(img):
    a=np.empty(img.size[0]*img.size[1]*4,dtype=np.float32);img.pixels.foreach_get(a)
    a=a.reshape(img.size[1],img.size[0],4)
    if not np.isfinite(a).all():raise RuntimeError("Nonfinite bake")
    return a
def save(img,path):
    img.filepath_raw=str(path);img.file_format="PNG";img.save()
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--object");p.add_argument("--occluder",action="append",default=[])
    p.add_argument("--output",required=True,type=Path);p.add_argument("--size",type=int,choices=[128,256,512,1024],default=1024)
    p.add_argument("--synthetic",action="store_true")
    a=p.parse_args(sys.argv[sys.argv.index("--")+1:])
    if bool(a.object)==a.synthetic:raise ValueError("Choose a reviewed object or synthetic mode")
    out=a.output.resolve()
    if out.exists():raise ValueError("New output required")
    source=Path(bpy.data.filepath).resolve() if bpy.data.filepath else None
    if not a.synthetic and (source is None or not source.is_file()):raise ValueError("Reviewed source file required")
    before=sha(source) if source else None
    if a.synthetic:obj,occluders=diagnostic()
    else:obj=bpy.context.scene.objects.get(a.object);occluders=a.occluder
    if not obj or obj.type!="MESH" or not obj.data.uv_layers.active:raise ValueError("Mesh with authored UV required")
    if obj.modifiers or obj.data.shape_keys or obj.data.users!=1:raise ValueError("Static single-user mesh only")
    if len(obj.data.polygons)>100000 or not obj.data.materials:raise ValueError("Bounded material mesh required")
    if not all(np.isfinite(v.uv).all() and all(0<=x<=1 for x in v.uv) for v in obj.data.uv_layers.active.data):raise ValueError("UV outside 0..1")
    signature=geom(obj)
    scene=bpy.context.scene
    selected={obj.name,*occluders}
    if any(name not in scene.objects or scene.objects[name].type!="MESH" for name in selected):raise ValueError("Explicit scene mesh occluders only")
    for ob in scene.objects:
        ob.hide_render=ob.name not in selected
        if ob.select_get():ob.select_set(False)
    obj.hide_set(False);obj.select_set(True);bpy.context.view_layer.objects.active=obj
    scene.render.engine="CYCLES";scene.cycles.device="CPU";scene.cycles.samples=16
    scene.render.threads_mode="FIXED";scene.render.threads=4
    scene.render.bake.use_selected_to_active=False
    scene.render.bake.margin=8;scene.render.bake.use_clear=True
    # Copy only in-memory materials; no source .blend save or external texture writes.
    slots=[]
    for i,mat in enumerate(list(obj.data.materials)):
        if mat is None or not mat.use_nodes:raise ValueError("Node material required")
        cp=mat.copy();obj.data.materials[i]=cp;nt=cp.node_tree
        outs=[n for n in nt.nodes if n.type=="OUTPUT_MATERIAL" and n.is_active_output]
        if len(outs)!=1 or not outs[0].inputs["Surface"].is_linked:raise ValueError("Single active material output required")
        surface=outs[0].inputs["Surface"];link=surface.links[0]
        if link.from_node.type!="BSDF_PRINCIPLED":raise ValueError("Direct Principled material required; nested mixed shaders not supported")
        slots.append((nt,surface,link.from_socket,link.from_node))
    out.mkdir(parents=True,exist_ok=False)
    arrays={};reports={}
    for channel,socket,kind in (("occlusion",None,"AO"),("roughness","Roughness","EMIT"),("metallic","Metallic","EMIT")):
        img=bpy.data.images.new(channel,width=a.size,height=a.size,alpha=True,float_buffer=True)
        img.colorspace_settings.name="Non-Color"
        temporary=[]
        for nt,surface,original,pr in slots:
            tex=nt.nodes.new("ShaderNodeTexImage");tex.image=img
            for n in nt.nodes:n.select=False
            tex.select=True;nt.nodes.active=tex
            emit=None
            if socket:
                inp=pr.inputs[socket];emit=nt.nodes.new("ShaderNodeEmission")
                if inp.is_linked:nt.links.new(inp.links[0].from_socket,emit.inputs["Color"])
                else:
                    v=float(inp.default_value);emit.inputs["Color"].default_value=(v,v,v,1)
                nt.links.new(emit.outputs[0],surface)
            temporary.append((nt,surface,original,tex,emit))
        bpy.context.view_layer.update()
        status=bpy.ops.object.bake(type=kind)
        if "FINISHED" not in status:raise RuntimeError("Bake failed")
        data=rgb(img);arrays[channel]=data[...,0].copy()
        covered=data[...,3]>.5
        if not covered.any():raise RuntimeError("No covered UV texels")
        reports[channel]={"min_covered":float(data[...,0][covered].min()),"max_covered":float(data[...,0][covered].max()),"covered_pixels":int(covered.sum())}
        save(img,out/(channel+".png"))
        for nt,surface,original,tex,emit in temporary:
            if emit is not None:nt.links.new(original,surface);nt.nodes.remove(emit)
            nt.nodes.remove(tex)
    orm=bpy.data.images.new("orm",width=a.size,height=a.size,alpha=True,float_buffer=True)
    orm.colorspace_settings.name="Non-Color"
    packed=np.ones((a.size,a.size,4),np.float32)
    for i,k in enumerate(("occlusion","roughness","metallic")):packed[...,i]=np.clip(arrays[k],0,1)
    orm.pixels.foreach_set(packed.ravel());orm.update();save(orm,out/"orm.png")
    if geom(obj)!=signature or (source and before!=sha(source)):raise RuntimeError("Original geometry, UV or file changed")
    if a.synthetic:
        assert reports["occlusion"]["max_covered"]-reports["occlusion"]["min_covered"]>.1
        assert reports["roughness"]["max_covered"]-reports["roughness"]["min_covered"]>.4
        assert abs(reports["metallic"]["min_covered"]-.6)<.02 and abs(reports["metallic"]["max_covered"]-.6)<.02
    d={"engine":"Blender Cycles CPU existing UV bake","source_sha256":before,"geometry_uv_sha256":signature,
       "object":obj.name,"occluders":occluders,"size":a.size,"maps":reports,"outputs":{p.name:sha(p) for p in sorted(out.glob("*.png"))},
       "quality_approved":False,"status":"candidate_pending_visual",
       "limits":["Explicit geometry AO, direct Principled roughness/metallic, existing authored UV only",
       "No automatic UV change, albedo repaint, normal projection, arbitrary Material Maker graph or Material Painter project conversion",
       "Overlapping UV and rendered appearance require existing V4 and native Godot review"]}
    (out/"receipt.json").write_text(json.dumps(d,indent=2,allow_nan=False));print(json.dumps(d))
if __name__=="__main__":main()

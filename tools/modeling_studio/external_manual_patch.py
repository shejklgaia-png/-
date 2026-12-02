"""Explicit source-landmark patch design. Preserve all non-target V4 polygons."""
import json,sys,math
from pathlib import Path
from collections import Counter
from mathutils import Vector
import bpy
sys.path.insert(0,str(Path(__file__).resolve().parent))
from external_mesh_build import make_mesh,sha
from external_mesh_retopo import surface_error, compact
from external_mesh_repair import edges

def boundary(faces):
    return Counter({e:len(rows) for e,rows in edges(faces).items() if len(rows)!=2})
def normal(v,f):
    a,b,c=(v[i] for i in f[:3])
    return (b-a).cross(c-a)
def warp(v,f):
    a,b,c,d=(v[i] for i in f)
    n=(b-a).cross(c-a)
    if n.length<1e-12:raise ValueError("degenerate quad")
    return abs((d-a).dot(n.normalized()))
def build(source,plan,sheet,design,out):
    p=json.loads(plan.read_text());s=json.loads(sheet.read_text());d=json.loads(design.read_text())
    if d["format"] not in ("SERA_EXTERNAL_MANUAL_PATCH_V10","SERA_EXTERNAL_MANUAL_PATCH_V11") or d["registration"]!="blocked" or d["source_sha256"]!=sha(source) or p["source_sha256"]!=sha(source) or d["production_plan_sha256"]!=sha(plan) or s["plan_sha256"]!=sha(plan) or s["source_sha256"]!=sha(source) or s["format"]!="SERA_EXTERNAL_SHEET_REPAIR_V4":raise ValueError("provenance")
    revision=11 if d["format"].endswith("V11") else 10
    cap=d["limits"]["max_vertex_move_source_units" if revision==11 else "max_vertex_move_m"]
    if p["source_sha256"]!=d["source_sha256"] or d["part"]!="head_shell_candidate":raise ValueError("unsupported target")
    row=next(x for x in s["parts"] if x["name"]==d["part"])
    src=next(x for x in p["parts"] if x["name"]==d["part"])
    origin=row["vertex_origin"];faces=row["polygons"];links=row["lineage"]
    if len(faces)!=len(links) or sorted(j for a in links for j in a)!=sorted(src["source_faces"]):raise ValueError("lineage")
    if any(set(origin[i] for i in f)!={j for k in a for j in p["triangles"][k]} for f,a in zip(faces,links)):raise ValueError("vertex lineage")
    ids=[i for q in d["quads"] for i in q["source_triangles"]]
    if len(set(ids))!=len(ids) or not set(ids)<=set(src["source_faces"]):raise ValueError("target coverage")
    ids=set(ids)
    target=[i for i,a in enumerate(links) if set(a)&ids]
    if {j for i in target for j in links[i]}!=ids:raise ValueError("existing patch boundary crossed")
    wanted={i for q in d["quads"] for i in q["quad"]}
    if any(origin.count(i)!=1 for i in wanted):raise ValueError("ambiguous source vertices")
    inv={i:origin.index(i) for i in wanted}
    new=[]
    v=[Vector(p["vertices"][i]) for i in origin];w=[x.copy() for x in v]
    for q in d["quads"]:
        f=q["quad"];a=q["source_triangles"]
        if len(f)!=4 or len(set(f))!=4 or len(a)!=2 or set(f)!={j for k in a for j in p["triangles"][k]}:raise ValueError("invalid explicit face")
        f=[inv[i] for i in f]
        n=sum((normal(v,faces[i]) for i in target if set(links[i])&set(a)),Vector((0,0,0)))
        if normal(v,f).dot(n)<0:f.reverse()
        if normal(v,f).dot(n)<=0:raise ValueError("face orientation")
        new.append(f)
    old=[faces[i] for i in target]
    if boundary(old)!=boundary(new):raise ValueError("patch boundary changed")
    outside=[f for i,f in enumerate(faces) if i not in target]
    fixed={i for e in boundary(old) for i in e}|{i for f in outside for i in f}
    for i,delta in d["offsets"].items():
        a=inv[int(i)];delta=Vector(delta)
        if a in fixed or delta.x!=0 or delta.y!=0 or delta.length>min(.0015,cap):raise ValueError("protected vertex moved")
        w[a]+=delta
    result=outside+new
    if boundary(faces)!=boundary(result):raise ValueError("whole part boundary changed")
    if sum(len(x)==2 and x[0][1]==x[1][1] for x in edges(result).values())>sum(len(x)==2 and x[0][1]==x[1][1] for x in edges(faces).values()):raise ValueError("winding regression")
    # V4 stores the full body vertex-origin array for each part. Sample only
    # referenced vertices, not all 5222 source vertices of the body.
    av,af=compact(v,faces);bv,bf=compact(w,result)
    e0,r0=surface_error(av,af,bv,bf);e1,r1=surface_error(bv,bf,av,af)
    out.mkdir(parents=True,exist_ok=False)
    files=[]
    for name,verts,polys in (("head_reference_v4",v,faces),(f"head_local_patch_v{revision}",w,result)):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        obj=make_mesh(name,[list(a) for a in verts],polys)
        obj["review_only"]=True
        # Highlight only modified area using material slots, separate from physical paint.
        m=bpy.data.materials.new("review_gray");m.diffuse_color=(.60,.60,.60,1);obj.data.materials.append(m)
        a=bpy.data.materials.new("review_patch");a.diffuse_color=(.20,.55,.72,1);obj.data.materials.append(a)
        for poly in obj.data.polygons:
            if (name=="head_reference_v4" and poly.index in target) or (name==f"head_local_patch_v{revision}" and poly.index>=len(outside)):poly.material_index=1
        b=out/(name+".blend");g=out/(name+".glb")
        bpy.ops.wm.save_as_mainfile(filepath=str(b));bpy.ops.export_scene.gltf(filepath=str(g),export_format="GLB")
        files.extend((b,g))
    report={"format":f"SERA_EXTERNAL_MANUAL_PATCH_REPORT_V{revision}","registration":"blocked","source_sha256":sha(source),"plan_sha256":sha(plan),"sheet_sha256":sha(sheet),"design_sha256":sha(design),"source_triangles_in_patch":len(ids),"prior_patch_faces":len(old),"new_patch_quads":len(new),"prior_head_faces":len(faces),"candidate_head_faces":len(result),"prior_head_quads":sum(len(f)==4 for f in faces),"candidate_head_quads":sum(len(f)==4 for f in result),"outside_faces_preserved":len(outside),"coordinate_unit":"source units (normalized body height 1.0 for this packet); multiply by V6 scale_to_m for meters","referenced_source_vertices":len(av),"referenced_candidate_vertices":len(bv),"max_vertex_move_source_units":max((a-b).length for a,b in zip(v,w)),"source_to_candidate_max":e0,"candidate_to_source_max":e1,"source_to_candidate_rms":r0,"candidate_to_source_rms":r1,"design_quad_warp_before_max":max(warp(v,f) for f in new),"design_quad_warp_after_max":max(warp(w,f) for f in new),"output_sha256":{f.name:sha(f) for f in files},"limitations":["Local head patch only; remaining shell, ears, joints and other parts unchanged","Review colors are not final materials; not all quad head","No silhouette/feature-line replacement outside the selected area; no game integration or automatic adoption"]}
    (out/"head_patch_report.json").write_text(json.dumps(report,indent=2))
if __name__=="__main__":
    build(*(Path(x).resolve() for x in sys.argv[sys.argv.index("--")+1:]))

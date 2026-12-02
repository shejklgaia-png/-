"""V6 provisional static R02 fit review, never replaces or registers equipment."""
import json, hashlib, sys
from pathlib import Path
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
sys.path.insert(0,str(Path(__file__).resolve().parent))
from external_mesh_build import make_mesh, sha

R02_BLOB="35808b0ca8ce9bbb61e1a65856854f5de754b52c"
STANDARD_BLOB="183f134326a972bd3b510b21846aba46e5984623"
BODY_MESHES={"Head_Mesh","Chest_Mesh","Waist_Mesh","Neck_Mesh","Waist_Secondary_Mesh","Torso_Mesh",*(f"{x}_{side}_Mesh" for side in ("L","R") for x in ("Shoulder","UpperArm","Forearm","Hand","Thigh","LowerLeg","Foot"))}
def blob(p):
    x=p.read_bytes()
    return hashlib.sha1(b"blob "+str(len(x)).encode()+b"\0"+x).hexdigest()
def bounds(points):
    return [Vector([min(x[k] for x in points) for k in range(3)]),Vector([max(x[k] for x in points) for k in range(3)])]
def center(points):
    a,b=bounds(points);return (a+b)*.5
def tree(v,p):
    # BVH uses the source coordinate basis; both inputs are transformed consistently.
    return BVHTree.FromPolygons(v,p,all_triangles=False)
def material(name,row):
    m=bpy.data.materials.new(name);m.diffuse_color=(*row["rgb"],1.0);m.use_nodes=True
    bs=m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value=m.diffuse_color
    bs.inputs["Roughness"].default_value=row["roughness"]
    return m
def build(source,plan,v4,v5,geometry,standard,out):
    d=json.loads(plan.read_text());a=json.loads(v4.read_text());b=json.loads(v5.read_text());g=json.loads(geometry.read_text());std=json.loads(standard.read_text())
    if blob(geometry)!=R02_BLOB or blob(standard)!=STANDARD_BLOB or g["revision"]!="R02":raise ValueError("canonical source changed")
    for r,fmt in ((a,"SERA_EXTERNAL_SHEET_REPAIR_V4"),(b,"SERA_EXTERNAL_RETOPO_V5")):
        if r["format"]!=fmt or r["source_sha256"]!=sha(source) or r["plan_sha256"]!=sha(plan) or r["registration"]!="blocked":raise ValueError("candidate provenance")
    if d["source_sha256"]!=sha(source) or b["prior_sha256"]!=sha(v4):raise ValueError("prior mismatch")
    if any(i["status"]=="candidate_retained" for p in b["parts"] for i in p["islands"]):
        raise ValueError("V5 geometry changed: explicit fit source required")
    # Reference height from current standard body's unrotated meshes, weapons/FX excluded.
    body=[e for e in std["elements"] if e["name"] in BODY_MESHES]
    if len(body)!=len(BODY_MESHES) or any(any(abs(x)>1e-9 for x in e["rotation"]) for e in body):raise ValueError("standard height evidence changed")
    ys=[v[1]+e["origin"][1] for e in body for v in e["vertices"].values()]
    height=(max(ys)-min(ys))*g["source"]["unit_m"]
    v0=[Vector(x) for x in d["vertices"]]
    lo,hi=bounds(v0);source_height=hi.y-lo.y
    if not source_height>0:raise ValueError("invalid height")
    factor=height/source_height
    scaled=[Vector((x.x,x.y-lo.y,x.z))*factor for x in v0]
    expected={p["name"]:p["source_faces"] for p in d["parts"]}
    parts={}
    for p in a["parts"]:
        name=p["name"];origin=p["vertex_origin"];polys=p["polygons"];links=p["lineage"]
        if name in parts or len(polys)!=len(links) or sorted(i for l in links for i in l)!=sorted(expected[name]):raise ValueError("lineage mismatch")
        if any(set(origin[i] for i in f)!={j for k in l for j in d["triangles"][k]} for f,l in zip(polys,links)):raise ValueError("vertex lineage")
        ids=sorted({i for f in polys for i in f}); remap={i:j for j,i in enumerate(ids)}
        verts=[scaled[origin[i]] for i in ids]; faces=[[remap[i] for i in f] for f in polys]
        parts[name]=(verts,faces)
    if set(parts)!=set(expected):raise ValueError("part coverage")
    def pts(n):return parts[n][0]
    head=pts("head_shell_candidate");torso=pts("torso_shell_candidate");pelvis=pts("pelvis_shell_candidate")
    shoulder=pts("shoulder_connection_candidates");waist=pts("lower_torso_connection_candidates")
    th0,th1=bounds(torso);hh0,hh1=bounds(head);ph0,ph1=bounds(pelvis)
    wc=center(waist)
    # AABB-derived hypotheses only: exact mating planes and anatomical labels remain unapproved.
    neck=Vector(((center(head).x+center(torso).x)*.5,(hh0.y+th1.y)*.5,(center(head).z+center(torso).z)*.5))
    placements=[("neck","NECK",neck,Vector((0,1,0)),["torso_shell_candidate","head_shell_candidate"],[]),
                ("waist","WAIST",Vector((wc.x,(th0.y+ph1.y)*.5,wc.z)),Vector((0,1,0)),["pelvis_shell_candidate","torso_shell_candidate"],["lower_torso_connection_candidates"])]
    for side,sgn in (("negative_x",-1),("positive_x",1)):
        old=[v for v in shoulder if v.x*sgn>0];arm=pts("shoulder_"+side)
        if not old:raise ValueError("shoulder landmarks absent")
        oc=center(old); al,ah=bounds(arm)
        plane=Vector((((th0.x+ah.x) if sgn<0 else (th1.x+al.x))*.5,oc.y,oc.z))
        placements.append(("shoulder_"+side,"SHOULDER",plane,Vector((sgn,0,0)),["torso_shell_candidate","shoulder_"+side],["shoulder_connection_candidates"]))
    modules={m["id"]:m for m in g["modules"]}
    if set(modules)!={"NECK","SHOULDER","WAIST"}:raise ValueError("R02 modules")
    out.mkdir(parents=True,exist_ok=False);bpy.ops.wm.read_factory_settings(use_empty=True)
    mats={k:material("R02_"+k,row) for k,row in g["materials"].items()}
    bodymat=material("Reference_body",{"rgb":[.6,.63,.67],"roughness":.7})
    body_objects=[]
    for name,(v,p) in parts.items():
        obj=make_mesh(name,v,p);obj.data.materials.append(bodymat);body_objects.append(obj)
    body_trees={name:tree(v,p) for name,(v,p) in parts.items()}
    connectors=[];reviews=[]
    for key,spec,plane,axis,owners,old in placements:
        rot=Vector((0,0,1)).rotation_difference(axis)
        module=modules[spec]; items=[]
        for geo in module["parts"]:
            if len(geo["vertices"])!=62 or len(geo["faces"])!=60 or any(len(f)!=4 for f in geo["faces"]):raise ValueError("noncanonical geometry")
            v=[plane+rot@Vector(x) for x in geo["vertices"]]; p=geo["faces"]
            obj=make_mesh("R02_"+key+"_"+geo["name"],v,p);obj.data.materials.append(mats[geo["material"]]);connectors.append(obj)
            obj["R02_source_blob"]=R02_BLOB;obj["fit_candidate_only"]=True
            t=tree(v,p); overlaps={}
            for name,bt in body_trees.items():
                pairs=t.overlap(bt)
                if pairs:overlaps[name]=len(pairs)
            items.append({"name":geo["name"],"vertices":62,"quads":60,"surface_overlap_pairs_by_body":overlaps,"bounds_m":[list(x) for x in bounds(v)]})
        reviews.append({"joint":key,"spec":spec,"plane_m":list(plane),"axis":list(axis),"possible_owners":owners,"possible_old_connector_groups":old,"parts":items,"status":"pending_visual_and_mechanical_fit"})
    # Keep inspection files separate; no deletion or swap of old connectors.
    blend=out/"r02_fit_review.blend";bpy.ops.wm.save_as_mainfile(filepath=str(blend))
    bpy.ops.object.select_all(action="SELECT")
    overlay=out/"r02_overlay_review.glb";bpy.ops.export_scene.gltf(filepath=str(overlay),export_format="GLB",use_selection=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in connectors:obj.select_set(True)
    only=out/"r02_connectors_only.glb";bpy.ops.export_scene.gltf(filepath=str(only),export_format="GLB",use_selection=True)
    report={"format":"SERA_EXTERNAL_R02_FIT_V6","registration":"blocked","source_sha256":sha(source),"plan_sha256":sha(plan),"v4_sha256":sha(v4),"v5_sha256":sha(v5),"r02_git_blob":R02_BLOB,"standard_git_blob":STANDARD_BLOB,"scale_basis":"standard body height, provisional","body_height_m":height,"source_height":source_height,"scale_to_m":factor,"joints":reviews,"connector_count":len(connectors),"connector_quad_count":60*len(connectors),"output_sha256":{p.name:sha(p) for p in (blend,overlay,only)},"limitations":["Provisional scale and AABB/landmark planes, not approved pivots","Overlay deliberately retains original geometry for collision review; not a replacement model or game asset","BVH surface overlap count is not containment, clearance or penetration-depth proof","No anatomical left/right mapping or moving-joint validation","R02 dimensions unscaled; internal joints/back/weapon specifications not inferred","All-quad body, materials, rig and approval remain blocked"]}
    (out/"r02_fit_report.json").write_text(json.dumps(report,indent=2))
if __name__=="__main__":
    build(*(Path(x).resolve() for x in sys.argv[sys.argv.index("--")+1:]))

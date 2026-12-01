"""R06 authoring evidence from saved BLEND, with discrete poses and detached branch preview."""
import bpy, sys, json, math
from pathlib import Path
from mathutils import Quaternion, Vector
sys.path.insert(0,str(Path(__file__).resolve().parent))
from build import render_views
from geometry_review import mesh_interference
from joint_hierarchy_review import review_joints
root=Path(sys.argv[sys.argv.index("--")+1]).resolve()
design=json.loads((root/"design.json").read_text())
manifest=json.loads((Path(__file__).resolve().parent/"reviews/type_s_r10_articulation.json").read_text())
bpy.ops.wm.open_mainfile(filepath=str(root/"model.blend"))
nodes={o.name:o for o in bpy.context.scene.objects}
objects=[nodes[p["name"]] for p in design["parts"]]
meshes=[o for o in objects if o.type=="MESH"]
dest=root/"articulation_review"
dest.mkdir(exist_ok=False)
arity={}
for obj in meshes:
    for p in obj.data.polygons:
        n=str(len(p.vertices))
        arity[n]=arity.get(n,0)+1
if set(arity)!={"4"}:
    raise ValueError("Nonquad saved source")
for p in design["parts"]:
    if p.get("parent") and nodes[p["name"]].parent != nodes[p["parent"]]:
        raise ValueError("Saved hierarchy mismatch "+p["name"])
checks=[]
for j in manifest["joints"]:
    for ax in [{"axis":j["axis"],"range_deg":j["range_deg"]}]+j["additional_axes"]:
        lo,hi=ax["range_deg"]
        angle=min(20,hi) if hi>0 else max(-20,lo)
        checks.append({"node":j["node"],"axis":ax["axis"],"range_deg":[lo,hi],"probe_deg":angle,"fixed":[j["socket"]],"moving":[j["rotor"]]})
hierarchy=review_joints(objects,checks)
if not hierarchy["all_passed"]:
    raise ValueError("Saved joint transform mismatch")
def pairset(r):
    return {tuple(sorted(x["parts"])) for x in r["candidates"]}
base=mesh_interference(objects,[])
base_pairs=pairset(base)
original={o.name:o.rotation_euler.copy() for o in objects if o.type=="EMPTY"}
poses={
 "guard":[("Shoulder_Pivot_R",(1,0,0),35),("Shoulder_Pivot_L",(1,0,0),35),("Elbow_Pivot_R",(1,0,0),-85),("Elbow_Pivot_L",(1,0,0),-85)],
 "stride":[("Hip_Pivot_R",(1,0,0),-45),("Hip_Pivot_L",(1,0,0),25),("Knee_Pivot_R",(1,0,0),25),("Knee_Pivot_L",(1,0,0),65),("Ankle_Pivot_L",(1,0,0),-20)],
 "crouch":[("Hip_Pivot_R",(1,0,0),-50),("Hip_Pivot_L",(1,0,0),-50),("Knee_Pivot_R",(1,0,0),85),("Knee_Pivot_L",(1,0,0),85),("Ankle_Pivot_R",(1,0,0),-35),("Ankle_Pivot_L",(1,0,0),-35),("Chest_Joint",(1,0,0),20)],
 "turn":[("Neck_Joint",(0,0,1),45),("Waist_Joint",(0,0,1),25),("Shoulder_Pivot_R",(0,1,0),-40)]
}
results={}
def reset():
    for n,r in original.items():
        nodes[n].rotation_euler=r
    bpy.context.view_layer.update()
try:
    for name,commands in poses.items():
        reset()
        for n,axis,deg in commands:
            nodes[n].rotation_euler=(original[n].to_quaternion()@Quaternion(Vector(axis),math.radians(deg))).to_euler()
        bpy.context.view_layer.update()
        current=mesh_interference(objects,[])
        results[name]={"commands":commands,"candidate_count":len(current["candidates"]),"new_pairs":sorted(pairset(current)-base_pairs),"candidates":current["candidates"]}
        out=dest/name
        out.mkdir()
        render_views(objects,out,384,{}, {}, {},selected_views=["front","right"])
    reset()
    detach={"Neck_Joint":(0,0,.13),"Elbow_Pivot_R":(-.13,0,-.03),"Elbow_Pivot_L":(.13,0,-.03),"Knee_Pivot_R":(-.06,0,-.15),"Knee_Pivot_L":(.06,0,-.15)}
    loc={n:nodes[n].location.copy() for n in detach}
    try:
        for n,v in detach.items():
            nodes[n].location+=Vector(v)
        bpy.context.view_layer.update()
        out=dest/"separated"
        out.mkdir()
        render_views(objects,out,512,{}, {}, {},selected_views=["front","right"])
    finally:
        for n,v in loc.items():
            nodes[n].location=v
finally:
    reset()
(dest/"report.json").write_text(json.dumps({"mesh_count":len(meshes),"face_arity":arity,"hierarchy":hierarchy,"rest_candidates":base,"poses":results,"separated_preview":list(detach),"limits":"Discrete pose candidates only; no continuous collision or runtime constraints, no source geometry changed by review."},indent=2)+"\n")

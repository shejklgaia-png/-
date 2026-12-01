"""R14 authoring evidence from saved BLEND, with discrete poses and detached branch preview."""
import bpy, sys, json, math
from pathlib import Path
from mathutils import Quaternion, Vector
sys.path.insert(0,str(Path(__file__).resolve().parent))
from build import render_views
from geometry_review import mesh_interference
from joint_hierarchy_review import review_joints
root=Path(sys.argv[sys.argv.index("--")+1]).resolve()
design=json.loads((root/"design.json").read_text())
manifest=json.loads((Path(__file__).resolve().parent/"reviews/type_s_r14_articulation.json").read_text())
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

# Read the actual saved model in its neutral stance, not just the design coordinates.
bpy.context.view_layer.update()
legs={}
leg_objects={}
for side in ("R","L"):
    sign=1 if side=="L" else -1
    h,k,a=[nodes[n+"_Pivot_"+side].matrix_world.translation.copy() for n in ("Hip","Knee","Ankle")]
    errors=[math.hypot(p.x-h.x,p.y-h.y) for p in (k,a)]
    if max(errors)>1e-5:
        raise ValueError("Nonvertical saved leg "+side)
    leg=[o for o in meshes if o.name.startswith(("Thigh_","Shin_","Foot_","Knee_","Ankle_","Hip_Pivot_")) and (o.name.endswith("_"+side) or "_"+side+"_" in o.name)]
    leg_objects[side]=leg
    vv=[o.matrix_world@v.co for o in leg for v in o.data.vertices]
    foot=[o for o in leg if o.name.startswith("Foot_")]
    fv=[o.matrix_world@v.co for o in foot for v in o.data.vertices]
    rail=nodes["Foot_Rail_"+side+"_A"]
    rv=[rail.matrix_world@v.co for v in rail.data.vertices]
    front=sum(rv[:8],Vector())/8
    rear=sum(rv[-8:],Vector())/8
    yaw=math.degrees(math.atan2(-(rear-front).x,(rear-front).y))
    if abs(yaw-sign*8)>.02:
        raise ValueError("Unexpected foot rail angle "+side)
    legs[side]={"centers":[list(h),list(k),list(a)],"max_horizontal_axis_error_m":max(errors),"foot_min_z_m":min(v.z for v in fv),"foot_yaw_deg":yaw,"rail_end_height_difference_m":abs(rear.z-front.z),"min_signed_x_m":min(sign*v.x for v in vv)}
gap=sum(v["min_signed_x_m"] for v in legs.values())
if gap<.02 or abs(legs["L"]["foot_min_z_m"]-legs["R"]["foot_min_z_m"])>1e-5:
    raise ValueError("Invalid neutral stance")
rnames={o.name for o in leg_objects["R"]};lnames={o.name for o in leg_objects["L"]}
cross=[p for p in base["candidates"] if set(p["parts"])&rnames and set(p["parts"])&lnames]
out=root/"leg_alignment_review"
out.mkdir()
(out/"report.json").write_text(json.dumps({"legs":legs,"gap_m":gap,"opposite_leg_candidates":cross,"scope":"Neutral stance only, no dynamic grounding guarantee"},indent=2)+"\n")
selected=leg_objects["R"]+leg_objects["L"]
for o in meshes:o.hide_render=o not in selected
render_views(selected,out,512,{}, {}, {},selected_views=["front","right","back"])

# Distinguish armor/armor and armor/frame contacts; containment alone is not a surface crossing.
armor_names=set(manifest["armor_meshes"])
def classify(candidates):
    groups={"frame_frame":[],"armor_frame":[],"armor_armor":[]}
    for c in candidates:
        n=sum(p in armor_names for p in c["parts"])
        groups[("frame_frame","armor_frame","armor_armor")[n]].append(c)
    return {k:{"surface_candidates":sum(x.get("surface_triangle_pairs",0)>0 for x in v),"containment_only":sum(x.get("surface_triangle_pairs",0)==0 for x in v),"pairs":v} for k,v in groups.items()}
out=root/"armor_review"
out.mkdir()
(out/"report.json").write_text(json.dumps({"rest":classify(base["candidates"]),"poses":{k:classify(v["candidates"]) for k,v in results.items()},"armor_mesh_count":len(armor_names),"scope":"BVH surface candidates, not proof of penetration; no continuous motion guarantee."},indent=2)+"\n")
# Compare full armor assembly, frame-only and isolated head/chest/limbs from saved geometry.
groups={"armor_only":armor_names,"frame_only":set(o.name for o in meshes)-armor_names,
        "head":{n for n in armor_names if n.startswith("Helmet_")},
        "torso":{n for n in armor_names if n.startswith(("Chest_","Abdomen_","Pelvis_"))},
        "arm_L":{n for n in armor_names if n.startswith(("Shoulder_","UpperArm_","Forearm_","Hand_")) and "_L_" in n},
        "leg_L":{n for n in armor_names if n.startswith(("Thigh_","Shin_","Foot_")) and "_L_" in n}}
for name,group in groups.items():
    selected=[o for o in meshes if o.name in group]
    if not selected: raise ValueError("Missing review group "+name)
    for o in meshes:o.hide_render=o not in selected
    folder=out/name
    folder.mkdir()
    render_views(selected,folder,384,{}, {}, {},selected_views=["front","right","back"])
for o in meshes:o.hide_render=False

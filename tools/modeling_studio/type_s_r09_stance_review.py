"""R07 saved-BLEND rest alignment review, not runtime motion validation."""
import bpy, sys, json, math
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from build import render_views
from geometry_review import mesh_interference
root=Path(sys.argv[sys.argv.index("--")+1]).resolve()
bpy.ops.wm.open_mainfile(filepath=str(root/"model.blend"))
nodes={o.name:o for o in bpy.context.scene.objects}
manifest=json.loads((Path(__file__).resolve().parent/"reviews/type_s_r09_articulation.json").read_text())
design=json.loads((root/"design.json").read_text())
objects=[nodes[p["name"]] for p in design["parts"]]
meshes=[o for o in objects if o.type=="MESH"]
arity={}
for o in meshes:
    for p in o.data.polygons:
        n=str(len(p.vertices));arity[n]=arity.get(n,0)+1
if set(arity)!={"4"}:
    raise ValueError("Nonquad saved mesh")
report={"face_arity":arity,"mesh_count":len(meshes),"legs":{},"bearing_errors_m":{}}
for j in manifest["joints"]:
    c=nodes[j["node"]].matrix_world.translation
    report["bearing_errors_m"][j["node"]]=max((nodes[j[k]].matrix_world.translation-c).length for k in ("socket","rotor"))
    if report["bearing_errors_m"][j["node"]]>1e-5:
        raise ValueError("Bearing off axis "+j["node"])
legsets={}
for side in ("R","L"):
    sign=1 if side=="L" else -1
    h,k,a=[nodes[n+"_Pivot_"+side].matrix_world.translation.copy() for n in ("Hip","Knee","Ankle")]
    x_at_k=h.x+(a.x-h.x)*(k.z-h.z)/(a.z-h.z)
    leg=[o for o in meshes if (o.name.endswith("_"+side) and o.name.startswith(("Thigh_","Shin_","Knee_","Ankle_","Foot_"))) or o.name in ["Knee_Pivot_"+side+"_Socket","Ankle_Pivot_"+side+"_Socket","Hip_Pivot_"+side+"_Rotor","Hip_Pivot_"+side+"_Socket"]]
    legsets[side]=leg
    verts=[o.matrix_world@v.co for o in leg for v in o.data.vertices]
    soles=[nodes["Foot_Sole_"+side].matrix_world@v.co for v in nodes["Foot_Sole_"+side].data.vertices]
    report["legs"][side]={"hip":list(h),"knee":list(k),"ankle":list(a),"knee_front_line_error_m":abs(k.x-x_at_k),"splay_deg":math.degrees(math.atan2(abs(a.x-h.x),h.z-a.z)),"minimum_signed_x_m":min(sign*v.x for v in verts),"sole_min_z_m":min(v.z for v in soles)}
    if abs(k.x-x_at_k)>1e-5:
        raise ValueError("Front knee center off straight leg axis")
report["conservative_leg_gap_m"]=sum(x["minimum_signed_x_m"] for x in report["legs"].values())
if report["conservative_leg_gap_m"]<.024:
    raise ValueError("Insufficient static separation")
all_contacts=mesh_interference(objects,[])
rnames={o.name for o in legsets["R"]};lnames={o.name for o in legsets["L"]}
cross=[c for c in all_contacts["candidates"] if set(c["parts"])&rnames and set(c["parts"])&lnames]
report["static_candidates_total"]=len(all_contacts["candidates"])
report["opposite_leg_candidates"]=cross
report["limits"]="Front-view alignment and static separation only; continuous motion and sagittal flexion not reviewed."
out=root/"leg_alignment_review"
out.mkdir()
(out/"report.json").write_text(json.dumps(report,indent=2)+"\n")
selected=set(legsets["R"]+legsets["L"])
for o in meshes:o.hide_render=o not in selected
render_views(list(selected),out,512,{}, {}, {},selected_views=["front","right","back"])

"""V7 material role candidates from the exact V6 review model; no geometry changes."""
import hashlib,json,sys
from pathlib import Path
import bpy
sys.path.insert(0,str(Path(__file__).resolve().parent))
from external_mesh_build import sha
ARMOR={"head_shell_candidate","torso_shell_candidate","pelvis_shell_candidate",*(f"{n}_{side}" for side in ("negative_x","positive_x") for n in ("shoulder","upper_arm","forearm","hand","thigh","shin","foot"))}
MECHANISM={"shoulder_connection_candidates","lower_torso_connection_candidates","hip_connection_candidates"}
UNKNOWN={"head_rear_tabs",*(f"{n}_{side}" for side in ("negative_x","positive_x") for n in ("elbow","knee"))}
R02={"R02_"+joint+"_"+spec+"_"+kind for joint,spec in (("neck","NECK"),("waist","WAIST"),("shoulder_negative_x","SHOULDER"),("shoulder_positive_x","SHOULDER")) for kind in ("plug","socket")}
def digest(o):
    d={"vertices":[list(v.co) for v in o.data.vertices],"faces":[list(f.vertices) for f in o.data.polygons],"world":[list(r) for r in o.matrix_world]}
    return hashlib.sha256(json.dumps(d,separators=(",",":")).encode()).hexdigest()
def new_material(name,rgb,rough,metal):
    m=bpy.data.materials.new(name);m.diffuse_color=(*rgb,1);m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF");p.inputs["Base Color"].default_value=m.diffuse_color;p.inputs["Roughness"].default_value=rough;p.inputs["Metallic"].default_value=metal
    return m
def build(blend,report,out):
    r=json.loads(report.read_text())
    if r["format"]!="SERA_EXTERNAL_R02_FIT_V6" or r["registration"]!="blocked" or r["output_sha256"]["r02_fit_review.blend"]!=sha(blend):raise ValueError("V6 source mismatch")
    bpy.ops.wm.open_mainfile(filepath=str(blend))
    objects={o.name:o for o in bpy.context.scene.objects if o.type=="MESH"}
    if set(objects)!=ARMOR|MECHANISM|UNKNOWN|R02 or len(objects)!=33:raise ValueError("material role source changed")
    if any(len(o.data.materials)!=1 or any(f.material_index!=0 for f in o.data.polygons) for o in objects.values()):raise ValueError("unexpected existing material structure")
    before={k:digest(o) for k,o in objects.items()}
    mats={"armor":new_material("armor_candidate",(.72,.75,.78),.65,.1),"dark_mechanism":new_material("dark_mechanism_candidate",(.105,.12,.14),.56,.25),"unclassified":new_material("unclassified_review",(.6,.63,.67),.7,0)}
    rows=[]
    for name,o in sorted(objects.items()):
        old=o.data.materials[0].name
        if name in R02:
            role="dark_mechanism";evidence="canonical_R02_preserve_material";m=o.data.materials[0]
            if old not in ("R02_frame","R02_steel"):raise ValueError("R02 material changed")
        else:
            role="armor" if name in ARMOR else "dark_mechanism" if name in MECHANISM else "unclassified"
            evidence="part_assignment_hypothesis" if role!="unclassified" else "manual_surface_review_required"
            m=mats[role];o.data.materials[0]=m
        o["sera_material_role_candidate"]=role
        o["sera_material_review_status"]=evidence
        rows.append({"mesh":name,"role":role,"evidence":evidence,"material_before":old,"material_after":m.name,"faces":len(o.data.polygons),"geometry_sha256":before[name]})
    if any(digest(o)!=before[k] for k,o in objects.items()):raise ValueError("geometry changed")
    out.mkdir(parents=True,exist_ok=False)
    b=out/"material_candidate.blend";g=out/"material_candidate.glb"
    bpy.ops.wm.save_as_mainfile(filepath=str(b))
    bpy.ops.export_scene.gltf(filepath=str(g),export_format="GLB",export_extras=True)
    (out/"material_report.json").write_text(json.dumps({"format":"SERA_EXTERNAL_MATERIAL_V7","registration":"blocked","source_blend_sha256":sha(blend),"source_report_sha256":sha(report),"original_glb_sha256":r["source_sha256"],"geometry_unchanged":True,"roles":{"armor":"provisional whole-mesh classification","dark_mechanism":"provisional body classification plus canonical R02 frame/steel preserved","lens":"unassigned_no_source_surface","emission":"unassigned_no_source_surface","unclassified":"manual review"},"rows":rows,"output_sha256":{p.name:sha(p) for p in (b,g)},"limitations":["No final color approval; neutral colors for review","No UV, texture or face-region lens/emission segmentation","R02 overlay retains old joints, collision unresolved","No rig, full quad, game registration or native preview approval"]},indent=2))
if __name__=="__main__":
    build(*(Path(x).resolve() for x in sys.argv[sys.argv.index("--")+1:]))

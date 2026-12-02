"""V8 rigid pivot hierarchy for review. No runtime rig or motion approval."""
import json,math,sys
from pathlib import Path
import bpy
from mathutils import Matrix,Vector
sys.path.insert(0,str(Path(__file__).resolve().parent))
from external_mesh_build import sha
from external_material_review import digest,ARMOR,MECHANISM,UNKNOWN,R02

def bounds(points):
    return (Vector([min(v[i] for v in points) for i in range(3)]),Vector([max(v[i] for v in points) for i in range(3)]))
def center(points):
    a,b=bounds(points);return (a+b)*.5
def gltf_to_blender(p):return Vector((p[0],-p[2],p[1]))
def blender_to_gltf(p):return [p.x,p.z,-p.y]
def world_vertices(o):return [o.matrix_world@v.co for v in o.data.vertices]
def matrix_error(a,b):return max(abs(a[i][j]-b[i][j]) for i in range(4) for j in range(4))
def overlap_center(a,b):
    lo,hi=bounds(a);l,h=bounds(b)
    left=Vector([max(lo[i],l[i]) for i in range(3)])
    right=Vector([min(hi[i],h[i]) for i in range(3)])
    if any(left[i]>right[i] for i in range(3)):raise ValueError("no overlap landmark")
    return (left+right)*.5

def build(blend,material_report,fit_report,out):
    mat=json.loads(material_report.read_text());fit=json.loads(fit_report.read_text())
    if mat["format"]!="SERA_EXTERNAL_MATERIAL_V7" or fit["format"]!="SERA_EXTERNAL_R02_FIT_V6" or mat["registration"]!="blocked" or fit["registration"]!="blocked" or mat["output_sha256"]["material_candidate.blend"]!=sha(blend) or mat["source_report_sha256"]!=sha(fit_report):raise ValueError("V7/V6 provenance")
    bpy.ops.wm.open_mainfile(filepath=str(blend))
    objects={o.name:o for o in bpy.context.scene.objects if o.type=="MESH"}
    if set(objects)!=ARMOR|MECHANISM|UNKNOWN|R02 or len(objects)!=33:raise ValueError("source mesh coverage")
    if any(o.parent is not None or len(o.modifiers) for o in objects.values()):raise ValueError("unexpected source hierarchy")
    bpy.context.view_layer.update()
    rows={r["mesh"]:r for r in mat["rows"]}
    if set(rows)!=set(objects) or any(digest(o)!=rows[n]["geometry_sha256"] for n,o in objects.items()):raise ValueError("source geometry fingerprint")
    local={n:([tuple(v.co) for v in o.data.vertices],[tuple(f.vertices) for f in o.data.polygons]) for n,o in objects.items()}
    rest={n:o.matrix_world.copy() for n,o in objects.items()}
    pts={n:world_vertices(o) for n,o in objects.items()}
    joints={x["joint"]:gltf_to_blender(x["plane_m"]) for x in fit["joints"]}
    if set(joints)!={"neck","waist","shoulder_negative_x","shoulder_positive_x"}:raise ValueError("missing R02 joint")
    pivots={};specs={};owners={}
    def add(name,position,parent,evidence,meshes):
        if name in pivots or (parent and parent not in pivots):raise ValueError("hierarchy")
        o=bpy.data.objects.new("PIVOT_"+name,None);bpy.context.collection.objects.link(o)
        o.empty_display_type="PLAIN_AXES";o.empty_display_size=.055
        if parent:
            o.parent=pivots[parent];o.location=position-specs[parent]["position"]
        else:o.location=position
        o["candidate_only"]=True;o["pivot_evidence"]=evidence
        pivots[name]=o;specs[name]={"position":position.copy(),"parent":parent,"evidence":evidence}
        for mesh in meshes:
            if mesh not in objects or mesh in owners:raise ValueError("invalid or duplicate mesh ownership")
            owners[mesh]=name
    add("pelvis",center(pts["pelvis_shell_candidate"]),None,"pelvis envelope center",["pelvis_shell_candidate","hip_connection_candidates","lower_torso_connection_candidates","R02_waist_WAIST_socket"])
    add("torso",joints["waist"],"pelvis","V6 provisional R02 waist plane",["torso_shell_candidate","shoulder_connection_candidates","R02_waist_WAIST_plug","R02_neck_NECK_socket",*[f"R02_shoulder_{s}_SHOULDER_socket" for s in ("negative_x","positive_x")]])
    add("head",joints["neck"],"torso","V6 provisional R02 neck plane",["head_shell_candidate","head_rear_tabs","R02_neck_NECK_plug"])
    for side,sign in (("negative_x",-1),("positive_x",1)):
        sh=joints["shoulder_"+side]; shoulder="shoulder_"+side;upper="upper_arm_"+side;elbow="elbow_"+side;wrist="wrist_"+side;hip="hip_"+side;knee="knee_"+side;ankle="ankle_"+side
        oldhip=[p for p in pts["hip_connection_candidates"] if p.x*sign>0]
        if not oldhip:raise ValueError("hip landmarks")
        add(shoulder,sh,"torso","V6 provisional R02 shoulder plane",[shoulder,f"R02_shoulder_{side}_SHOULDER_plug"])
        add(upper,sh,shoulder,"shared provisional shoulder origin",[upper])
        add(elbow,center(pts[elbow]),upper,"elbow candidate envelope center",[elbow,"forearm_"+side])
        add(wrist,overlap_center(pts["forearm_"+side],pts["hand_"+side]),elbow,"forearm-hand overlap envelope",["hand_"+side])
        add(hip,center(oldhip),"pelvis","side-specific hip connection envelope",["thigh_"+side])
        add(knee,center(pts[knee]),hip,"knee candidate envelope center",[knee,"shin_"+side])
        add(ankle,overlap_center(pts["shin_"+side],pts["foot_"+side]),knee,"shin-foot overlap envelope",["foot_"+side])
    if set(owners)!=set(objects):raise ValueError("unassigned mesh")
    bpy.context.view_layer.update()
    for n,o in objects.items():
        o.parent=pivots[owners[n]];o.matrix_parent_inverse=Matrix.Identity(4);o.matrix_world=rest[n]
        o["rig_candidate_owner"]=owners[n]
    bpy.context.view_layer.update()
    max_rest=max(matrix_error(o.matrix_world,rest[n]) for n,o in objects.items())
    if max_rest>1e-6 or any(([tuple(v.co) for v in o.data.vertices],[tuple(f.vertices) for f in o.data.polygons])!=local[n] for n,o in objects.items()):raise ValueError("rest transform changed")
    def is_descendant(owner,joint):
        while owner is not None:
            if owner==joint:return True
            owner=specs[owner]["parent"]
        return False
    audit=[]
    # Small arbitrary axis diagnostic only, not animation or approved hinge limits.
    for name,p in pivots.items():
        if name=="pelvis":continue
        p.rotation_euler.x=math.radians(5)
        bpy.context.view_layer.update()
        c=specs[name]["position"];d=Matrix.Translation(c)@Matrix.Rotation(math.radians(5),4,"X")@Matrix.Translation(-c)
        errors=[];moving=0
        for n,o in objects.items():
            affected=is_descendant(owners[n],name)
            expected=d@rest[n] if affected else rest[n]
            errors.append(matrix_error(o.matrix_world,expected))
            moving+=int(affected)
        err=max(errors)
        if err>2e-6 or moving==0:raise ValueError("rigid transform diagnostic "+name)
        audit.append({"pivot":name,"diagnostic_rotation_deg":5,"diagnostic_axis":"Blender world X at rest","descendant_meshes":moving,"max_matrix_error":err})
        p.rotation_euler.x=0
        bpy.context.view_layer.update()
    rest_vertices=max((max((a-b).length for a,b in zip(world_vertices(o),pts[n])) for n,o in objects.items()),default=0)
    if rest_vertices>2e-6:raise ValueError("rest geometry changed after diagnostic")
    out.mkdir(parents=True,exist_ok=False)
    b=out/"rigid_candidate.blend";g=out/"rigid_candidate.glb"
    bpy.ops.wm.save_as_mainfile(filepath=str(b))
    bpy.ops.export_scene.gltf(filepath=str(g),export_format="GLB",export_extras=True)
    report={"format":"SERA_EXTERNAL_RIGID_HIERARCHY_V8","registration":"blocked","source_blend_sha256":sha(blend),"source_material_report_sha256":sha(material_report),"source_fit_report_sha256":sha(fit_report),"pivot_count":len(pivots),"mesh_count":len(objects),"pivots":[{"name":"PIVOT_"+n,"parent":"PIVOT_"+s["parent"] if s["parent"] else None,"position_gltf_m":blender_to_gltf(s["position"]),"evidence":s["evidence"],"mesh_owners":[m for m,o in owners.items() if o==n]} for n,s in specs.items()],"max_rest_vertex_error_m":rest_vertices,"max_rest_matrix_error":max_rest,"diagnostics":audit,"output_sha256":{p.name:sha(p) for p in (b,g)},"limitations":["Provisional Node3D-style rigid pivots, not a Skeleton3D or a game rig","Anatomical sides and hinge axes unapproved; 5 degree rotations are transform diagnostics only","Old bilateral connections fixed to torso/pelvis; R02 overlays retained and collision unresolved","No game motion, AP registration, continuous clearance, materials approval or full-quad approval"]}
    (out/"rigid_report.json").write_text(json.dumps(report,indent=2))
if __name__=="__main__":
    build(*(Path(x).resolve() for x in sys.argv[sys.argv.index("--")+1:]))

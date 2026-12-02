"""V12: immutable V8 geometry, explicit Standard FK retarget review.
Uses authored Standard clips and V116 sampled run bank, not the live game solver.
"""
import base64, hashlib, json, math, re, struct, sys
from pathlib import Path
import bpy
from mathutils import Matrix, Vector, Quaternion, Euler
from mathutils.bvhtree import BVHTree
sys.path.insert(0,str(Path(__file__).resolve().parent))
from external_mesh_build import sha
from external_texture_transfer import preserve_atlas

# Standard/Godot Y-up, -Z front -> V8 Blender Z-up, +glTF Z front.
C=Matrix(((-1,0,0),(0,0,1),(0,1,0)))
CQ=C.to_quaternion()
UNIT=.065
FPS=32
MAPPING={"pelvis":"Waist","torso":"Chest","head":"Head"}
AXES={}
for side,letter in (("negative_x","R"),("positive_x","L")):
    for role,name in (("shoulder","Shoulder"),("upper_arm","UpperArm"),("elbow","Forearm"),("wrist","Hand"),("hip","Thigh"),("knee","LowerLeg"),("ankle","Foot")):
        MAPPING[role+"_"+side]=name+"_"+letter
    for a,b in (("upper_arm","elbow"),("elbow","wrist"),("hip","knee"),("knee","ankle")):
        AXES[a+"_"+side]=b+"_"+side

def qrot(v):
    return Euler(tuple(math.radians(float(x)) for x in v),"XYZ").to_quaternion().normalized()
def sample(keys,t,default,quat=False):
    if not keys:return default.copy()
    if t<=keys[0][0]:return keys[0][1].copy()
    for (a,x),(b,y) in zip(keys,keys[1:]):
        if t<=b:
            u=(t-a)/max(b-a,1e-6)
            return x.slerp(y,u).normalized() if quat else x.lerp(y,u)
    return keys[-1][1].copy()

def load_standard(path,bank):
    d=json.loads(path.read_text());g={x["uuid"]:x for x in d["groups"]};names={x["name"]:u for u,x in g.items()}
    parents={};order=[]
    def visit(x,parent=None):
        if not isinstance(x,dict):return
        u=x["uuid"];parents[u]=parent;order.append(u)
        for child in x.get("children",[]):visit(child,u)
    for x in d["outliner"]:visit(x)
    t=bank.read_text();uuids=json.loads(re.search(r'const UUIDS\s*=\s*(\[[^\n]+\])',t).group(1))
    directions=int(re.search(r'const DIRECTIONS\s*=\s*(\d+)',t).group(1))
    phases=int(re.search(r'const PHASES\s*=\s*(\d+)',t).group(1))
    raw=base64.b64decode("".join(re.findall(r'"([A-Za-z0-9+/=]{20,})"',t.split("const DATA",1)[1])),validate=True)
    if directions!=24 or phases!=32 or len(uuids)!=19 or len(set(uuids))!=19 or len(raw)!=directions*phases*158 or not set(uuids)<=set(g):raise ValueError("V116 bank structure changed")
    if not set(MAPPING.values())<=set(names):raise ValueError("missing Standard roles")
    needed=set(names[n] for n in MAPPING.values())
    if not needed<=set(uuids):raise ValueError("missing bank joint")
    if any(any(abs(float(x))>1e-8 for x in g[u].get("rotation",[0,0,0])) for u in uuids):raise ValueError("nonzero Standard bind rotation requires explicit review")
    clips={}
    for clip in d["animations"]:
        if clip["name"] not in ("Wait_motion","Guard","melee1"):continue
        tracks={}
        for u,anim in clip.get("animators",{}).items():
            if u not in g:continue
            tr={"rotation":[],"position":[]}
            for key in anim.get("keyframes",[]):
                ch=key.get("channel")
                if ch not in tr or not key.get("data_points"):continue
                x=key["data_points"][0];v=[float(x.get(k,0)) for k in "xyz"]
                tr[ch].append((float(key["time"]),qrot(v) if ch=="rotation" else Vector(v)*UNIT))
            tracks[u]={k:sorted(v,key=lambda a:a[0]) for k,v in tr.items()}
        clips[clip["name"]]=(float(clip["length"]),tracks)
    if set(clips)!={"Wait_motion","Guard","melee1"}:raise ValueError("required authored clips missing")
    def authored(name,seconds):
        length,tr=clips[name];world={};offset=Vector((0,0,0))
        for u in order:
            q=sample(tr.get(u,{}).get("rotation",[]),seconds,qrot(g[u].get("rotation",[0,0,0])),True)
            world[u]=world[parents[u]]@q if parents[u] else q
            if u==names["Waist"]:offset=sample(tr.get(u,{}).get("position",[]),seconds,Vector((0,0,0)))
        return world,offset
    def run(direction,phase):
        values=struct.unpack_from("<79h",raw,(direction*phases+phase%phases)*158)
        local={}
        for i,u in enumerate(uuids):
            x,y,z,w=values[4*i:4*i+4];q=Quaternion((w,x,y,z))
            if q.magnitude<1:raise ValueError("zero bank quaternion")
            local[u]=q.normalized()
        world={}
        for u in order:
            q=local.get(u,qrot(g[u].get("rotation",[0,0,0])))
            world[u]=world[parents[u]]@q if parents[u] else q
        return world,Vector(values[76:79])*.001
    return g,names,clips,authored,run,uuids

def fingerprint(o):
    h=hashlib.sha256()
    for v in o.data.vertices:h.update(struct.pack("<3d",*v.co))
    for f in o.data.polygons:
        h.update(struct.pack("<I",len(f.vertices)));h.update(struct.pack("<"+"I"*len(f.vertices),*f.vertices))
    return h.hexdigest()

def build(blend,rig_report,standard,bank,out,texture_report=None):
    report=json.loads(rig_report.read_text())
    if report["format"]!="SERA_EXTERNAL_RIGID_HIERARCHY_V8" or report["registration"]!="blocked":raise ValueError("V8 provenance")
    jpeg=None
    if texture_report:
        tex=json.loads(texture_report.read_text())
        jpg=texture_report.parent/"source_basecolor.jpg"
        if tex["format"]!="SERA_EXTERNAL_TEXTURE_TRANSFER_V13" or tex["registration"]!="blocked" or tex["source_blend_sha256"]!=report["output_sha256"]["rigid_candidate.blend"] or tex["source_rig_report_sha256"]!=sha(rig_report) or tex["output_sha256"]["textured_candidate.blend"]!=sha(blend) or tex["output_sha256"]["source_basecolor.jpg"]!=sha(jpg):raise ValueError("V13 texture provenance")
        jpeg=jpg.read_bytes()
    elif report["output_sha256"]["rigid_candidate.blend"]!=sha(blend):raise ValueError("V8 blend provenance")
    g,names,clips,authored,run,uuids=load_standard(standard,bank)
    rows={x["name"].removeprefix("PIVOT_"):x for x in report["pivots"]}
    if set(rows)!=set(MAPPING) or report["mesh_count"]!=33:raise ValueError("V8 role coverage")
    parents={n:(x["parent"].removeprefix("PIVOT_") if x["parent"] else None) for n,x in rows.items()}
    order=list(rows)
    if any(p and order.index(p)>=order.index(n) for n,p in parents.items()):raise ValueError("parent order")
    out.mkdir(parents=True,exist_ok=False)
    bpy.ops.wm.open_mainfile(filepath=str(blend))
    piv={n:bpy.data.objects["PIVOT_"+n] for n in order}
    meshes={o.name:o for o in bpy.context.scene.objects if o.type=="MESH"}
    if set(meshes)!={m for r in rows.values() for m in r["mesh_owners"]}:raise ValueError("mesh coverage")
    bpy.context.view_layer.update()
    rest={n:o.matrix_world.translation.copy() for n,o in piv.items()}
    for n,o in piv.items():
        expected=C@Vector((-rows[n]["position_gltf_m"][0],rows[n]["position_gltf_m"][1],-rows[n]["position_gltf_m"][2]))
        if (rest[n]-expected).length>2e-6 or (o.parent.name if o.parent else None)!=rows[n]["parent"]:raise ValueError("pivot provenance")
        if o.matrix_world.to_quaternion().rotation_difference(Quaternion()).angle>1e-5:raise ValueError("unexpected V8 bind basis")
    geom={n:fingerprint(o) for n,o in meshes.items()}
    offsets={n:o.location.copy() for n,o in piv.items()}
    correction={n:Quaternion() for n in order}
    calibrations=[]
    for n,child in AXES.items():
        a=rest[child]-rest[n]
        sb=Vector(g[names[MAPPING[child]]]["origin"])-Vector(g[names[MAPPING[n]]]["origin"])
        b=C@sb
        if min(a.length,b.length)<1e-6:raise ValueError("zero segment")
        correction[n]=a.normalized().rotation_difference(b.normalized())
        calibrations.append({"pivot":n,"target_length_m":a.length,"standard_length_m":sb.length*UNIT,"alignment_deg":math.degrees(correction[n].angle)})
    # Only vertices referenced by polygons contribute to floor and overlap measurements.
    used={n:sorted({i for f in o.data.polygons for i in f.vertices}) for n,o in meshes.items()}
    feet=[n for n in meshes if n.startswith("foot_")]
    if len(feet)!=2:raise ValueError("feet")
    _,idle_offset=authored("Wait_motion",0)
    specs=[("wait",math.ceil(clips["Wait_motion"][0]*FPS),lambda i,N:authored("Wait_motion",min(i/FPS,clips["Wait_motion"][0]))),
           ("guard",FPS,lambda i,N:authored("Guard",0)),
           ("melee1",math.ceil(clips["melee1"][0]*FPS),lambda i,N:authored("melee1",min(i/FPS,clips["melee1"][0])))]
    for direction,label in ((0,"front"),(6,"right"),(12,"back"),(18,"left")):
        specs.append(("run_"+label,32,lambda i,N,d=direction:run(d,i)))
    results=[];files={}
    for label,count,fn in specs:
        bpy.ops.wm.open_mainfile(filepath=str(blend))
        piv={n:bpy.data.objects["PIVOT_"+n] for n in order}
        meshes={o.name:o for o in bpy.context.scene.objects if o.type=="MESH"}
        scene=bpy.context.scene;scene.render.fps=FPS;scene.render.fps_base=1;scene.frame_start=1;scene.frame_end=count+1
        for o in piv.values():o.rotation_mode="QUATERNION";o.animation_data_clear()
        prev={};samples=[];floor_shift=0;overlap=[]
        for i in range(count+1):
            f=i+1;scene.frame_set(f)
            world,root=fn(i,count);desired={}
            for n in order:
                q=(CQ@world[names[MAPPING[n]]]@CQ.inverted()@correction[n]).normalized()
                desired[n]=q
                local=desired[parents[n]].inverted()@q if parents[n] else q
                if n in prev and prev[n].dot(local)<0:local.negate()
                prev[n]=local.copy()
                o=piv[n];o.rotation_quaternion=local;o.location=offsets[n]
                if parents[n] is None:o.location=offsets[n]+C@(root-idle_offset)
            bpy.context.view_layer.update()
            def points(n):
                o=meshes[n];return [o.matrix_world@o.data.vertices[j].co for j in used[n]]
            if i==0:floor_shift=-min(v.z for n in feet for v in points(n))
            piv["pelvis"].location.z+=floor_shift
            bpy.context.view_layer.update()
            for n,o in piv.items():
                o.keyframe_insert(data_path="rotation_quaternion",frame=f)
                if n=="pelvis":o.keyframe_insert(data_path="location",frame=f)
            z={n:min(v.z for v in points(n)) for n in feet}
            samples.append({"frame":f,"sole_z_m":z,"body_min_z_m":min(v.z for n in meshes for v in points(n)),"pivots_gltf_m":{n:[o.matrix_world.translation.x,o.matrix_world.translation.z,-o.matrix_world.translation.y] for n,o in piv.items()}})
            if i in (0,count//2,count):
                # Non-adjacent armor surface intersections only; adjacent/R02 excluded.
                armor=[n for n,o in meshes.items() if not n.startswith("R02_") and ("shell" in n or n.startswith(("upper_arm_","forearm_","thigh_","shin_","foot_","hand_","shoulder_")))]
                trees={n:BVHTree.FromPolygons([meshes[n].matrix_world@v.co for v in meshes[n].data.vertices],[list(p.vertices) for p in meshes[n].data.polygons],all_triangles=False) for n in armor}
                pairs=[]
                for j,a in enumerate(armor):
                    pa=meshes[a].parent
                    for b in armor[j+1:]:
                        pb=meshes[b].parent
                        if pa==pb or pa.parent==pb or pb.parent==pa:continue
                        hits=trees[a].overlap(trees[b])
                        if hits:pairs.append({"a":a,"b":b,"polygon_pairs":len(hits)})
                overlap.append({"frame":f,"nonadjacent_surface_overlap_pairs":pairs})
        for o in piv.values():
            action=o.animation_data.action
            for layer in action.layers:
                for strip in layer.strips:
                    bag=strip.channelbag(o.animation_data.action_slot)
                    if bag:
                        for fc in bag.fcurves:
                            for k in fc.keyframe_points:k.interpolation="LINEAR"
        if any(fingerprint(o)!=geom[n] for n,o in meshes.items()):raise ValueError("geometry changed")
        scene.frame_set(1);bpy.context.view_layer.update()
        path=out/(label+".glb")
        bpy.ops.export_scene.gltf(filepath=str(path),export_format="GLB",export_animations=True,export_animation_mode="SCENE",export_anim_scene_split_object=False,export_anim_slide_to_zero=True,export_frame_range=True,export_force_sampling=True)
        if jpeg is not None:preserve_atlas(path,jpeg)
        files[path.name]=sha(path)
        if label=="wait":
            bp=out/"wait_review.blend";bpy.ops.wm.save_as_mainfile(filepath=str(bp));files[bp.name]=sha(bp)
        results.append({"clip":label,"frames":count+1,"fps":FPS,"duration_s":count/FPS,"initial_floor_shift_m":floor_shift,"min_sole_z_m":min(min(s["sole_z_m"].values()) for s in samples),"min_body_z_m":min(s["body_min_z_m"] for s in samples),"samples":samples,"surface_overlap_samples":overlap})
    result={"format":"SERA_EXTERNAL_MOTION_REVIEW_V12","registration":"blocked","source_blend_sha256":sha(blend),"texture_report_sha256":sha(texture_report) if texture_report else None,"source_rig_report_sha256":sha(rig_report),"standard_sha256":sha(standard),"bank_sha256":sha(bank),"mesh_count":len(geom),"unchanged_geometry_sha256":geom,"pivot_count":len(order),"mapping":MAPPING,"coordinate_policy":"Standard -Z front -> V8 +Z front via proper 180deg yaw and Y-up to Z-up conversion; signs swap; semantic front/sides are provisional","calibrations":calibrations,"clips":results,"output_sha256":files,"limitations":["Mesh unchanged; V9-V11 not used","Bind-axis calibration, not copying raw local angles; combined torso/chest and neck/head at target pivots; no new mesh pivots","V116 raw sampled bank, no runtime blend, IK, head lock, afterimage, weapon or game solver","Root translation relative to authored idle; fixed first-frame sole adjustment per clip, not foot planting","Scale/non-root translation omitted to preserve rigid segment lengths; source phase timing is diagnostic, not game speed","Sparse non-adjacent surface overlap only, excludes intended joints/R02; no continuous collision or approved limits","Private unapproved preview, no runtime or formal equipment registration"]}
    (out/"motion_review.json").write_text(json.dumps(result,indent=2))
if __name__=="__main__":
    build(*(Path(x).resolve() for x in sys.argv[sys.argv.index("--")+1:]))

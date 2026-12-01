"""F1 R21 dedicated modeling review: animate the real open-hand master."""
import bpy, json, math, sys, struct
from itertools import product
from pathlib import Path
from mathutils import Vector, Euler
from mathutils.bvhtree import BVHTree
from itertools import combinations

out=Path(sys.argv[sys.argv.index("--")+1]).resolve()
spec=json.loads((out/"design.json").read_text())
pose=spec["reference_notes"]["grip_pose_degrees"]
nodes={n:bpy.data.objects[n] for n in pose}
start={n:tuple(o.rotation_euler) for n,o in nodes.items()}
scene=bpy.context.scene
def smooth(t):
    t=max(0,min(1,t));return t*t*(3-2*t)
def fraction(n,t):
    if n.startswith("Thumb_"): return smooth((t-.35)/.65)
    if "_PIP_" in n: return smooth(t/.85)
    if "_DIP_" in n: return smooth((t-.08)/.82)
    return smooth((t-.12)/.88)
scene.frame_start=1; scene.frame_end=61; scene.render.fps=30
hand=bpy.data.objects["Hand_R"]
def descendant(o,p):
    while o:
        if o==p:return True
        o=o.parent
    return False
meshes=[o for o in scene.objects if o.type=="MESH" and descendant(o,hand)]
def tree(o):
    return BVHTree.FromPolygons([o.matrix_world@v.co for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons],all_triangles=False)
def sample(frame):
    scene.frame_set(frame);bpy.context.view_layer.update()
    trees={o.name:tree(o) for o in meshes}
    pairs=[]
    for a,b in combinations(meshes,2):
        if trees[a.name].overlap(trees[b.name]):pairs.append(tuple(sorted((a.name,b.name))))
    return sorted(pairs)
# Evaluate the real authored meshes before baking. Preserve all four-finger targets.
def apply_direct(t, candidate):
    for n,o in nodes.items():
        a=fraction(n,t)
        o.rotation_euler=tuple(s+(math.radians(v)-s)*a for s,v in zip(start[n],candidate[n]))
    bpy.context.view_layer.update()
# R19: contact-aware ranking. Preserve the neutral geometry and measure contact against
# actual surfaces, not just an arbitrary target point or disappearance of overlap.
byname={o.name:o for o in meshes}
palm_objs=[o for o in meshes if o.name in ("Fist_palm_frame","Fist_thenar_pad","Fist_hypothenar_pad")]
thumb_objs=[o for o in meshes if o.name.startswith("Thumb_")]
thumb_names={o.name for o in thumb_objs}
finger_names=("Index","Middle","Ring","Little")
def surface_gap(obj, targets):
    # Vertex-to-surface proxy, not an exact minimum between triangles.
    pts=[obj.matrix_world@v.co for v in obj.data.vertices]
    return min(t.find_nearest(p)[3] for p in pts for t in targets)
def pairs_of(active):
    trees={o.name:tree(o) for o in meshes}
    return {tuple(sorted((a.name,b.name))) for a,b in combinations(meshes,2)
            if (a.name in active or b.name in active) and trees[a.name].overlap(trees[b.name])}
def finger_shell_hits(name):
    active={o.name for o in meshes if o.name.startswith("Finger_"+name+"_") and o.name.endswith("_shell")}
    # Keep raw pairs for audit. Ranking omits hinge pins, not shell-shell intersections.
    return {p for p in pairs_of(active) if not any(n.endswith("_pin") for n in p)}
# R20: fix the already measured R19 four-finger closure; only the first ray changes.
# Distinct parent Euler orientation sets metacarpal direction, child Z sets axial pronation.
apply_direct(1,pose)
contact_shells=[byname[f"Finger_{n}_{j}_R_shell"] for n in ("Index","Middle") for j in ("MCP","PIP")]
target_trees=[tree(o) for o in contact_shells]
inv=hand.matrix_world.inverted()
index_pip=inv@nodes["Finger_Index_PIP_R"].matrix_world.translation
middle_pip=inv@nodes["Finger_Middle_PIP_R"].matrix_world.translation
target=(index_pip+middle_pip)*.5+Vector((-.012,.002,.006))
thumb_tip_obj=byname["Thumb_distal_shell"]
def thumb_hits():return pairs_of(thumb_names)
apply_direct(0,pose)
base_thumb=thumb_hits()
def point(n,local=(0,0,0)):
    return inv@(nodes[n].matrix_world@Vector(local))
neutral={"CMC":tuple(point("Thumb_Opposition_R")),"MCP":tuple(point("Thumb_MCP_R")),"IP":tuple(point("Thumb_IP_R")),"tip":tuple(point("Thumb_IP_R",(0,0,-.024)))}
def endpoint(candidate):
    apply_direct(1,candidate)
    hits=thumb_hits()
    cross={p for p in hits if any(n.startswith("Finger_") for n in p) and not any(n.endswith("_pin") for n in p)}
    tip=point("Thumb_IP_R",(0,0,-.024))
    pad_world=nodes["Thumb_IP_R"].matrix_world@Vector((-.007,0,-.014))
    pad_normal=(nodes["Thumb_IP_R"].matrix_world.to_3x3()@Vector((-1,0,0))).normalized()
    near=min((t.find_nearest(pad_world) for t in target_trees),key=lambda h:h[3])
    delta=near[0]-pad_world
    gap=surface_gap(thumb_tip_obj,target_trees)
    # When the contact is nearly coincident, use the opposite target normal as direction.
    facing=pad_normal.dot(delta.normalized()) if delta.length>.0004 else pad_normal.dot(-near[1])
    # Nearest oriented surface sign is only an approximate penetration indicator.
    signed=(pad_world-near[0]).dot(near[1])
    dist=(tip-target).length
    side_ok=tip.x<=index_pip.x+.006 and tip.y>=index_pip.y-.012
    feasible=gap<=.006 and near[3]<=.012 and dist<=.025 and facing>=.15 and signed>=-.003 and side_ok and not cross
    penalty=max(0,gap-.006)*450+max(0,near[3]-.012)*350+max(0,dist-.025)*250+max(0,.15-facing)*4+max(0,-.003-signed)*700+(0 if side_ok else 8)+len(cross)*3
    return feasible,len(cross),gap,dist,tuple(tip),penalty,side_ok,facing,signed,near[3]
# The R20 reviewed pose is frozen: isolate the palm contour change from pose optimization.
candidate=dict(pose)
feasible,n,gap,dist,tip,penalty,side_ok,facing,signed,padgap=endpoint(candidate)
closed={"CMC":tuple(point("Thumb_Opposition_R")),"MCP":tuple(point("Thumb_MCP_R")),"IP":tuple(point("Thumb_IP_R")),"tip":tuple(point("Thumb_IP_R",(0,0,-.024)))}
(out/"grip_selected_pose.json").write_text(json.dumps({"searched":0,"selected_pose":pose,"fixed_baseline":"R20","contact_gate_passed":feasible,"finger_shell_pairs_endpoint":n,"distal_thumb_to_finger_surface_proxy_m":gap,"distance_to_target_m":dist,"closed_tip_hand_local":tip,"outside_and_across_index":side_ok,"pad_facing_cos":facing,"pad_signed_nearest_proxy_m":signed,"pad_center_gap_m":padgap,"target_hand_local":tuple(target),"thumb_neutral_joint_centers":neutral,"thumb_closed_joint_centers":closed,"limits":"Pose is held fixed for geometry comparison. Existing R20 opposition not solved."},indent=2))
apply_direct(0,pose)

for frame in range(1,62):
    t=(frame-1)/60
    for n,o in nodes.items():
        a=fraction(n,t)
        o.rotation_euler=tuple(s+(math.radians(v)-s)*a for s,v in zip(start[n],pose[n]))
        o.keyframe_insert(data_path="rotation_euler",frame=frame,group="Grip")

baseline=set(sample(1));samples=[]
for frame in range(1,62):
    hits=set(sample(frame))
    samples.append({"frame":frame,"fraction":(frame-1)/60,"overlap_pairs":sorted(hits),"new_vs_open":sorted(hits-baseline),"new_non_pin_pairs":sorted(p for p in hits-baseline if not any(n.endswith("_pin") for n in p))})
(out/"grip_motion_review.json").write_text(json.dumps({"method":"61 discrete sampled poses, world-space surface BVH; contacts and penetrations not classified, containment and continuous collisions not proven","open_pair_count":len(baseline),"samples":samples,"new_union":sorted(set(tuple(p) for s in samples for p in s["new_vs_open"]))},indent=2))
scene.frame_set(1)
bpy.ops.wm.save_as_mainfile(filepath=str(out/"grip_animated.blend"))
bpy.ops.object.select_all(action="DESELECT")
for o in scene.objects:
    if o.type in {"MESH","EMPTY"}:o.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(out/"grip_animated.glb"),export_format="GLB",use_selection=True,export_yup=True,export_animations=True,export_animation_mode="SCENE",export_extras=True)

# Merge independently exported synchronized channels without altering any mesh/accessor/BIN data.
# Verify each animated pivot has one rotation channel and common two-second range.
path=out/"grip_animated.glb"
raw=path.read_bytes()
magic,version,total=struct.unpack_from("<4sII",raw)
assert magic==b"glTF" and version==2 and total==len(raw)
chunks=[];offset=12
while offset<len(raw):
    size,kind=struct.unpack_from("<II",raw,offset);offset+=8
    chunks.append((kind,raw[offset:offset+size]));offset+=size
assert chunks[0][0]==0x4E4F534A
g=json.loads(chunks[0][1])
original=g.get("animations",[])
merged={"name":"Grip","samplers":[],"channels":[]}
seen=set()
for anim in original:
    shift=len(merged["samplers"])
    merged["samplers"].extend(anim["samplers"])
    for channel in anim["channels"]:
        target=channel["target"];key=(target["node"],target["path"])
        if key in seen:raise RuntimeError("duplicate animation channel: "+str(key))
        seen.add(key)
        ch=dict(channel);ch["sampler"]+=shift;merged["channels"].append(ch)
animated={g["nodes"][i].get("name") for i,p in seen if p=="rotation"}
missing=set(nodes)-animated
if missing:raise RuntimeError("missing pivot animation: "+str(missing))
ranges=[]
for ch in merged["channels"]:
    a=g["accessors"][merged["samplers"][ch["sampler"]]["input"]]
    ranges.append((a.get("min",[None])[0],a.get("max",[None])[0]))
if any(lo is None or hi is None or abs(hi-lo-2)>1e-4 or abs(lo-ranges[0][0])>1e-4 or abs(hi-ranges[0][1])>1e-4 for lo,hi in ranges):
    raise RuntimeError("unsynchronized duration: "+str(ranges))
g["animations"]=[merged]
j=json.dumps(g,separators=(",",":"),ensure_ascii=False).encode()
j+=b" "*((-len(j))%4)
chunks[0]=(0x4E4F534A,j)
body=b"".join(struct.pack("<II",len(data),kind)+data for kind,data in chunks)
path.write_bytes(struct.pack("<4sII",b"glTF",2,12+len(body))+body)
(out/"grip_clip_review.json").write_text(json.dumps({"source_animations":len(original),"final_animations":1,"name":"Grip","animated_pivots":sorted(animated),"channels":len(merged["channels"]),"time_ranges":ranges,"binary_chunks_unchanged":True},indent=2))

# Same geometry and neutral framing at all sampled poses. Camera follows hand coordinates only.
scene.render.engine="CYCLES";scene.cycles.device="CPU";scene.cycles.samples=20
scene.render.resolution_x=scene.render.resolution_y=640;scene.render.resolution_percentage=100
scene.render.image_settings.file_format="PNG";scene.render.image_settings.color_mode="RGBA";scene.render.film_transparent=True
scene.world=bpy.data.worlds.new("Grip Review World");scene.world.use_nodes=True
scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value=.65
cam=bpy.data.objects.new("Grip Camera",bpy.data.cameras.new("Grip Camera"));scene.collection.objects.link(cam);scene.camera=cam
cam.data.type="ORTHO";cam.data.ortho_scale=.32;cam.data.clip_start=.001
target=hand.matrix_world@Vector((-.006,0,-.115))
def aim(o,t):o.rotation_euler=(t-o.location).to_track_quat("-Z","Y").to_euler()
for i,direction in enumerate(((2,-3,4),(-3,1,2),(1,3,-2))):
    l=bpy.data.lights.new("Grip Light "+str(i),"AREA");l.energy=35;l.shape="DISK";l.size=.4
    o=bpy.data.objects.new(l.name,l);scene.collection.objects.link(o);o.location=target+Vector(direction)*.18;aim(o,target)
views={"palm":(-1,0,0),"dorsal":(1,0,0),"side":(0,-1,0),"side_other":(0,1,0),"dorsal_3q":(1,-.65,.25),"palm_3q":(-1,.65,.25)}
for frame in (1,16,31,46,61):
    scene.frame_set(frame)
    for label,vec in views.items():
        if frame not in (1,61) and label!="palm":continue
        cam.location=target+hand.matrix_world.to_3x3()@Vector(vec).normalized()*.65;aim(cam,target)
        scene.render.filepath=str(out/("grip_%02d_%s.png"%(frame,label)))
        bpy.ops.render.render(write_still=True)
scene.frame_set(1)

# Orthographic extents in the exact local hand frame, independent of camera/perspective.
# The drawings are not calibrated CAD; measurements compare dimensionless ratios, not exact depth.
def local_bounds(frame,selection):
    scene.frame_set(frame);bpy.context.view_layer.update()
    inv=hand.matrix_world.inverted()
    verts=[inv@(o.matrix_world@v.co) for o in selection for v in o.data.vertices]
    return [[min(v[i] for v in verts),max(v[i] for v in verts)] for i in range(3)]
def dims(b):return [hi-lo for lo,hi in b]
palm=[o for o in meshes if o.name in ("Fist_palm_frame","Fist_dorsal_plate")]
dorsal=[o for o in meshes if o.name=="Fist_dorsal_plate"]
fingers=[o for o in meshes if o.name.startswith("Finger_")]
model=[o for o in meshes if o.name!="Wrist_hinge_axle"]
cuff=[bpy.data.objects["Wrist_fixed_socket"]]
open_size=dims(local_bounds(1,model));closed_size=dims(local_bounds(61,model))
cuff_width=dims(local_bounds(1,cuff))[1]
dorsal_size=dims(local_bounds(1,dorsal))
(out/"blueprint_proportion_review.json").write_text(json.dumps({"source":"F1 right arm redesign concept (fist) and F1 mechanical 10-view (open hand), manual approximate image trace; hidden surfaces inferred","open_hand_xyz_m":open_size,"fist_xyz_m":closed_size,"palm_xyz_m":dims(local_bounds(1,palm)),"dorsal_xyz_m":dorsal_size,"fist_to_cuff_width":closed_size[1]/cuff_width,"reference_fist_to_cuff_width_approx":74/54,"dorsal_width_to_cuff_width":dorsal_size[1]/cuff_width,"reference_tolerance_is_provisional":True,"not_a_calibrated_silhouette_match":True},indent=2))
scene.frame_set(1)

# Human-like open-hand audit: measure actual authored pivot centres, tip positions,
# and the palm silhouette excluding the abducted thumb, in the hand-local frame.
scene.frame_set(1);bpy.context.view_layer.update()
inv=hand.matrix_world.inverted()
def loc(n):return inv@nodes[n].matrix_world.translation
records={}
for name,cfg in spec["reference_notes"]["anthropometry"]["digits"].items():
    joints=[f"Finger_{name}_{j}_R" for j in ("MCP","PIP","DIP")]
    a,b,c0=[loc(n) for n in joints]
    distal=nodes[joints[-1]]
    tip=inv@(distal.matrix_world@Vector((0,0,-cfg["L"][-1])))
    lengths=[(b-a).length,(c0-b).length,(tip-c0).length]
    records[name]={"MCP":tuple(a),"PIP":tuple(b),"DIP":tuple(c0),"tip":tuple(tip),
                   "lengths":lengths,"total":sum(lengths),
                   "proximal_to_distal_sum":lengths[0]/sum(lengths[1:]),
                   "middle_to_tip":lengths[1]/lengths[2],
                   "straight_deviation_deg":math.degrees((b-a).angle(tip-c0))}
width=dims(local_bounds(1,[o for o in meshes if o.name=="Fist_palm_frame"]))[1]
length=-records["Middle"]["tip"][2]
palm_thickness=dims(local_bounds(1,[o for o in meshes if o.name=="Fist_palm_frame"]))[0]
thumb_tip=inv@(nodes["Thumb_IP_R"].matrix_world@Vector((0,0,-.024)))
summary={"measurement":"wrist hinge to middle tip; palm width excludes thumb; nonclinical reference",
         "hand_length_m":length,"palm_width_m":width,"length_to_width":length/width,
         "palm_thickness_m":palm_thickness,"digits":records,"thumb_tip":tuple(thumb_tip),
         "length_order":sorted(records,key=lambda n:records[n]["total"],reverse=True),
         "reference_joint_center":"PMID 12475513; approximate proportions; not exact biological bone lengths",
         "reference_sample_length_to_width":185/83,
         "target_length_width_range":[2.1,2.3],
         "visual_review_required":True}
(out/"anthropometric_open_hand_review.json").write_text(json.dumps(summary,indent=2))
scene.frame_set(1)

# R21: section-line audit at real moving wrist and palm. Use actual authored edges
# in hand-local coordinates; no forearm cuff proxy for the hinge boundary.
scene.frame_set(1);bpy.context.view_layer.update()
inv=hand.matrix_world.inverted()
contour_names=["Fist_palm_frame","Fist_dorsal_plate","Fist_hypothenar_pad"]
hinge_names=["Wrist_yoke_-1","Wrist_yoke_1","Wrist_hinge_bearing_-1","Wrist_hinge_bearing_1","Wrist_hinge_axle"]
def section_outer_y(objs,z):
    ys=[]
    for o in objs:
        v=[inv@(o.matrix_world@p.co) for p in o.data.vertices]
        for edge in o.data.edges:
            a,b=(v[k] for k in edge.vertices)
            if abs(a.z-z)<1e-8:ys.append(a.y)
            if abs(b.z-z)<1e-8:ys.append(b.y)
            if (a.z-z)*(b.z-z)<0:ys.append(a.y+(b.y-a.y)*(z-a.z)/(b.z-a.z))
    return max(ys) if ys else None
hinges=[bpy.data.objects[n] for n in hinge_names]
palm=[bpy.data.objects[n] for n in contour_names]
sections=[{"z_m":z,"palm_outer_y_m":section_outer_y(palm,z),"frame_outer_y_m":section_outer_y(palm[:1],z),"hinge_outer_y_m":section_outer_y(hinges,z)} for z in (-.010,-.023,-.043,-.070,-.087,-.093)]
# Discrete wrist flexion and twist grid: report potential surface overlaps, no
# claim of mechanical contact classification or continuous clearance.
twist=bpy.data.objects["WristTwist_R"]
hand_start=hand.rotation_euler.copy();twist_start=twist.rotation_euler.copy()
fixed=[bpy.data.objects[n] for n in ("Wrist_fixed_socket","Wrist_fixed_bearing","Wrist_twist_shaft",*hinge_names) if n!="Wrist_hinge_axle"]
def wrist_hits():
    return sorted([a.name,b.name] for a in palm for b in fixed if tree(a).overlap(tree(b)))
grid=[]
base_hits={tuple(x) for x in wrist_hits()}
for ta,ha in product((-90,-45,0,45,90),(-30,-15,0,15,30)):
    twist.rotation_euler=twist_start.copy();twist.rotation_euler.z+=math.radians(ta)
    hand.rotation_euler=hand_start.copy();hand.rotation_euler.x+=math.radians(ha)
    bpy.context.view_layer.update()
    hits=wrist_hits()
    grid.append({"twist_deg":ta,"hinge_deg":ha,"pairs":hits,"new_vs_neutral":sorted(set(tuple(x) for x in hits)-base_hits)})
hand.rotation_euler=hand_start;twist.rotation_euler=twist_start;bpy.context.view_layer.update()
(out/"ulnar_wrist_contour_review.json").write_text(json.dumps({"reference":spec["reference_notes"]["ulnar_wrist_contour"],"actual_sections":sections,"neutral_pairs":sorted(base_hits),"wrist_samples":grid,"limits":"Section extrema are geometric projections, not visual acceptance. 25 discrete wrist positions with surface BVH, not continuous collision or penetration classification."},indent=2))
# Additional fixed orthographic view at hinge-to-little-finger scale.
cam.data.ortho_scale=.18
target=hand.matrix_world@Vector((0,0,-.055))
for label,vec in (("palm",(-1,0,0)),("dorsal",(1,0,0)),("ulnar",(0,1,0))):
    cam.location=target+hand.matrix_world.to_3x3()@Vector(vec).normalized()*.65;aim(cam,target)
    scene.render.filepath=str(out/("wrist_contour_"+label+".png"))
    bpy.ops.render.render(write_still=True)

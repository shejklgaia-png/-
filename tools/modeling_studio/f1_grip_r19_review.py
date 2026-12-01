"""F1 R19 dedicated modeling review: animate the real open-hand master."""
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
apply_direct(0,pose)
open_shell={n:finger_shell_hits(n) for n in finger_names}
finger_report={}
palm_trees=[tree(o) for o in palm_objs]
for digit in finger_names:
    keys=[f"Finger_{digit}_{j}_R" for j in ("MCP","PIP","DIP")]
    seed=[pose[k][1] for k in keys]
    tipobj=byname[keys[-1]+"_shell"]
    trials_digit=[]
    for a,b,d in product([seed[0]-6,seed[0],seed[0]+6],[seed[1]-8,seed[1],seed[1]+8,92],[seed[2]-8,seed[2],seed[2]+8,60]):
        cand=dict(pose)
        for key,angle in zip(keys,(a,b,d)):cand[key]=[pose[key][0],angle,0]
        # Keep thumb in its open pose during the four-finger fit.
        neutral_cand=dict(cand)
        for n in nodes:
            if n.startswith("Thumb_"):neutral_cand[n]=[math.degrees(v) for v in start[n]]
        apply_direct(1,neutral_cand)
        hits=finger_shell_hits(digit)-open_shell[digit]
        gap=surface_gap(tipobj,palm_trees)
        # Contact target is a small gap; do not reward tip passing through palm.
        excess=max(0,gap-.010)
        rank=(len(hits)+excess*350, excess, len(hits),abs(gap-.003))
        trials_digit.append((rank,a,b,d,gap,len(hits),cand))
    best_digit=min(trials_digit,key=lambda q:q[0]);pose=best_digit[-1]
    finger_report[digit]={"trials":len(trials_digit),"angles":list(best_digit[1:4]),"tip_surface_gap_m":best_digit[4],"new_non_pin_shell_pairs":best_digit[5],"within_10mm":best_digit[4]<=.010}
# Establish a target on the outside of the actual curled index/middle fingers.
apply_direct(1,pose)
contact_shells=[byname[f"Finger_{n}_{j}_R_shell"] for n in ("Index","Middle") for j in ("MCP","PIP")]
target_trees=[tree(o) for o in contact_shells]
inv=hand.matrix_world.inverted()
index_pip=inv@nodes["Finger_Index_PIP_R"].matrix_world.translation
middle_pip=inv@nodes["Finger_Middle_PIP_R"].matrix_world.translation
target=(index_pip+middle_pip)*.5+Vector((-.012,.002,.006))
thumb_tip_obj=byname["Thumb_distal_shell"]
def thumb_hits():
    return pairs_of(thumb_names)
apply_direct(0,pose)
base_thumb=thumb_hits()
def endpoint(candidate):
    apply_direct(1,candidate)
    hits=thumb_hits()
    cross={p for p in hits if not all(n.startswith("Thumb_") for n in p) and not any(n.endswith("_pin") for n in p)}
    new=cross-base_thumb
    tip=inv@(nodes["Thumb_IP_R"].matrix_world@Vector((0,0,-.024)))
    gap=surface_gap(thumb_tip_obj,target_trees)
    dist=(tip-target).length
    # Require a thumb on the external side of the fist and reaching across the index.
    side_ok=tip.x<=index_pip.x+.006 and tip.y>=index_pip.y-.012
    feasible=gap<=.008 and dist<=.020 and side_ok
    penalty=max(0,gap-.008)*450+max(0,dist-.020)*250+(0 if side_ok else 8)
    return feasible,len(new),gap,dist,tuple(tip),penalty,side_ok
trials=[]
for a,b,c,d,roll in product((35,50,65,80,95),(12,24,36,48),(8,20,32),(8,20,32),(-18,0,18)):
    candidate=dict(pose)
    candidate.update(Thumb_Opposition_R=[a,0,0],Thumb_CMC_R=[-37,b,roll],Thumb_MCP_R=[0,c,0],Thumb_IP_R=[0,d,0])
    feasible,n,gap,dist,tip,penalty,side_ok=endpoint(candidate)
    trials.append((not feasible,penalty+n,n,gap,dist,tip,side_ok,candidate))
trials.sort(key=lambda x:x[:5])
ranked=[]
for not_ok,penalty,n,gap,dist,tip,side_ok,candidate in trials[:24]:
    counts=[];union=set()
    for k in range(1,13):
        apply_direct(k/12,candidate)
        hits={p for p in thumb_hits()-base_thumb if not any(s.endswith("_pin") for s in p)}
        counts.append(len(hits));union.update(hits)
    ranked.append((not_ok,penalty+max(counts),len(union),sum(counts),n,gap,dist,tip,side_ok,candidate))
ranked.sort(key=lambda x:x[:7])
best=ranked[0];pose=best[-1]
(out/"grip_selected_pose.json").write_text(json.dumps({"searched":len(trials),"trajectory_shortlist":len(ranked),"selected_pose":pose,"contact_gate_passed":not best[0],"feasible_endpoints":sum(not q[0] for q in trials),"new_non_pin_shell_pairs_endpoint":best[4],"distal_thumb_to_finger_surface_proxy_m":best[5],"distance_to_target_m":best[6],"closed_tip_hand_local":best[7],"outside_and_across_index":best[8],"target_hand_local":tuple(target),"finger_fit":finger_report,"limits":"vertex-to-surface proximity and surface BVH overlap are proxies, not penetration volume, containment proof, exact contact or continuous collision. Failed gate is a rejected pose, not a success."},indent=2))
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

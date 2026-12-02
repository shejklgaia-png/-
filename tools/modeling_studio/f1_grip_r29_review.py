"""F1 R27 dedicated modeling review: animate the real open-hand master."""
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
# R22: shape-aware closure, matching the four-finger projected edges to the palm.
# The root is fixed in the thenar mount. Optimize finger closure before thumb opposition.
from mathutils import Matrix
import heapq
inv=hand.matrix_world.inverted()
cfg=spec["reference_notes"]["fist_design"]
L=cfg["thumb_lengths_m"]
def point(n,local=(0,0,0)):
    return inv@(nodes[n].matrix_world@Vector(local))
def verts(o):
    return [inv@(o.matrix_world@v.co) for v in o.data.vertices]
def yrange(objs):
    ys=[v.y for o in objs for v in verts(o)]
    return min(ys),max(ys)
palm_shell=byname["Fist_palm_frame"]
thenar=byname["Fist_thenar_pad"]
apply_direct(0,pose)
neutral_pose={n:[math.degrees(v) for v in q] for n,q in start.items()}
palm_y=yrange([palm_shell])
# Fixed neutral root connection and visible web space measured on real geometry.
root_local=point("Thumb_Opposition_R")
root_world=nodes["Thumb_Opposition_R"].matrix_world.translation
pad_tree=tree(thenar)
near=pad_tree.find_nearest(root_world)
root_signed=(root_world-near[0]).dot(near[1])
index_shell=byname["Finger_Index_MCP_R_shell"]
pad_v=verts(thenar);idx_v=verts(index_shell)+verts(byname["Finger_Index_MCP_R_pin"])
# Distal separation of projected outlines along local Z (positive = empty space).
web_gap=min(v.z for v in pad_v)-max(v.z for v in idx_v)
root_contact=bool(pad_tree.overlap(tree(byname["Thumb_CMC_pin"])))
def shape_pairs(active):
    return {p for p in pairs_of(active) if not any(n.endswith("_pin") for n in p)}
open_shells={n:finger_shell_hits(n) for n in finger_names}
palm_trees=[tree(o) for o in palm_objs]
finger_report={}
for digit in finger_names:
    keys=[f"Finger_{digit}_{j}_R" for j in ("MCP","PIP","DIP")]
    shell=[byname[k+"_shell"] for k in keys]
    seed=[pose[k][1] for k in keys]
    trials_digit=[]
    for a,b,d in product([seed[0]-6,seed[0],seed[0]+6],[seed[1]-8,seed[1],seed[1]+8],[seed[2]-10,seed[2],seed[2]+10]):
        cand=dict(pose)
        for key,ang in zip(keys,(a,b,d)):cand[key]=[0,ang,0]
        cand.update({n:neutral_pose[n] for n in nodes if n.startswith("Thumb_")})
        apply_direct(1,cand)
        hits=finger_shell_hits(digit)-open_shells[digit]
        gap=surface_gap(shell[-1],palm_trees)
        z=min(v.z for o in shell for v in verts(o))
        zerr=abs(z-cfg["knuckle_targets_z_m"][digit])
        # A close palm-facing tip, exposed knuckle, and no extra shell crossing.
        score=len(hits)*2.5+abs(gap-.004)*170+max(0,gap-.012)*350+zerr*240
        trials_digit.append((score,a,b,d,gap,z,len(hits)))
    best=min(trials_digit)
    for key,ang in zip(keys,best[1:4]):pose[key]=[0,ang,0]
    finger_report[digit]={"angles":list(best[1:4]),"tip_gap_m":best[4],"distal_z_m":best[5],"new_shell_pairs":best[6],"trials":len(trials_digit)}
apply_direct(1,pose)
contact_shells=[byname[f"Finger_{n}_{j}_R_shell"] for n in ("Index","Middle") for j in ("MCP","PIP")]
target_trees=[tree(o) for o in contact_shells]
# Prefer the exterior of the curled index and middle row, not a thumb merely
# hanging beside the index. A surface-based target chosen from middle PIP.
index_pip=point("Finger_Index_PIP_R")
middle_pip=point("Finger_Middle_PIP_R")
middle_vertices=verts(byname["Finger_Middle_PIP_R_shell"])
target_v=[v for v in middle_vertices if v.x< middle_pip.x]
target=min(target_v,key=lambda v:abs(v.y-middle_pip.y)+abs(v.z-middle_pip.z)*.35)
target=target+Vector((-.005,-.004,0))
thumb_tip_obj=byname["Thumb_distal_shell"]
thumb_names={o.name for o in thumb_objs}
apply_direct(0,pose)
base_thumb=pairs_of(thumb_names)
neutral={n:tuple(point(k)) for n,k in (("CMC","Thumb_Opposition_R"),("MCP","Thumb_MCP_R"),("IP","Thumb_IP_R"))}
neutral["tip"]=tuple(point("Thumb_IP_R",(0,0,-L[-1])))
# Fast analytical candidate screening using actual pivot convention XYZ and
# the authored thumb pad point. Only shortlisted solutions run mesh BVH.
def rot(a):return Euler(tuple(math.radians(x) for x in a),"XYZ").to_matrix()
def fk(a,b,roll,m,ip):
    r=rot((a,b,0))@rot((0,0,roll))
    mcp=root_local+r@Vector((0,0,-L[0]))
    r=r@rot((0,m,0))
    ipp=mcp+r@Vector((0,0,-L[1]))
    r=r@rot((0,ip,0))
    tip=ipp+r@Vector((0,0,-L[2]))
    pad=ipp+r@Vector((-.007,0,-L[2]*.60))
    return tip,pad,r@Vector((-1,0,0))
def near_target(local):
    w=hand.matrix_world@local
    return min((t.find_nearest(w) for t in target_trees),key=lambda h:h[3])
screened=[]
for a,b,roll,m,ip in product(range(-15,76,15),range(-5,71,15),range(-175,46,15),(0,15,30,45,60),(0,15,30,45,60)):
    tip,pad,normal=fk(a,b,roll,m,ip)
    dist=(tip-target).length
    hit=near_target(pad)
    normal_world=(hand.matrix_world.to_3x3()@normal).normalized()
    delta=hit[0]-(hand.matrix_world@pad)
    face=normal_world.dot(delta.normalized()) if delta.length>.0003 else normal_world.dot(-hit[1])
    # Reach across the index to the radial half of the middle digit.
    crossing=max(0,middle_pip.y-.012-tip.y)
    outside=max(0,tip.x-index_pip.x-.008)
    signed=(hand.matrix_world@pad-hit[0]).dot(hit[1])
    score=dist*160+abs(hit[3]-.003)*260+crossing*500+outside*400+max(0,.25-face)*2+max(0,-.002-signed)*700
    screened.append((score+abs(roll+65)*.012,a,b,roll,m,ip))
screened.sort()
def evaluate(candidate):
    apply_direct(1,candidate)
    hits=pairs_of(thumb_names)
    shell_cross={p for p in hits if any(n.startswith("Finger_") for n in p) and not any(n.endswith("_pin") for n in p)}
    new_shell={p for p in hits-base_thumb if not any(n.endswith("_pin") for n in p)}
    # Thumb housing/CMC contact is expected; intersections elsewhere are not.
    new_shell={p for p in new_shell if not ("Fist_thenar_pad" in p and "Thumb_metacarpal_shell" in p)}
    tip=point("Thumb_IP_R",(0,0,-L[-1]))
    pad=nodes["Thumb_IP_R"].matrix_world@Vector((-.007,0,-L[-1]*.60))
    normal=(nodes["Thumb_IP_R"].matrix_world.to_3x3()@Vector((-1,0,0))).normalized()
    hit=min((t.find_nearest(pad) for t in target_trees),key=lambda h:h[3])
    delta=hit[0]-pad
    face=normal.dot(delta.normalized()) if delta.length>.0003 else normal.dot(-hit[1])
    signed=(pad-hit[0]).dot(hit[1])
    gap=surface_gap(thumb_tip_obj,target_trees)
    dist=(tip-target).length
    crossing=tip.y>=middle_pip.y-.012
    outside=tip.x<=index_pip.x+.008
    feasible=gap<=.006 and hit[3]<=.010 and dist<=.018 and face>=.2 and signed>=-.002 and crossing and outside and not shell_cross
    score=len(shell_cross)*7+len(new_shell)*4+abs(candidate["Thumb_CMC_R"][2]+65)*.012+dist*160+abs(hit[3]-.003)*260+max(0,middle_pip.y-.012-tip.y)*500+max(0,tip.x-index_pip.x-.008)*400+max(0,.2-face)*2+max(0,-.002-signed)*700
    return {"feasible":feasible,"score":score,"finger_shell_pairs":sorted(shell_cross),"new_shell_pairs":sorted(new_shell),"tip":tuple(tip),"gap_m":gap,"target_distance_m":dist,"pad_gap_m":hit[3],"pad_facing":face,"signed_proxy_m":signed,"crosses_index":crossing,"outside":outside}
short=[]
for _,a,b,roll,m,ip in screened[:160]:
    cand=dict(pose);cand.update(Thumb_Opposition_R=[a,b,0],Thumb_CMC_R=[0,0,roll],Thumb_MCP_R=[0,m,0],Thumb_IP_R=[0,ip,0])
    info=evaluate(cand);short.append((info,cand))
short.sort(key=lambda item:(not item[0]["feasible"],item[0]["score"]))
# Refine the best few orientations with a smaller coordinate step.
refined=[]
for _,seed in short[:6]:
    angles=[seed["Thumb_Opposition_R"][0],seed["Thumb_Opposition_R"][1],seed["Thumb_CMC_R"][2],seed["Thumb_MCP_R"][1],seed["Thumb_IP_R"][1]]
    current=seed;ci=evaluate(current)
    for step in (7.5,3.75):
        for axis in range(5):
            base=[current["Thumb_Opposition_R"][0],current["Thumb_Opposition_R"][1],current["Thumb_CMC_R"][2],current["Thumb_MCP_R"][1],current["Thumb_IP_R"][1]]
            for sign in (-1,1):
                a,b,r,m,ip=[x+(sign*step if j==axis else 0) for j,x in enumerate(base)]
                if not (-30<=a<=90 and -20<=b<=85 and -175<=r<=45 and 0<=m<=70 and 0<=ip<=70):continue
                cand=dict(pose);cand.update(Thumb_Opposition_R=[a,b,0],Thumb_CMC_R=[0,0,r],Thumb_MCP_R=[0,m,0],Thumb_IP_R=[0,ip,0])
                inf=evaluate(cand)
                if (not inf["feasible"],inf["score"])<(not ci["feasible"],ci["score"]):ci,current=inf,cand
    refined.append((ci,current))
all_ranked=short+refined
all_ranked.sort(key=lambda item:(not item[0]["feasible"],item[0]["score"]))
paths=[]
for info,cand in all_ranked[:20]:
    counts=[]
    for k in range(1,13):
        apply_direct(k/12,cand)
        hits={p for p in pairs_of(thumb_names)-base_thumb if not any(n.endswith("_pin") for n in p)}
        hits={p for p in hits if not ("Fist_thenar_pad" in p and "Thumb_metacarpal_shell" in p)}
        counts.append(len(hits))
    paths.append((not info["feasible"],info["score"]+max(counts)*3+sum(counts)*.35,info,cand,counts))
paths.sort(key=lambda p:p[:2])
_,_,selected,pose,counts=paths[0]
apply_direct(1,pose)
closed={n:tuple(point(k)) for n,k in (("CMC","Thumb_Opposition_R"),("MCP","Thumb_MCP_R"),("IP","Thumb_IP_R"))}
closed["tip"]=tuple(point("Thumb_IP_R",(0,0,-L[-1])))
finger_shells=[o for o in meshes if o.name.startswith("Finger_") and o.name.endswith("_shell")]
fy=yrange(finger_shells)
ratio=(fy[1]-fy[0])/(palm_y[1]-palm_y[0])
edges=[fy[0]-palm_y[0],fy[1]-palm_y[1]]
fist_review={"thumb_axial_travel_deg":abs(pose["Thumb_CMC_R"][2]-neutral_pose["Thumb_CMC_R"][2]),"front_axis":"hand local -Z; width Y, also dorsal view +X","palm_width_m":palm_y[1]-palm_y[0],"four_finger_width_m":fy[1]-fy[0],"width_ratio":ratio,"edge_offsets_m":edges,"width_gate":cfg["desired_finger_palm_width_ratio"][0]<=ratio<=cfg["desired_finger_palm_width_ratio"][1] and max(abs(x) for x in edges)<=cfg["desired_edge_offset_m"],"thenar_to_index_projected_axial_gap_m":web_gap,"web_gap_gate":cfg["desired_thenar_index_clearance_m"][0]<=web_gap<=cfg["desired_thenar_index_clearance_m"][1],"root_nearest_signed_proxy_m":root_signed,"root_pin_touches_thenar_surface":root_contact,"root_joint_local_m":tuple(root_local),"thumb_lengths_m":L,"finger_fit":finger_report,"thumb":selected,"thumb_path_counts":counts,"screened":len(screened),"mesh_endpoints":len(short),"refined_seeds":len(refined),"limits":"Projection width is not aesthetic approval. Signed nearest and BVH overlap are proxies, not exact solid contact, clearance or continuous collision. The CMC pin is intentionally seated into the thenar shell. Web gap is axial projected separation, not exact 3D distance."}
(out/"fist_silhouette_review.json").write_text(json.dumps(fist_review,indent=2))
(out/"grip_selected_pose.json").write_text(json.dumps({"searched":len(screened),"mesh_candidates":len(short),"refined":len(refined),"selected_pose":pose,"contact_gate_passed":selected["feasible"],"thumb":selected,"thumb_neutral_joint_centers":neutral,"thumb_closed_joint_centers":closed,"target_hand_local":tuple(target),"fist_silhouette":fist_review},indent=2))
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
bpy.ops.export_scene.gltf(filepath=str(out/"grip_animated.glb"),export_format="GLB",use_selection=True,export_yup=True,export_animations=True,export_animation_mode="SCENE",export_optimize_animation_size=False,export_extras=True)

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
# Constant animated pivots may be omitted by the exporter. Only allow this if
# the selected target equals its authored neutral value AND the exported node exists.
# Add an exact constant quaternion channel (from that exported node, in glTF coordinates)
# using the existing common time accessor; preserve all original mesh/accessor data.
constant_restored=[]
if missing:
    bin_index=next(i for i,(k,_) in enumerate(chunks) if k==0x004E4942)
    data=bytearray(chunks[bin_index][1])
    time_acc=merged["samplers"][0]["input"]
    count=g["accessors"][time_acc]["count"]
    for name in sorted(missing):
        if any(abs(math.radians(v)-q)>1e-6 for v,q in zip(pose[name],start[name])):
            raise RuntimeError("missing nonconstant pivot animation: "+name)
        matches=[i for i,node in enumerate(g["nodes"]) if node.get("name")==name]
        if len(matches)!=1:raise RuntimeError("missing/ambiguous exported pivot: "+name)
        ni=matches[0];node=g["nodes"][ni]
        if "matrix" in node:raise RuntimeError("constant node matrix cannot be used with TRS animation")
        quat=node.get("rotation",[0,0,0,1])
        data.extend(b"\0"*((-len(data))%4))
        offset=len(data);data.extend(struct.pack("<4f",*quat)*count)
        vi=len(g["bufferViews"]);g["bufferViews"].append({"buffer":0,"byteOffset":offset,"byteLength":count*16})
        ai=len(g["accessors"]);g["accessors"].append({"bufferView":vi,"componentType":5126,"count":count,"type":"VEC4"})
        si=len(merged["samplers"]);merged["samplers"].append({"input":time_acc,"output":ai,"interpolation":"LINEAR"})
        merged["channels"].append({"sampler":si,"target":{"node":ni,"path":"rotation"}})
        animated.add(name);constant_restored.append(name)
    g["buffers"][0]["byteLength"]=len(data)
    chunks[bin_index]=(0x004E4942,bytes(data))
if set(nodes)-animated:raise RuntimeError("missing required pivot after constant restoration")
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
(out/"grip_clip_review.json").write_text(json.dumps({"source_animations":len(original),"final_animations":1,"name":"Grip","animated_pivots":sorted(animated),"channels":len(merged["channels"]),"time_ranges":ranges,"binary_chunks_unchanged":not constant_restored,"constant_rotation_channels_restored":constant_restored,"existing_binary_data_unchanged":True},indent=2))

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
views={"fist_front":(0,0,-1),"fist_front_3q":(-.55,-.25,-1),"palm":(-1,0,0),"dorsal":(1,0,0),"side":(0,-1,0),"side_other":(0,1,0),"dorsal_3q":(1,-.65,.25),"palm_3q":(-1,.65,.25)}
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
thumb_tip=inv@(nodes["Thumb_IP_R"].matrix_world@Vector((0,0,-L[-1])))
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

# Isolated two-direction authored part silhouette evidence (same coordinate frame).
scene.frame_set(1);bpy.context.view_layer.update()
for names,stem,center,scale in [
    (["Fist_thenar_pad","Thumb_CMC_pin","Thumb_metacarpal_shell","Thumb_proximal_shell","Thumb_distal_shell","Thumb_MCP_pin","Thumb_IP_pin"],"thenar_thumb",(-.03,-.052,-.075),.15),
    (["Fist_palm_frame","Fist_dorsal_plate","Fist_thenar_pad","Fist_hypothenar_pad"],"palm_outline",(0,0,-.055),.15)
]:
    keep=set(names)
    old_hidden={o.name:o.hide_render for o in scene.objects if o.type=="MESH"}
    for o in scene.objects:
        if o.type=="MESH":o.hide_render=o.name not in keep
    target=hand.matrix_world@Vector(center);cam.data.ortho_scale=scale
    for label,vec in (("palm",(-1,0,0)),("radial",(0,-1,0))):
        cam.location=target+hand.matrix_world.to_3x3()@Vector(vec).normalized()*.65;aim(cam,target)
        scene.render.filepath=str(out/(stem+"_"+label+".png"));bpy.ops.render.render(write_still=True)
    for name,h in old_hidden.items():bpy.data.objects[name].hide_render=h

# R23 actual part outline evidence: compare convex projected outline of authored target and
# evaluated mesh in the SAME local coordinates; no camera/perspective distortion.
def cross2(o,a,b):return (a[0]-o[0])*(b[1]-o[1])-(a[1]-o[1])*(b[0]-o[0])
def hull(points):
    p=sorted(set(tuple(round(x,8) for x in v) for v in points))
    if len(p)<3:return p
    lo=[];hi=[]
    for v in p:
        while len(lo)>1 and cross2(lo[-2],lo[-1],v)<=0:lo.pop()
        lo.append(v)
    for v in reversed(p):
        while len(hi)>1 and cross2(hi[-2],hi[-1],v)<=0:hi.pop()
        hi.append(v)
    return lo[:-1]+hi[:-1]
def error(a,b):
    def dist(p,q):return math.hypot(p[0]-q[0],p[1]-q[1])
    return max(max(min(dist(x,y) for y in b) for x in a),max(min(dist(y,x) for x in a) for y in b))
scene.frame_set(1);bpy.context.view_layer.update()
report={}
for n,t in spec["reference_notes"]["angular_hand"]["part_targets"].items():
    obj=bpy.data.objects[n]
    data=[tuple(v.co) for v in obj.data.vertices]
    views={}
    for key,axes in (("palm_YZ",(1,2)),("side_XZ",(0,2))):
        wanted=hull(t["projected_contours"][key]);actual=hull([(v[axes[0]],v[axes[1]]) for v in data])
        views[key]={"target_hull_m":wanted,"actual_hull_m":actual,"hull_vertex_error_m":error(wanted,actual)}
    report[n]={"actual_quads":sum(len(p.vertices)==4 for p in obj.data.polygons),"nonquad_faces":sum(len(p.vertices)!=4 for p in obj.data.polygons),"views":views}
# Perimeter tracking: actual thenar and palm radial edge at comparable stations.
def section_min_y(obj,z):
    vv=[inv@(obj.matrix_world@p.co) for p in obj.data.vertices];ys=[]
    for e in obj.data.edges:
        a,b=(vv[i] for i in e.vertices)
        if abs(a.z-z)<1e-7:ys.append(a.y)
        if abs(b.z-z)<1e-7:ys.append(b.y)
        if (a.z-z)*(b.z-z)<0:ys.append(a.y+(b.y-a.y)*(z-a.z)/(b.z-a.z))
    return min(ys) if ys else None
perimeter=[]
for z in (-.025,-.039,-.048,-.057,-.073,-.085):
    a=section_min_y(palm_shell,z);b=section_min_y(thenar,z)
    perimeter.append({"z_m":z,"palm_edge_y_m":a,"thenar_edge_y_m":b,"offset_m":None if a is None or b is None else b-a})
(out/"angular_hand_review.json").write_text(json.dumps({"parts":report,"perimeter":perimeter,"thumb_axial_travel_deg":abs(pose["Thumb_CMC_R"][2]-neutral_pose["Thumb_CMC_R"][2]),"gap_m":web_gap,"fist":fist_review,"limits":"Convex hull matches authored design coordinates, not user visual approval; local axis projections may hide concavities. Compare assembled images separately."},indent=2))
# Render all finger armor in isolation for direct neutral silhouette inspection.
old_hidden={o.name:o.hide_render for o in scene.objects if o.type=="MESH"}
for o in scene.objects:
    if o.type=="MESH":o.hide_render=not (o.name.startswith("Finger_") and o.name.endswith("_shell"))
target=hand.matrix_world@Vector((0,0,-.16));cam.data.ortho_scale=.17
for label,vec in (("palm",(-1,0,0)),("radial",(0,-1,0))):
    cam.location=target+hand.matrix_world.to_3x3()@Vector(vec).normalized()*.65;aim(cam,target)
    scene.render.filepath=str(out/("angular_fingers_"+label+".png"));bpy.ops.render.render(write_still=True)
for n,h in old_hidden.items():bpy.data.objects[n].hide_render=h

# R24 review: actual planar area (not inferred from bounding boxes), and
# the two-zone palm silhouette. Geometry is evaluated in authored local coordinates.
scene.frame_set(1);bpy.context.view_layer.update()
r24=spec["reference_notes"]["palm_r24"]
obj=bpy.data.objects["Fist_thenar_pad"]
main_plane_area=sum(p.area for p in obj.data.polygons if all(abs(obj.data.vertices[i].co.x+.029)<1e-6 for i in p.vertices))
hp=hull([(v.co.y,v.co.z) for v in obj.data.vertices])
area=abs(sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(hp,hp[1:]+hp[:1])))/2
def section_bounds(obj,z):
    vs=[v.co for v in obj.data.vertices];ys=[]
    for e in obj.data.edges:
        a,b=(vs[i] for i in e.vertices)
        if abs(a.z-z)<1e-7:ys.append(a.y)
        if abs(b.z-z)<1e-7:ys.append(b.y)
        if (a.z-z)*(b.z-z)<0:ys.append(a.y+(b.y-a.y)*(z-a.z)/(b.z-a.z))
    return [min(ys),max(ys)] if ys else None
palm=bpy.data.objects["Fist_palm_frame"]
sections=[{"z_mm":z,"y_bounds_m":section_bounds(palm,z/1000)} for z in (-10,-20,-30,-40,-48,-60,-73,-85,-98)]
(out/"palm_r24_review.json").write_text(json.dumps({"thenar_planar_face_mm2":main_plane_area*1e6,"thenar_hull_area_mm2":area*1e6,"baseline_design_hull_area_mm2":r24["baseline_thenar_hull_area_mm2"],"hull_area_increase_ratio":area*1e6/r24["baseline_thenar_hull_area_mm2"],"palm_sections":sections,"thenar_index_axial_gap_m":web_gap,"perimeter":perimeter,"root_pin_touches_thenar_surface":root_contact,"limits":"Projected hull area is not the exposed area after assembly. The planar area is authored face area before occlusion. Check assembled views for actual visibility."},indent=2))
# Close-up orthographic palm view with the wrist and index roots both visible.
cam.data.ortho_scale=.17
target=hand.matrix_world@Vector((0,0,-.056))
for label,vec in (("palm",(-1,0,0)),("dorsal",(1,0,0)),("radial",(0,-1,0))):
    cam.location=target+hand.matrix_world.to_3x3()@Vector(vec).normalized()*.65;aim(cam,target)
    scene.render.filepath=str(out/("palm_r24_"+label+".png"));bpy.ops.render.render(write_still=True)

# R25 evidence: measure all fifteen authored shell dimensions, including unchanged
# axial extent; report neutral and terminal overlaps without dropping prior collisions.
scene.frame_set(1);bpy.context.view_layer.update()
r25=spec["reference_notes"]["fingers_r25"]
rows=[]
for row in r25["parts"]:
    obj=bpy.data.objects[row["name"]]
    v=[v.co for v in obj.data.vertices]
    dims=[(max(q[k] for q in v)-min(q[k] for q in v))*1000 for k in range(3)]
    old=row["baseline_dimensions_mm"]
    rows.append({"name":row["name"],"measured_dimensions_mm":dims,"baseline_dimensions_mm":old,"dimension_ratio":[a/b for a,b in zip(dims,old)],"length_unchanged":abs(dims[2]-old[2])<.0001})
neutral=sample(1);terminal=sample(61)
def shells_only(pairs):
    return [list(p) for p in pairs if any(n.endswith("_shell") and n.startswith(("Finger_","Thumb_")) for n in p) and not any(n.endswith("_pin") for n in p)]
(out/"fingers_r25_review.json").write_text(json.dumps({"parts":rows,"neutral_shell_pairs":shells_only(neutral),"terminal_shell_pairs":shells_only(terminal),"neutral_shell_pair_count":len(shells_only(neutral)),"terminal_shell_pair_count":len(shells_only(terminal)),"four_finger_width_ratio":ratio,"projected_index_gap_m":web_gap,"baseline_new_union":r25["baseline_grip_new_union"],"baseline_terminal":r25["baseline_grip_terminal"],"limits":"Surface intersections are candidates, not solid penetration or exact contact; dimensions measured in shell local axes."},indent=2))
scene.frame_set(1);bpy.context.view_layer.update()

# R29 coaxial half-angle elbow guard: sweep the actual 0–110 degree elbow joint. Preserve
# Grip export, separately record articulation and render close views.
scene.frame_set(1);bpy.context.view_layer.update()
fore=bpy.data.objects["Forearm_R"];upper=bpy.data.objects["UpperArm_R"]
neutral_fore=fore.rotation_euler.copy()
guard_cfg=spec["reference_notes"]["elbow_guard_r29"]
guards=[bpy.data.objects[n] for n in guard_cfg["added_names"]]
follow=bpy.data.objects[guard_cfg["follow_parent"]]
neutral_follow=follow.rotation_euler.copy()
assert (follow.matrix_world.translation-fore.matrix_world.translation).length<1e-6
all_meshes=[o for o in scene.objects if o.type=="MESH" and descendant(o,bpy.data.objects["F1_Root"])]
guard_names={o.name for o in guards}
intended={tuple(sorted(p["parts"])) for p in guard_cfg["intended_pairs"]}
def set_elbow(deg):
    fore.rotation_euler=neutral_fore.copy()
    fore.rotation_euler.x-=math.radians(deg)
    follow.rotation_euler=neutral_follow.copy()
    follow.rotation_euler.x-=math.radians(deg)*0.5
    bpy.context.view_layer.update()
def guard_scan(deg):
    set_elbow(deg)
    trees={o.name:tree(o) for o in all_meshes}
    pairs=set()
    for a in guards:
        for b in all_meshes:
            if a==b:continue
            if trees[a.name].overlap(trees[b.name]):pairs.add(tuple(sorted((a.name,b.name))))
    moving=[b for b in all_meshes if descendant(b,fore)]
    # Exact BVH surface overlaps plus vertex-to-surface proxy (not solid penetration).
    near=[]
    for a in guards:
        for b in moving:
            dist=min(trees[b.name].find_nearest(a.matrix_world@v.co)[3] for v in a.data.vertices)
            near.append((dist,a.name,b.name))
    gap=min(near)
    return {"angle_deg":deg,"actual_forearm_deg":math.degrees(fore.rotation_euler.x-neutral_fore.x),"actual_guard_deg":math.degrees(follow.rotation_euler.x-neutral_follow.x),"half_angle_error_deg":abs(math.degrees((follow.rotation_euler.x-neutral_follow.x)-0.5*(fore.rotation_euler.x-neutral_fore.x))),"intended":[list(p) for p in sorted(pairs&intended)],"unexpected":[list(p) for p in sorted(pairs-intended)],"moving_intersections":[list(p) for p in sorted(pairs) if any(n in {b.name for b in moving} for n in p)],"nearest_guard_vertex_to_moving_surface_m":gap[0],"nearest_pair":list(gap[1:])}
scan=[guard_scan(a) for a in range(0,111,2)]
unexpected=sorted({tuple(p) for row in scan for p in row["unexpected"]})
moving_hits=sorted({tuple(p) for row in scan for p in row["moving_intersections"]})
seats={tuple(p) for p in scan[0]["intended"]}
(out/"elbow_guard_r29_review.json").write_text(json.dumps({"parentage_ok":all(bpy.data.objects[n].parent==upper for n in guard_cfg["fixed_names"]) and all(bpy.data.objects[n].parent==follow for n in guard_cfg["moving_names"]),"max_half_angle_error_deg":max(r["half_angle_error_deg"] for r in scan),"all_seats_at_all_poses":all({tuple(p) for p in r["intended"]}==intended for r in scan),"missing_seats_by_pose":[{"angle":r["angle_deg"],"missing":[list(p) for p in sorted(intended-{tuple(p) for p in r["intended"]})]} for r in scan if {tuple(p) for p in r["intended"]}!=intended],"journal":guard_cfg["journal"],"parts":[{"name":o.name,"vertices":len(o.data.vertices),"quads":sum(len(p.vertices)==4 for p in o.data.polygons)} for o in guards],"axis":"Forearm_R local -X","samples":scan,"unexpected_union":[list(p) for p in unexpected],"moving_union":[list(p) for p in moving_hits],"all_intended_seats_present":seats==intended,"missing_seats":[list(p) for p in sorted(intended-seats)],"min_sampled_vertex_gap_m":min(r["nearest_guard_vertex_to_moving_surface_m"] for r in scan),"limits":"Surface BVH intersections and sampled vertex distances, not exact continuous solid collision or mechanical strength. All intended contacts are explicit. Grip clip remains the original hand animation."},indent=2))
# Measure actual assembled guard and each authored shell in upper-arm local space.
set_elbow(0)
ui=upper.matrix_world.inverted()
def span_mm(objs,axis):
    pts=[(ui@o.matrix_world@v.co)[axis] for o in objs for v in o.data.vertices]
    return (max(pts)-min(pts))*1000
rear_obj=bpy.data.objects["Elbow_guard_rear_plate"]
cheeks=[o for o in guards if "cheek" in o.name]
dims={"guard_width":span_mm(guards,0),"rear_axial":span_mm([rear_obj],2),"cheek_axial":span_mm(cheeks,2)}
(out/"elbow_guard_r29_dimensions.json").write_text(json.dumps({"measured_mm":dims,"baseline_mm":guard_cfg["baseline_dimensions_mm"],"targets_mm":guard_cfg["target_dimensions_mm"],"part_dimensions_mm":{o.name:[span_mm([o],k) for k in range(3)] for o in guards},"within_target":all(abs(dims[k]-v)<.01 for k,v in guard_cfg["target_dimensions_mm"].items()),"limits":"Upper-arm local spans, not a protected area or strength rating."},indent=2))
# Verify signed movement against anatomical flexion direction and screen report.
# Scan all moving vs fixed meshes, not only new armor: reversed flexion may reveal
# pre-existing upper-arm / forearm envelope issues. Keep neutral overlaps distinct.
def cross_group(deg):
    set_elbow(deg)
    moving=[o for o in all_meshes if descendant(o,fore)]
    fixed=[o for o in all_meshes if not descendant(o,fore)]
    trees={o.name:tree(o) for o in all_meshes}
    pairs={tuple(sorted((a.name,b.name))) for a in moving for b in fixed if trees[a.name].overlap(trees[b.name])}
    distal=upper.matrix_world.inverted()@fore.matrix_world@Vector((0,0,-.250))
    return pairs,list(distal)
base_pairs,base_point=cross_group(0)
directions=[];cross_new=set()
for angle in range(0,111,2):
    pairs,point=cross_group(angle)
    new=pairs-base_pairs
    cross_new.update(new)
    directions.append({"ui_angle_deg":angle,"local_x_deg":-angle,"distal_point_upper_local_m":point,"new_cross_group_pairs":[list(p) for p in sorted(new)]})
(out/"elbow_direction_r29_review.json").write_text(json.dumps({"neutral_point":base_point,"terminal_point":directions[-1]["distal_point_upper_local_m"],"negative_y_flexion":all(r["distal_point_upper_local_m"][1]<base_point[1] for r in directions[1:]),"neutral_cross_group_pairs":[list(p) for p in sorted(base_pairs)],"new_cross_group_union":[list(p) for p in sorted(cross_new)],"samples":directions,"limits":"Discrete surface intersections; existing assembly contacts can be legitimate. Reverse flexion is not inferred from camera direction."},indent=2))
for angle in (0,55,110):
    set_elbow(angle)
    target=upper.matrix_world@Vector((0,.025,-.325))
    cam.data.ortho_scale=.40
    for label,vec in (("rear",(0,1,0)),("side",(1,0,0)),("rear_3q",(1,1,.45))):
        cam.location=target+(upper.matrix_world.to_3x3()@Vector(vec)).normalized()*.85
        aim(cam,target)
        scene.render.filepath=str(out/("elbow_guard_%03d_%s.png"%(angle,label)))
        bpy.ops.render.render(write_still=True)
set_elbow(0)
# Dedicated standalone articulation proof; never change the already exported Grip.
for o in bpy.data.objects:
    if o.animation_data:o.animation_data_clear()
for frame,angle in ((1,0),(61,110),(121,0)):
    scene.frame_set(frame);set_elbow(angle);fore.keyframe_insert(data_path="rotation_euler",frame=frame);follow.keyframe_insert(data_path="rotation_euler",frame=frame)
if fore.animation_data and fore.animation_data.action:fore.animation_data.action.name="ElbowFlex"
if follow.animation_data and follow.animation_data.action:follow.animation_data.action.name="ElbowGuardHalf"
# Bake synchronized samples so interpolation retains the half-angle relationship.
for frame in range(1,122):
    angle=110*(frame-1)/60 if frame<=61 else 110*(121-frame)/60
    scene.frame_set(frame);set_elbow(angle)
    fore.keyframe_insert(data_path="rotation_euler",frame=frame)
    follow.keyframe_insert(data_path="rotation_euler",frame=frame)
scene.frame_start=1;scene.frame_end=121;scene.frame_set(1)
bpy.ops.object.select_all(action="DESELECT")
for o in bpy.data.objects:
    if descendant(o,bpy.data.objects["F1_Root"]):o.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(out/"elbow_animated.glb"),export_format="GLB",use_selection=True,export_yup=True,export_animations=True,export_animation_mode="SCENE",export_optimize_animation_size=False,export_extras=True)

# Store editable driver-based demonstration separately from the baked GLB.
scene.frame_set(1)
for node in (fore,follow):
    if node==follow:node.animation_data_clear()
fc=follow.driver_add("rotation_euler",0)
dr=fc.driver;dr.type="SCRIPTED";dr.expression="rest + 0.5*(elbow-base)"
v=dr.variables.new();v.name="elbow";v.type="SINGLE_PROP";v.targets[0].id=fore;v.targets[0].data_path="rotation_euler[0]"
# Constants are embedded from measured neutral transforms, not assumed zero.
dr.expression=f"{neutral_follow.x:.12g}+0.5*(elbow-({neutral_fore.x:.12g}))"
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(out/"elbow_follow_animated.blend"))

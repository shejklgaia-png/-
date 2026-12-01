"""F1 R15 dedicated modeling review: animate the real open-hand master."""
import bpy, json, math, sys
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
for frame in range(1,62):
    t=(frame-1)/60
    for n,o in nodes.items():
        a=fraction(n,t)
        o.rotation_euler=tuple(s+(math.radians(v)-s)*a for s,v in zip(start[n],pose[n]))
        o.keyframe_insert(data_path="rotation_euler",frame=frame,group="Grip")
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
baseline=set(sample(1));samples=[]
for frame in range(1,62):
    hits=set(sample(frame))
    samples.append({"frame":frame,"fraction":(frame-1)/60,"overlap_pairs":sorted(hits),"new_vs_open":sorted(hits-baseline)})
(out/"grip_motion_review.json").write_text(json.dumps({"method":"61 discrete sampled poses, world-space surface BVH; contacts and penetrations not classified, containment and continuous collisions not proven","open_pair_count":len(baseline),"samples":samples,"new_union":sorted(set(tuple(p) for s in samples for p in s["new_vs_open"]))},indent=2))
scene.frame_set(1)
bpy.ops.wm.save_as_mainfile(filepath=str(out/"grip_animated.blend"))
bpy.ops.object.select_all(action="DESELECT")
for o in scene.objects:
    if o.type in {"MESH","EMPTY"}:o.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(out/"grip_animated.glb"),export_format="GLB",use_selection=True,export_yup=True,export_animations=True,export_animation_mode="SCENE",export_extras=True)
# Same geometry and neutral framing at all sampled poses. Camera follows hand coordinates only.
scene.render.engine="CYCLES";scene.cycles.device="CPU";scene.cycles.samples=20
scene.render.resolution_x=scene.render.resolution_y=640;scene.render.resolution_percentage=100
scene.render.image_settings.file_format="PNG";scene.render.image_settings.color_mode="RGBA";scene.render.film_transparent=True
scene.world=bpy.data.worlds.new("Grip Review World");scene.world.use_nodes=True
scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value=.65
cam=bpy.data.objects.new("Grip Camera",bpy.data.cameras.new("Grip Camera"));scene.collection.objects.link(cam);scene.camera=cam
cam.data.type="ORTHO";cam.data.ortho_scale=.29;cam.data.clip_start=.001
target=hand.matrix_world@Vector((-.012,0,-.12))
def aim(o,t):o.rotation_euler=(t-o.location).to_track_quat("-Z","Y").to_euler()
for i,direction in enumerate(((2,-3,4),(-3,1,2),(1,3,-2))):
    l=bpy.data.lights.new("Grip Light "+str(i),"AREA");l.energy=35;l.shape="DISK";l.size=.4
    o=bpy.data.objects.new(l.name,l);scene.collection.objects.link(o);o.location=target+Vector(direction)*.18;aim(o,target)
views={"palm":(-1,-.3,.12),"dorsal":(1,.35,.12),"side":(.1,-1,.05)}
for frame in (1,16,31,46,61):
    scene.frame_set(frame)
    for label,vec in views.items():
        if frame not in (1,61) and label!="palm":continue
        cam.location=target+hand.matrix_world.to_3x3()@Vector(vec).normalized()*.65;aim(cam,target)
        scene.render.filepath=str(out/("grip_%02d_%s.png"%(frame,label)))
        bpy.ops.render.render(write_still=True)
scene.frame_set(1)

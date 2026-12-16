## D02's film-only two-finger keeper press. The skin's rigid plate
## islands rotate about their own articulated pin; the palm never deforms.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const H=preload("res://opening/cinema/d02_hand_islands.gd")
const F=preload("res://opening/cinema/field_repair.gd")

# These witness points are on the two distal pads, each on the same
# actual face of the orange button in the fitted (fully pressed) pose.
const INDEX_TIP:=Vector3(0.26978660,-0.00863100,-0.03874870)
const MIDDLE_TIP:=Vector3(0.26981109,-0.00862716,-0.03498160)
const MID:=Vector3(0.26979885,-0.00862908,-0.03686515)
const PITCH:=26.0
const ROLL:=0.0
const ELBOW:=Vector3(-0.65551447,0.07712281,0.75123422)
const ELBOW_REACH:=Vector3(-0.64894568,0.07619848,0.75700944)
const ELBOW_SEAT:=Vector3(-0.68076360,0.06626121,0.72950009)
const HIP_LOAD:=Vector3(-0.06466173,-0.00554843,-0.11347192)
const CHEST_LOAD:=Vector3(-10.8,47.60788233,23.87696814)
const FINGERS:=[
    Vector3(2.00000000,19.00000000,36.00000000),
    Vector3(32.00000000,12.27192094,-12.32698282),
    Vector3(-7.00000000,-11.00000000,-14.00000000),
    Vector3(-8.00000000,-12.00000000,-16.00000000),
]
const THUMB:=[20, 12, 20, 0, 8]
const STEPS:=20
# Keep the original ankle pin while the knee yields away from the sleeve.
const KNEE_ROOM:=[
    Vector2(32.395,0.), Vector2(32.426,19.), Vector2(32.464,35.),
    Vector2(32.495,33.), Vector2(32.529,15.), Vector2(32.611,15.),
    Vector2(32.660,8.), Vector2(32.704,8.), Vector2(32.744,33.),
    Vector2(32.765,36.), Vector2(32.793,0.)
]

static func knee_room(t:float)->float:
    for i in range(1,KNEE_ROOM.size()):
        var end:Vector2=KNEE_ROOM[i]
        if t<=end.x:
            var start:Vector2=KNEE_ROOM[i-1]
            return deg_to_rad(lerpf(start.y,end.y,S.edge(t,start.x,end.x)))
    return 0.
var mesh_node:MeshInstance3D
var neutral:Mesh
var islands:Array=[]
var poses:Array[Mesh]=[]

static func engagement(t:float)->float:
    return S.hold(t,F.TAKE_IN-.024,F.GRASP-.010,F.RELEASE+.004,F.TAKE_OUT+.029)

static func weight_transfer(t:float)->float:
    return S.hold(t,32.401,32.509,32.712,32.831)

static func elbow_plane(t:float)->Vector3:
    return ELBOW_REACH.lerp(ELBOW,S.edge(t,F.GRASP,32.605)).lerp(ELBOW_SEAT,S.edge(t,32.605,F.SEAT))

static func wrist_attitude(shoe:Basis)->Basis:
    # Work normal on the floor plane, then lower the two pads. The back
    # of the hand stays on the upper side; no palm-up axial flip.
    var dir:=(-shoe.x).slide(Vector3.UP).normalized()
    var angle:=deg_to_rad(PITCH)
    var forward:=dir*cos(angle)+Vector3.DOWN*sin(angle)
    var up:=Vector3.UP.slide(forward).normalized()
    return Basis(forward,up,forward.cross(up)).rotated(forward,deg_to_rad(ROLL))

func restore()->void:
    if is_instance_valid(mesh_node) and mesh_node.mesh in poses:
        mesh_node.mesh=neutral

func prepare(hand:Node3D)->bool:
    if is_instance_valid(mesh_node):return true
    var part:=hand.find_child("D02_arms__Hand_R__Ceramic_and_Frame",true,false) as MeshInstance3D
    if not part:return false
    var labels:=H.identify(part.mesh)
    if labels.is_empty():return false
    mesh_node=part
    neutral=part.mesh
    islands=labels
    poses.resize(STEPS)
    return true

func present(t:float)->void:
    if not is_instance_valid(mesh_node):return
    var index:=roundi(engagement(t)*STEPS)-1
    if index<0:return
    if poses[index]==null:poses[index]=_pose(float(index+1)/STEPS)
    mesh_node.mesh=poses[index]

func _pose(w:float)->ArrayMesh:
    var src:Array=neutral.surface_get_arrays(0)
    var vertices:PackedVector3Array=src[Mesh.ARRAY_VERTEX]
    var normals:PackedVector3Array=src[Mesh.ARRAY_NORMAL]
    var base:=mesh_node.transform
    var inverse:=base.affine_inverse()
    for i:int in islands.size():
        var fold:=Transform3D.IDENTITY
        if i<3:
            var root:=Vector3(.039,-.008,-.061)
            fold=H.pivot(root,Vector3.BACK,THUMB[0]*w)*H.pivot(root,Vector3.UP,THUMB[2]*w)*H.pivot(root,Vector3.RIGHT,THUMB[1]*w)
            if i>=1:fold=fold*H.pivot(Vector3(.048,-.044,-.074),Vector3.BACK,THUMB[3]*w)
            if i>=2:fold=fold*H.pivot(Vector3(.064,-.080,-.057),Vector3.UP,THUMB[4]*w)
        else:
            var order:=i-3
            var digit:=int(order/3)
            var phalanx:=order%3
            var side:float=[-.05485,-.01833,.0183,.0549][digit]
            var outer:=digit in [0,3]
            var angles:Vector3=FINGERS[digit]*w
            fold=H.pivot(Vector3(.128,-.010,side),Vector3.BACK,angles.x)
            if phalanx>=1:fold=fold*H.pivot(Vector3(.179 if outer else .187,-.008,side),Vector3.BACK,angles.y)
            if phalanx>=2:fold=fold*H.pivot(Vector3(.209 if outer else .218,-.030,side),Vector3.BACK,angles.z)
        var tr:=inverse*fold*base
        for k:int in islands[i]:
            vertices[k]=tr*vertices[k]
            normals[k]=(tr.basis*normals[k]).normalized()
    src[Mesh.ARRAY_VERTEX]=vertices
    src[Mesh.ARRAY_NORMAL]=normals
    var result:=ArrayMesh.new()
    result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,src)
    result.surface_set_material(0,neutral.surface_get_material(0))
    return result

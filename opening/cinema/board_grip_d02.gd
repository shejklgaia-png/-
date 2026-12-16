## D02 only: each rigid finger shell follows three local, separately keyed
## hinge rotations. No vertex assigned to the palm is deformed. Mesh values
## are rebuilt from the unmodified source, not accumulated frame by frame.
extends RefCounted

const H=preload("res://opening/cinema/d02_hand_islands.gd")
const TAKE:Animation=preload("res://opening/cinema/clips/D02_BoardGrip.tres")
const THUMB_PINS:=[Vector3(.039,-.008,-.061),Vector3(.048,-.044,-.074),Vector3(.064,-.080,-.057)]
const WIDTHS:=[-.05485,-.01833,.0183,.0549]
const BLUE_OPEN:=3.13
const BLUE_END:=6.48
const ORANGE_OPEN:=8.88
const ORANGE_END:=12.01
var mesh_node:MeshInstance3D
var neutral:Mesh
var islands:Array=[]
var poses:Dictionary={}
var track_indices:Array[int]=[]

static func enabled(q:float)->bool:
    return (q>BLUE_OPEN and q<BLUE_END) or (q>ORANGE_OPEN and q<ORANGE_END)

func restore()->void:
    if is_instance_valid(mesh_node) and mesh_node.mesh and mesh_node.mesh.has_meta(&"d02_board_grip"):
        mesh_node.mesh=neutral

func prepare(hand:Node3D)->bool:
    if is_instance_valid(mesh_node):return true
    var part:=hand.find_child("D02_arms__Hand_R__Ceramic_and_Frame",true,false) as MeshInstance3D
    if not part:return false
    var labels:=H.identify(part.mesh)
    if labels.size()!=15:return false
    for digit:String in ["Thumb","Index","Middle","Ring","Little"]:
        for j:int in 3:
            var i:=TAKE.find_track(NodePath(digit+"/"+str(j+1)),Animation.TYPE_ROTATION_3D)
            if i<0:return false
            track_indices.append(i)
    mesh_node=part
    neutral=part.mesh
    islands=labels
    return true

func sample(q:float,hand:Node3D)->void:
    if not enabled(q):
        restore()
        return
    if not prepare(hand):return
    # Use the authored takes' native interpolation, rounded to 120Hz only
    # for reusable visual shell buffers. The solid pose is reused wholesale.
    var stable:bool=(q>=3.37 and q<=6.34) or (q>=9.12 and q<=11.82)
    var bucket:int=-1 if stable else roundi(q*120.)
    if not poses.has(bucket):poses[bucket]=_pose(3.37 if stable else float(bucket)/120.)
    mesh_node.mesh=poses[bucket]

func _pose(q:float)->ArrayMesh:
    var src:Array=neutral.surface_get_arrays(0)
    var vertices:PackedVector3Array=src[Mesh.ARRAY_VERTEX]
    var normals:PackedVector3Array=src[Mesh.ARRAY_NORMAL]
    var base:=mesh_node.transform
    var inverse:=base.affine_inverse()
    var at:=0
    for digit:int in 5:
        var local:=Transform3D.IDENTITY
        for shell:int in 3:
            var pos:Vector3
            if digit==0:
                pos=THUMB_PINS[shell]
            else:
                var side:float=WIDTHS[digit-1]
                var outer:bool=digit in [1,4]
                pos=[Vector3(.128,-.010,side),Vector3(.179 if outer else .187,-.008,side),Vector3(.209 if outer else .218,-.030,side)][shell]
            var basis:=Basis(TAKE.rotation_track_interpolate(track_indices[at],q))
            local=local*Transform3D(basis,pos-basis*pos)
            var tr:=inverse*local*base
            for k:int in islands[at]:
                vertices[k]=tr*vertices[k]
                normals[k]=(tr.basis*normals[k]).normalized()
            at+=1
    src[Mesh.ARRAY_VERTEX]=vertices
    src[Mesh.ARRAY_NORMAL]=normals
    var result:=ArrayMesh.new()
    result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,src)
    result.surface_set_material(0,neutral.surface_get_material(0))
    result.set_meta(&"d02_board_grip",true)
    return result

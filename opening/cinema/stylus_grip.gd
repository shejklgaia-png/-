## Pencil grip on the D02 right hand. The ferrule is between the thumb and
## index pads, with the middle finger underneath. The existing tool/wrist
## registration stays untouched; only the discrete metal finger islands turn.
extends RefCounted

const HandIslands=preload("res://opening/cinema/d02_hand_islands.gd")
const S=preload("res://opening/cinema/score.gd")
const B=preload("res://opening/cinema/story_beats.gd")
var hand_mesh:MeshInstance3D
var neutral:Mesh
var islands:Array=[]
var grip_poses:Array[Mesh]=[]

func sample(t:float,hand:Node3D,movie:bool)->void:
    var w:=0.
    if movie:
        if t>=B.PANEL_TOOL_IN and t<B.PANEL_TOOL_OUT:w=1.
        elif t>=B.GET_B and t<33.742:w=S.edge(t,B.GET_B,B.GET_B+.035)*(1.-S.edge(t,33.64,33.742))
    if w<=0. and not is_instance_valid(hand_mesh):return
    if not is_instance_valid(hand_mesh):
        hand_mesh=hand.find_child("D02_arms__Hand_R__Ceramic_and_Frame",true,false) as MeshInstance3D
        if not hand_mesh or not hand_mesh.mesh or hand_mesh.mesh.get_surface_count()!=1:return
        neutral=hand_mesh.mesh
        islands=HandIslands.identify(neutral)
        if islands.is_empty():
            hand_mesh=null
            return
        for step in range(1,9):grip_poses.append(_pose(float(step)/8.))
    if w<=0.:
        if hand_mesh.mesh in grip_poses:hand_mesh.mesh=neutral
    elif hand_mesh.mesh==neutral or hand_mesh.mesh in grip_poses:
        hand_mesh.mesh=grip_poses[clampi(ceili(w*8.)-1,0,7)]

func _pin(axis:Vector3,angle:float,centre:Vector3)->Transform3D:
    var r:=Basis(axis,deg_to_rad(angle))
    return Transform3D(r,centre-r*centre)

func _pose(w:float)->ArrayMesh:
    var folds:=HandIslands.straight()
    var thumb:=_pin(Vector3.BACK,2.50*w,Vector3(.039,-.008,-.061))
    var index_pin:=Vector3(.179,-.008,-.0549)
    var index:=_pin(Vector3.UP,12.*w,index_pin)*_pin(Vector3.BACK,-3.*w,index_pin)
    var index_tip:=_pin(Vector3.BACK,4.*w,Vector3(.212,-.035,-.0549))
    var mid_pin:=Vector3(.187,-.008,-.0184)
    var middle:=_pin(Vector3.BACK,-4.25*w,mid_pin)
    var middle_tip:=_pin(Vector3.BACK,4.*w,Vector3(.220,-.035,-.0184))
    for island in range(3):folds[island]=thumb
    folds[4]=index
    folds[5]=index*index_tip
    folds[7]=middle
    folds[8]=middle*middle_tip
    # Undriven digits stay in their original calibrated guard pose.
    return HandIslands.bend(neutral,islands,folds,hand_mesh.transform)

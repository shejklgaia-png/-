## Film-only R335C. The two existing panel nodes have one continuous
## world transform each. Position constraints are only for their handles.
## Sera's hips, feet and acting come from the editable Animation resource.
extends RefCounted

const S=preload("res://opening/cinema/score.gd")
const TAKE:Animation=preload("res://opening/cinema/clips/D02_BoardSalvage.tres")
const IN:=94.264
const ASSEMBLED:=94.278
const HANDOVER:=94.440
const BODY_SECONDS:=12.90
const HANDOVER_SECONDS:=.85
const DECK_TAKE:=3.37
const DECK_LIFT:=3.58
const DECK_APPROACH:=6.01
const DECK_SEAT:=6.34
const BACK_TAKE:=9.12
const BACK_LIFT:=9.34
const BACK_APPROACH:=11.42
const BACK_SEAT:=11.82
const PALM:=Vector3(.179,.011,-.029)
# The right hand closes over the existing rail of each panel, not the
# center of the mesh. These marks stay in the original prop coordinates.
const DECK_GRIP:=Vector3(-.669,.485,1.025)
const BACK_GRIP:=Vector3(-.674,.768,.318)
# Measured from the hand-authored right-palm contact frames. The boards
# are static on these marks before reach, and are never generated on cue.
const DECK_GRASP:=Vector3(1.000,.747,-.566)
const BACK_GRASP:=Vector3(.611,.625,-1.648)
const RUBBLE_MARK:=Vector3(.87,.0,-1.33)
# Boards occupy two actual recesses. Their same old grasp marks are clear
# at the rim; the hidden faces rotate out only after the pinned contact.
const BLUE_ROTATION:=[
    [0.,Vector3(-12.,-26.,-1.)],
    [DECK_LIFT,Vector3(-12.,-26.,-1.)],
    [3.67,Vector3(-10.,-25.,-2.)],
    [3.76,Vector3(-7.,-21.,-3.)],
    [3.92,Vector3(7.,-9.,-4.)],
    [4.06,Vector3(13.,-10.,-4.)],
    [4.16,Vector3(23.,-13.,-3.)],
    [4.28,Vector3(28.,-10.,-3.)],
    [4.44,Vector3(22.,-3.,-3.)],
    [4.61,Vector3(13.,7.,-3.)],
    [4.82,Vector3(11.,8.,-1.)],
    [5.42,Vector3(10.,10.,-2.)],
    [5.95,Vector3(8.,12.,-1.)],
    [DECK_SEAT,Vector3(0.,12.61,0.)],
]
const ORANGE_ROTATION:=[
    [0.,Vector3(-78.,38.,-4.)],
    [BACK_LIFT,Vector3(-78.,38.,-4.)],
    [9.42,Vector3(-75.,37.,-5.)],
    [9.51,Vector3(-68.,31.,-5.)],
    [9.65,Vector3(-52.,23.,-6.)],
    [9.81,Vector3(-25.,11.,-6.)],
    [9.96,Vector3(9.,-3.,-6.)],
    [10.13,Vector3(28.,-11.,-5.)],
    [10.24,Vector3(28.,-12.,-4.)],
    [10.95,Vector3(27.,-4.,-2.)],
    [11.37,Vector3(18.,11.,-1.)],
    [BACK_SEAT,Vector3(0.,12.61,0.)],
]

static func seconds(t:float)->float:
    if t>=ASSEMBLED:
        return BODY_SECONDS+HANDOVER_SECONDS*clampf(inverse_lerp(ASSEMBLED,HANDOVER,t),0.,1.)
    return BODY_SECONDS*clampf(inverse_lerp(IN,ASSEMBLED,t),0.,1.)

static func play(t:float,a)->void:
    var q:=seconds(t)
    var k:=NodePath("SalvageTravel")
    var position:=TAKE.position_track_interpolate(TAKE.find_track(k,Animation.TYPE_POSITION_3D),q)
    var rotation:=TAKE.rotation_track_interpolate(TAKE.find_track(k,Animation.TYPE_ROTATION_3D),q)
    a.player.global_transform=Transform3D(Basis(rotation),position)
    a.rig.position=Vector3.ZERO
    a._play_keys(TAKE,q,1.)
    a.grip_world=(a.bones.Hand_R as Node3D).to_global(a.GRIP)

static func _orientation(track:Array,q:float)->Basis:
    for i in range(1,track.size()):
        if q>float(track[i][0]):continue
        var lower:Array=track[i-1]
        var upper:Array=track[i]
        var blend:=S.edge(q,float(lower[0]),float(upper[0]))
        return Basis.from_euler((lower[1] as Vector3).lerp(upper[1],blend)*PI/180.)
    return Basis.from_euler((track.back()[1] as Vector3)*PI/180.)

static func _on_mark(point:Vector3,k:Vector3,face:Basis)->Transform3D:
    return Transform3D(face,point-face*k)

static func panel(t:float,a,seat:Transform3D,deck:bool)->Transform3D:
    var q:=seconds(t)
    var track:=BLUE_ROTATION if deck else ORANGE_ROTATION
    var grip:=DECK_GRIP if deck else BACK_GRIP
    var stock:=_on_mark(DECK_GRASP if deck else BACK_GRASP,grip,_orientation(track,0.))
    var lift:=DECK_LIFT if deck else BACK_LIFT
    var approach:=DECK_APPROACH if deck else BACK_APPROACH
    var placed:=DECK_SEAT if deck else BACK_SEAT
    if q<lift:return stock
    if q>=placed:return seat
    var palm:Vector3=(a.bones.Hand_R as Node3D).to_global(PALM)
    var held:=_on_mark(palm,grip,_orientation(track,q))
    # Blend only the prop across the first scrape. The sampled artist
    # performance owns the hand/feet; the late carry remains rigid.
    var release:=stock.interpolate_with(held,S.edge(q,lift,lift+.138))
    var contact:=S.edge(q,approach,placed)
    var seated:=release.interpolate_with(seat,contact)
    seated.origin.y=maxf(seat.origin.y,seated.origin.y)
    return seated

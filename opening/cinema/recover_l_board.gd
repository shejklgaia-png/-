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
const PALM:=Vector3(0.1540000,-0.0530000,0.0000000)
const DECK_RAIL:=Vector3(-0.6635424,0.5311109,1.0894916)
const BACK_RAIL:=Vector3(-0.7125278,0.7206529,0.3641944)
const DECK_AXIS:=Vector3(0.9449157,0.0395640,0.3249139)
const BACK_AXIS:=Vector3(0.9233246,-0.2600576,0.2825626)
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
    [4.53,Vector3(11.,3.1,-3.)],
    [4.64,Vector3(-2.059,7.023,-2.953)],
    [4.72,Vector3(-8.379,7.545,-1.911)],
    [4.81,Vector3(-12.773,7.999,-1.002)],
    [4.90,Vector3(-13.801,8.038,-1.019)],
    [5.00,Vector3(-15.337,8.326,-1.163)],
    [5.095,Vector3(-13.104,8.844,-1.422)],
    [5.18,Vector3(-9.919,9.365,-1.683)],
    [5.26,Vector3(-10.159,9.756,-1.878)],
    [5.34,Vector3(-10.944,9.962,-1.981)],
    [5.43,Vector3(-10.360,10.,-2.)],
    [5.52,Vector3(-10.037,10.099,-1.95)],
    [5.61,Vector3(-11.573,10.497,-1.752)],
    [5.70,Vector3(-12.801,11.106,-1.447)],
    [5.79,Vector3(-11.773,11.669,-1.166)],
    [5.87,Vector3(-9.295,11.946,-1.027)],
    [5.95,Vector3(-9.571,12.,-1.)],
    [6.02,Vector3(-6.136,12.026,-.957)],
    [6.10,Vector3(-4.389,12.178,-.709)],
    [6.17,Vector3(-3.517,12.378,-.381)],
    [DECK_SEAT,Vector3(0.,12.61,0.)],
]
const ORANGE_ROTATION:=[
    [0.,Vector3(-78.,38.,-4.)],
    [BACK_LIFT,Vector3(-78.,38.,-4.)],
    [9.42,Vector3(-75.,37.,-5.)],
    [9.51,Vector3(-68.,31.,-5.)],
    [9.65,Vector3(-49.,23.,-6.)],
    [9.76,Vector3(-38.,13.,-6.)],
    [9.84,Vector3(-41.258,10.189,-6.)],
    [9.94,Vector3(-60.,-2.731,-6.)],
    [10.05,Vector3(-65.17,-7.44,-5.445)],
    [10.14,Vector3(-67.009,-11.007,-4.993)],
    [10.23,Vector3(-67.006,-11.993,-4.007)],
    [10.32,Vector3(-66.292,-11.904,-3.976)],
    [10.42,Vector3(-62.919,-11.142,-3.785)],
    [10.53,Vector3(-56.545,-9.343,-3.336)],
    [10.63,Vector3(-58.564,-7.265,-2.816)],
    [10.73,Vector3(-67.261,-5.411,-2.353)],
    [10.82,Vector3(-64.303,-4.366,-2.092)],
    [10.91,Vector3(-59.522,-4.013,-2.003)],
    [11.02,Vector3(-57.253,-3.468,-1.965)],
    [11.11,Vector3(-49.222,.276,-1.715)],
    [11.20,Vector3(-55.088,6.114,-1.326)],
    [11.29,Vector3(-53.270,10.237,-1.051)],
    [11.37,Vector3(-61.146,11.,-1.)],
    [11.51,Vector3(-36.,11.6,-.6)],
    [11.66,Vector3(-12.,12.1,-.35)],
    [BACK_SEAT,Vector3(0.,12.61,0.)],
]



const DECK_ROLL:=[
    Vector2(4.54000,0.00000),
    Vector2(4.55900,-0.21975),
    Vector2(4.58100,-1.82618),
    Vector2(4.60300,-2.02016),
    Vector2(4.62500,-2.31165),
    Vector2(4.64700,-3.41700),
    Vector2(4.66900,-3.57684),
    Vector2(4.69100,-2.31010),
    Vector2(4.71300,-1.98964),
    Vector2(4.72000,-2.36990),
    Vector2(4.73500,-2.71090),
    Vector2(4.75700,-2.77413),
    Vector2(4.77900,-2.14815),
    Vector2(4.80100,-1.70303),
    Vector2(4.82300,-1.35040),
    Vector2(4.84500,-0.60796),
    Vector2(4.86700,0.31282),
    Vector2(4.88900,0.99993),
    Vector2(4.91100,0.91723),
    Vector2(4.93300,0.93449),
    Vector2(4.95500,1.04142),
    Vector2(4.97700,1.18949),
    Vector2(4.99900,1.15167),
    Vector2(5.02100,0.97918),
    Vector2(5.04300,0.72173),
    Vector2(5.06500,0.54100),
    Vector2(5.08700,0.58366),
    Vector2(5.10900,0.79154),
    Vector2(5.13100,0.34152),
    Vector2(5.15300,-0.38073),
    Vector2(5.17500,-0.52669),
    Vector2(5.19700,-0.31330),
    Vector2(5.21900,-0.12319),
    Vector2(5.24100,0.07562),
    Vector2(5.26300,-0.14882),
    Vector2(5.28500,-0.61904),
    Vector2(5.30700,-0.78895),
    Vector2(5.32900,-0.88634),
    Vector2(5.35100,-1.00331),
    Vector2(5.37300,-1.03882),
    Vector2(5.39500,-0.75686),
    Vector2(5.41700,-0.05829),
    Vector2(5.43900,0.80140),
    Vector2(5.46100,1.40262),
    Vector2(5.48300,1.28636),
    Vector2(5.50500,0.59526),
    Vector2(5.52700,0.04600),
    Vector2(5.54900,-0.25470),
    Vector2(5.57100,-0.33412),
    Vector2(5.59300,-0.48248),
    Vector2(5.61500,-1.28913),
    Vector2(5.63700,-1.67953),
    Vector2(5.65900,-1.53499),
    Vector2(5.68100,-0.95466),
    Vector2(5.70300,-0.17129),
    Vector2(5.72500,0.54253),
    Vector2(5.74700,0.29457),
    Vector2(5.76900,0.10354),
    Vector2(5.79100,0.61911),
    Vector2(5.81300,0.41501),
    Vector2(5.83000,-0.46414),
    Vector2(5.83500,-0.47793),
    Vector2(5.85700,-1.37160),
    Vector2(5.87900,-1.72333),
    Vector2(5.90100,-2.13308),
    Vector2(5.92300,-2.58721),
    Vector2(5.94500,-1.45675),
    Vector2(5.96700,-0.65829),
    Vector2(5.98900,-0.88544),
    Vector2(6.01100,-0.82080),
    Vector2(6.03300,-0.14272),
    Vector2(6.05500,-0.07158),
    Vector2(6.07700,-0.25144),
    Vector2(6.09900,-0.20344),
    Vector2(6.12100,0.29815),
    Vector2(6.14300,0.41285),
    Vector2(6.16500,0.55562),
    Vector2(6.18700,1.16571),
    Vector2(6.20900,1.77868),
    Vector2(6.23100,2.04373),
    Vector2(6.25300,1.63880),
    Vector2(6.27500,1.89744),
    Vector2(6.29700,2.17619),
    Vector2(6.31900,2.51290),
    Vector2(6.34000,0.00000),
]

const BACK_ROLL:=[
    Vector2(9.80000,0.00000),
    Vector2(9.81900,-0.03675),
    Vector2(9.84100,-0.32644),
    Vector2(9.86300,-0.92899),
    Vector2(9.88500,-2.74969),
    Vector2(9.90700,-14.47826),
    Vector2(9.92900,-6.43478),
    Vector2(9.95100,-6.43478),
    Vector2(9.97300,-4.82609),
    Vector2(9.98000,-3.00000),
    Vector2(10.00000,-3.00000),
    Vector2(10.02000,-3.00000),
    Vector2(10.04000,-3.00000),
    Vector2(10.06000,-3.00000),
    Vector2(10.08000,-3.00000),
    Vector2(10.10000,-3.00000),
    Vector2(10.12000,-3.00000),
    Vector2(10.14000,-3.00000),
    Vector2(10.16000,-3.00000),
    Vector2(10.18000,-3.00000),
    Vector2(10.20000,-3.00000),
    Vector2(10.22000,-3.00000),
    Vector2(10.24000,-3.00000),
    Vector2(10.26000,-3.00000),
    Vector2(10.28000,-3.00000),
    Vector2(10.30000,-3.00000),
    Vector2(10.32000,-3.00000),
    Vector2(10.34000,-3.00000),
    Vector2(10.36000,-3.00000),
    Vector2(10.38000,-3.00000),
    Vector2(10.40000,-3.00000),
    Vector2(10.42000,-3.00000),
    Vector2(10.44000,-3.00000),
    Vector2(10.46000,-3.00000),
    Vector2(10.48000,-3.00000),
    Vector2(10.50000,-3.00000),
    Vector2(10.52000,-3.00000),
    Vector2(10.54000,-3.00000),
    Vector2(10.56000,-3.00000),
    Vector2(10.58000,-3.00000),
    Vector2(10.60000,0.00000),
    Vector2(10.62000,3.00000),
    Vector2(10.64000,6.00000),
    Vector2(10.66000,9.00000),
    Vector2(10.68000,12.00000),
    Vector2(10.70000,15.00000),
    Vector2(10.72000,18.00000),
    Vector2(10.74000,21.00000),
    Vector2(10.76000,24.00000),
    Vector2(10.78000,27.00000),
    Vector2(10.80000,30.00000),
    Vector2(10.82000,33.00000),
    Vector2(10.84000,33.00000),
    Vector2(10.86000,33.00000),
    Vector2(10.88000,33.00000),
    Vector2(10.90000,33.00000),
    Vector2(10.92000,33.00000),
    Vector2(10.94000,33.00000),
    Vector2(10.96000,33.00000),
    Vector2(10.98000,33.00000),
    Vector2(11.00000,33.00000),
    Vector2(11.02000,33.00000),
    Vector2(11.04000,33.00000),
    Vector2(11.06000,33.00000),
    Vector2(11.08000,33.00000),
    Vector2(11.10000,33.00000),
    Vector2(11.12000,33.00000),
    Vector2(11.14000,33.00000),
    Vector2(11.16000,33.00000),
    Vector2(11.18000,33.00000),
    Vector2(11.20000,33.00000),
    Vector2(11.22000,33.00000),
    Vector2(11.24000,33.00000),
    Vector2(11.26000,33.00000),
    Vector2(11.28000,33.00000),
    Vector2(11.30000,33.00000),
    Vector2(11.32000,33.00000),
    Vector2(11.34000,33.00000),
    Vector2(11.36000,36.00000),
    Vector2(11.38000,39.00000),
    Vector2(11.40000,39.00000),
    Vector2(11.42000,39.00000),
    Vector2(11.44000,39.00000),
    Vector2(11.46000,39.00000),
    Vector2(11.48000,39.00000),
    Vector2(11.50000,39.00000),
    Vector2(11.52000,36.00000),
    Vector2(11.54000,33.00000),
    Vector2(11.56000,30.00000),
    Vector2(11.58000,27.00000),
    Vector2(11.60000,24.00000),
    Vector2(11.62000,21.00000),
    Vector2(11.64000,18.00000),
    Vector2(11.66000,15.00000),
    Vector2(11.68000,15.00000),
    Vector2(11.70000,15.00000),
    Vector2(11.72000,12.00000),
    Vector2(11.74000,9.00000),
    Vector2(11.76000,6.00000),
    Vector2(11.78000,3.00000),
    Vector2(11.80000,0.00000),
    Vector2(11.82000,0.00000),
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

static func _rail_roll(keys:Array,q:float)->float:
    for i:int in range(1,keys.size()):
        var a:Vector2=keys[i-1]
        var b:Vector2=keys[i]
        if q<=b.x:return lerpf(a.y,b.y,clampf(inverse_lerp(a.x,b.x,q),0.,1.))
    return 0.

static func _on_mark(point:Vector3,k:Vector3,face:Basis)->Transform3D:
    return Transform3D(face,point-face*k)

static func panel(t:float,a,seat:Transform3D,deck:bool)->Transform3D:
    var q:=seconds(t)
    var track:=BLUE_ROTATION if deck else ORANGE_ROTATION
    var grip:=DECK_GRIP if deck else BACK_GRIP
    var stock:=_on_mark(DECK_GRASP if deck else BACK_GRASP,grip,_orientation(track,0.))
    var lift:=DECK_LIFT if deck else BACK_LIFT
    var placed:=DECK_SEAT if deck else BACK_SEAT
    if q<lift:return stock
    if q>=placed:return seat
    var palm:Vector3=(a.bones.Hand_R as Node3D).to_global(PALM)
    # This small authored roll rests the dragging tail while the grip
    # axis and grip center remain in the hand.
    var axis:=DECK_AXIS if deck else BACK_AXIS
    var face:=_orientation(track,q)*Basis(axis,deg_to_rad(_rail_roll(DECK_ROLL if deck else BACK_ROLL,q)))
    var held:=_on_mark(palm,DECK_RAIL if deck else BACK_RAIL,face)
    return held

## 04BX, 04BD and 04BT. He lifts the two offcuts from the tray, turns them over
## the pocket and lets them drop. She has seen his back by then: two taps on the
## ear, he stops, looks round for her, and the treads bring the rest of him.
## Seconds run from the 04BX cut.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const C=preload("res://opening/cinema/crate_stage.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const CUT:=Beats.A_RELEASE
const LAST:=Beats.KIT_CUT
const NUDGE:=5.160           # 04BT
const GRAB:=1.26
const DROP:=2.465
const TAP_A:=NUDGE+.72
const TAP_B:=NUDGE+1.12
const ROOT:=Vector3(-.472,0.,-11.12)
const YAW:=90.

static func owns(t:float)->bool:
    return t>=CUT and t<LAST

static func clock(t:float)->float:
    return Beats.pace_time(t)-Beats.pace_time(CUT)

## Out of the picture the tool box stands clear of his turning circle.
static func aside(t:float)->Vector3:
    return Vector3(-.34,0.,-.30) if t>=S.REAR_VIEW_END and t<LAST else Vector3.ZERO

# --- his claws, all in his own frame -----------------------------------------
static func _home()->Transform3D:
    return Transform3D(C.facing(YAW),ROOT)

## Pads closing on a world point, the claw heading and sloping so many degrees.
static func _on(point:Vector3,heading:float,slope:float,back:=0.)->Transform3D:
    var ahead:=Basis(Vector3.UP,deg_to_rad(heading))*Basis(Vector3.RIGHT,deg_to_rad(slope))*Vector3.FORWARD
    return _home().affine_inverse()*C.behind(point,C.claw(ahead,Vector3.UP),C.PADS+back)

static func _own(point:Vector3,ahead:Vector3,over:Vector3)->Transform3D:
    return Transform3D(C.claw(Vector3(ahead.x,ahead.y,-ahead.z),Vector3(over.x,over.y,-over.z)),Vector3(point.x,point.y,-point.z))

const STACK:=Vector3(-1.005,.411,-11.585)
const OVER_POCKET:=Vector3(-.985,.585,-11.800)
static var _right:=[]
static func right(s:float)->Transform3D:
    if _right.is_empty():
        var up:=Vector3(0.,1.,0.)
        _right=[
            [0.,_on(Vector3(-.955,.520,-11.590),72.,-35.)],[.40,_on(Vector3(-.965,.535,-11.600),70.,-34.)],
            [.94,_on(STACK+up*.012,65.,-40.,.058)],[1.04,_on(STACK+up*.008,65.,-40.,.046)],[GRAB,_on(STACK,65.,-40.)],[GRAB+.10,_on(STACK,65.,-40.)],
            [1.50,_on(STACK+up*.026,65.,-39.,.012)],[1.90,_on(Vector3(-.985,.592,-11.665),73.,-31.)],[2.26,_on(OVER_POCKET+up*.014,85.,-23.)],[2.38,_on(OVER_POCKET,85.,-24.)],[DROP,_on(OVER_POCKET,85.,-24.)],
            [2.58,_on(OVER_POCKET+up*.016,85.,-22.)],[2.94,_on(Vector3(-.945,.625,-11.770),84.,-27.)],
            [3.34,_on(Vector3(-.965,.545,-11.800),84.,-38.)],[3.62,_on(Vector3(-.980,.522,-11.802),84.,-41.)],[4.00,_on(Vector3(-.945,.585,-11.780),84.,-33.)],
            [4.44,_on(Vector3(-.975,.530,-11.775),80.,-40.)],[4.84,_on(Vector3(-.925,.600,-11.740),80.,-32.)],
            [5.30,_on(Vector3(-.930,.560,-11.740),80.,-36.)],[5.62,_on(Vector3(-.950,.530,-11.750),80.,-39.)],[TAP_A+.02,_on(Vector3(-.952,.522,-11.750),80.,-40.)],[TAP_A+.14,_on(Vector3(-.946,.540,-11.746),80.,-38.)],
            [TAP_B+.12,_on(Vector3(-.944,.544,-11.744),80.,-38.)],
            [6.86,_own(Vector3(.470,.625,.250),Vector3(-.10,-.16,.98),Vector3(-.10,1.,0.))],[7.50,_own(Vector3(.470,.580,.250),Vector3(-.16,-.06,.98),Vector3(-.12,1.,0.))],
            [8.20,_own(Vector3(.462,.565,.262),Vector3(-.22,.02,.97),Vector3(-.12,1.,0.))],[8.87,_own(Vector3(.460,.570,.264),Vector3(-.22,.04,.97),Vector3(-.12,1.,0.))]]
    return C.track(_right,s)

const GAP:=[[0.,.104],[.90,.092],[GRAB,.066],[GRAB+.09,.046,"hit"],[DROP,.046],[DROP+.07,.122],[2.74,.120],[2.82,.074],[2.90,.112],[3.50,.060],[4.44,.040],[4.80,.074],[5.62,.040],[TAP_A,.036],[TAP_B+.2,.040],[7.10,.082],[8.87,.074]]

## The two offcuts: in the tray, in the claw, then on the bed of the pocket.
const BED:=[Transform3D(Basis(Vector3(-.177327,0.,.984152),Vector3(.984152,0.,.177327),Vector3.UP),Vector3(-1.050554,.3746,-11.81897)),
    Transform3D(Basis(Vector3(-.701336,0.,.712831),Vector3(.712831,0.,.701336),Vector3.UP),Vector3(-1.03224,.3889,-11.84143))]
static func chip(s:float,j:int,tray:Transform3D)->Transform3D:
    if s<GRAB+.08:return tray
    var palm:=_home()*right(minf(s,DROP))*right(GRAB+.08).affine_inverse()*_home().affine_inverse()
    var held:=palm*tray
    if s<DROP:return held
    var bed:Transform3D=BED[j]
    var age:=s-DROP-.012*j
    var fall:=sqrt(2.*(held.origin.y-bed.origin.y)/9.2)
    var u:=clampf(age/fall,0.,1.)
    var way:=Basis(held.basis.get_rotation_quaternion().slerp(bed.basis.get_rotation_quaternion(),u*u*(1.6-.6*u)))
    var at:=held.origin.lerp(bed.origin,u)
    at.y=lerpf(held.origin.y,bed.origin.y,u*u)
    # One short bounce on the bed.
    var hop:=clampf((age-fall)/.11,0.,1.)
    at.y+=(.010-.003*j)*4.*hop*(1.-hop)
    return Transform3D(way,at)

## His right ear under her finger: it gives, springs back and rings.
static func _flick(s:float)->float:
    var out:=0.
    for tap:float in [TAP_A,TAP_B]:
        var a:=s-tap
        if a<=0.:continue
        var ring:=11.*smoothstep(0.,.045,a) if a<.045 else 11.*exp(-(a-.045)/.13)*cos(TAU*(a-.045)/.17)
        # Her finger is still close when it swings back towards her.
        out+=ring if ring>0. else ring*.3
    return out

static func _round(bearing:float,height:float)->Vector3:
    return ROOT+C.facing(bearing)*Vector3(0.,0.,-1.1)+Vector3(0.,height,0.)

const HER_FACE:=Vector3(.52,1.44,-10.90)
static func sheet(s:float)->Dictionary:
    return {
        "root":[[0.,ROOT]],
        "turn":[[0.,YAW],[6.62,YAW],[7.40,12.],[8.12,-50.],[8.34,-55.],[8.54,-53.5]],
        "lean":[[0.,Vector3(4.,0.,1.)],[.94,Vector3(7.,2.,2.)],[GRAB,Vector3(7.8,3.,2.4)],[1.50,Vector3(5.8,3.,1.8)],[1.90,Vector3(5.,8.,3.6)],[2.28,Vector3(6.6,13.,6.)],[DROP,Vector3(6.6,13.,6.)],[2.62,Vector3(4.6,12.,5.)],
            [3.00,Vector3(4.4,9.,3.4)],[3.54,Vector3(8.6,14.,6.)],[3.72,Vector3(8.8,14.5,6.2)],[4.02,Vector3(5.6,11.,4.)],[4.42,Vector3(8.2,12.5,5.6)],[4.84,Vector3(4.4,6.,2.6)],[5.20,Vector3(5.,6.,2.8)],[5.62,Vector3(6.6,9.,4.)],
            [TAP_A+.03,Vector3(6.6,9.,4.)],[TAP_A+.15,Vector3(5.6,8.,3.4)],[TAP_B+.12,Vector3(5.5,8.,3.4)],[TAP_B+.32,Vector3(.8,4.,1.4)],[6.70,Vector3(-1.,3.,1.8)],[7.14,Vector3(1.2,-11.,-3.4)],[7.80,Vector3(1.6,-9.,-2.6)],
            [8.24,Vector3(-.6,1.,2.)],[8.50,Vector3(-2.2,-2.,-.8)],[8.87,Vector3(-2.6,-2.,-.6)]],
        "body":[[0.,Vector3(.004,.020,0.)],[GRAB,Vector3(.012,.036,0.)],[1.60,Vector3(.004,.022,0.)],[2.40,Vector3(.006,.028,0.)],[2.62,Vector3(.0,.022,0.)],[3.60,Vector3(.010,.034,0.)],[5.62,Vector3(.010,.032,0.)],[TAP_A+.03,Vector3(.010,.032,0.)],
            [TAP_A+.14,Vector3(.008,.029,0.)],[TAP_B+.12,Vector3(.008,.029,0.)],[TAP_B+.32,Vector3(-.006,.004,0.)],[7.10,Vector3(.008,.0,0.)],[8.10,Vector3(.004,.006,0.)],[8.44,Vector3(-.004,.006,0.)]],
        "look":[[0.,Vector3(-1.24,.80,-11.42)],[.80,Vector3(-1.24,.74,-11.44)],[1.40,Vector3(-1.24,.74,-11.44)],[1.96,Vector3(-1.24,.82,-11.56)],[2.50,Vector3(-1.24,.80,-11.60)],[2.72,Vector3(-1.22,.70,-11.62)],[4.60,Vector3(-1.24,.72,-11.58)],[4.90,Vector3(-1.30,.76,-11.72)],[5.40,Vector3(-1.24,.72,-11.58)],
            [TAP_A+.05,Vector3(-1.24,.72,-11.58)],[TAP_A+.17,Vector3(-1.26,.80,-11.55)],[TAP_B+.15,Vector3(-1.26,.81,-11.55)],[6.64,Vector3(-1.45,1.02,-11.40)],[6.84,_round(56.,1.04)],[7.04,_round(12.,1.06)],[7.34,_round(-40.,1.10)],[7.68,_round(-86.,1.22)],[7.96,HER_FACE]],
        "face":[[0.,Vector3(0.,0.,2.)],[GRAB,Vector3(0.,0.,4.)],[2.30,Vector3(0.,0.,-3.)],[2.72,Vector3(2.,0.,2.)],[3.60,Vector3(1.,0.,4.)],[4.90,Vector3(0.,0.,-2.)],[TAP_A+.03,Vector3(0.,0.,1.)],[TAP_A+.16,Vector3(-1.5,0.,-2.)],[TAP_B+.05,Vector3(-1.,0.,-2.)],
            [6.80,Vector3(-2.,0.,4.)],[7.80,Vector3(0.,0.,2.)],[8.20,Vector3(-2.,0.,-3.)],[8.56,Vector3(-2.,0.,-7.)]],
        "ears":[[0.,Vector3(5.,6.,0.)],[1.60,Vector3(2.,3.,0.)],[DROP+.20,Vector3(3.,3.,0.)],[DROP+.27,Vector3(12.,11.,0.)],[3.00,Vector3(3.,4.,0.)],[4.40,Vector3(7.,8.,0.)],[5.60,Vector3(6.,8.,0.)],[TAP_A+.06,Vector3(6.,8.,0.)],[TAP_A+.20,Vector3(-3.,-5.,0.)],
            [TAP_B+.14,Vector3(-4.,-6.,0.)],[6.90,Vector3(10.,2.,0.)],[7.70,Vector3(8.,3.,0.)],[8.20,Vector3(-7.,-6.,0.)],[8.60,Vector3(-3.,2.,0.)]],
    }

static func _crate(cast,s:float)->void:
    var plan:=sheet(s)
    C.play(cast,plan,s)
    var frame:Transform3D=cast.partner.global_transform.orthonormalized()
    C.reach(cast,"L",frame*right(s),Vector3(1.8,-.7,0.)*(1.-S.edge(s,6.60,7.20)))
    C.pinch(cast,"L",Keys.at(GAP,s))
    var sway:=.006*sin(TAU*s/2.5)
    C.reach(cast,"R",frame*_own(Vector3(-.462,.520+sway,.268),Vector3(.18,-.08,.98),Vector3(.15,.98,0.)))
    C.pinch(cast,"R",.085)

# --- her ---------------------------------------------------------------------
const HER_YAW:=90.
const LEFT_BOOT:=Vector3(.749,0.,-10.607)
const RIGHT_BOOT:=Vector3(.720,0.,-11.065)
const HIPS:=[[0.,Vector3(.664,.915,-10.856)],[3.78,Vector3(.664,.915,-10.856)],[4.50,Vector3(.652,.908,-10.850)],[NUDGE,Vector3(.648,.906,-10.850)],[NUDGE+.26,Vector3(.650,.896,-10.846)],[NUDGE+.66,Vector3(.640,.890,-10.868)],
    [NUDGE+1.14,Vector3(.660,.892,-10.870)],[NUDGE+1.28,Vector3(.660,.892,-10.870)],[NUDGE+1.96,Vector3(.640,.902,-10.862)],[NUDGE+2.70,Vector3(.652,.910,-10.846)],[8.87,Vector3(.650,.909,-10.842)]]
const WAIST:=[[0.,Vector3(3.,0.,0.)],[NUDGE,Vector3(4.,0.,0.)],[NUDGE+.66,Vector3(11.,3.,1.)],[NUDGE+1.28,Vector3(11.,3.,1.)],[NUDGE+2.10,Vector3(4.,0.,0.)],[8.87,Vector3(4.,0.,0.)]]
const TORSO:=[[0.,Vector3(9.,0.,0.)],[4.50,Vector3(12.,-2.,1.)],[NUDGE,Vector3(12.,-2.,1.)],[NUDGE+.24,Vector3(13.,-4.,1.)],[NUDGE+.68,Vector3(18.,7.,2.)],[NUDGE+1.28,Vector3(18.,7.,2.)],[NUDGE+2.10,Vector3(9.,0.,0.)],[8.87,Vector3(10.,-1.,0.)]]
const CHEST:=[[0.,Vector3(18.,-4.,1.)],[4.50,Vector3(25.,-7.,4.)],[NUDGE,Vector3(25.,-7.,4.)],[NUDGE+.24,Vector3(26.,-9.,4.)],[NUDGE+.70,Vector3(24.,15.,3.)],[NUDGE+1.16,Vector3(22.,14.,3.)],[NUDGE+1.28,Vector3(22.,14.,3.)],[NUDGE+2.10,Vector3(16.,-2.,0.)],[NUDGE+2.9,Vector3(17.,-4.,1.)],[8.87,Vector3(18.,-5.,2.)]]
const BACK_WOUND:=Vector3(-.05,.60,-11.28)
const LOOK:=[[0.,BACK_WOUND],[NUDGE+.26,BACK_WOUND],[NUDGE+.52,Vector3(-.28,1.24,-11.30)],[NUDGE+1.30,Vector3(-.28,1.24,-11.30)],[NUDGE+1.74,Vector3(-.40,1.00,-11.40)],[NUDGE+2.30,Vector3(-.24,.92,-11.30)],[NUDGE+2.90,Vector3(-.12,.90,-11.12)]]
const TILT:=[[3.78,Vector3(0.,0.,0.)],[4.60,Vector3(0.,0.,6.)],[NUDGE+.30,Vector3(0.,0.,5.)],[NUDGE+.60,Vector3(0.,0.,-2.)],[NUDGE+2.0,Vector3(0.,0.,0.)],[NUDGE+2.74,Vector3(-3.,0.,5.)],[NUDGE+2.90,Vector3(-4.,0.,5.)],[NUDGE+3.10,Vector3(7.,0.,5.)],[NUDGE+3.34,Vector3(-2.,0.,5.)]]
# Where the fingertip is, measured from the back edge of the ear at rest.
const TOUCH:=[[NUDGE+.10,Vector3(.60,-.44,.10)],[NUDGE+.34,Vector3(.30,-.12,.05)],[NUDGE+.52,Vector3(.115,.030,.01)],[NUDGE+.62,Vector3(.060,.018,0.)],[TAP_A,Vector3(.012,.004,0.),"hit"],[TAP_A+.04,Vector3(-.004,0.,0.)],[TAP_A+.11,Vector3(.046,.016,0.)],[TAP_A+.26,Vector3(.058,.020,0.)],
    [TAP_B,Vector3(.012,.004,0.),"hit"],[TAP_B+.04,Vector3(-.006,0.,0.)],[TAP_B+.11,Vector3(.052,.020,0.)],[TAP_B+.17,Vector3(.080,.034,-.010)],[TAP_B+.30,Vector3(.150,.070,-.040)],[TAP_B+.56,Vector3(.310,-.020,-.130)],[TAP_B+1.00,Vector3(.52,-.40,-.10)]]
const TIP:=Vector3(.284,-.034,-.050)
# A light flick of the wrist does the tapping, not the shoulder.
const WRIST:=[[NUDGE+.34,-4.],[NUDGE+.62,9.],[TAP_A,-9.,"hit"],[TAP_A+.17,8.],[TAP_A+.26,9.],[TAP_B,-10.,"hit"],[TAP_B+.18,7.],[TAP_B+.70,-10.]]
const EAR:=Vector3(-.285,1.330,-11.265)

static func _ear(cast)->Vector3:
    var rig:=C.skeleton(cast)
    return rig.global_transform*rig.get_bone_global_pose(rig.find_bone("AntennaHingeL"))*(Vector3(0.,.225,-.172)/C.SIZE)

static func _sera(cast,s:float,ear:Vector3)->void:
    var breath:=.8*sin(TAU*s/3.1)
    Stage.trunk(cast,Keys.at(HIPS,s),HER_YAW,Keys.at(WAIST,s),Keys.at(TORSO,s),(Keys.at(CHEST,s) as Vector3)+Vector3(breath,0.,0.))
    Stage.head(cast,HER_YAW,Stage.toward(cast,HER_YAW,Keys.at(LOOK,s))+(Keys.at(TILT,s) as Vector3))
    Stage.legs(cast,Stage.planted(LEFT_BOOT,HER_YAW+3.),Stage.planted(RIGHT_BOOT,HER_YAW-9.))
    Stage.loose(cast,8.+breath,31.,26.)
    var rest:=Stage.arm(cast)
    var w:=S.edge(s,NUDGE+.06,NUDGE+.44)*(1.-S.edge(s,TAP_B+.40,TAP_B+1.16))
    if w<=0.:return
    var down:float=Keys.at(WRIST,s)
    var fingers:=Vector3(-.965*cos(deg_to_rad(down-8.)),sin(deg_to_rad(down-8.)),-.26).normalized()
    var over:=Vector3(0.,.86,-.50).slide(fingers).normalized()
    var hand:=Basis(fingers,over,fingers.cross(over))
    var tip:Vector3=EAR.lerp(ear,S.hold(s,NUDGE+.40,NUDGE+.60,TAP_B+.05,TAP_B+.12))+(Keys.at(TOUCH,s) as Vector3)
    Stage.hand(cast,Transform3D(hand,tip-hand*TIP),Vector3(.30,-.80,-.50),1.,.0)
    if w<1.:Stage.ease_arm(cast,rest,w)

const OPEN:=[[NUDGE+.10,0.],[NUDGE+.50,.50],[TAP_B+.30,.50],[TAP_B+.90,0.]]
static func _fingers(cast,s:float)->void:
    if not is_instance_valid(cast.kneel_hand):cast._relax_plate(71.109)
    if not is_instance_valid(cast.kneel_hand) or cast.palm_open.is_empty():return
    var i:=roundi(16.*float(Keys.at(OPEN,s)))
    cast.kneel_hand.mesh=cast.palm_open[i-1] if i>0 else cast.norm_mesh

static func pose(cast,t:float)->void:
    var s:=clock(t)
    _crate(cast,s)
    var ear:=_ear(cast)
    var plan:Vector3=Keys.at(sheet(s).ears,s)
    var flick:=_flick(s)
    if absf(flick)>.01:C.ears(cast,plan.x-flick,plan.y-.25*_flick(s-.03))
    _sera(cast,s,ear)
    _fingers(cast,s)

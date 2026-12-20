## Opening-only practicals; display seconds throughout. The R05 and R2 keep
## their original hierarchies, skin, materials, gear and combat controller.
extends RefCounted
const S = preload("res://opening/cinema/score.gd")
const IMPACT := S.RESCUE_HIT
# The contact is the outer, camera-side corner of the actual R05 GrabJaw0,
# met by the A blade middle outside edge at Sword-local (.13,.195,0).
const STRIKE := Vector3(.9071878,1.9908546,2.1056378)
# The two brushed tips just clear the antennae and seat against the shoulder
# rings. R2 has different keyed arm pitches L/R, hence two contact angles.
# Opening portrayal only. Re-seat the R2 on its tracks and transfer
# the shorter load height to the lift, not to the machine's world target.
const CRATE_OPENING_SCALE := .69
const CRATE_VISUAL_RATIO := CRATE_OPENING_SCALE/.75
const GRAB_BASE := Vector3(0.,1.78,.055)
const GRAB := GRAB_BASE*CRATE_VISUAL_RATIO
const SHORT_LOAD := GRAB_BASE.y-GRAB.y
const BITE := Vector2(-.133638,-.133497)
const CRANE := [&"CraneBoom",&"CraneTip",&"CranePulley",&"CraneLine",
    &"CraneBlock",&"CraneGrab",&"GrabJaw0",&"GrabJaw1"]

var crane:={}
var _rest:={}
const FAINT:Animation=preload("res://opening/cinema/clips/R2_Faint.tres")
const RELEASE_CURVE:Animation=preload("res://opening/cinema/clips/R2_Suspension.tres")
const EMPTY_SWING:Animation=preload("res://opening/cinema/clips/R05_EmptyHookSwing.tres")
const EMPTY_SWING_START:=77.0
const LAND_KEY:=77.41 # Take-local mark; the projected landing is Score.CRATE_LAND.
# Compare with the exact original release relationship: the left tongue,
# jaws, load, short pendulum and cable all sample the SAME reference time.
# Values are monotone cubic Hermite: time/scene key/speed. The F43 lead-in,
# impact, and first 27 ms are untouched.
const RELEASE_KEYS:=[
    Vector3(76.577,76.577,1.0),Vector3(76.607,76.785,6.95),
    Vector3(76.662,77.000,1.41),Vector3(77.166,LAND_KEY,.84),
    Vector3(77.66,77.66,1.0)]
static func impact_clock(t:float)->float:
    if t<=76.577 or t>=77.66:return t
    for i in range(1,RELEASE_KEYS.size()):
        var b:Vector3=RELEASE_KEYS[i]
        if t>b.x:continue
        var a:Vector3=RELEASE_KEYS[i-1]
        var len:=b.x-a.x
        var u:=(t-a.x)/len
        var v:=u*u
        var w:=v*u
        return (2.*w-3.*v+1.)*a.y+(w-2.*v+u)*len*a.z+(-2.*w+3.*v)*b.y+(w-v)*len*b.z
    return t
# Fixed yard axes for this authored shot; never follow or move the camera.
const HOOK_LATERAL:=Vector3(.7588,0.,-.6513)
const HOOK_AWAY:=Vector3(-.6513,0.,-.7588)
var ties:Array[MeshInstance3D]=[]
static func recoil(t:float)->Vector3:
    return RELEASE_CURVE.position_track_interpolate(0,clampf(t-IMPACT,0.,1.11))
var _engaged:=false
var door:Node3D
var _rails:Array[Node3D]=[]
var _light:OmniLight3D
var _flash:OmniLight3D

const OPEN_CLIP:Animation=preload("res://opening/cinema/clips/D02_Breakout.tres")
# The only moving leaf. Its first acceleration key is also the first key
# on which D02's opened palm meets the *flat end* of the sliding panel.
const PALM_EXIT:Animation=preload("res://opening/cinema/clips/D02_PalmExit.tres")
static func door_x(display:float)->float:
    # The panel is ajar on entry; it settles on its rail once both feet are inside.
    if display<62.88:return .68
    if display<64.55:return lerpf(.68,.450,S.edge(display,62.88,64.55))
    if display<=71.265:return .450
    if display>=71.954:return 1.60
    # Long contact at low speed, followed by a short inertial coast to the stop.
    # Single rigid leaf and same track; no rotation, scaling or camera movement.
    var keys:=[Vector2(71.265,.450),Vector2(71.282,.465),Vector2(71.302,.523),Vector2(71.330,.677),Vector2(71.353,.806),Vector2(71.374,.912),Vector2(71.401,1.028),Vector2(71.4322,1.155),Vector2(71.48,1.263),Vector2(71.56,1.39),Vector2(71.69,1.52),Vector2(71.83,1.584),Vector2(71.954,1.60)]
    for i in range(keys.size()-1):
        var a:Vector2=keys[i]
        var b:Vector2=keys[i+1]
        if display>b.x:continue
        var dt:=b.x-a.x
        var m0:float=0. if i==0 else (b.y-keys[i-1].y)/(b.x-keys[i-1].x)
        var m1:float=0. if i==keys.size()-2 else (keys[i+2].y-a.y)/(keys[i+2].x-a.x)
        var u:float=(display-a.x)/dt
        return (2.*u*u*u-3.*u*u+1.)*a.y+(u*u*u-2.*u*u+u)*dt*m0+(-2.*u*u*u+3.*u*u)*b.y+(u*u*u-u*u)*dt*m1
    return 1.60

func bind(actor:Node3D)->void:
    # Do not substitute an animated stand-in on an older, conveyor-only load.
    for label in CRANE:
        var p:=actor.find_child(label,true,false) as Node3D
        if not p:
            crane.clear()
            _rest.clear()
            return
        crane[label]=p
        _rest[label]=p.transform

func reset_crane()->void:
    # CrusherMotion writes only the travel channels. Restore the remaining
    # authored channels as well on a backwards seek, skip or direct handoff.
    if not _engaged:return
    for label in CRANE:
        (crane[label] as Node3D).transform=_rest[label]
    (crane.CraneLine as Node3D).visible=true
    for strip in ties:strip.hide()
    _engaged=false

# Still rising at the strike, then arrested: the intact lifting motion and
# the actual suspended R2 share this height, not separate keyed actors.
static func extra_hoist(t:float)->float:
    var before:=minf(t,IMPACT)
    return .18*S.stride(before,70.42,77.1,.34)+.36*S.stride(before,75.30,77.35,.25)

static func strike_point()->Vector3:
    return STRIKE+Vector3.UP*extra_hoist(IMPACT)

const DROP_11A:Animation=preload("res://opening/cinema/clips/R2_Drop11A.tres")

static func _load_frame(t:float)->Transform3D:
    # One Blender take for the loaded jaws and R2. The authored release
    # clock drives both actors, including direct seeks and the first fall.
    if t>=IMPACT and t<LAND_KEY:
        var local_time:=t-IMPACT
        var facing:=DROP_11A.rotation_track_interpolate(1,local_time)
        return Transform3D(Basis(facing),DROP_11A.position_track_interpolate(0,local_time))
    # This one frame is shared by both scoops and the skinned load. The
    # visual's half-turn compensates the R2 game-facing conversion.
    var seat:=S.hold(t,68.25,68.81,77.00,77.41)
    var rise:=S.edge(t,68.86,70.60)
    var drop:=clampf(inverse_lerp(77.00,LAND_KEY,t),0.,1.)
    var drift:=S.hold(t,71.37,74.68,76.74,77.41)
    var weight:=S.hold(t,68.86,69.55,76.09,76.51)
    var settle:=S.hold(t,LAND_KEY,77.51,77.54,77.65)
    var origin:=S.HOME+Vector3(.152,0.,-.15)*drift
    origin.y=.0315*CRATE_VISUAL_RATIO*(1.-seat)+((.74+SHORT_LOAD)*rise+extra_hoist(t))*(1.-drop*drop)
    # Compensate the change of jaw opening at the marked yellow corner.
    # Move both jaw frames and the suspended load, never just the prop.
    origin+=Vector3(.0012,.0002,.0038)*S.hold(t,75.07,76.42,76.72,77.36)
    # Keep the exact incoming corner position up to the contact key.
    if t<IMPACT:
        origin+=HOOK_LATERAL*(.00022*S.edge(t,IMPACT-.034,IMPACT))
    origin+=Vector3(.052*sin(t*3.20),.019*cos(t*3.05),.039*sin(t*2.62))*weight
    var roll:=.069*(1.-seat)+.028*sin(t*3.20-.68)*weight+.027*settle
    # The short asymmetric seat catches first on the right. The lift
    # rotates the entire suspended assembly; the two scoops do not slip.
    roll+=.204*S.hold(t,69.19,69.87,70.42,73.28)-.048*S.hold(t,69.95,70.17,70.22,70.62)
    var yaw:=.22+.038*sin(t*2.14)*weight
    # A slight drift of the suspended load exposes the undamaged lower run
    # from Sera's fixed sightline, never before ground clearance.
    yaw+=.453*S.hold(t,69.118,70.278,70.936,73.622)
    # Brief isolated chassis check as the grip closes. No camera or line impulse.
    if t>68.759 and t<69.043:
        var check:=FAINT.position_track_interpolate(3,t-66.)
        origin+=Vector3(.018*check.x,check.y,-.009*check.x)
        yaw+=.033*check.z
    return Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,roll),origin)

func pose_crate(partner:Node3D,t:float)->void:
    if crane.is_empty() or t<68.25 or t>=77.66:return
    # Sample BEFORE the seven unfastened drive shoes are pinned to the yard.
    partner.global_transform=_load_frame(impact_clock(t))*Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)

const R2_LIFT_FROM:=66.26
const R2_LIFT_TO:=70.94
const R2_RESPONSE_OUT:=82.95
const R2_LIFT_LOOK:Animation=preload("res://opening/cinema/clips/R2_RescueLiftLook.tres")
const R2_RESPONSE:Animation=preload("res://opening/cinema/clips/R2_RescueFailure.tres")
const R2_SHUTDOWN_START := 78.42
const R2_SHUTDOWN:Animation=preload("res://opening/cinema/clips/R2_FailedResponseOptics.tres")

static func shutdown_level(t:float)->float:
    if t<R2_SHUTDOWN_START:return 1.
    return R2_SHUTDOWN.value_track_interpolate(0,clampf(t-R2_SHUTDOWN_START,0.,R2_SHUTDOWN.length))


# Authored Skeleton3D local rotation keys. The load/ground solver remains
# shared with the crane. Neither takes ownership of the damaged track.
static func _r2_take(tree:Skeleton3D,clip:Animation,t:float)->void:
    for i in clip.get_track_count():
        var path:=clip.track_get_path(i)
        var id:=tree.find_bone(str(path.get_subname(0)))
        if id>=0:tree.set_bone_pose_rotation(id,clip.rotation_track_interpolate(i,t))

static func play_lift_performance(tree:Skeleton3D,t:float)->void:
    if t>=R2_LIFT_FROM and t<=R2_LIFT_TO:
        _r2_take(tree,R2_LIFT_LOOK,t-R2_LIFT_FROM)

static func rest_after_impact(partner:Node3D,t:float)->void:
    if t>=S.CRATE_LAND and t<=R2_RESPONSE_OUT:
        var acting_time:=impact_clock(t)-LAND_KEY
        _r2_take(partner.get_meta("sera_crate_rig") as Skeleton3D,R2_RESPONSE,acting_time)
        return
    t=impact_clock(t)
    if 66.0<t and t<83.:
        var tree:=partner.get_meta("sera_crate_rig") as Skeleton3D
        var u:=t-66.
        var amount:=S.hold(t,66.,66.281,81.824,82.951)
        var droop:=FAINT.position_track_interpolate(1,u)
        var fore:=FAINT.position_track_interpolate(2,u)
        var pose:={"NeckPitch":Vector3(droop.x,0.,0.),"NeckYaw":Vector3(0.,droop.y,droop.z)}
        for tag:String in ["L","R"]:
            var hand:=1. if tag=="L" else -1.
            pose["ShoulderJoint"+tag]=Vector3(fore.x-.63*hand,-hand*fore.z,0.)
            pose["ElbowJoint"+tag]=Vector3(fore.y*.907+.65*hand,0.,0.)
            pose["AntennaHinge"+tag]=Vector3((-35. if hand>0. else -27.)*S.edge(u,.22,.81),0.,0.)
            pose["WristJoint"+tag]=Vector3(11.6*S.edge(u,.54,.96),0.,hand*5.)
        for label:String in pose:
            var idx:=tree.find_bone(label)
            if idx<0:continue
            var angle:Vector3=pose[label]
            var depressed:=tree.get_bone_rest(idx).basis.get_rotation_quaternion()*Quaternion.from_euler(angle*(PI/180.))
            tree.set_bone_pose_rotation(idx,tree.get_bone_pose_rotation(idx).slerp(depressed,amount))
        if t<=81.824:return
    if t<=LAND_KEY or t>=97.:return
    var neck:=S.edge(t,77.45,77.59)
    var arms:=S.edge(t,77.49,77.72)
    var long_rest:=(1.-S.edge(t,94.92,95.52))*S.edge(t,81.824,82.951)
    var catch_up:=S.hold(t,77.55,77.62,77.64,77.83)
    var rig:=partner.get_meta("sera_crate_rig") as Skeleton3D
    var answer:=RELEASE_CURVE.position_track_interpolate(1,clampf(t-IMPACT,0.,4.84))
    var offsets:Dictionary={
        "NeckYaw":Vector3(0.,-8.*neck+answer.y,-13.*neck-3.*catch_up+answer.z),
        "NeckPitch":Vector3(26.*neck+5.*catch_up+answer.x,0.,0.),
        "ShoulderJointL":Vector3(31.*arms,0.,0.),
        "ShoulderJointR":Vector3(26.*arms,0.,0.),
        "ElbowJointL":Vector3(10.*arms,0.,0.),
        "ElbowJointR":Vector3(8.*arms,0.,0.)
    }
    for name:String in offsets:
        var id:=rig.find_bone(name)
        if id<0:continue
        var delta:Vector3=offsets[name]*long_rest
        rig.set_bone_pose_rotation(id,rig.get_bone_pose_rotation(id)*Quaternion.from_euler(delta*(PI/180.)))

# Seven of the right pads already lie on the yard. Bow only the
# unsupported lower span; the front and tail and upper rollers remain keyed.
static func loose_run(skel:Skeleton3D,t:float)->void:
    if t<=69.064 or t>=77.39:return
    var amt:=FAINT.position_track_interpolate(0,t-66.).x
    var scale:=maxf(.01,skel.global_basis.y.length())
    for side in ["L","R"]:
        for k in 6:
            if side=="R" and k<4:continue
            var key:=skel.find_bone("Shoe%s%02d"%[side,k])
            if key<0:continue
            var how:=float(k+1)/7.
            var bow:=.049*amt if side=="L" else .024*amt
            var delta:=bow*sin(PI*how)/scale
            var tilt:=atan(bow*PI*cos(PI*how)/.596)
            skel.set_bone_pose_position(key,skel.get_bone_pose_position(key)-Vector3.UP*delta)
            skel.set_bone_pose_rotation(key,Quaternion(Vector3.RIGHT,tilt)*skel.get_bone_pose_rotation(key))

func _sweep_live(t:float)->bool:
    return EMPTY_SWING_START<t and t<EMPTY_SWING_START+EMPTY_SWING.length

func _wire_bow(t:float)->float:
    # Tension is lost as the load lets go; the early bow then pulls straight.
    return .345*S.hold(t,77.0,77.038,77.060,77.132)

func _sweep_empty_hook(t:float,top:Node3D,block:Node3D)->void:
    if not _sweep_live(t):return
    var key:=EMPTY_SWING.position_track_interpolate(0,t-EMPTY_SWING_START)
    # Rotate the existing, damped two-axis performance so the first large
    # excursion points from the struck corner through the suspension line.
    # Radius and release energy are not scaled, nor is the rope stretched.
    var offset:=HOOK_LATERAL*(.818*key.y-.575*key.x)+HOOK_AWAY*(.818*key.x+.575*key.y)
    # Wait for the inside edge to clear R2's head before carrying the
    # free hook across. The original crest and return stay on their keys.
    offset*=S.edge(t,77.099,77.216)
    var pivot:=top.global_position
    var baseline:=block.global_position-pivot
    var rest:=baseline.length()
    var slack:=_wire_bow(t)
    # Keep the tip and the deployed line length. The swept load follows the
    # chord of that line; the slack reserve is in its bow, not wire stretch.
    var chord:=maxf(.01,rest-8.*slack*slack/(3.*maxf(.01,rest)))
    var side:=(baseline+offset).slide(Vector3.UP).limit_length(.825*chord)
    var hanging:=side+Vector3.DOWN*sqrt(maxf(.0,chord*chord-side.length_squared()))
    var roll:=Quaternion(baseline.normalized(),hanging.normalized())
    var shell:=Basis(Quaternion.IDENTITY.slerp(roll,.73))*block.global_basis
    block.global_transform=Transform3D(shell,pivot+hanging)

func hoist(t:float)->void:
    if crane.is_empty() or t<=62.66 or t>=82.78:return
    t=impact_clock(t)
    _engaged=true
    var boom:Node3D=crane.CraneBoom
    var tip:Node3D=crane.CraneTip
    var pulley:Node3D=crane.CranePulley
    var block:Node3D=crane.CraneBlock
    var grab:Node3D=crane.CraneGrab
    var line:Node3D=crane.CraneLine
    var erect:=S.hold(t,62.66,64.73,80.88,82.78)
    var extend:=S.hold(t,64.40,66.29,79.09,81.16)
    var lower:=S.hold(t,66.04,68.29,77.45,79.21)
    var turn:=S.hold(t,64.74,67.98,78.89,81.23)
    var hit:=S.hold(t,IMPACT,76.684,76.685,77.17)
    var counter:=recoil(t)
    var free:=S.edge(t,76.89,77.34)
    var ungrip:=S.edge(t,76.72,77.18)
    var attach:=_load_frame(minf(t,76.996))
    var hook:=attach*GRAB+Vector3(.37,.60,-.32)*free
    var base_length:float=-block.position.y
    var upright:=Basis(Vector3.UP,PI)
    var vertical:Basis=tip.global_basis.orthonormalized().slerp(upright,erect)
    # The existing R05 sits at the rear, roughly thirteen metres from HOME.
    # Stand its rigid mast up, then run the real wheel and hanging head out
    # over the cabin on three nested yard-stock rails. No scaling of the jaws.
    boom.rotation.x=lerpf(boom.rotation.x,-1.04+.029*hit+.293*counter.z,erect)
    var seat:Vector3=boom.to_global(_rest.CraneTip.origin)
    var trolley:=seat.lerp(Vector3(hook.x,seat.y-.26-.061*hit+counter.z,hook.z),extend)
    tip.global_transform=Transform3D(vertical,trolley)
    pulley.global_position=trolley
    var slack:=lerpf(base_length,.49,erect)
    var length:=lerpf(slack,trolley.y-hook.y+float(_rest.CraneGrab.origin.y),lower)
    line.scale.y=length/1.50
    block.position.y=-length
    pulley.rotation.x+=(length-base_length)*5.91
    var direction:=attach.basis*Basis(Vector3.UP,-PI*.5+.34*free)
    grab.global_basis=grab.global_basis.orthonormalized().slerp(direction,turn)
    for i in 2:
        var angle:=lerpf(-.579,BITE[i],S.edge(t,68.24,68.82))-.524*ungrip
        var jaw:Node3D=crane[CRANE[6+i]]
        var axis:=Vector3.RIGHT if i==0 else Vector3.LEFT
        jaw.basis=jaw.basis.slerp(Basis(axis,angle),turn)
    # Until the separation marker every jaw stays on the original take.
    _sweep_empty_hook(t,tip,block)

func _hatch(a)->void:
    var pod:Node3D=a.refuge
    # Closed left rebate to x=-.605, sliding right leaf from x=.68. Thus
    # the clear opening is 1.285 m at the dive and 2.205 m after the push.
    # Keep the steel ceiling, front lintel, sill and rear shell intact.
    # Derive both stops and the separate sliding batch from the same shell
    # origin as Weather's roof volume. The front plane is 4 cm before it.
    var sill:=pod.global_position+Vector3(-.45,0.,-.04)
    var fixed:Node3D=a._node("FixedReturn",pod)
    fixed.global_position=sill+Vector3.LEFT*.605
    a._box(fixed,Vector3(-.257,1.196,0.),Vector3(.514,2.37,.10),1)
    for x:float in [-.126,-.266,-.406]:
        a._box(fixed,Vector3(x,1.19,0.),Vector3(.047,2.31,.141),0)
    a._box(fixed,Vector3(-.047,1.20,0),Vector3(.094,2.36,.18),3)
    a._box(fixed,Vector3(-.015,1.20,0),Vector3(.03,2.31,.184),2)
    var pocket:Node3D=a._node("SlidingDoorPocketReturn",pod)
    pocket.global_position=sill+Vector3(1.445,0.,.145)
    a._box(pocket,Vector3(.29,1.167,.0),Vector3(.58,2.32,.067),1)
    a._box(pocket,Vector3(.022,1.169,-.052),Vector3(.044,2.333,.079),0)
    var track:Node3D=a._node("HatchTrack",pod)
    track.global_position=sill
    a._box(track,Vector3(1.185,2.39,0),Vector3(3.69,.118,.248),0)
    a._box(track,Vector3(1.185,2.427,-.132),Vector3(3.71,.063,.045),2)
    a._box(track,Vector3(2.957,2.386,0),Vector3(.129,.217,.301),3)
    # A separate batching root: otherwise the original static-pod batch
    # eats the moving geometry, leaving a beautiful but immobile door.
    door=a._node("FreightDoorSlide")
    door.global_position=sill+Vector3.RIGHT*.68
    a._box(door,Vector3(.682,1.174,0.),Vector3(1.328,2.29,.081),1)
    for x:float in [.267,.466,.665,.864,1.063,1.262]:
        a._box(door,Vector3(x,1.174,0),Vector3(.081,2.217,.115),0)
    for y:float in [.096,1.167,2.267]:
        a._box(door,Vector3(.698,y,0.),Vector3(1.303,.095,.144),2)
        a._box(door,Vector3(.708,y,-.076),Vector3(1.256,.046,.014),3)
    for x:float in [.268,1.154]:
        a._box(door,Vector3(x,2.32,0.),Vector3(.21,.143,.20),2)
        a._box(door,Vector3(x,2.329,-.099),Vector3(.079,.083,.031),0)
    a._box(door,Vector3(.076,1.179,0.),Vector3(.152,2.319,.162),3)
    a._box(door,Vector3(.018,1.179,0.),Vector3(.036,2.319,.18),2)
    for y:float in [.304,.492,.68,1.727,1.915,2.103]:
        a._box(door,Vector3(.09,y,0.),Vector3(.125,.08,.17),0,Vector3(0,0,.48))
    for z:float in [-.085,.085]:
        a._box(door,Vector3(.067,1.1735,z),Vector3(.134,.382,.010),0)
        a._box(door,Vector3(.057,1.1735,z),Vector3(.074,.316,.011),4)
    for y:float in [.91,1.433]:
        a._box(door,Vector3(.086,y,0.),Vector3(.113,.056,.197),2)
    # No handle, bracket, or protruding stop at the contact. The existing
    # rectangular end cap (x=0, z=±.09) is what actually takes the force.
    a._batch_practicals(door)

func mount(a)->void:
    _hatch(a)
    for i in 3:
        var sleeve:Node3D=a._node("FlyJib%d"%i)
        var width:=.64-i*.127
        a._box(sleeve,Vector3(0.,0.,-.5),Vector3(width,width*.72,1.0),1)
        for k:float in [-1.,1.]:
            a._box(sleeve,Vector3(k*width*.50,.066,-.5),Vector3(.052,.142,.996),2)
        a._box(sleeve,Vector3(0.,0.,-.047),Vector3(width+.077,width*.72+.076,.094),3)
        a._batch_practicals(sleeve)
        _rails.append(sleeve)
    for i in 24:
        var ribbon:MeshInstance3D=a._box(a.pieces,Vector3.ZERO,Vector3.ONE,2 if i%3 else 1)
        ribbon.name="LineBow_%d"%i
        ribbon.hide()
        ties.append(ribbon)
    _light=OmniLight3D.new()
    _light.name="LoadBounce"
    _light.light_color=Color("ff9c51")
    _light.omni_range=2.9
    a.pieces.add_child(_light)
    _flash=OmniLight3D.new()
    _flash.name="ContactFlash"
    _flash.light_color=Color("ffe4a5")
    _flash.omni_range=1.95
    a.pieces.add_child(_flash)

func _rigging(t:float,tool:Node3D,display:float,lab_delta:float=0.)->void:
    var a:=Vector3.ZERO
    var b:=Vector3.ZERO
    if _engaged:
        a=(crane.CraneBoom as Node3D).to_global(_rest.CraneTip.origin)
        b=crane.CraneTip.global_position
    var spacing:=a.distance_to(b)/3.
    for i in _rails.size():
        var rail:=_rails[i]
        rail.visible=spacing>.018
        if not rail.visible:continue
        var alignment:=Basis.looking_at(b-a,Vector3.UP)
        rail.global_transform=Transform3D(alignment.scaled_local(Vector3(1.,1.,spacing+.042)),a.lerp(b,i/3.))
    _light.visible=_engaged and t>66.12 and t<79.15
    if _light.visible:
        _light.global_position=crane.CraneGrab.global_position+Vector3(-.45,-.10,.46)
        _light.light_energy=(.66+.31*sin(t*10.4))*S.hold(t,66.12,68.08,77.05,79.15)
    # One native starter display: light its broad face as the hand closes.
    var ground_glint:=S.hold(t,72.066,72.128,72.181,72.253) if tool.visible else 0.
    # The mechanical release traverses .176 s of keys in about 50 ms.
    # Light and chips share the unwarped hit clock across the cut to 11A1.
    var hit_age:=display-IMPACT
    _flash.visible=(hit_age>=0. and hit_age<.176) or ground_glint>0.
    if ground_glint>0.:
        _flash.global_position=tool.to_global(Vector3(0.,.26,.31))+Vector3(.46,.58,-.29)
        _flash.light_energy=.79*ground_glint
    elif _flash.visible:
        _flash.global_position=strike_point()+Vector3(-.18,.0,.12+lab_delta)
        _flash.light_energy=1.94*(1.-S.edge(hit_age,0.,.176))

func sample(t:float,cast,art)->void:
    door.visible=art.refuge.visible
    door.position.x=door_x(t)
    var display:=t
    t=impact_clock(t)
    if _engaged and t>IMPACT and t<IMPACT+.269:
        # Swap only the pair of straight graphic strokes. The original
        # lower block and claw stay under their own keyframed transform.
        (crane.CraneLine as Node3D).hide()
        var top:Node3D=crane.CraneTip
        var ring:Node3D=crane.CraneBlock
        var lag:=recoil(t).x
        for side in 2:
            var offset:=Vector3(.142*(2.*side-1.),0.,0.)
            var p:=top.to_global(offset)
            var h:=ring.to_global(offset)
            var prev:=p
            for k in 12:
                var u:float=(k+1)/12.
                var residue:=Vector3(.907,-.405,.484)*sin(PI*u)*lag
                var bend:=p.lerp(h,u)+residue*(.4+u)+Vector3(0.,.07,.195)*sin(2.*PI*u)*lag
                art._bar(ties[side*12+k],prev,bend,.076)
                prev=bend
    elif _engaged and _sweep_live(t):
        # Use the original double graphic rope and the same socket spacing.
        # Both ends are evaluated on the live nodes, not on a second prop rig.
        # The straight parts stay taut while the heavy block swings back.
        (crane.CraneLine as Node3D).hide()
        var top:Node3D=crane.CraneTip
        var ring:Node3D=crane.CraneBlock
        var slack:=_wire_bow(t)
        for side in 2:
            var offset:=Vector3(.142*(2.*side-1.),0.,0.)
            var p:=top.to_global(offset)
            var h:=ring.to_global(offset)
            var axis:=(h-p).normalized()
            var plane:=(-HOOK_LATERAL*.87+HOOK_AWAY*.24+Vector3.DOWN*.26).slide(axis).normalized()
            var prev:=p
            for k in 12:
                var u:=float(k+1)/12.
                var bend:=p.lerp(h,u)+plane*(4.*u*(1.-u))*slack
                art._bar(ties[side*12+k],prev,bend,.076)
                prev=bend
    else:
        for strip in ties:strip.hide()
    _rigging(t,cast.tool,display,cast.lab_crane_delta)
    var altitude:=smoothstep(.0315,.74,cast.partner.position.y)
    if altitude>0.:
        art.partner_shade.albedo_color.a*=1.-.62*altitude
        art.shadows[1].scale*=Vector3(1.-.17*altitude,1.,1.-.17*altitude)

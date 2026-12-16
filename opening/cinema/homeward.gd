## Movie-only afterword. This file owns neither the encounter nor save state.
## Actor time holds the already settled film guard. The yard, route and grade do
## not enter the old relighting gesture. R2 stays damaged through the fade.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const B=preload("res://opening/cinema/blocking.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Stops=preload("res://opening/cinema/joint_limits.gd")
const MovieTreads=preload("res://scripts/sera_crate_model.gd")
const Lift:Animation=preload("res://opening/cinema/clips/D02_Carry.tres")
const Sentry:Animation=preload("res://opening/cinema/clips/D02_Sentry.tres")
const PUT_DOWN:Animation=preload("res://opening/cinema/clips/D02_CrateRollAndAssemble.tres")
const Run=preload("res://opening/cinema/reunion_run.gd")
const Acting=preload("res://opening/cinema/final_acting.gd")
const HeldGirder=preload("res://opening/cinema/held_girder.gd")
const GUARD_TRANSFER:=92.29
const ATTEND:=Run.LOOK
const RUN_CUT:=Run.CUT
const DECK_IN:=94.278
const START:=94.44
const ROLL_IN:=94.461
const ROLL_STOP:=94.570
const SEATING_AT:=94.583
const END:=97.
const FACING:=Vector3(.65,0.,1.65)
const WEST:=Vector3(-1.,0.,0.)
var carrier:Node3D
var upright_frame:Node3D
const Recovery=preload("res://opening/cinema/recover_l_board.gd")
var deck_frame:Node3D
var junk_stack:Node3D
const Lashing=preload("res://opening/cinema/scrap_lashing.gd")
var lashing:=Lashing.new()
const LASH_ACTOR:Animation=preload("res://opening/cinema/clips/D02_OneHandLash.tres")
const BRACED_LASH:Animation=preload("res://opening/cinema/clips/D02_BracedLash.tres")
const LASH_BACK_IN:=94.602
var roll_travel:=0.
var roll_phase:=0.
var rolling_live:=false
var base_seated:=false
var binding_tight:=false
# The clamp and the camera cut share a key. The tray never gets a
# horizontal "turn" track: the actor walks around it between shots.
const DOCK_CUT:=94.848
const ALIGN_AT:=95.055
const SEAL_AT:=95.159
var receiver:Node3D
var lock_ticks:Array[MeshInstance3D]=[]
var black:ColorRect
var cross:Transform3D

# The turn is anchored at the ball of each boot. Match the horizontal
# contact first; choose the nearest *possible* azimuth, rather than
# winding an already planted ankle and tipping its outer edge under the floor.
static func flat_turn(shin:Basis, requested:Basis)->Basis:
    var aim:=Basis(Vector3.UP,requested.get_euler().y)
    var inv:=shin.orthonormalized().transposed()
    for deg in range(0,81):
        for sign_value in [1.,-1.]:
            var test:=Basis(Vector3.UP,deg_to_rad(float(deg)*float(sign_value)))*aim
            var local:Vector3=(inv*test).get_euler()*180./PI
            if local.is_equal_approx(local.clamp(Stops.ANKLE_MIN,Stops.ANKLE_MAX)):return test
    return aim

static func actor_time(t:float)->float:
    if t<=GUARD_TRANSFER:return S.END
    if t<=RUN_CUT:return lerpf(S.END,89.69,inverse_lerp(GUARD_TRANSFER,RUN_CUT,t))
    if t<ATTEND:return 93.50
    return lerpf(93.50,94.15,clampf((t-93.92)/.343,0.,1.))

func set_up(a)->void:
    carrier=a._node("ScrapRigidLBoard")
    carrier.visible=false
    upright_frame=a._node("RigidUpright",carrier)
    deck_frame=a._node("RigidDeck",carrier)
    # Original cabinet back and floor plate remain the pieces seen in the pile.
    var deck:Node3D=a._node("ChippedDeck",deck_frame)
    deck.rotation.x=-PI*.5
    a._sheet(deck,[[-584,38],[557,31],[574,-70],[565,-1091],[512,-1161],[-517,-1161],[-577,-1108]],-.004,.037,2)
    a._sheet(upright_frame,[[-542,31],[542,28],[555,848],[489,949],[381,952],[-408,981],[-528,920]],-.110,-.044,3)
    a._sheet(deck,[[-536,-133],[-490,-146],[-287,-107],[-198,-302],[-358,-343],[-469,-281]],.0371,.038,3)
    a._sheet(deck,[[146,-682],[218,-669],[284,-709],[431,-698],[476,-764],[373,-818],[171,-797]],.0371,.038,3)
    a._sheet(deck,[[-472,-873],[-296,-893],[-246,-912],[-318,-946],[-455,-959]],.0371,.038,1)
    a._sheet(upright_frame,[[-525,733],[-450,826],[-344,813],[-209,890],[-283,947],[-511,899]],-.0435,-.043,9)
    a._sheet(upright_frame,[[109,261],[262,187],[396,212],[431,425],[174,377]],-.0435,-.043,2)
    for side:float in [-1.,1.]:
        a._box(deck_frame,Vector3(side*.384,-.018,.463),Vector3(.089,.035,1.016),2)
        # Proud tread branches and fixed, low ramps. The free front edge
        # stays open, and nothing rises in the runners' path.
        a._box(deck_frame,Vector3(side*.384,.0438,.462),Vector3(.314,.015,1.034),2)
        a._box(deck_frame,Vector3(side*.384,.021,1.079),Vector3(.304,.024,.211),2,Vector3(.217,0.,0.))
        a._box(upright_frame,Vector3(side*.474,.566,-.127),Vector3(.064,.824,.054),1)
        a._box(upright_frame,Vector3(side*.465,.146,-.129),Vector3(.134,.056,.064),2,Vector3(0.,0.,side*.30))
        for z:float in [.025,.174,.730]:
            a._box(deck_frame,Vector3(side*.548,.036,z),Vector3(.034,.026,.034),2)
        for y:float in [.14,.40,.81]:
            a._box(upright_frame,Vector3(side*.466,y,-.042),Vector3(.028,.030,.011),2)
    for y:float in [.202,.547,.798]:
        a._box(upright_frame,Vector3(-.045,y,-.125),Vector3(.831,.054,.033),1,Vector3(0.,0.,-.027))
    # Mismatched paint and an irregular patch survive from the two sheets.
    a._box(upright_frame,Vector3(-.195,.572,-.043),Vector3(.306,.287,.005),2,Vector3(0.,0.,.069))
    a._box(upright_frame,Vector3(.277,.259,-.042),Vector3(.125,.210,.006),8,Vector3(0.,0.,-.143))
    a._box(upright_frame,Vector3(.282,.251,-.039),Vector3(.034,.168,.003),4,Vector3(0.,0.,-.143))
    var eye_l:Node3D=a._node("FixedLashingEyeSupport",upright_frame)
    a._box(eye_l,Vector3(-.533,.812,-.038),Vector3(.079,.045,.047),2)
    a._box(eye_l,Vector3(-.558,.815,.121),Vector3(.034,.029,.334),9)
    a._box(eye_l,Vector3(-.599,.817,.285),Vector3(.149,.020,.029),2)
    var eye_r:Node3D=a._node("FixedLashingEyeSupportRight",upright_frame)
    a._box(eye_r,Vector3(.601,.341,-.093),Vector3(.211,.050,.033),2)
    a._box(eye_r,Vector3(.700,.344,.038),Vector3(.035,.051,.229),9)
    # Fixed low handhold, outboard of the tread runner. No telescoping
    # structure and no actor-side insert part left behind on the floor.
    for z:float in [.941,1.059]:
        a._box(deck_frame,Vector3(-.617,.238,z),Vector3(.045,.491,.044),1,Vector3(0.,0.,.18))
        a._box(deck_frame,Vector3(-.572,.073,z),Vector3(.064,.093,.057),2)
    a._pipe(deck_frame,Vector3(-.661,.486,.940),Vector3(-.661,.486,1.073),.034,9)
    # Do not batch these pieces together: each panel carries its own hardware.
    a._batch_practicals(deck_frame)
    a._batch_practicals(upright_frame)
    _build_load_yoke(a)
    lashing.setup(a,carrier,upright_frame)
    junk_stack=a._node("NearbyJunkStack")
    for datum:Array in [
        [Vector3(.585,-.062,-.688),Vector3(.784,.064,.368),2,Vector3(0.,.178,.027)],
        [Vector3(.644,.014,-.834),Vector3(.514,.102,.238),3,Vector3(0.,-.361,.224)],
        [Vector3(.747,.102,-.569),Vector3(.204,.280,.225),2,Vector3(0.,.25,.11)],
        [Vector3(.873,.014,.078),Vector3(.343,.086,.416),1,Vector3(.029,-.43,.037)],
        [Vector3(.918,.083,.019),Vector3(.265,.058,.379),2,Vector3(.20,.26,-.19)],
        [Vector3(.896,.160,-.066),Vector3(.307,.055,.226),3,Vector3(-.32,.32,.24)],
        [Vector3(.895,.205,-.114),Vector3(.239,.042,.247),9,Vector3(.26,-.31,-.34)],
        [Vector3(.384,.085,-.859),Vector3(.442,.072,.363),2,Vector3(0.,.336,-.195)],
        [Vector3(.740,.122,-.690),Vector3(.402,.063,.272),1,Vector3(.291,.183,-.322)],
        [Vector3(.925,-.034,-.429),Vector3(.370,.088,.322),3,Vector3(-.128,-.444,.194)],
        [Vector3(.701,-.031,-.182),Vector3(.318,.069,.111),1,Vector3(0.,.755,0.)],
        [Vector3(-.118,-.044,-.721),Vector3(.296,.052,.225),1,Vector3(0.,.437,0.)],
        [Vector3(.293,-.041,-1.033),Vector3(.518,.055,.631),2,Vector3(.055,.640,.059)],
    ]:
        a._box(junk_stack,datum[0],datum[1],datum[2],datum[3])
    a._batch_practicals(junk_stack)
    junk_stack.hide()
    var canvas:=CanvasLayer.new()
    canvas.name="JourneyFade"
    canvas.layer=23
    a.add_child(canvas)
    black=ColorRect.new()
    black.name="LastFootfall"
    black.mouse_filter=Control.MOUSE_FILTER_IGNORE
    black.color=Color.BLACK
    black.visible=false
    canvas.add_child(black)
    black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

# R313: a rectangular steel torque box on the recovered frame. The two
# sleeves deliver load into a common spreader tied to both rear posts.
# All litter-side forks are rigid. Only the chest receiver keepers move.
func _build_load_yoke(a)->void:
    var spreader:Node3D=a._node("Carry_LoadSpreader",upright_frame)
    a._box(spreader,Vector3(0.,.800,-.104),Vector3(.747,.081,.046),2)
    a._box(spreader,Vector3(0.,.985,-.110),Vector3(.655,.072,.043),2)
    a._box(spreader,Vector3(0.,.902,-.084),Vector3(.452,.137,.050),0)
    receiver=a._node("D02_LitterBackReceiver")
    receiver.visible=false
    var bed:Node3D=a._node("Carry_Backplate",receiver)
    a._box(bed,Vector3(0.,.907,-.256),Vector3(.456,.245,.046),1)
    a._box(bed,Vector3(0.,.915,-.226),Vector3(.169,.196,.015),0)
    a._box(bed,Vector3(0.,.915,-.216),Vector3(.106,.093,.006),2)
    var rails:Node3D=a._node("Carry_SplitShoulderYoke",receiver)
    rails.transform=DOCK_FROM_CHEST.affine_inverse()
    a._box(rails,Vector3(0.,-.038,.200),Vector3(.376,.054,.076),2)
    for sign_x:float in [-1.,1.]:
        var x:=sign_x*RAIL_X
        # The return hooks fit beside the existing twin pack, not in it.
        a._box(rails,Vector3(sign_x*.175,-.065,.192),Vector3(.035,.358,.051),2)
        a._box(rails,Vector3(sign_x*.175,.100,.163),Vector3(.033,.028,.009),9)
        a._box(rails,Vector3(sign_x*.175,-.116,.227),Vector3(.036,.230,.035),1)
        a._box(rails,Vector3(sign_x*.175,-.162,.255),Vector3(.041,.084,.043),2)
        a._box(rails,Vector3(sign_x*.175,-.037,.193),Vector3(.046,.062,.085),9)
        # Open-front socket. The tongue can enter between both flanges
        # before the bright keeper is pushed home across the outer cheek.
        for h:float in [.824,.976]:
            a._box(bed,Vector3(x,h,-.190),Vector3(.144,.047,.087),2)
            a._box(bed,Vector3(x,h,-.149),Vector3(.145,.032,.010),10)
        a._box(bed,Vector3(sign_x*.212,.900,-.197),Vector3(.025,.108,.072),1)
        a._box(bed,Vector3(sign_x*.091,.900,-.197),Vector3(.019,.108,.072),1)
        var cap:MeshInstance3D=a._disc_at(bed,Vector3(sign_x*.234,.900,-.194),Vector3(.117,.020,.117),2)
        cap.rotation.z=PI*.5
        var bush:MeshInstance3D=a._disc_at(bed,Vector3(sign_x*.248,.900,-.194),Vector3(.086,.010,.086),0)
        bush.rotation.z=PI*.5
        var keeper:MeshInstance3D=a._disc_at(receiver,Vector3(sign_x*.259,.900,-.194),Vector3(.061,.015,.061),9)
        keeper.rotation.z=PI*.5
        lock_ticks.append(keeper)
        # Twin, rectangular guides. A backed box sleeve hides the initial
        # overlap of the sliding stock, never the open end of the socket.
        a._box(spreader,Vector3(x,.900,-.109),Vector3(.121,.149,.070),1)
        a._box(spreader,Vector3(x,.900,-.133),Vector3(.127,.118,.026),9)
        a._box(spreader,Vector3(sign_x*.296,.907,-.086),Vector3(.046,.211,.074),9)
        var fork:Node3D=a._node("Carry_ThrustBlock",upright_frame)
        fork.position=Vector3(x,.900,-.206)
        a._box(fork,Vector3(.0,.0,.041),Vector3(.078,.078,.096),10)
        a._box(fork,Vector3(0.,.0,-.009),Vector3(.085,.086,.017),9)
    for steel in [spreader,bed,rails]:a._batch_practicals(steel)

static func at(k:String,time:float)->Vector3:
    return Lift.position_track_interpolate(Lift.find_track(NodePath(k),Animation.TYPE_POSITION_3D),time)

static func angle(k:String,time:float)->Basis:
    return Basis(Lift.rotation_track_interpolate(Lift.find_track(NodePath(k),Animation.TYPE_ROTATION_3D),time))

static func frame(c:Camera3D,eye:Vector3,target:Vector3,fov:float)->void:
    c.global_position=eye
    c.look_at(target,Vector3.UP)
    c.fov=fov

# This take alone: hands close, hips below rest, soles on their marks.
# Hold the height of the chest sensor and line of sight independently.
func _hold_ground(t:float,a)->void:
    var weight:Vector3=Sentry.position_track_interpolate(4,t-89.)
    if weight.x<=0.:return
    var marks:Dictionary={}
    for side:String in ["R","L"]:
        marks[side]=(a.bones["Foot_"+side] as Node3D).global_transform
    var waist:=a.bones.Waist as Node3D
    waist.global_position.y-=weight.x
    for side:String in ["R","L"]:
        var target:Transform3D=marks[side]
        var foot:=a.bones["Foot_"+side] as Node3D
        var shin:=a.bones["LowerLeg_"+side] as Node3D
        a.rig._solve_v107_standard_foot(foot,target)
        Stops.leg(a.bones["Thigh_"+side],shin)
        foot.global_basis=flat_turn(shin.global_basis,target.basis)
        Stops.euler(foot,Stops.ANKLE_MIN,Stops.ANKLE_MAX)
    var axis:Vector3=a.exit_origin.origin-a.player.global_position
    axis.y=0.
    if axis.length_squared()<.0001:axis=Vector3.FORWARD
    var neck:=a.bones.Neck as Node3D
    var head:=a.bones.Head as Node3D
    var old:=head.global_basis.orthonormalized()
    neck.rotation_degrees.x=lerpf(neck.rotation_degrees.x,-13.,weight.z)
    head.global_basis=old.slerp(Basis.looking_at(axis.normalized(),Vector3.UP),weight.y)

## R288 (film only). Runtime rescue, owner pose range and last overhead
## camera are deliberately outside this contact pass.
# D02's drawn fingers, sampled against this film mesh. The sword
# socket is behind this plate and does not hold a fabric end.
const SEAT_LIP:=.007
const CARRIER_GAP:=Vector3(-.197,0.,-.016)
var soles:Dictionary={}


func _sole_points(boot:Node3D)->PackedVector3Array:
    var side:=str(boot.name)
    if soles.has(side):return soles[side]
    var pts:=PackedVector3Array()
    var into:=boot.global_transform.affine_inverse()
    for child:Node in boot.find_children("*","MeshInstance3D",true,false):
        var shape:=child as MeshInstance3D
        if shape.mesh==null or not shape.is_visible_in_tree() or str(boot.get_path_to(shape)).contains("ViewEdges"):continue
        var convert:=into*shape.global_transform
        for surface in shape.mesh.get_surface_count():
            var data:=shape.mesh.surface_get_arrays(surface)
            if data.is_empty():continue
            for point:Vector3 in data[Mesh.ARRAY_VERTEX]:
                pts.append(convert*point)
    soles[side]=pts
    return pts

func _seat_boot(a,boot:Node3D,upper:Node3D,lower:Node3D,pin:Transform3D,minimum:float,flight:=0.)->void:
    var pts:=_sole_points(boot)
    for i in 10:
        # In the return's airborne arc, start the rigid hinge on the
        # anatomically bent branch. Near extension the generic solver can
        # otherwise choose the invalid branch and then snap to the stop.
        if flight>0.:lower.quaternion=Quaternion(Vector3.RIGHT,deg_to_rad(-44.))
        a.rig._solve_v107_standard_foot(boot,pin)
        Stops.leg(upper,lower)
        boot.global_basis=flat_turn(lower.global_basis,pin.basis)
        Stops.euler(boot,Stops.ANKLE_MIN,Stops.ANKLE_MAX)
        if pts.is_empty():break
        var lowest:=INF
        var xform:=boot.global_transform
        # The chosen ankle azimuth can tilt a long corner of the boot.
        # Test the equipped asset's real sole before accepting the floor.
        for point:Vector3 in pts:lowest=minf(lowest,(xform*point).y)
        if lowest>=minimum-.0004:break
        pin.origin.y+=minf(minimum-lowest+.0018,.055)

# Film-only stance and the existing hard-poly right hand. D02's left
# hand is absent; the broad shell comes closer to the chest as she rises.
const TRAY_SIDE:=Vector3(0.,0.,-.910)
const ROLL_GRIP:=Vector3(.408,.529,-.177)
const ROLL_VECTOR:=Vector3(-.198,0.,-.886)
const ROLL_DIP:=.0535
const PICK_PALM:=Vector3(.208,.038,-.025)
const HOLD_POSE_END:=95.07
const REST_CRATE:=Vector3(1.500,.0345,1.650)
const REST_YAW:=deg_to_rad(-167.39)
const DOCK_AT:float=95.174
const DOCK_FROM_CHEST:=Transform3D(Basis(Vector3(1.000000119,0.,0.),Vector3(0.,0.897283847,0.441454050),Vector3(0.,-0.441453990,0.897283966)),Vector3(-0.016003573,-1.144251862,0.066232754))
# The hardpoint is designed in the same coordinates as the upright.
# Two shoulder rails leave the central 306 mm free for the damaged pack.
const RAIL_X:=.154

func _loaded_market(world:Transform3D)->Transform3D:
    return world*Transform3D(angle("Rack",0.),at("Travel",0.)+at("Rack",0.))

func _load_target(q:float)->Transform3D:
    var nest:=at("Settle",q)
    return Transform3D(angle("Settle",q)*Basis(Vector3.UP,PI),Vector3(0.,.079+SEAT_LIP,.549)+nest)

func _grasp_crate(a,target:Vector3,weight:float,contact:Vector3=PICK_PALM,roll:=0.,deck_hold:=false)->void:
    if weight<=0.:return
    var up:Node3D=a.bones.UpperArm_R
    var fore:Node3D=a.bones.Forearm_R
    var hand:Node3D=a.bones.Hand_R
    var aim_u:=up.quaternion
    var aim_f:=fore.quaternion
    var aim_h:=hand.quaternion
    var out:=hand.global_basis.orthonormalized()
    var pole:=Vector3(-.8,-.49,.61) if deck_hold else Vector3(.05,-1.,.31)
    var across:Vector3=(target-up.global_position).slide(Vector3.UP).normalized()
    var forward:Vector3=(target-up.global_position).normalized() if deck_hold else (across+Vector3.DOWN*.12).normalized()
    var upward:Vector3=Vector3.UP.slide(forward).normalized()
    var ceiling:=Basis(forward,upward,forward.cross(upward))*Basis(Vector3.RIGHT,roll)
    # Iterate the palm-to-wrist offset across the real link lengths.
    # HOLD only influences the shown grip; no return to a raised weapon pose.
    for i in (10 if deck_hold else 4):
        var endpoint:=target-out*contact
        a._wrist(endpoint,ceiling,pole,1.,.66 if deck_hold else .13)
        Stops.arm(a.bones)
        out=hand.global_basis.orthonormalized()
    up.quaternion=aim_u.slerp(up.quaternion,weight)
    fore.quaternion=aim_f.slerp(fore.quaternion,weight)
    hand.quaternion=aim_h.slerp(hand.quaternion,weight)
    a.grip_world=hand.to_global(a.GRIP)

func _parked_roll_seat()->Transform3D:
    return Transform3D(Basis(Vector3.UP,REST_YAW),REST_CRATE+ROLL_VECTOR+Vector3.UP*ROLL_DIP)

func _set_tread_roll(a,distance:float)->void:
    var partner:Node3D=a.partner
    var skin:=partner.get_meta("sera_crate_rig") as Skeleton3D
    var player:=a.partner_treads as AnimationPlayer
    var pinned:Dictionary={}
    # The shared drive includes other joints. Continue the same working
    # tread rig, while keeping each disabled arm/head pose as authored.
    for i in skin.get_bone_count():
        var label:=str(skin.get_bone_name(i))
        if label.begins_with("Shoe") or "Wheel" in label or "TrackPad" in label:continue
        pinned[i]=[skin.get_bone_pose_position(i),skin.get_bone_pose_rotation(i),skin.get_bone_pose_scale(i)]
    var stock:float=float(partner.get_meta("sera_crate_tread_phase"))
    var circumference:float=MovieTreads.R2_TREAD_LOOP_METERS*MovieTreads.R2_SCALE*a.CRATE_SCALE
    roll_phase=fposmod(stock-distance/circumference,1.)
    player.seek(roll_phase*player.current_animation_length,true,true)
    for i:int in pinned:
        skin.set_bone_pose_position(i,pinned[i][0])
        skin.set_bone_pose_rotation(i,pinned[i][1])
        skin.set_bone_pose_scale(i,pinned[i][2])
    # The opening's torn right track does not resurrect. Seven detached
    # pads stay behind in world coordinates through the reassembly.
    a._shed_tread(skin,93.57,true)

func _read_lash_take(t:float,a)->void:
    # Only the visible rear performance uses the new authored supported take.
    # Its keys are timed in exhibition seconds; the tray, cord and previous
    # finger mesh track still run on their existing authored shot clock.
    var q:=clampf(t-Lashing.START,0.,LASH_ACTOR.length)
    var braced:=t>=LASH_BACK_IN and t<Lashing.TIGHT
    var take:=BRACED_LASH if braced else LASH_ACTOR
    var sample:=clampf(Beats.pace_time(t)-Beats.pace_time(LASH_BACK_IN),0.,take.length) if braced else q
    for i in take.get_track_count():
        var kind:=take.track_get_type(i)
        if kind!=Animation.TYPE_ROTATION_3D and kind!=Animation.TYPE_POSITION_3D:continue
        var node:=a.player.get_node_or_null(take.track_get_path(i)) as Node3D
        if node==null:continue
        if kind==Animation.TYPE_ROTATION_3D:
            node.quaternion=take.rotation_track_interpolate(i,sample)
        else:
            node.position=take.position_track_interpolate(i,sample)
    if not is_instance_valid(a.kneel_hand):a._relax_plate(71.109)
    if is_instance_valid(a.kneel_hand) and not a.palm_open.is_empty():
        var f:int=LASH_ACTOR.value_track_interpolate(LASH_ACTOR.get_track_count()-1,q)
        a.kneel_hand.mesh=a.palm_open[f-1] if f>0 else a.norm_mesh
    if t>=Lashing.TIGHT and t<DOCK_CUT:
        # Preserve the previous pose registration under the finished-knot
        # insert. The visible rear take already has registered sole keys.
        var support:=INF
        for side:String in ["L","R"]:
            var boot:Node3D=a.bones["Foot_"+side]
            for point:Vector3 in _sole_points(boot):
                support=minf(support,(boot.global_transform*point).y)
        var hip:Node3D=a.bones.Waist
        hip.global_position.y+=clampf(S.FLOOR+.002-support,0.,.122)
    a.grip_world=(a.bones.Hand_R as Node3D).to_global(a.GRIP)
    cross=_parked_roll_seat()*_load_target(.4).affine_inverse()
    a.partner.global_transform=_parked_roll_seat()
    roll_travel=ROLL_VECTOR.length()
    rolling_live=false
    base_seated=true
    binding_tight=t>=Lashing.TIGHT
    _set_tread_roll(a,roll_travel)

func _direct_load(t:float,a)->void:
    if t>=Lashing.START:
        _read_lash_take(t,a)
        return
    var q:=clampf(t-ATTEND,0.,PUT_DOWN.length)
    # Keep the same planted feet from the roll-on into the cable work.
    var supported:=minf(q,.824)
    var path:=PUT_DOWN.position_track_interpolate(0,supported)
    # Make room for the damaged track. Keep the palm target in world
    # coordinates; move the pelvis and the step lane, not the partner.
    var sidestep:=Run.SERVICE_SHIFT
    path.x-=sidestep+.167*S.hold(t,94.583,94.642,DOCK_CUT,94.940)
    var pose_key:=PUT_DOWN.position_track_interpolate(1,supported)
    var hand_key:=PUT_DOWN.position_track_interpolate(5,q)
    var seat:=_parked_roll_seat()
    cross=seat*_load_target(.4).affine_inverse()

    # A different shot starts the loading. Even the working tread stays
    # still until the push, and its complete travel still feeds its phase.
    var u:=S.stride(t,ROLL_IN,ROLL_STOP,.36)
    if t<ROLL_IN:
        a.partner.global_transform=Transform3D(Basis(Vector3.UP,REST_YAW),REST_CRATE)
    else:
        var rise:=ROLL_DIP*S.edge(u,.205,.614)+.043*S.hold(u,.271,.531,.748,.974)
        var onto:=REST_CRATE+ROLL_VECTOR*u+Vector3.UP*rise
        var tip_in:=S.edge(t,ROLL_IN,ROLL_IN+.028)
        var housing:=Basis(Vector3.UP,REST_YAW)*Basis(Vector3.BACK,-.069*tip_in*(1.-S.edge(u,.34,.94)))*Basis(Vector3.RIGHT,-.086*S.hold(u,.37,.53,.73,.94))
        var grounded:=Transform3D(housing,onto)
        a.partner.global_transform=grounded.interpolate_with(seat,S.edge(t,ROLL_STOP,SEATING_AT))
    roll_travel=ROLL_VECTOR.length()*u
    rolling_live=u>.00001 and u<.99999
    base_seated=t>=SEATING_AT
    binding_tight=t>=Lashing.TIGHT
    var old_root:Transform3D=a.player.global_transform
    var carried:=S.edge(q,.916,1.128)
    var task:=S.hold(q,.06,.238,.69,.947)
    var heave:=S.hold(t,Lashing.GRASP,Lashing.SURGE,94.686,94.715)
    var lowering:=S.hold(t,94.733,94.758,94.779,94.803)
    a.player.global_transform=old_root.interpolate_with(Transform3D(Basis(Vector3.UP,deg_to_rad(pose_key.x)),path),S.edge(q,.006,.078))
    a.rig.position=a.rig.position.lerp(Vector3.ZERO,S.edge(q,.02,.15))
    a._play_keys(Lift,.4,carried)
    var waist:Node3D=a.bones.Waist
    waist.global_position.y=lerpf(waist.global_position.y,pose_key.y,S.hold(q,.012,.083,1.105,1.15))-.023*heave-.014*lowering
    # Sink under the weight before bringing the bar to its full height.
    # The hips, not an extended arm link, close the last few centimetres.
    var touch:=.050*S.hold(q,.117,.225,.633,.684)
    touch+=S.edge(q,.621,.703)*(.082-.069*S.hold(q,.734,.771,.835,.876))
    waist.global_position.y-=touch+.047*S.hold(t,94.594,94.623,94.648,94.681)
    var chest:Node3D=a.bones.Chest
    chest.rotate_x(deg_to_rad(-pose_key.z)*task+.045*heave+.032*lowering)
    # Lean from the abdominal pivot into the side reach, not by
    # stretching the wrist links or moving the planted soles.
    var spine:Node3D=a.bones.Torso
    var stretch:=.248*S.hold(q,.078,.221,.625,.688)
    stretch+=(.24-.135*heave)*S.edge(q,.632,.702)
    spine.global_basis=Basis(Vector3.FORWARD,stretch)*spine.global_basis
    var head:Node3D=a.bones.Head
    var gaze:Vector3=a.partner.global_position+Vector3(0.,.57,.08)-head.global_position
    if gaze.length_squared()>.04:
        var sight:=Basis.looking_at(gaze,Vector3.UP)
        head.global_basis=head.global_basis.orthonormalized().slerp(sight,.58*S.hold(q,.04,.165,.846,.977))
        Stops.euler(head,Stops.HEAD_MIN,Stops.HEAD_MAX)
    for side:String in ["R","L"]:
        var boot:=a.bones["Foot_"+side] as Node3D
        var pin:=PUT_DOWN.position_track_interpolate(2 if side=="R" else 3,q)
        pin.x-=sidestep
        # Preserve the wide stop until each boot is actually airborne.
        if side=="L":
            pin+=Run.LEFT_SERVICE_CLEARANCE*(1.-S.edge(q,.182,.263))
            pin+=Vector3(.04,0.,-.165)*S.hold(q,.393,.447,.589,.647)
            pin+=Vector3(-.132,.035,-.134)*S.hold(q,.957,1.007,1.065,1.144)
        else:
            pin+=Run.RIGHT_SERVICE_CLEARANCE*(1.-S.edge(q,.04,.180))
            pin+=Vector3(-.11,0.,.04)*S.hold(q,.45,.560,.649,.789)
            pin+=cross.basis*Vector3(-.105,0.,.012)*S.hold(q,.674,.765,.946,1.035)
        pin.y+=S.FLOOR-float(a.sole_offset[side])
        var yaw:=deg_to_rad(-97. if side=="R" else -114.)
        yaw=lerpf(yaw,deg_to_rad(-270.),S.edge(q,.929,1.155))
        var key:=Transform3D(Basis(Vector3.UP,yaw),pin)
        _seat_boot(a,boot,a.bones["Thigh_"+side],a.bones["LowerLeg_"+side],boot.global_transform.interpolate_with(key,S.edge(q,.0,.068)),S.FLOOR+.0046)
    var actual:Vector3=a.partner.global_transform*ROLL_GRIP
    var press:=actual+Vector3(-.021,-.035,.016)
    if t<ROLL_IN:
        # 13Seat starts with a quick anticipation; do not move the
        # equipment until the actual pushing grip is already seated.
        var approach:=S.edge(t,START,ROLL_IN)
        _grasp_crate(a,press+Vector3(-.065,.017,.030)*(1.-approach),hand_key.x)
    elif t<ROLL_STOP:
        _grasp_crate(a,press,1.)
    else:
        var setback:=press+Vector3(-.161,.073,-.108)
        var leave:=press.lerp(setback,S.edge(t,ROLL_STOP,Lashing.START))
        _grasp_crate(a,leave,1.)
    _set_tread_roll(a,roll_travel)

# Use the exact outgoing push stance as registration. The new retrieval
# moves the panel hardware, torso and alternating sole marks only here.
func _recover_board(t:float,a)->void:
    _direct_load(START,a)
    var settle:Transform3D=a.player.global_transform
    var p:=Recovery.phase(t)
    var handover:=clampf(inverse_lerp(DECK_IN,START,t),0.,1.)
    var release:=S.edge(handover,.12,.74)
    var mark:=Recovery.body(p).lerp(settle.origin,S.edge(handover,.00,.97))
    var feet:Dictionary={}
    for side:String in ["L","R"]:
        feet[side]=(a.bones["Foot_"+side] as Node3D).global_transform
    a.player.global_position=mark
    var effort:=S.hold(p,.08,.18,.75,.95)*(1.-release)
    var carry:=S.edge(p,.53,.81)*(1.-release)
    var waist:=a.bones.Waist as Node3D
    var low_pull:=S.hold(p,.022,.101,.402,.476)*(1.-release)
    waist.global_position.y-=.041*effort+.024*(1.-release)+.058*low_pull
    var chest:=a.bones.Chest as Node3D
    chest.rotate_x(-.052*effort+.037*carry)
    var trunk:=a.bones.Torso as Node3D
    trunk.rotate_z(-.049*effort)
    # Turn the intact shoulder towards the next piece before reaching.
    # The regrip is across the body, not behind the elbow.
    var turn:=.49*S.hold(p,.43,.62,.87,.985)*(1.-release)
    trunk.global_basis=Basis(Vector3.UP,turn+.224*low_pull*(1.-S.edge(p,.28,.37)))*trunk.global_basis
    var pins:Dictionary={}
    var rise:=0.
    for side:String in ["L","R"]:
        var stance:Transform3D=feet[side]
        var boot:Node3D=a.bones["Foot_"+side]
        var spot:=Recovery.foot(p,side)
        if handover>0.:
            var dest:=Vector3(stance.origin.x,0.,stance.origin.z)
            if side=="L":spot=Recovery.step(spot,dest,handover,.03,.47,.054)
            else:spot=Recovery.step(spot,dest,handover,.47,.94,.066)
        if handover>=.976:continue # exact outgoing boot solution, once
        spot.y+=S.FLOOR-float(a.sole_offset[side])+.005
        stance.origin=spot
        stance.basis=Basis(Vector3.UP,deg_to_rad(-107. if side=="L" else -99.))
        pins[side]=stance
        var hip:Node3D=a.bones["Thigh_"+side]
        var knee:Node3D=a.bones["LowerLeg_"+side]
        # When the long D02 shin is folded against the knee stop, lifting
        # the requested boot drives it further into the ground. Brace the
        # pelvis on the authored sole pins at an actually reachable length.
        var folded:float=(knee.position+Quaternion(Vector3.RIGHT,deg_to_rad(-116.))*boot.position).length()
        var planar:=hip.global_position-spot
        var span:=planar.x*planar.x+planar.z*planar.z
        rise=maxf(rise,sqrt(maxf(0.,folded*folded-span))-planar.y)
    waist.global_position.y+=rise
    var base:=p<.49
    var weight:float=S.hold(p,.015,.106,.420,.485) if base else S.edge(p,.476,.603)*(1.-release)
    var section:=Recovery.panel(Recovery.BED if base else Recovery.BACK,p)
    var point:Vector3=cross*section*(Recovery.DECK_GRIP if base else Recovery.UPRIGHT_GRIP)
    var load_lane:Vector3=(point-trunk.global_position).slide(Vector3.UP).normalized()
    if rise>.001 and not load_lane.is_zero_approx():
        var tipping:=Vector3.UP.cross(load_lane).normalized()
        trunk.global_basis=Basis(tipping,minf(rise*2.1,.30)*(1.-release))*trunk.global_basis
    for side:String in pins:
        _seat_boot(a,a.bones["Foot_"+side],a.bones["Thigh_"+side],a.bones["LowerLeg_"+side],pins[side],S.FLOOR+.003,1.)
    var head:=a.bones.Head as Node3D
    var gaze:=point-head.global_position
    if gaze.length_squared()>.04:
        head.global_basis=head.global_basis.orthonormalized().slerp(Basis.looking_at(gaze,Vector3.UP),.65*(1.-release))
        Stops.euler(head,Stops.HEAD_MIN,Stops.HEAD_MAX)
    if weight>.0:
        _grasp_crate(a,point,weight,Vector3(.179,.011,-.029),-.09,true)

func _run_take(t:float,a)->void:
    a.player.global_transform=Transform3D(Basis(Vector3.UP,Run.yaw(t)),Run.body(t))
    a.rig.position=Vector3.ZERO
    # Preserve the calibrated pelvis for long boots and the asymmetric
    # locks. Only upper-body performance is replaced by the manual keys.
    var stride:=Run.gait(t)
    var phase:=Run.swing(t)
    var brake:=S.hold(t,93.33,93.485,93.58,93.76)
    var waist:Node3D=a.bones.Waist
    var support:=lerpf(.018,-.033,absf(phase))*stride
    waist.position=Vector3(.027*phase*stride,.856+support-.048*brake,.014*stride)
    waist.rotation=Vector3(-.047*stride,.063*phase*stride,-.042*phase*stride)
    a._play_keys(Acting.RETURN_BODY,t-RUN_CUT,1.)
    Stops.arm(a.bones)
    Stops.euler(a.bones.Head,Stops.HEAD_MIN,Stops.HEAD_MAX)
    var targets:Dictionary={}
    var sink:=0.
    for side:String in ["L","R"]:
        var ankle:Transform3D=Run.pin(t,side=="L")
        ankle.origin.y+=S.FLOOR-float(a.sole_offset[side])
        targets[side]=ankle
        var thigh:Node3D=a.bones["Thigh_"+side]
        var shin:Node3D=a.bones["LowerLeg_"+side]
        var boot:Node3D=a.bones["Foot_"+side]
        var reach:=shin.position.length()+boot.position.length()-.028
        var delta:=thigh.global_position-ankle.origin
        var length_y:=sqrt(maxf(.10,reach*reach-delta.x*delta.x-delta.z*delta.z))
        sink=maxf(sink,delta.y-length_y)
    waist.global_position.y-=clampf(sink,0.,.185)
    for side:String in ["L","R"]:
        var key:Transform3D=targets[side]
        var lift:=key.origin.y-S.FLOOR+float(a.sole_offset[side])
        # At landing the original ground/sole fit is unchanged. In flight
        # the shoe follows the authored arc; the ground isn't raised up to it.
        var flying:=lift>.002
        var minimum:=S.FLOOR+.003+lift*(1.-S.edge(lift,.002,.020))
        _seat_boot(a,a.bones["Foot_"+side],a.bones["Thigh_"+side],a.bones["LowerLeg_"+side],key,minimum,1. if flying else 0.)
    a.grip_world=(a.bones.Hand_R as Node3D).to_global(a.GRIP)

func pose(t:float,a,c:Camera3D,cut:String,victory:RefCounted=null)->void:
    var sec:=Beats.pace_time(t)-Beats.pace_time(89.)
    var home:Vector3=a.player.global_position
    # Out of sight first, then out of hearing. The opposite angle at the
    # reunion must not suddenly put the distant machine back in frame.
    a.salvage.visible=t<90.667
    if cut=="13A":
        # Centre the whole confrontation on the two static ground marks.
        # No offset, tracking, blending from the previous camera or sensor pan.
        var sight:Vector3=a.exit_origin.origin-home
        sight.y=0.
        sight=sight.normalized() if sight.length_squared()>.0001 else Vector3.FORWARD
        var low_back:Vector3=home-sight*9.55+Vector3.UP*0.34
        frame(c,low_back,low_back+sight+Vector3.UP*tan(deg_to_rad(7.49)),22.2)
    if cut=="13Off":
        var along:Vector3=(a.exit_origin.origin-home).normalized()
        along.y=0.
        if along.length()<.05:along=Vector3.FORWARD
        var side:Vector3=along.cross(Vector3.UP).normalized()
        # Set the raised blade beside, not across, the visor. Leave room
        # below it for the release while keeping the same fixed wait mark.
        var eye:Vector3=home+along.normalized()*4.47+side*2.00+Vector3.UP*1.03
        frame(c,eye,home+side*.260-along.normalized()*.015+Vector3.UP*1.03,52.)
    if cut=="13Off" and t<92.17:
        # The shot change is quiet. The first step is OFF camera. Quieter
        # five diminishing rolls stop before the hand lowers.
        var elapsed:=Beats.pace_time(t)-Beats.pace_time(90.667)
        var energy:=S.edge(t,90.667,90.752)*exp(-.864*maxf(0.,elapsed-.18))*(1.-S.edge(t,91.755,92.156))
        c.position+=energy*Vector3(.004*cos(32.73*sec),.013*sin(41.8*sec)+.005*cos(54.*sec),.003*sin(27.8*sec))
        c.rotate_object_local(Vector3.RIGHT,.00133*energy*sin(34.3*sec))
    if t<92.477:
        a._play_keys(Sentry,t-89.,1.-S.edge(t,92.37,92.477))
        _hold_ground(t,a)
        Stops.arm(a.bones)
        a.grip_world=(a.bones.Hand_R as Node3D).to_global(a.GRIP)
    if t>92.299 and t<RUN_CUT:
        # Foot transfer during the final quarter-turn. While the right
        # boot is lifted, do not re-route the lift to the loaded side.
        var loose:Transform3D=a.tool.global_transform
        var local:=actor_time(t)
        var match_pivot:=S.hold(t,92.299,92.36,92.54,92.757)
        var waist:=a.bones.Waist as Node3D
        var y_before:=waist.global_position.y
        var base:Transform3D=a.player.global_transform
        waist.global_position.y=lerpf(y_before,base.origin.y+.842,match_pivot)
        for side:String in ["R","L"]:
            var src:Transform3D=a.return_feet.get(side,a.wait_frame[side]) if a.film_from!=null else a.wait_frame[side]
            var goal:=B.rest_frame(local,side=="L",a.film_from,src)
            goal.origin.y+=S.FLOOR-float(a.sole_offset[side])
            var foot:=a.bones["Foot_"+side] as Node3D
            # The inside heel must clear the opposite toe of D02's large
            # boot. Offset only the middle footfall and the free-foot arc;
            # never slide an already planted contact or alter the return.
            var ground:Basis=a.film_from.actor.basis.orthonormalized() if a.film_from!=null else Basis.IDENTITY
            if side=="L":
                goal.origin+=ground.x*.182*S.hold(t,92.370,92.425,92.477,92.530)
            else:
                goal.origin+=ground*Vector3(-.064,.041,.053)*S.hold(t,92.430,92.451,92.451,92.480)
            var from:Transform3D=foot.global_transform
            var aim:=from.interpolate_with(goal,match_pivot)
            a.rig._solve_v107_standard_foot(foot,aim)
            Stops.leg(a.bones["Thigh_"+side],a.bones["LowerLeg_"+side])
            var low:=a.bones["LowerLeg_"+side] as Node3D
            var flat:=flat_turn(low.global_basis,aim.basis)
            foot.global_basis=aim.basis.orthonormalized().slerp(flat,match_pivot)
            Stops.euler(foot,Stops.ANKLE_MIN,Stops.ANKLE_MAX)
        a.tool.global_transform=loose
    if t<92.378:
        # Override the former relay's automatic release. No pre-emptive
        # downward travel through the closed palm during the rising pose.
        a.grip_world=(a.bones.Hand_R as Node3D).to_global(a.GRIP)
        var attached:Basis=(a.bones.Hand_R as Node3D).global_basis.orthonormalized()
        a.tool.global_transform=Transform3D(attached,a.grip_world-attached*a.BLADE_GRIP)
        a.tracked_grip=a.grip_world
    else:
        # Preserve the deck mark in the actor's *initial* coordinate frame;
        # the return path and the litter do not parent or drag it with them.
        var anchor:=Transform3D.IDENTITY
        if victory:
            anchor=victory.actor
            anchor.origin.y=0.
            anchor.basis=Basis(Vector3.UP,anchor.basis.get_euler().y)
        # R275. The released prop follows the glove only BEFORE release.
        # Capture the hand's last authored position in the fixed opening
        # frame rather than pulling it back when the torso turns.
        var air:=clampf((t-92.378)/.127,0.,1.)
        var late:=S.edge(air,.055,.974)
        # The editor and a real return have different turns here. Use the
        # return's heading at release, not its current heading, so the prop
        # neither pops sideways nor follows the wrist on later frames.
        var free:=Vector3(.538579,.781403,.039342)
        var from:=Basis.from_euler(Vector3(.319886,-.475377,-1.119722))
        if victory and air<1.:
            var key:=S.remap(actor_time(92.378))
            var release:Transform3D=anchor.affine_inverse()*victory.transform_at(key)
            free=release*Vector3(.539852,.781395,.011586)
            from=release.basis*Basis.from_euler(Vector3(.319832,-.423928,-1.119694))
        var deck:=Vector3(1.66,S.FLOOR+HeldGirder.rest_grip_height(a.tool),-.34)
        var spot:=free.lerp(deck,air)
        spot.y=lerpf(free.y,deck.y,air*air)-.148*air*(1.-air)+.012*S.hold(t,92.505,92.516,92.521,92.539)
        var pos:=anchor*spot
        var basis:=anchor.basis*from.slerp(Basis(Vector3.UP,-.205),late)
        a.tool.global_transform=Transform3D(basis,pos-basis*a.BLADE_GRIP)
        a.tracked_grip=pos
        # The editorial cut leaves the prop in the previous space. Keep
        # its world mark, but don't include it on the second stage plate.
        a.tool.visible=t<RUN_CUT
    if t>=Acting.NOTICE_AT and t<RUN_CUT:
        Acting.watch_then_notice(t,a)
    # Use this display-time grip after the snapshot/actor clock has been
    # sampled. Otherwise the earlier guard clock never reaches release.
    if t>=92.30 and t<93.00:
        a._relax_plate(t)
    var world:=Transform3D(Basis(Vector3.UP,PI/2.),FACING+TRAY_SIDE)
    if t<RUN_CUT:return
    var discarded:Transform3D=a.tool.global_transform
    if t<ATTEND:
        _run_take(t,a)
        a.tool.global_transform=discarded
    elif t<Run.JOIN:
        # On the existing handling shot the edited arrival is the source
        # pose. Blend the body into the first reach, not a second approach.
        var mix:=S.edge(t,ATTEND,Run.JOIN)
        var rig_base:Transform3D=a.rig.transform
        var joints:Dictionary={}
        for label:String in ["Waist","Torso","Chest","Neck","Head","Shoulder_R","UpperArm_R","Forearm_R","Hand_R"]:
            joints[label]=a.bones[label].transform
        _run_take(t,a)
        a.rig.transform=a.rig.transform.interpolate_with(rig_base,mix)
        for label:String in joints:
            var bone:Node3D=a.bones[label]
            bone.transform=bone.transform.interpolate_with(joints[label],mix)
    if t<ATTEND:
        cross=_parked_roll_seat()*_load_target(.4).affine_inverse()

        roll_phase=0.
        roll_travel=0.
        rolling_live=false
        binding_tight=false
        base_seated=false
        return
    if t<DOCK_CUT:
        if t>=Recovery.IN and t<START:_recover_board(t,a)
        else:_direct_load(t,a)
        a.tool.global_transform=discarded
        return
    # Straight cut at the first seated catch. Register the whole walking
    # take on the installed tray instead of sliding or turning the cargo.
    var seated:=_parked_roll_seat()*_load_target(.4).affine_inverse()
    var registration:=seated*_loaded_market(world).affine_inverse()
    world=registration*world
    var q:=clampf(t-START,0.,END-START)
    if t<95.73:q=lerpf(.40,1.29,S.edge(t,HOLD_POSE_END,95.73))
    var gap:=registration.basis*CARRIER_GAP
    # Move the torso the final handspan into the waiting frame. Both
    # planted foot pins stay where they were, including across direct seeks.
    var approach:=.087*(1.-S.edge(Beats.pace_time(t),Beats.pace_time(DOCK_CUT),Beats.pace_time(ALIGN_AT)))
    # Short loaded steps keep the recovery heel clear of the bottom rail.
    # Apply one common scale to travel and both world-space foot pins, so
    # the shortened stride still has no backward drift on planted frames.
    var gait:=.82
    var travel:=at("Travel",q)
    travel.z*=gait
    a.player.global_transform=(world*Transform3D(Basis.IDENTITY,travel)).translated(gap-seated.basis.z*approach)
    a.rig.position=Vector3.ZERO
    a._play_keys(Lift,q,1.)
    if t>Acting.WALK_AT:Acting.carry_balance(t,a)
    # Seat the back onto the stationary sockets, then lift vertically.
    # The take's first forward sway waits for clearance under the deck.
    # Correct the pelvis above the same foot marks, not the locked cargo.
    var register:=S.hold(t,ALIGN_AT,DOCK_AT,95.220,95.354)
    if register>0.:
        var proposed:Transform3D=(a.bones.Chest as Node3D).global_transform*DOCK_FROM_CHEST
        a.player.global_position+=(seated.origin-proposed.origin).slide(Vector3.UP)*register
    for side:String in ["L","R"]:
        var foot:=a.bones["Foot_"+side] as Node3D
        var mark:=at("FootPin_"+side,q)
        mark.z=mark.z*gait-.094
        var pin:=world*mark+gap
        pin.y+=S.FLOOR-float(a.sole_offset[side])
        _seat_boot(a,foot,a.bones["Thigh_"+side],a.bones["LowerLeg_"+side],Transform3D(world.basis,pin),S.FLOOR+.0025)
    Stops.arm(a.bones)
    Stops.euler(a.bones.Head,Stops.HEAD_MIN,Stops.HEAD_MAX)
    a.grip_world=(a.bones.Hand_R as Node3D).to_global(a.GRIP)
    cross=seated
    if t>=DOCK_AT:
        # Locked metal faces use one transform from now on, not a
        # separately keyframed prop or an invisible pulling system.
        cross=(a.bones.Chest as Node3D).global_transform*DOCK_FROM_CHEST
    a.partner.global_transform=cross*_load_target(.4)
    a.tool.global_transform=discarded
    binding_tight=true
    base_seated=true
    rolling_live=false
    roll_travel=ROLL_VECTOR.length()
    _set_tread_roll(a,roll_travel)

func present(t:float,a,art)->void:
    black.visible=t>96.661
    black.color=Color(0.,0.,0.,S.edge(t,96.686,96.927))
    # The two original panels are already visible as nearby scrap in this
    # area. Keep their identities, including the dented edges, across the cut.
    carrier.visible=t>=RUN_CUT
    junk_stack.visible=t>=RUN_CUT
    if carrier.visible:
        junk_stack.global_transform=_parked_roll_seat()*_load_target(.4).affine_inverse()
        carrier.global_transform=cross
        var u:=Recovery.phase(t)
        deck_frame.transform=Recovery.panel(Recovery.BED,u)
        upright_frame.transform=Recovery.panel(Recovery.BACK,u)
        # The fixed fittings stay with the boards; the dressed bundle only
        # enters the frame on the binding cut, after the treads are seated.
        lashing.root.visible=t>=94.602
        if lashing.root.visible:lashing.pose(t)
    var torso:=a.bones.Chest as Node3D
    receiver.visible=t>=DOCK_CUT
    receiver.global_transform=torso.global_transform*DOCK_FROM_CHEST
    var lock:=S.edge(t,SEAL_AT-.017,DOCK_AT)
    for i in lock_ticks.size():
        var side:float=-1. if i==0 else 1.
        lock_ticks[i].position.x=side*lerpf(.281,.259,lock)
        lock_ticks[i].scale.y=lerpf(.058,.015,lock)

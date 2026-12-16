## Movie-only afterword. This file owns neither the encounter nor save state.
## Actor time freezes the final encounter pose. The yard, route and grade do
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
const ATTEND:=93.92
const START:=94.44
const END:=97.
const FACING:=Vector3(.65,0.,1.65)
const WEST:=Vector3(-1.,0.,0.)
var carrier:Node3D
var upright_frame:Node3D
var entry_ramp:MeshInstance3D
var roll_travel:float=0.
var roll_phase:float=0.
var frame_locked:=false
var rolling_live:=false
var base_seated:=false
var frame_hand_contact:Vector3=Vector3.ZERO
var cage_guides:Array[Node3D]=[]
var cage_leaves:Array[Node3D]=[]
var guard:Node3D
var guard_pads:Array[Node3D]=[]
var guard_cups:Array[Node3D]=[]
var guard_progress:=0.
var guard_lift:=0.
var guard_yaw:=0.
var cage_locked:=false
var frame_slider:Node3D
var pressure_pad:Node3D
var pressure_stem:MeshInstance3D
# Outer points of D02's three drawn right finger plates in Hand_R space.
const CONTACT_TIPS:=[
    Vector3(.229768,-.013787,.069963),Vector3(.239701,-.023757,.034443),
    Vector3(.247760,-.041423,-.033367)
]
var cage_catch:Node3D
var cage_socket:Node3D
var bolt_phase:=0.
var catch_phase:=0.
const BOLT_TRAVEL:=.083
const BOLT_FROM:=.879
const BOLT_TO:=.904
const CATCH_START:=.905
const CATCH_CLOSE:=.928
var cage_key:=Vector3.ZERO
# The clamp and the camera cut share a key. The tray never gets a
# horizontal "turn" track: the actor walks around it between shots.
const DOCK_CUT:=94.848
const ALIGN_AT:=95.055
const SEAL_AT:=95.159
const CAGE_RAIL_X:=.608
const CAGE_NOSE_Z:=1.246
var tread_stops:Array[MeshInstance3D]=[]
var deck_dogs:Array[MeshInstance3D]=[]
var receiver:Node3D
var latch_parts:Array[Node3D]=[]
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
    if t<=92.29:return S.END
    if t<=92.55:return lerpf(S.END,89.69,(t-92.29)/.26)
    if t<93.92:return lerpf(89.69,93.50,(t-92.55)/1.37)
    return lerpf(93.50,94.15,clampf((t-93.92)/.343,0.,1.))

const CAGE_TUBES := [
    ["roof_middle_L",Vector3(-0.714,1.782,0.254),Vector3(0.053,0.066,0.648),Vector3(0.,0.,0.462),false,2],
    ["roof_tip_L",Vector3(-0.714,1.782,0.302),Vector3(0.038,0.049,0.56),Vector3(0.,0.,0.895),false,9],
    ["elbow_L",Vector3(-0.714,1.727,0.517),Vector3(0.088,0.133,0.103),Vector3(0.,0.,0.895),false,2],
    ["front_head_L",Vector3(-0.714,1.565,0.517),Vector3(0.061,0.376,0.061),Vector3(0.,0.,0.895),false,9],
    ["front_L_stage_1",Vector3(-0.714,1.559,0.517),Vector3(0.05,0.389,0.05),Vector3(0.,-0.299,0.895),true,2],
    ["front_L_stage_2",Vector3(-0.714,1.553,0.517),Vector3(0.041,0.389,0.041),Vector3(0.,-0.598,0.895),true,9],
    ["front_L_stage_3",Vector3(-0.714,1.547,0.517),Vector3(0.033,0.389,0.033),Vector3(0.,-0.897,0.895),true,2],
    ["front_L_stage_4",Vector3(-0.714,1.541,0.517),Vector3(0.026,0.274,0.026),Vector3(0.,-1.196,0.895),true,9],
    ["roof_middle_R",Vector3(0.714,1.782,0.254),Vector3(0.053,0.066,0.648),Vector3(0.,0.,0.462),false,2],
    ["roof_tip_R",Vector3(0.714,1.782,0.302),Vector3(0.038,0.049,0.56),Vector3(0.,0.,0.895),false,9],
    ["elbow_R",Vector3(0.714,1.727,0.517),Vector3(0.088,0.133,0.103),Vector3(0.,0.,0.895),false,2],
    ["front_head_R",Vector3(0.714,1.565,0.517),Vector3(0.061,0.376,0.061),Vector3(0.,0.,0.895),false,9],
    ["front_R_stage_1",Vector3(0.714,1.559,0.517),Vector3(0.05,0.389,0.05),Vector3(0.,-0.299,0.895),true,2],
    ["front_R_stage_2",Vector3(0.714,1.553,0.517),Vector3(0.041,0.389,0.041),Vector3(0.,-0.598,0.895),true,9],
    ["front_R_stage_3",Vector3(0.714,1.547,0.517),Vector3(0.033,0.389,0.033),Vector3(0.,-0.897,0.895),true,2],
    ["front_R_stage_4",Vector3(0.714,1.541,0.517),Vector3(0.026,0.274,0.026),Vector3(0.,-1.196,0.895),true,9],
    ["front_crossmember",Vector3(0.,1.782,0.517),Vector3(1.486,0.066,0.055),Vector3(0.,0.,0.895),false,9],
]
var steel_tubes:Array[MeshInstance3D]=[]

func _build_steel_cage(a)->void:
    var steel:Node3D=a._node("Cage_SteelFrame",upright_frame)
    var deck:Node3D=a._node("Cage_SteelFootPockets",carrier)
    a._box(steel,Vector3(-0.301,1.403,-0.064),Vector3(0.046,0.862,0.052),9).name="rear_riser_L"
    a._box(steel,Vector3(-0.342,0.954,-0.064),Vector3(0.127,0.075,0.054),2).name="rear_splice_L"
    a._box(steel,Vector3(-0.714,1.782,0.19),Vector3(0.06,0.087,0.58),9).name="roof_outer_L"
    a._box(deck,Vector3(-0.689,0.171,1.382),Vector3(0.055,0.054,0.202),9).name="front_skin_L"
    a._box(deck,Vector3(-0.66,0.207,1.429),Vector3(0.108,0.053,0.041),9).name="retainer_reach_L"
    a._box(deck,Vector3(-0.714,0.113,1.412),Vector3(0.07,0.183,0.072),2).name="socket_stem_L"
    a._box(deck,Vector3(-0.654,-0.01,1.351),Vector3(0.135,0.024,0.091),9).name="socket_foot_L"
    a._box(deck,Vector3(-0.696,0.011,1.386),Vector3(0.036,0.045,0.038),2).name="socket_gusset_L"
    a._box(deck,Vector3(-0.714,0.204,1.412),Vector3(0.073,0.016,0.074),2).name="socket_saddle_L"
    a._box(deck,Vector3(-0.748,0.235,1.412),Vector3(0.023,0.063,0.087),9).name="socket_L_width_-1"
    a._box(deck,Vector3(-0.714,0.235,1.378),Vector3(0.043,0.063,0.023),2).name="socket_L_depth_-1"
    a._box(deck,Vector3(-0.68,0.235,1.412),Vector3(0.023,0.063,0.087),9).name="socket_L_width_1"
    a._box(deck,Vector3(-0.714,0.235,1.446),Vector3(0.043,0.063,0.023),2).name="socket_L_depth_1"
    a._box(deck,Vector3(-0.714,0.25,1.46),Vector3(0.036,0.016,0.014),12).name="socket_indicator_L"
    a._box(steel,Vector3(0.301,1.403,-0.064),Vector3(0.046,0.862,0.052),9).name="rear_riser_R"
    a._box(steel,Vector3(0.342,0.954,-0.064),Vector3(0.127,0.075,0.054),2).name="rear_splice_R"
    a._box(steel,Vector3(0.714,1.782,0.19),Vector3(0.06,0.087,0.58),9).name="roof_outer_R"
    a._box(deck,Vector3(0.689,0.171,1.382),Vector3(0.055,0.054,0.202),9).name="front_skin_R"
    a._box(deck,Vector3(0.66,0.207,1.429),Vector3(0.108,0.053,0.041),9).name="retainer_reach_R"
    a._box(deck,Vector3(0.714,0.113,1.412),Vector3(0.07,0.183,0.072),2).name="socket_stem_R"
    a._box(deck,Vector3(0.654,-0.01,1.351),Vector3(0.135,0.024,0.091),9).name="socket_foot_R"
    a._box(deck,Vector3(0.696,0.011,1.386),Vector3(0.036,0.045,0.038),2).name="socket_gusset_R"
    a._box(deck,Vector3(0.714,0.204,1.412),Vector3(0.073,0.016,0.074),2).name="socket_saddle_R"
    a._box(deck,Vector3(0.68,0.235,1.412),Vector3(0.023,0.063,0.087),9).name="socket_R_width_-1"
    a._box(deck,Vector3(0.714,0.235,1.378),Vector3(0.043,0.063,0.023),2).name="socket_R_depth_-1"
    a._box(deck,Vector3(0.748,0.235,1.412),Vector3(0.023,0.063,0.087),9).name="socket_R_width_1"
    a._box(deck,Vector3(0.714,0.235,1.446),Vector3(0.043,0.063,0.023),2).name="socket_R_depth_1"
    a._box(deck,Vector3(0.714,0.25,1.46),Vector3(0.036,0.016,0.014),12).name="socket_indicator_R"
    a._box(steel,Vector3(0.,1.782,-0.064),Vector3(1.5,0.074,0.073),9).name="rear_crossmember"
    a._box(steel,Vector3(-0.518,1.758,-0.064),Vector3(0.061,0.112,0.08),2).name="rear_split_left"
    a._box(steel,Vector3(0.518,1.758,-0.064),Vector3(0.061,0.112,0.08),2).name="rear_split_right"
    for piece:Array in CAGE_TUBES:
        var node:MeshInstance3D=a._box(steel,piece[1],piece[2],piece[5])
        node.name=piece[0]
        steel_tubes.append(node)

func _steel_cage_pose(progress:float)->void:
    var reach:=S.edge(progress,.145,.690)
    var drop:=S.edge(progress,.765,.999)
    for i:int in steel_tubes.size():
        var piece:Array=CAGE_TUBES[i]
        var base:Vector3=piece[1]
        var delta:Vector3=piece[3]
        # The roof rails stay engaged while extending. The front foot stages
        # move down only once centered over the deck cups. Both follow the
        # same authored guard track, including direct seek and rewind.
        var position:=base+delta*Vector3(reach,drop if piece[4] else reach,reach)
        if (piece[0] as String).begins_with("front_") and piece[0]!="front_crossmember":
            # Stow the telescoping legs along the roof until the top rail
            # is past Sera's head. Swing down first, then extend vertically.
            var pivot:=Vector3(position.x,1.695,position.z)
            var fold:=PI*.5*(1.-S.edge(progress,.615,.761))
            steel_tubes[i].basis=Basis(Vector3.RIGHT,fold).scaled_local(piece[2])
            position=pivot+Basis(Vector3.RIGHT,fold)*(position-pivot)
        steel_tubes[i].position=position

func set_up(a)->void:
    carrier=a._node("Scrap_Litter")
    carrier.visible=false
    upright_frame=a._node("Salvage_Socket_Frame",carrier)
    guard=upright_frame
    # A weathered floor grate and a salvaged cabinet door, not a second
    # torso assembly. One L-shaped cradle remains beneath the tread deck.
    for s:float in [-1.,1.]:
        a._box(upright_frame,Vector3(s*.382,.491,-.064),Vector3(.062,1.025,.061),1)
        a._box(carrier,Vector3(s*.382,.002,.511),Vector3(.062,.066,1.094),2)
        a._box(carrier,Vector3(s*.382,.004,.843),Vector3(.067,.074,.141),9)
        a._box(upright_frame,Vector3(s*.382,.809,-.064),Vector3(.069,.125,.067),9)
        a._box(carrier,Vector3(s*.382,.029,.998),Vector3(.063,.064,.061),1)
    for z in [.206,.521,.803]:
        a._box(carrier,Vector3(0.,.031,z),Vector3(.827,.037,.133),2)
    for y in [.091,.447,.775]:
        a._box(upright_frame,Vector3(0.,y,-.055),Vector3(.813,.075,.051),1)
    # Outboard handhold stays with the independent frame, clear of the treads.
    var handle:Node3D=a._node("Frame_Carry_Grip",upright_frame)
    frame_slider=handle
    # Reuse the gripped handle as the sliding foot key. Its lower tongue
    # enters an opening on the upright; a small catch closes behind it.
    cage_socket=a._node("CageBolt_Receiver",carrier)
    cage_socket.position=Vector3(-.371,.657,.123)
    for x:float in [-.034,.034]:
        a._box(cage_socket,Vector3(x,.0,-.025),Vector3(.020,.099,.123),2)
    for y:float in [-.043,.044]:
        a._box(cage_socket,Vector3(.0,y,-.025),Vector3(.070,.018,.123),8)
    a._box(cage_socket,Vector3(.034,.062,-.050),Vector3(.042,.040,.073),9)
    a._box(cage_socket,Vector3(.052,.049,-.054),Vector3(.076,.042,.066),2)
    a._box(cage_socket,Vector3(.067,.0,-.095),Vector3(.082,.102,.047),9)
    var tongue:Node3D=a._node("CageBolt_Tongue",handle)
    a._box(tongue,Vector3(-0.371,0.657,0.249),Vector3(0.034,0.03,0.072),12)
    a._box(tongue,Vector3(-0.371,0.657,0.277),Vector3(0.047,0.049,0.031),9)
    a._box(tongue,Vector3(-0.391,0.657,0.254),Vector3(0.008,0.015,0.04),13)
    a._box(tongue,Vector3(-0.381,0.607,0.267),Vector3(0.022,0.082,0.022),9)
    a._box(tongue,Vector3(-0.396,0.566,0.255),Vector3(0.051,0.018,0.027),9)
    cage_catch=a._node("CageBolt_Catch",cage_socket)
    cage_catch.position=Vector3(.046,.052,.029)
    a._box(cage_catch,Vector3(-.035,-.018,.026),Vector3(.085,.025,.026),12)
    a._box(cage_catch,Vector3(-.071,-.034,.026),Vector3(.026,.052,.031),9)
    _pose_clasp(0.)
    a._box(handle,Vector3(-0.413,0.565,0.107),Vector3(0.028,0.023,0.334),9)
    a._box(handle,Vector3(-0.399,0.565,-0.049),Vector3(0.086,0.027,0.047),8)
    a._box(handle,Vector3(-0.394,0.62,0.241),Vector3(0.02,0.118,0.019),9)
    a._box(handle,Vector3(-0.416,0.679,0.251),Vector3(0.041,0.015,0.02),9)
    var grasp:Node3D=a._node("Guard_GripBar",handle)
    a._box(grasp,Vector3(-0.437,0.689,0.254),Vector3(0.029,0.092,0.031),12)
    # A small spring-loaded heel gives the damaged hand a broad pressure
    # surface. Its stem retracts inside the grip; the arm never scales.
    pressure_pad=a._node("Guard_PressPlate",handle)
    a._box(pressure_pad,Vector3(.009,.0,.0),Vector3(.018,.156,.144),2)
    a._box(pressure_pad,Vector3(.002,.0,.0),Vector3(.004,.132,.122),9)
    pressure_stem=a._box(handle,Vector3(-.467,.667,.254),Vector3(.078,.053,.061),10)
    # A short matching bevel at the open edge. The chassis stays on
    # its tracks rather than following the upper actor's vertical path.
    entry_ramp=a._box(carrier,Vector3(.0,.009,1.119),Vector3(.843,.022,.241),2,Vector3(.264,0.,0.))
    var cage_body:Node3D=a._node("Cage_Rigid_Assembly",upright_frame)
    for side:float in [-1.,1.]:
        var foot:Node3D=a._node("Cage_DropFoot",cage_body)
        foot.position=Vector3(side*.382,.034,-.065)
        guard_pads.append(foot)
        a._box(foot,Vector3(0.,.004,0.),Vector3(.047,.059,.043),9)
        var cup:Node3D=a._node("Cage_DeckCups",carrier)
        cup.position=Vector3(side*.382,.035,-.065)
        guard_cups.append(cup)
        a._box(carrier,Vector3(side*.382,-.006,-.066),Vector3(.117,.020,.125),10)
        for sx:float in [-1.,1.]:
            a._box(cup,Vector3(sx*.041,.005,0.),Vector3(.020,.064,.119),12)
            a._box(cup,Vector3(0.,.005,sx*.049),Vector3(.062,.064,.020),12)
        var guide:Node3D=a._node("Cage_SideGuide",cage_body)
        cage_guides.append(guide)
        a._box(guide,Vector3(side*.473,.350,-.082),Vector3(.245,.060,.048),8)
        a._box(guide,Vector3(side*.567,.350,-.020),Vector3(.043,.058,.131),8)
        a._box(guide,Vector3(side*.578,.356,.035),Vector3(.053,.043,.057),9)
        a._box(guide,Vector3(side*.534,.259,-.090),Vector3(.042,.153,.043),9)
        a._box(guide,Vector3(side*.567,.259,-.067),Vector3(.055,.100,.069),2)
        var leaf:Node3D=a._node("Cage_NoseLeaf",carrier)
        cage_leaves.append(leaf)
        # These low stops are part of the deck, not parts that unfold into the treads.
        a._box(leaf,Vector3(side*.506,.001,1.326),Vector3(.267,.027,.080),9)
        a._box(leaf,Vector3(side*.622,.057,1.340),Vector3(.061,.099,.065),8)
        a._box(leaf,Vector3(side*.625,.121,1.345),Vector3(.059,.033,.063),12)
        a._box(carrier,Vector3(side*.383,-.002,1.116),Vector3(.032,.023,.363),8)
    # This cradle does not use a strap. Stop the track runners at the
    # floor grate with short metal shoulders, leaving the upper shell free.
    for rail:float in [-1.,1.]:
        deck_dogs.append(a._box(carrier,Vector3(rail*.381,.067,.965),Vector3(.086,.074,.139),8))
        for y:float in [.135,.224]:
            tread_stops.append(a._box(carrier,Vector3(rail*.556,y,.840),Vector3(.044,.071,.26),1))
    _build_load_yoke(a)
    _build_steel_cage(a)
    _pose_clasp(0.)
    _pose_cage(0.,0.)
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
# Static colour groups share meshes. Only the two plungers and catches move.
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
        fork.position=Vector3(x,.900,-.150)
        a._box(fork,Vector3(.0,.0,.041),Vector3(.078,.078,.096),10)
        a._box(fork,Vector3(0.,.0,-.009),Vector3(.085,.086,.017),9)
        latch_parts.append(fork)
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

func _seat_boot(a,boot:Node3D,upper:Node3D,lower:Node3D,pin:Transform3D,minimum:float)->void:
    var pts:=_sole_points(boot)
    for i in 10:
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
const FRAME_INSTALLED:=.864
const FRAME_GET:=.698
const FRAME_HANDLE:=Vector3(-.460,.699,.261)
const FRAME_PEDESTAL:=Vector3(-.126,.008,-.266)
const PICK_PALM:=Vector3(.208,.038,-.025)
const HOLD_POSE_END:=95.07
const REST_CRATE:=Vector3(1.500,.0345,1.650)
const REST_YAW:=deg_to_rad(-167.39)
const DOCK_AT:float=95.174
const DOCK_FROM_CHEST:=Transform3D(Basis(Vector3(1.000000119,0.,0.),Vector3(0.,0.897283847,0.441454050),Vector3(0.,-0.441453990,0.897283966)),Vector3(-0.016003573,-1.144251862,0.066232754))
# The hardpoint is designed in the same coordinates as the upright.
# Two shoulder rails leave the central 306 mm free for the damaged pack.
const RAIL_X:=.154
const LATCH_ADVANCE:=.056

func _loaded_market(world:Transform3D)->Transform3D:
    return world*Transform3D(angle("Rack",0.),at("Travel",0.)+at("Rack",0.))

func _load_target(q:float)->Transform3D:
    var nest:=at("Settle",q)
    return Transform3D(angle("Settle",q)*Basis(Vector3.UP,PI),Vector3(0.,.079+SEAT_LIP,.549)+nest)

func _grasp_crate(a,target:Vector3,weight:float)->void:
    if weight<=0.:return
    var up:Node3D=a.bones.UpperArm_R
    var fore:Node3D=a.bones.Forearm_R
    var hand:Node3D=a.bones.Hand_R
    var aim_u:=up.quaternion
    var aim_f:=fore.quaternion
    var aim_h:=hand.quaternion
    var out:=hand.global_basis.orthonormalized()
    var pole:=Vector3(.05,-1.,.31)
    var across:Vector3=(target-up.global_position).slide(Vector3.UP).normalized()
    var forward:Vector3=(across+Vector3.DOWN*.12).normalized()
    var upward:Vector3=Vector3.UP.slide(forward).normalized()
    var ceiling:=Basis(forward,upward,forward.cross(upward))
    # Iterate the palm-to-wrist offset across the real link lengths.
    # HOLD only influences the shown grip; no return to a raised weapon pose.
    for i in 4:
        var endpoint:=target-out*PICK_PALM
        a._wrist(endpoint,ceiling,pole,1.,.13)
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

func _ready_ground_frame(progress:float)->Transform3D:
    # Lift clear of the two fixed stops before crossing their rear edge.
    var lift:=S.hold(progress,.025,.205,.765,.999)
    var slide:=S.edge(progress,.225,.745)
    var yaw:=lerpf(.045,0.,S.edge(progress,.32,.73))
    return Transform3D(Basis(Vector3.UP,yaw),FRAME_PEDESTAL*(1.-slide)+Vector3.UP*.105*lift)

func _pose_clasp(q:float)->void:
    bolt_phase=S.edge(q,BOLT_FROM,BOLT_TO)
    catch_phase=S.edge(q,CATCH_START,CATCH_CLOSE)
    frame_slider.position.z=-BOLT_TRAVEL*bolt_phase
    cage_catch.rotation.z=lerpf(-.64,0.,catch_phase)

func _pose_cage(progress:float,q:float)->void:
    guard_progress=progress
    upright_frame.transform=_ready_ground_frame(progress)
    _steel_cage_pose(progress)
    guard_lift=upright_frame.position.y
    guard_yaw=upright_frame.rotation.y
    cage_key=Vector3(progress,1./(1.+guard_lift),catch_phase)
    cage_locked=progress>.99995 and catch_phase>.99995 and q>=CATCH_CLOSE

func _grip_buffer(t:float,a)->void:
    var edge:=.089
    if t>=DOCK_CUT:
        # The spring returns after the hand leaves the locked cage.
        edge=lerpf(.047,.089,S.edge(t,DOCK_CUT,DOCK_CUT+.082))
    elif t>=ATTEND+.65:
        var held:=cross*upright_frame.transform*frame_slider.transform
        var palm:Transform3D=held.affine_inverse()*(a.bones.Hand_R as Node3D).global_transform
        for point:Vector3 in CONTACT_TIPS:
            edge=minf(edge,-.437-(palm*point).x-.002)
        edge=maxf(.012,edge)
    pressure_pad.position=Vector3(-.437-edge,.667,.254)
    pressure_stem.position.x=-.429-.5*edge
    pressure_stem.scale.x=edge

func _direct_load(t:float,a)->void:
    var q:=clampf(t-ATTEND,0.,PUT_DOWN.length)
    # Plant for the last push until the latch clicks and the camera cuts.
    var supported:=minf(q,.824)
    var path:=PUT_DOWN.position_track_interpolate(0,supported)
    # Make room for the damaged track. Keep the palm target in world
    # coordinates; move the pelvis and the step lane, not the partner.
    var sidestep:=.162
    path.x-=sidestep
    var pose_key:=PUT_DOWN.position_track_interpolate(1,supported)
    var load_key:=PUT_DOWN.position_track_interpolate(4,q)
    var hand_key:=PUT_DOWN.position_track_interpolate(5,q)
    # Contact first. The upright with its two enclosing cheeks then travels as one piece.
    var mounted:=S.edge(q,.713,.875)
    _pose_clasp(q)
    _pose_cage(mounted,q)

    var seat:=_parked_roll_seat()
    cross=seat*_load_target(.4).affine_inverse()
    var old:Transform3D=a.partner.global_transform
    # This is the same travel value driving both the visible translation
    # and the tread phase. Before the palm settles and after the stop it
    # is exactly constant; it is not a self-powered gait.
    var u:=clampf(load_key.x,0.,1.)
    var rise:=ROLL_DIP*S.edge(u,.205,.614)+.043*S.hold(u,.271,.531,.748,.974)
    var onto:=REST_CRATE+ROLL_VECTOR*u+Vector3.UP*rise
    var housing:=Basis(Vector3.UP,REST_YAW)*Basis(Vector3.BACK,-.069*(1.-S.edge(u,.34,.94)))*Basis(Vector3.RIGHT,-.086*S.hold(u,.37,.53,.73,.94))
    var grounded:=Transform3D(housing,onto)
    a.partner.global_transform=old.interpolate_with(grounded.interpolate_with(seat,S.edge(q,.632,.653)),S.edge(q,.027,.076))
    roll_travel=ROLL_VECTOR.length()*u
    rolling_live=u>.00001 and u<.99999
    base_seated=q>=.653
    frame_locked=guard_progress>.99995
    frame_hand_contact=cross*upright_frame.transform*(FRAME_HANDLE+frame_slider.position)
    var old_root:Transform3D=a.player.global_transform
    var carried:=S.edge(q,.916,1.128)
    var task:=S.hold(q,.06,.238,.69,.947)
    var heave:=S.hold(q,.698,.729,.758,.793)
    var lowering:=S.hold(q,.826,.853,.886,.927)
    a.player.global_transform=old_root.interpolate_with(Transform3D(Basis(Vector3.UP,deg_to_rad(pose_key.x)),path),S.edge(q,.006,.078))
    a.rig.position=a.rig.position.lerp(Vector3.ZERO,S.edge(q,.02,.15))
    a._play_keys(Lift,.4,carried)
    var waist:Node3D=a.bones.Waist
    waist.global_position.y=lerpf(waist.global_position.y,pose_key.y,S.hold(q,.012,.083,1.105,1.15))-.023*heave-.014*lowering
    # Sink under the weight before bringing the bar to its full height.
    # The hips, not an extended arm link, close the last few centimetres.
    var touch:=.050*S.hold(q,.117,.225,.633,.684)
    touch+=S.edge(q,.621,.703)*(.082-.069*S.hold(q,.734,.771,.835,.876))
    waist.global_position.y-=touch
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
    if q>=FRAME_GET:gaze=frame_hand_contact-head.global_position
    if gaze.length_squared()>.04:
        var sight:=Basis.looking_at(gaze,Vector3.UP)
        head.global_basis=head.global_basis.orthonormalized().slerp(sight,.58*S.hold(q,.04,.165,.846,.977))
        Stops.euler(head,Stops.HEAD_MIN,Stops.HEAD_MAX)
    for side:String in ["R","L"]:
        var boot:=a.bones["Foot_"+side] as Node3D
        var pin:=PUT_DOWN.position_track_interpolate(2 if side=="R" else 3,q)
        pin.x-=sidestep
        if side=="L":
            pin+=Vector3(-.132,.035,-.134)*S.hold(q,.957,1.007,1.065,1.144)
        else:
            pin+=cross.basis*Vector3(-.105,0.,.012)*S.hold(q,.674,.765,.946,1.035)
        pin.y+=S.FLOOR-float(a.sole_offset[side])
        var yaw:=deg_to_rad(-97. if side=="R" else -114.)
        yaw=lerpf(yaw,deg_to_rad(-270.),S.edge(q,.929,1.155))
        var key:=Transform3D(Basis(Vector3.UP,yaw),pin)
        _seat_boot(a,boot,a.bones["Thigh_"+side],a.bones["LowerLeg_"+side],boot.global_transform.interpolate_with(key,S.edge(q,.0,.068)),S.FLOOR+.0046)
    var actual:Vector3=a.partner.global_transform*ROLL_GRIP
    var press:=actual+Vector3(-.021,-.035,.016)
    var carry_handle:=frame_hand_contact+Vector3(-.004,.006,.006)
    if q<=.631:
        var offset:=Vector3(-.070,-.022,.050)*(1.-hand_key.y)
        _grasp_crate(a,press+offset,hand_key.x)
    elif q<FRAME_GET:
        var rest:=press+Vector3(-.207,.022,-.052)
        var out:=press.lerp(rest,S.edge(q,.631,.667))
        _grasp_crate(a,out.lerp(carry_handle,S.edge(q,.657,FRAME_GET)),1.)
    else:
        var clear:=carry_handle+Vector3(-.212,.057,-.097)
        var depart:=S.edge(q,.927,.953)
        _grasp_crate(a,carry_handle.lerp(clear,depart),1.-S.edge(q,.945,.972))
    _set_tread_roll(a,roll_travel)

func pose(t:float,a,c:Camera3D,cut:String)->void:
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
        var eye:Vector3=home+along.normalized()*3.13+side*4.02+Vector3.UP*1.008
        frame(c,eye,home+side*.135+along.normalized()*.114+Vector3.UP*1.041,35.6)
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
    if t>92.299 and t<92.773:
        # Foot transfer during the final quarter-turn. While the right
        # boot is lifted, do not re-route the lift to the loaded side.
        var loose:Transform3D=a.tool.global_transform
        var local:=actor_time(t)
        var match_pivot:=S.hold(t,92.299,92.36,92.54,92.757)
        var waist:=a.bones.Waist as Node3D
        var y_before:=waist.global_position.y
        var base:Transform3D=a.player.global_transform
        var travel:=B.span(local,a.film_from)
        var metres:float=a.film_from.movement(local).x if a.film_from!=null else B.pairing(local).x
        waist.global_position.y=lerpf(y_before,base.origin.y+.842,match_pivot)
        for side:String in ["R","L"]:
            var src:Transform3D=a.return_feet.get(side,a.wait_frame[side]) if a.film_from!=null else a.wait_frame[side]
            var goal:=B.foot_frame(travel,metres,side=="L",a.film_from,src) if not travel.is_empty() else B.rest_frame(local,side=="L",a.film_from,src)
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
        if a.film_from!=null:anchor=a.film_from.actor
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
        if a.film_from!=null and air<1.:
            var key:=S.remap(actor_time(92.378))
            var release:Transform3D=anchor.affine_inverse()*a.film_from.transform_at(key,0.)
            free=release*Vector3(.539852,.781395,.011586)
            from=release.basis*Basis.from_euler(Vector3(.319832,-.423928,-1.119694))
        var deck:=Vector3(1.66,S.FLOOR+.065,-.34)
        var spot:=free.lerp(deck,air)
        spot.y=lerpf(free.y,deck.y,air*air)-.148*air*(1.-air)+.012*S.hold(t,92.505,92.516,92.521,92.539)
        var pos:=anchor*spot
        var basis:=anchor.basis*from.slerp(Basis(Vector3.UP,-.205),late)
        a.tool.global_transform=Transform3D(basis,pos-basis*a.BLADE_GRIP)
        a.tracked_grip=pos
    if t>92.158 and t<START:
        # Let the line of sight go first; the hand loosens as the head
        # passes the shoulder. Track the partner, not the moving wrist.
        var head:=a.bones.Head as Node3D
        var neck:=a.bones.Neck as Node3D
        var glance:Vector3=a.partner.global_position+Vector3(0.,.566,.127)-head.global_position
        if glance.length_squared()>.04:
            var temp:=head.global_basis.orthonormalized()
            var urge:=S.edge(t,92.158,92.363)
            var tie:=S.hold(t,92.184,92.36,92.541,92.71)
            neck.rotation_degrees.y-=23.5*tie
            neck.rotation_degrees.x=lerpf(neck.rotation_degrees.x,-13.,tie)
            var toward:=Basis.looking_at(glance,Vector3.UP)
            # Share the continuing turn through the neck. Without this,
            # a pitched base forced the visor into the local roll stop.
            var look_basis:=Basis.from_euler(Vector3(toward.get_euler().x-.224,toward.get_euler().y,0.))
            neck.global_basis=neck.global_basis.orthonormalized().slerp(look_basis,.49*S.hold(t,92.514,92.666,93.854,94.273))
            var horizontal:=temp.z.signed_angle_to(toward.z,Vector3.UP)
            var sought:=-clampf(absf(horizontal),0.,deg_to_rad(77.)*urge)
            var yaw:=temp.get_euler().y+sought
            var target:=Basis.from_euler(Vector3(lerpf(0.,toward.get_euler().x,urge),yaw,0.))
            head.global_basis=target.slerp(toward,S.edge(t,92.392,92.590))
            Stops.euler(head,Stops.HEAD_MIN,Stops.HEAD_MAX)
    var world:=Transform3D(Basis(Vector3.UP,PI/2.),FACING+TRAY_SIDE)
    if t<92.55:return
    # Set the last returning toe outside the motionless R2. The first
    # loaded stance inherits this mark instead of kicking through a tread.
    if t>=93.592 and t<ATTEND+.078:
        var clearance:=.162*S.edge(t,93.592,93.805)
        var left:Node3D=a.bones.Foot_L
        var pin:=left.global_transform
        pin.origin.x-=clearance
        var held:Transform3D=a.tool.global_transform
        var right:Node3D=a.bones.Foot_R
        var pin_r:=right.global_transform
        a.player.global_position.x-=.162*S.edge(t,93.65,ATTEND)
        _seat_boot(a,left,a.bones.Thigh_L,a.bones.LowerLeg_L,pin,S.FLOOR+.003)
        _seat_boot(a,right,a.bones.Thigh_R,a.bones.LowerLeg_R,pin_r,S.FLOOR+.003)
        a.tool.global_transform=held
    if t<ATTEND:
        cross=_parked_roll_seat()*_load_target(.4).affine_inverse()
        _pose_clasp(0.)
        _pose_cage(0.,0.)
        roll_phase=0.
        roll_travel=0.
        rolling_live=false
        frame_locked=false
        base_seated=false
        return
    var discarded:Transform3D=a.tool.global_transform
    if t<DOCK_CUT:
        _direct_load(t,a)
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
    _pose_clasp(1.22)
    _pose_cage(1.,1.22)
    frame_locked=true
    base_seated=true
    rolling_live=false
    roll_travel=ROLL_VECTOR.length()
    _set_tread_roll(a,roll_travel)

func present(t:float,a,art)->void:
    black.visible=t>96.661
    black.color=Color(0.,0.,0.,S.edge(t,96.686,96.927))
    # An editorial insert introduces the recovered deck under the treads.
    # It is not scenery on the walk back: that would put its tall frame
    # through the returning actor and the plate through the fallen partner.
    carrier.visible=t>=94.44
    for stop:MeshInstance3D in tread_stops:stop.visible=base_seated
    for dog:MeshInstance3D in deck_dogs:
        dog.position.y=lerpf(.007,.067,S.edge(t,94.556,94.598))
    if carrier.visible:
        carrier.global_transform=cross
        _grip_buffer(t,a)
        frame_hand_contact=pressure_pad.global_position
    var torso:=a.bones.Chest as Node3D
    receiver.visible=t>=DOCK_CUT
    receiver.global_transform=torso.global_transform*DOCK_FROM_CHEST
    var bite:=S.edge(t,ALIGN_AT,SEAL_AT)
    var lock:=S.edge(t,SEAL_AT-.017,DOCK_AT)
    for i in latch_parts.size():
        var fork:Node3D=latch_parts[i]
        var side:float=-1. if i==0 else 1.
        fork.position.z=-.150-LATCH_ADVANCE*bite
        lock_ticks[i].position.x=side*lerpf(.281,.259,lock)
        lock_ticks[i].scale.y=lerpf(.058,.015,lock)

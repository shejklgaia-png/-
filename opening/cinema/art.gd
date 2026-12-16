## Time-addressable practicals. Scenery and cast stay in world coordinates;
## no particle simulation needs to catch up after an arbitrary edit seek.
extends Node3D
const Pursuit=preload("res://opening/cinema/chase_motion.gd")
const Beats = preload("res://opening/cinema/story_beats.gd")
const B = preload("res://opening/cinema/blocking.gd")
const S = preload("res://opening/cinema/score.gd")
const PALETTE := ["243341","3b5058","5b686b","ac7542","de9b49","fff0b4","97c4c7","ea532c"]
const LightPass = preload("res://opening/cinema/light_pass.gd")
const Edges = preload("res://scripts/sera_view_edges.gd")
var cast
const TrackWork=preload("res://opening/cinema/field_repair.gd")
var field_repair=TrackWork.new()
var loose_stock:Node3D
var first_trim:Node3D
var cylinders:Array[MeshInstance3D]=[]
var live_diode:Array[MeshInstance3D]=[]
var pursuit_stage=preload("res://opening/cinema/chase_stage.gd").new()
var grade:=LightPass.new()
var held_girder:=preload("res://opening/cinema/held_girder.gd").new()
const MiddleTone=preload("res://opening/cinema/middle_shot_tone.gd")
var arrival_photo=preload("res://opening/cinema/arrival_photography.gd").new()
var env: Environment
var key: DirectionalLight3D
var world: WorldEnvironment
var mats := []
var pieces: Node3D
var slate: Node3D
var shack: Node3D
var refuge: Node3D
var posts:Array[Node3D]=[]
var steel_feet:Array[Node3D]=[]
var ribs:Array[Node3D]=[]
var tin:Array[Node3D]=[]
var adjacent_tin:Array[Node3D]=[]
var shards:Array[Node3D]=[]
var canopy: Node3D
var wreck: Node3D
var rail: Node3D
var spool: Node3D
var dropped: Node3D
var sorter_strip:MeshInstance3D
var drum_nodes:Array[Node3D]=[]
var wear_bands:Array[Node3D]=[]
var scan_bin:Node3D
var roof_seat:Node3D
var roof_left_stock:Node3D
var roof_right_stock:Node3D
var tread_clip:Node3D
var raw_slot:Node3D
var back_plate_bead:Node3D
var case_a:Node3D
var case_b:Node3D
var arc_pin:Node3D
const COLLAR:=.173
var supply: Node3D
var case_handles:Array[Node3D]=[]
var flap:Node3D
var patch_amber:Node3D
const Aperture = preload("res://opening/cinema/d02_aperture.gd")
var shin_edit:=Aperture.new()
var sleeve_parts:Array[MeshInstance3D]=[]
var flash_mark:Node3D
var scar_shin:Node3D
var fine_mount:Node3D
var pad_tips:Array[Node3D]=[]
var lead_stripes:Array[MeshInstance3D]=[]
var harness:Array[MeshInstance3D]=[]
var offcut:Node3D
var case_hooks:Node3D
var bad_air:Array[MeshInstance3D]=[]
var loose_arc:Array[MeshInstance3D]=[]
var spindle: Node3D
var bent: Node3D
var lamp: OmniLight3D
var beacon: OmniLight3D
var tread_bounce: OmniLight3D
var shadows := []
var contact_shade:StandardMaterial3D
var partner_shade:StandardMaterial3D
const MARK_IN := [Vector3(1.36,.005,1.),Vector3(1.42,.005,1.36),Vector3(5.65,.005,6.52)]
# Match diameter, thickness, colour and altitude of main.gd PlayerFloorMark
# and OpeningBattle.RecoveryGroundMark before their same-frame exchange.
const MARK_OUT := [Vector3(1.38,.014,1.38),Vector3(1.42,.005,1.36),Vector3(5.658,.014,6.5688)]
var sparks := []
var ignition:Node3D
var throats:Array[Node3D]=[]
var flares:Array[Node3D]=[]
var jets:Array[Node3D]=[]
var jet_inks:Array[ShaderMaterial]=[]
var restart_smoke:Array[MeshInstance3D]=[]
var spatters:Array[MeshInstance3D]=[]
var pilot_light:OmniLight3D
const FilmJet=preload("res://scripts/back_thruster_fx.gd")
const MISFIRES:=[72.313,72.401,72.467,72.516]
var scanning: Node3D
var bands := []
var strip: MeshInstance3D
var sweep: MeshInstance3D
var welder: Node3D
var nozzle: Node3D
var tip_contact:MeshInstance3D
var tip_shade:StandardMaterial3D
var weld_light: OmniLight3D
var weld_point:=Vector3.ZERO
var tack_wire:MeshInstance3D
var tack_arc:MeshInstance3D
var welding:=false

var haze := []
var marks := []
var verge: Node3D
var foreground: Node3D
var shard: Node3D
var hub_paint: Node3D
var rig_shade: MeshInstance3D
var work_shade: MeshInstance3D
var _unit: BoxMesh
var _disc: CylinderMesh
var _owned_env := false
var _owned_key := false
var _opaque_props := true

func _node(label: String,parent: Node3D = null) -> Node3D:
    var p := Node3D.new()
    p.name = label
    if parent: parent.add_child(p)
    else: pieces.add_child(p)
    return p

func _surface(c: Color, unlit: bool=false, alpha: bool=false) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = c
    m.roughness = .69
    m.metallic = .22
    if unlit: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    if alpha:
        m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        m.cull_mode = BaseMaterial3D.CULL_DISABLED
    return m

func _mesh(node: Node3D,shape: Mesh,p: Vector3,size: Vector3,material: Material) -> MeshInstance3D:
    var mesh := MeshInstance3D.new()
    mesh.mesh = shape
    mesh.material_override = material
    mesh.set_meta("FX_NO_OUTLINE",true)
    if _opaque_props:
        mesh.set_meta("sera_outline_occluder_only",true)
        mesh.set_meta("sera_cinema_rigid_id",true)
    mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.add_child(mesh)
    mesh.position = p
    mesh.scale = size
    return mesh

func _box(node: Node3D,p: Vector3,size: Vector3,color: int,angle: Vector3=Vector3.ZERO) -> MeshInstance3D:
    var m := _mesh(node,_unit,p,size,mats[color])
    m.rotation = angle
    return m

func _disc_at(node: Node3D,p: Vector3,size: Vector3,color: int) -> MeshInstance3D:
    return _mesh(node,_disc,p,size,mats[color])

func _bar(mesh: MeshInstance3D,a: Vector3,b: Vector3,r: float) -> void:
    var delta := b-a
    var length := delta.length()
    if length < .001: mesh.visible = false; return
    mesh.visible = true
    var up := Vector3.RIGHT if absf(delta.normalized().y)>.99 else Vector3.UP
    mesh.global_transform = Transform3D(Basis.looking_at(delta,up).scaled_local(Vector3(r,r,length)),(a+b)*.5)

func _lighting(options: Dictionary) -> void:
    world = options.get("environment") as WorldEnvironment
    key = options.get("sun") as DirectionalLight3D
    if world == null:
        world = WorldEnvironment.new()
        world.name = "DustSky"
        add_child(world)
        _owned_env = true
        env = Environment.new()
        var sky := Sky.new()
        var sky_material := ProceduralSkyMaterial.new()
        sky_material.sky_top_color = Color("405469")
        sky_material.sky_horizon_color = Color("f1cf9c")
        sky_material.ground_bottom_color = Color("4f555c")
        sky_material.ground_horizon_color = Color("ccac87")
        sky_material.sky_curve = .35
        sky_material.sun_angle_max = 5.0
        sky.sky_material = sky_material
        env.sky = sky
        env.background_mode = Environment.BG_SKY
        env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
        env.ambient_light_color = Color("b6c9d6")
        env.ambient_light_energy = .67
        env.fog_enabled = true
        env.fog_density = .011
        env.fog_light_color = Color("b1aa96")
        env.fog_sky_affect = .48
        world.environment=env
    else: env=world.environment
    if key == null:
        key=DirectionalLight3D.new()
        key.name="YardKey"
        key.rotation_degrees=Vector3(-38.,-39.,-5.)
        key.light_color = Color("ffe6c5")
        key.light_energy = 1.39
        key.shadow_enabled = false
        # The very first rendered frame can be the battle checkpoint.
        # Enter the tree in the final orientation rather than the identity.
        add_child(key)
        key.force_update_transform()
        key.reset_physics_interpolation()
        _owned_key=true
    lamp=OmniLight3D.new()
    lamp.name="WorkLight"
    pieces.add_child(lamp)
    lamp.position=Vector3(-.68,1.68,-11.91)
    lamp.omni_range=3.7
    lamp.light_color=Color("ff9f4d")
    beacon=OmniLight3D.new()
    beacon.name="ProcessingLight"
    pieces.add_child(beacon)
    beacon.light_color=Color("ff5e24")
    beacon.omni_range=6.7
    # Fixed bounce on the near gravel and dark belt, not a second key on
    # the yard or a spotlight travelling with the camera.
    tread_bounce=OmniLight3D.new()
    tread_bounce.name="TreadShotBounce"
    pieces.add_child(tread_bounce)
    tread_bounce.position=Vector3(2.61,.74,.88)
    tread_bounce.omni_range=2.15
    tread_bounce.omni_attenuation=1.32
    tread_bounce.light_color=Color("bccddf")
    tread_bounce.light_specular=.08
    tread_bounce.light_energy=.64
    tread_bounce.visible=false

func _station() -> void:
    # One and the same standing set, including its deformed end pose.
    shack=_node("Shelter")
    shack.position=Vector3(-.62,0,-10.92)
    _roof()
    # A torn steel cover carries her hips, both shoes rest on the slab.
    roof_seat=_node("ScrapSeat",shack)
    roof_seat.position=Vector3(-.82,0.,-.077)
    _box(roof_seat,Vector3(0.,.001,0.),Vector3(.669,.074,.514),3,Vector3(0.,.069,0.))
    _box(roof_seat,Vector3(0.,.014,0.),Vector3(.630,.057,.491),1)
    # Rejected drive casing beside the eave. The whole knee silhouette is clear.
    scan_bin=_node("SpentCoils",shack)
    scan_bin.position=Vector3(3.19,0.,-1.641)
    _box(scan_bin,Vector3(-.049,.055,.04),Vector3(.643,.113,.51),0,Vector3(0,.211,0))
    _box(scan_bin,Vector3(0,.273,0),Vector3(.438,.353,.381),3,Vector3(-.065,.092,-.165))
    _box(scan_bin,Vector3(.032,.454,.018),Vector3(.392,.043,.349),0,Vector3(-.065,.092,-.165))
    _box(scan_bin,Vector3(-.164,.528,.078),Vector3(.465,.045,.391),2,Vector3(.09,.189,-.995))
    _box(scan_bin,Vector3(.265,.229,.051),Vector3(.148,.383,.312),8,Vector3(.076,.283,-.289))
    for j in 4:
        _box(scan_bin,Vector3(.012+.009*j,.374-.069*j,-.192),Vector3(.265,.038,.036),0,Vector3(-.091,.14,-.16))
    for i in 3:
        var p:=Vector3(-.025+.063*i,.355,.11-.078*i)
        var crimp:=Vector3(.049+.033*i,.648-.052*i,.106-.141*i)
        var snap:=Vector3(.253+.153*i,.733-.078*i,.005-.072*i)
        _pipe(scan_bin,p,crimp,.056,0)
        _pipe(scan_bin,crimp,snap,.052,3 if i==1 else 8)
        _pipe(scan_bin,snap,snap+Vector3(.036,-.038,-.013),.027,2)
    _box(scan_bin,Vector3(-.274,.128,-.163),Vector3(.351,.053,.35),3,Vector3(.637,.164,.024))
    _box(scan_bin,Vector3(.319,.037,-.242),Vector3(.271,.042,.155),2,Vector3(.077,-.305,-.046))
    roof_left_stock=_node("LeftStock",shack)
    roof_left_stock.position=Vector3(-1.95,0.,-.62)
    for i in 5:
        _disc_at(roof_left_stock,Vector3(0.,.053+i*.136,0.),Vector3(.6,.12,.6),i%3)
    roof_right_stock=_node("RightStock",shack)
    roof_right_stock.position=Vector3(2.024,0.,-.46)
    _box(roof_right_stock,Vector3(0.,.41,0.),Vector3(.6,.84,.8),1)
    for i in 3:
        _box(roof_right_stock,Vector3(0.,.77-i*.245,-.42),Vector3(.48,.16,.049),0)
        _box(roof_right_stock,Vector3(-.14,.79-i*.245,-.45),Vector3(.12,.039,.027),5)
    for i in 3:
        var bin_ring:=_disc_at(roof_right_stock,Vector3(.30,.23+.16*i,.55),Vector3(.57,.157,.58),i+1)
        bin_ring.rotation.z=.07*i
    for moving in [roof_seat,scan_bin,roof_left_stock,roof_right_stock]:_batch_practicals(moving)
    _salvage_bin()

func _pipe(root:Node3D,p:Vector3,q:Vector3,width:float,tone:int)->void:
    var arm:Vector3=q-p
    var sleeve:=_disc_at(root,(p+q)*.5,Vector3(width,arm.length(),width),tone)
    sleeve.quaternion=Quaternion(Vector3.UP,arm.normalized())

func _salvage_bin()->void:
    supply=_node("CarrierBox")
    _box(supply,Vector3(0,.026,0),Vector3(.602,.044,.373),0)
    for side:float in [-1.,1.]:
        _box(supply,Vector3(.288*side,.183,0.),Vector3(.022,.311,.36),1)
        _box(supply,Vector3(.302*side,.17,.055),Vector3(.012,.181,.182),8)
        _box(supply,Vector3(.308*side,.147,-.096),Vector3(.008,.156,.148),2)
        _box(supply,Vector3(.314*side,.247,.032),Vector3(.011,.033,.252),10,Vector3(-.073,0,0))
        _box(supply,Vector3(.291*side,.343,0.),Vector3(.034,.023,.374),0)
        _box(supply,Vector3(0,.18,.176*side),Vector3(.562,.29,.021),1)
        _box(supply,Vector3(-.119,.178,.188*side),Vector3(.322,.261,.009),13,Vector3(0.,0.,.028))
        _box(supply,Vector3(.145,.13,.191*side),Vector3(.225,.196,.012),2)
        _box(supply,Vector3(.002,.209,.194*side),Vector3(.112,.125,.012),14,Vector3(0.,0.,.155))
        for h:float in [.049,.322]:
            _box(supply,Vector3(0,h,.193*side),Vector3(.604,.026,.027),0)
        for j:float in [-.254,.058,.242]:
            _box(supply,Vector3(j,.181,.201*side),Vector3(.021,.308,.019),8 if j>0 else 2)
            for y:float in [.081,.219,.292]:
                var stud:=_disc_at(supply,Vector3(j,y,.215*side),Vector3(.016,.011,.016),10)
                stud.rotation.x=PI/2
        for j in 6:
            _box(supply,Vector3(-.207+.015*j,.102+.016*(j%3),.197*side),Vector3(.022,.013,.004),12,Vector3(0,0,.164))
        _box(supply,Vector3(side*.226,.009,0.),Vector3(.058,.018,.352),1)
    for side:float in [-1.,1.]:
        var beyond:=Vector3(.343*side,.396418,.193)
        _pipe(supply,Vector3(side*.296,.347,.165),beyond,.029,10)
        _pipe(supply,Vector3(.301*side,.165,.157),Vector3(.343*side,.165,.193),.024,2)
        var ear:=_node("SideGrip",supply)
        case_handles.append(ear)
        ear.position=beyond
        _pipe(ear,Vector3.ZERO,Vector3(side*.211,0.,0.),.034,4)
        _pipe(ear,Vector3(side*.006,0.,0.),Vector3(side*.184,0.,0.),.095,2)
        _pipe(ear,Vector3(side*.211,0.,0.),Vector3(side*.211,-.248418,-.003),.024,13)
        _pipe(ear,Vector3(side*.211,-.248418,-.003),Vector3(0.,-.231418,0.),.024,2)
        _batch_practicals(ear)
    flap=_node("ServiceLip")
    _box(flap,Vector3(.073,.338,.148),Vector3(.312,.026,.292),1)
    _box(flap,Vector3(-.077,.340,.148),Vector3(.014,.035,.292),8)
    _box(flap,Vector3(-.011,.354,.069),Vector3(.136,.025,.023),2)
    _box(flap,Vector3(.125,.314,-.078),Vector3(.042,.043,.245),8)
    _batch_practicals(flap)
    # Lip for the distinct second facing: still visible after removing the first.
    for j:float in [-.053,.053]:
        _box(supply,Vector3(.172+.49*j,.354,.101-.81*j),Vector3(.031,.152,.029),2,Vector3(0.,1.08,0.))
        _box(supply,Vector3(.171+.49*j,.424,.102-.81*j),Vector3(.035,.017,.04),3,Vector3(0.,1.08,0.))
    for j in 4:
        var mount:=Vector3(-.222+.097*j,.149,-.103)
        var p:=mount+Vector3(-.104+.032*j,.272+.056*((j+1)%3),-.031)
        _pipe(supply,mount,p,.035+.01*(j%2),2 if j<2 else 9)
        _pipe(supply,p,p+(p-mount).normalized()*.004,.027+.009*(j%2),0)
    _box(supply,Vector3(-.196,.245,.036),Vector3(.068,.319,.152),2,Vector3(.13,.11,.18))
    _box(supply,Vector3(-.196,.347,.04),Vector3(.072,.038,.157),8,Vector3(.13,.11,.18))
    _box(supply,Vector3(.16,.298,-.084),Vector3(.179,.222,.105),12,Vector3(-.15,.03,-.18))
    _box(supply,Vector3(.149,.315,-.082),Vector3(.191,.04,.121),8,Vector3(-.15,.03,-.18))
    # Crooked loop and bright cut end, not another usable plate.
    var p:=Vector3(-.082,.227,-.105)
    for j in 8:
        var a:=PI*(j/7.)
        var q:=Vector3(-.173+.073*cos(a),.351+.092*sin(a),-.09+.023*sin(a))
        _pipe(supply,p,q,.024,0 if j!=5 else 10)
        p=q
    _pipe(supply,p,Vector3(-.229,.281,-.09),.021,8)
    # Two passive, open steel hooks on the chassis mate with the same
    # welded crossbars on the carrier. No cable or active latch is added.
    case_hooks=_node("Carrier_OpenHooks")
    var mount:=Beats.case_mount()
    for side:float in [-1.,1.]:
        var catch:=Vector3(.210*side,.236,Beats.CASE_HOOK_INLET)
        var joint:=mount*catch
        for end:float in [-1.,1.]:
            _pipe(supply,catch+Vector3(.041*end,0.,-.039),catch+Vector3(.041*end,0.,0.),.022,2)
        _box(supply,catch,Vector3(.094,.020,.022),8)
        var bolt:=Vector3(joint.x,joint.y-.026,.344)
        var cradle:=joint+Vector3(0.,-.019,0.)
        _box(case_hooks,bolt+Vector3(.0,.010,-.006),Vector3(.067,.067,.035),0)
        _pipe(case_hooks,bolt,cradle+Vector3(0.,-.004,-.074),.037,2)
        _box(case_hooks,cradle+Vector3(0.,0.,-.020),Vector3(.040,.018,.114),2)
        # An open, upturned lip on the CRATE side of the crossbar leaves
        # the free forward exit for the staged case, rather than enclosing it.
        _pipe(case_hooks,cradle+Vector3(.0,-.004,-.067),cradle+Vector3(.0,.016,-.067),.023,8)
    _batch_practicals(case_hooks)

func _spindle() -> void:
    # The same low salvage station in the opening and encounter gives the
    # damaged seal, offered ring and returned ring a visible contact plane.
    spindle=_node("ScavengedBearing")
    _box(spindle,Vector3(0,.14,0),Vector3(.49,.346,.83),0)
    _box(spindle,Vector3(0,.338,0),Vector3(.52,.067,.86),1)
    _box(spindle,Vector3(0,.377,0),Vector3(.47,.013,.78),2)
    for s in [-1.,1.]:
        _box(spindle,Vector3(.258*s,.205,-.253),Vector3(.059,.253,.207),3)
        _box(spindle,Vector3(.257*s,.191,.25),Vector3(.057,.295,.055),2)
        for i in 3:
            _box(spindle,Vector3(.246*s,.238-.057*i,.025),Vector3(.027,.027,.234),1)
        _box(spindle,Vector3(.15*s,.226,.421),Vector3(.095,.065,.027),3)
    # Crooked industrial offcuts extend away from the incoming fingers.
    for n in 3:
        var origin:=Vector3(-.194,.201,.021+.061*n)
        var tip:=origin+Vector3(-.171-.037*n,.092+.106*n,-.013)
        _pipe(spindle,origin,tip,.039,2 if n!=2 else 8)
        _pipe(spindle,tip,tip+(tip-origin).normalized()*.002,.031,0)
    var p:=Vector3(.212,.147,.351)
    for j in 7:
        var q:=Vector3(.207+.143*sin(PI*j/6.),.181-.019*j,.391+.054*j)
        _pipe(spindle,p,q,.026,8 if j%4==0 else 0)
        p=q
    bent=_node("Shared_Bearing_Plate")
    for i in 7:
        var a:=PI*(.01+.213*i)
        _box(bent,Vector3(.073*cos(a)-.008,.036,.073*sin(a)),Vector3(.041,.019,.049),4 if i<6 else 10,Vector3(0,-a,0))
    _disc_at(bent,Vector3(-.008,.022,0.),Vector3(.081,.009,.081),0)

# Open salvage freight pod: measured from the inner sill, facing -Z.
# The ribs, locks, deck and door leaves use the yard's existing metal set.
# Static batches also serve as depth blockers for the shared outline pass.
func _refuge() -> void:
    refuge=_node("Refuge")
    refuge.position=Vector3(.45,S.FLOOR,7.84+B.LANE)
    _box(refuge,Vector3(0.,-.036,2.075),Vector3(3.14,.078,4.15),0)
    _box(refuge,Vector3(0.,1.35,4.12),Vector3(3.13,2.72,.13),0)
    _box(refuge,Vector3(0.,2.70,2.075),Vector3(3.19,.105,4.17),0)
    for j in 11:
        var x:float=-1.29+j*.258
        _box(refuge,Vector3(x,1.34,4.025),Vector3(.145,2.51,.097),1)
    for j in 5:
        var z:float=.51+.78*j
        _box(refuge,Vector3(0.,2.578,z),Vector3(3.02,.126,.107),1)
        _box(refuge,Vector3(0.,.001,z),Vector3(2.93,.007,.063),1)
    for side:float in [-1.,1.]:
        _box(refuge,Vector3(side*1.543,1.35,2.075),Vector3(.115,2.70,4.15),1)
        for j in 14:
            var z:float=.27+.271*j
            _box(refuge,Vector3(side*1.478,1.32,z),Vector3(.106,2.52,.162),0)
            _box(refuge,Vector3(side*1.615,1.33,z),Vector3(.074,2.52,.164),3)
        for height:float in [.113,2.52]:
            _box(refuge,Vector3(side*1.43,height,2.05),Vector3(.105,.15,4.09),2)
        _box(refuge,Vector3(side*1.45,1.28,.02),Vector3(.21,2.76,.232),3)
        _box(refuge,Vector3(side*1.54,1.29,-.117),Vector3(.085,2.61,.11),0)
        _box(refuge,Vector3(side*1.53,1.34,4.01),Vector3(.29,2.68,.27),0)
        _box(refuge,Vector3(side*1.061,.002,2.04),Vector3(.06,.006,4.06),3)
        for y:float in [.20,2.48]:
            _box(refuge,Vector3(side*1.456,y,-.13),Vector3(.217,.19,.127),2)
        for y:float in [.40,.61,2.,2.21]:
            _box(refuge,Vector3(side*1.45,y,-.119),Vector3(.185,.076,.046),4,Vector3(0,0,side*.4))
    _box(refuge,Vector3(0.,2.625,.06),Vector3(3.28,.286,.375),3)
    _box(refuge,Vector3(0.,2.45,.034),Vector3(2.87,.094,.221),0)
    _box(refuge,Vector3(0.,2.718,-.142),Vector3(2.615,.059,.055),2)
    _box(refuge,Vector3(0.,.002,.071),Vector3(2.826,.006,.136),3)
    for j in 13:
        _box(refuge,Vector3(-1.29+.215*j,.003,.082),Vector3(.106,.008,.113),0,Vector3(0.,.357,0.))
    for x:float in [-1.13,-.87,.87,1.13]:
        _box(refuge,Vector3(x,2.591,-.139),Vector3(.173,.105,.047),0)
    _box(refuge,Vector3(0.,2.60,-.139),Vector3(.78,.159,.055),0)
    _box(refuge,Vector3(0.,2.59,-.174),Vector3(.49,.027,.025),4)

# Outline is editable in portrait-local millimetres, +Z outside the skin.
func _sheet(root:Node3D,outline:Array,rear:float,face:float,tone:int)->void:
    var line:=PackedVector2Array()
    for xy in outline:line.append(Vector2(xy[0],xy[1])*.001)
    var indices:=Geometry2D.triangulate_polygon(line)
    var st:=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    st.set_color(Color.WHITE)
    st.set_uv(Vector2(.5,.5))
    var pigment:Color=mats[tone].albedo_color
    for i in range(0,indices.size(),3):
        st.set_normal(Vector3.BACK)
        st.set_color(pigment)
        for n in [2,1,0]:
            var p:=line[indices[i+n]]
            st.set_uv(p+Vector2(.5,.5))
            st.add_vertex(Vector3(p.x,p.y,face))
        st.set_normal(Vector3.FORWARD)
        st.set_color(pigment.darkened(.33))
        for n in [0,1,2]:
            var p:=line[indices[i+n]]
            st.set_uv(p+Vector2(.5,.5))
            st.add_vertex(Vector3(p.x,p.y,rear))
    for i in line.size():
        var a:=line[i]
        var b:=line[(i+1)%line.size()]
        var p:=Vector3(a.x,a.y,rear)
        var q:=Vector3(a.x,a.y,face)
        var r:=Vector3(b.x,b.y,face)
        var u:=Vector3(b.x,b.y,rear)
        var normal:=Vector3(b.y-a.y,a.x-b.x,0.).normalized()
        st.set_normal(normal)
        st.set_color(pigment.darkened(.16 if normal.y>0 else .38))
        for vertex:Vector3 in [p,q,r,p,r,u]:
            st.set_uv(Vector2(vertex.x+.5,vertex.y+.5))
            st.add_vertex(vertex)
    var mat:=_surface(Color.WHITE,true)
    mat.vertex_color_use_as_albedo=true
    mat.vertex_color_is_srgb=true
    _mesh(root,st.commit(),Vector3.ZERO,Vector3.ONE,mat)

func _torn_back()->void:
    # The film body now owns the real torn, dented metal edge and cracks.
    # Keep the existing inner switchgear and copper, recessed behind it;
    # no silhouette foil or painted bridge covering the aperture.
    var g:=raw_slot
    _sheet(g,[[-77,-60],[60,-63],[74,-34],[55,49],[-65,58],[-82,31]],-.186,-.159,0)
    _box(g,Vector3(-.016,-.014,-.125),Vector3(.051,.046,.008),1)
    for x in [-.032,-.015,.003]:
        _box(g,Vector3(x,-.008,-.117),Vector3(.006,.033,.007),2,Vector3(0.,0.,.08))
    _pipe(g,Vector3(-.066,.025,-.092),Vector3(-.027,.016,-.077),.0044,3)
    _pipe(g,Vector3(-.027,.016,-.077),Vector3(-.010,-.007,-.094),.0044,3)
    _pipe(g,Vector3(.048,-.037,-.096),Vector3(.014,-.022,-.082),.0040,3)
    _pipe(g,Vector3(.014,-.022,-.082),Vector3(-.008,-.014,-.115),.0040,2)

func _setpieces() -> void:
    _refuge()
    _spindle()
    verge=_node("Verge")
    # Cropped broken conduits in the foreground, leaving a clear route on-axis.
    for side in [-1.,1.]:
        var cluster:=_node("Scrap",verge)
        cluster.position=Vector3(4.42*side,.01,5.16 if side<0. else 3.9)
        cluster.rotation.y=-.23*side
        for rail_no in 3:
            var drift:=Vector3(.17*rail_no,.16+rail_no*.31,.13*rail_no)
            var pipe:=_disc_at(cluster,drift,Vector3(.51,2.35,.51),1)
            pipe.rotation=Vector3(1.41-.09*rail_no,.11*side,0.)
            for sign_z in [-1.,1.]:
                var rim:=_disc_at(cluster,drift+pipe.basis.y.normalized()*1.1*sign_z,Vector3(.67,.16,.67),3 if rail_no==0 else 2)
                rim.rotation=pipe.rotation
                var hole:=_disc_at(cluster,drift+pipe.basis.y.normalized()*1.19*sign_z,Vector3(.41,.017,.41),0)
                hole.rotation=pipe.rotation
        _box(cluster,Vector3(.7*side,.65,.24),Vector3(.3,1.72,3.3),1,Vector3(.23,.12,.36*side))
        _box(cluster,Vector3(-.55*side,.23,-.37),Vector3(1.25,.35,1.72),0,Vector3(-.17,.26,.22))
        for i in 5:
            _box(cluster,Vector3(-.76*side,.13+.092*i,.73-i*.44),Vector3(.72,.12,.29),2 if i%2 else 3,Vector3(-.2,.16*i,.26))
    # One broken line of compressors leads the eye toward the wheel rather
    # than an empty painted square. Keep the central crossing free of props.
    foreground=_node("SalvageBanks",verge)
    for j in 7:
        var side:float=-1. if j%2 else 1.
        var pos:=Vector3(side*(4.95+.91*sin(j*1.73)),.1,-.92-j*.86)
        var angle:=Vector3(.07*j,.09*j*side,.13*side)
        _box(foreground,pos+Vector3(.25*side,.12,0),Vector3(2.25,.53,2.91),0,angle)
        _box(foreground,pos+Vector3(.19*side,.63,0),Vector3(1.87,.8+.05*j,1.37),1,angle)
        _box(foreground,pos+Vector3(-.6*side,.92,0),Vector3(.3,.77,1.55),2,angle)
        for end in [-1.,1.]:
            var ring:=_disc_at(foreground,pos+Vector3(.45,1.,end*.82),Vector3(1.46,.34,1.46),3 if j==3 else 1)
            ring.rotation=Vector3(1.54,.07*j,0)
            var inset:=_disc_at(foreground,pos+Vector3(.45,1.,end*1.),Vector3(1.16,.039,1.16),0)
            inset.rotation=ring.rotation
        if j in [1,4,5]:
            _box(foreground,pos+Vector3(0,1.77,.29),Vector3(.19,3.42,.22),3,Vector3(.38,.22,side*.27))
            _box(foreground,pos+Vector3(.12,1.78,.35),Vector3(.32,3.31,.24),1,Vector3(.38,.22,side*.27))
    shard=_node("FallingDebris")
    # Broken roof spar: a recessed steel web, flanges and a chipped edge.
    # Most of its side stays under the yard light, not a flat warning face.
    var section:Array[MeshInstance3D]=[_box(shard,Vector3.ZERO,Vector3(.17,.142,.705),2)]
    for side in [-1.,1.]:
        section.append(_box(shard,Vector3(0.,.084*side,0.),Vector3(.24,.028,.72),3))
        _box(shard,Vector3(.12*side,.083,-.055),Vector3(.011,.025,.512),4)
    _box(shard,Vector3(0.,0.,.162),Vector3(.25,.214,.073),1)
    held_girder.mount(cast.tool,section,cast.BLADE_GRIP)
    slate=_node("Cover")
    slate.position=Vector3(-2.03,.05,1.18)
    slate.rotation_degrees=Vector3(9,-8,-9)
    _box(slate,Vector3(0,.71,0),Vector3(2.38,1.57,.45),1)
    for s in [-1.,1.]:
        _box(slate,Vector3(s*1.06,.73,0),Vector3(.31,1.84,.68),2)
        for i in 4: _box(slate,Vector3(s*1.06,.18+i*.38,.36),Vector3(.14,.14,.04),0)
    for i in 4: _box(slate,Vector3(-.62+i*.4,.75,.26),Vector3(.21,1.34,.18),0)
    _box(slate,Vector3(0,1.55,0),Vector3(2.55,.22,.58),3)
    wreck=_node("RescueLane")
    wreck.position=Vector3(0,0,-7.3)
    for s in [-1.,1.]:
        for i in 4:
            var x:float=s*(2.75+i*.31)
            _box(wreck,Vector3(x,.78+.19*i,i*1.6),Vector3(.47,1.75+.42*i,1.42),1 if i%2==0 else 0,Vector3(.1*i,.28*s,.13*s))
            _box(wreck,Vector3(x,1.58+.38*i,i*1.61),Vector3(.65,.29,1.42),3,Vector3(.1*i,.28*s,.13*s))
    rail=_node("Breakaway",wreck)
    rail.position=Vector3(-2.6,0,-3.55)
    _box(rail,Vector3(0,2.59,0),Vector3(.26,5.4,.46),1)
    for s in [-1.,1.]: _box(rail,Vector3(s*.21,2.59,0),Vector3(.17,5.43,.62),3)
    _box(rail,Vector3(-.06,3.41,-1.14),Vector3(.44,.38,2.9),2)
    _box(rail,Vector3(-.06,2.82,-1.13),Vector3(.29,.17,2.91),3,Vector3(.36,0.,.0))
    for i in 6: _box(rail,Vector3(0,.26+i*.84,.259),Vector3(.42,.095,.09),2)
    # A visibly laminated discarded panel, not either repair plate.
    offcut=_node("Notched_Laminate",bent)
    for ply in 4:
        var h:=-.015+.010*ply
        _box(offcut,Vector3(-.034,h,.0),Vector3(.249-.004*ply,.009,.293),[12,10,8,14][ply])
        _box(offcut,Vector3(.118,h,.030),Vector3(.055,.009,.233-.004*(ply%2)),[12,10,8,14][ply])
    _box(offcut,Vector3(-.121,.023,-.004),Vector3(.033,.006,.292),8)
    for j in 3:
        _disc_at(offcut,Vector3(-.121,.028,-.11+j*.11),Vector3(.018,.004,.018),10)
    _box(offcut,Vector3(.102,.023,.031),Vector3(.016,.006,.218),2)
    _box(offcut,Vector3(.001,.024,-.119),Vector3(.074,.008,.023),8)
    _box(offcut,Vector3(.102,.024,.097),Vector3(.040,.008,.038),4)
    _pipe(offcut,Vector3(.097,.008,-.075),Vector3(.137,.029,-.135),.013,8)
    _pipe(offcut,Vector3(.137,.029,-.135),Vector3(.163,.020,-.102),.013,10)
    spool=_node("Coupling")
    # A machined slotted ring with a recessed dark collar, four amber
    # dogs and keyed bolts. The opening remains visible on both faces.
    # Batched with the same salvage materials as the bearing.
    for i in 12:
        var a:=TAU*i/12.
        var spoke:=Vector3(cos(a),0.,sin(a))
        var aligned:=Vector3(0.,-a,0.)
        _box(spool,spoke*.099,Vector3(.035,.061,.053),0,aligned)
        _box(spool,spoke*.129,Vector3(.039,.072,.066),3,aligned)
        if i%3==0:
            _box(spool,spoke*.134,Vector3(.067,.085,.054),4,aligned)
            _box(spool,spoke*.137,Vector3(.026,.088,.027),0,aligned)
        else:
            _box(spool,spoke*.148,Vector3(.009,.051,.059),2,aligned)
    hub_paint=_node("R2HubEnamel")
    # Two worn, unequal enamel tabs fixed to the spinning wheel, not the shoe.
    _box(hub_paint,Vector3(.126,.066,0),Vector3(.007,.060,.024),4)
    _box(hub_paint,Vector3(.126,-.077,0),Vector3(.007,.029,.024),6)
    # A ripped outer vent on the back, with a dark reveal, bent lips,
    # recessed copper and a visibly different key-shaped cap.
    raw_slot=_node("R2_TornRearVent")
    _torn_back()
    scar_shin=_node("Torn_D02")
    shin_edit.open_on(cast.bones.LowerLeg_L)
    # Real cut edges, irregular bare layers and depth below the porcelain.
    _sheet(scar_shin,Aperture.EDGE,.0682,.0754,0)
    for i in Aperture.EDGE.size():
        var p:=Aperture._outline(i)
        var q:=Aperture._outline(i+1)
        var phi:=atan2(q.y-p.y,q.x-p.x)
        var bright:=.010+.0025*cos(.6*float(i))
        _box(scar_shin,(p+q)*.5+Vector3.BACK*(.5*(bright+.073)),Vector3(p.distance_to(q)+.004,.007,.073-bright),1 if i%3 else 2,Vector3(0,0,phi))
        _box(scar_shin,(p+q)*.5+Vector3.BACK*bright,Vector3(p.distance_to(q)+.001,.007,.003),10 if i%3 else 13,Vector3(0,0,phi))
    _pipe(scar_shin,Vector3(-.029,.045,.058),Vector3(-.029,-.042,.055),.014,13)
    _pipe(scar_shin,Vector3(.041,.032,.057),Vector3(.024,-.049,.064),.009,14)
    for y in [-.051,.049]:
        _box(scar_shin,Vector3(0.,y,.048),Vector3(.086,.016,.029),2)
        _box(scar_shin,Vector3(-.006,y,.035),Vector3(.038,.022,.012),0)
        _box(scar_shin,Vector3(.021,y,.033),Vector3(.010,.014,.009),13)
    # The fine jaws telescope from the centre of the R2 wrist barrel,
    # never the lower moving finger. All shafts and contacts are rigid.
    fine_mount=_node("Palm_Precision_Jaws")
    for k in 4:
        cylinders.append(_disc_at(pieces,Vector3.ZERO,Vector3.ONE,[0,2,10,3][k]))
    for side:float in [-1.,1.]:
        _pipe(scar_shin,Vector3(-.006,.049*side,.037),Vector3(-.006,.049*side,.029),.025,1)
    _box(fine_mount,Vector3(.0,.0,.004),Vector3(.069,.023,.019),0)
    _box(fine_mount,Vector3(.0,.002,.013),Vector3(.057,.016,.009),13)
    for side:float in [-1.,1.]:
        var pad:=_node("InsetJaw",fine_mount)
        _box(pad,Vector3(.0,.0,.041),Vector3(.0075,.013,.058),2)
        _box(pad,Vector3(.0,.0,.060),Vector3(.009,.012,.021),8)
        _box(pad,Vector3(-.001*side,.0,.075),Vector3(.007,.012,.017),10)
        _box(pad,Vector3(-.0045*side,.0,.078),Vector3(.002,.010,.012),1)
        pad_tips.append(pad)
        _batch_practicals(pad)
    for j in 8:
        lead_stripes.append(_disc_at(scar_shin,Vector3.ZERO,Vector3.ONE,1 if j%2==0 else 13))
    for j in 24:
        var band:int=16 if j%12==11 else (7 if j%12==10 else (2 if j%12 in [0,1] else (4 if j<12 else 6)))
        harness.append(_disc_at(scar_shin,Vector3.ZERO,Vector3.ONE,band))
    for j in 5:
        sleeve_parts.append(_disc_at(scar_shin,Vector3.ZERO,Vector3.ONE,10 if j==0 else (9 if j<3 else 14)))
    _box(scar_shin,Vector3(.059,.059,.011),Vector3(.005,.031,.006),3,Vector3(0,0,-.28))
    patch_amber=_node("BrassStrip_Shin")
    # No scored outline before contact: from the first pickup to the
    # first nip the blank has one skin, one continuous top, one silhouette.
    _sheet(patch_amber,[[-66,-52],[-45,-89],[42,-89],[78,-75],[78,68],[54,97],[-38,97],[-60,68],[-66,36]],-.006,.00816,4)
    _box(patch_amber,Vector3(.051,-.006,-.007),Vector3(.021,.118,.002),10)
    for j in 4:
        _box(patch_amber,Vector3(-.043+.019*j,-.050+.007*(j%2),-.006),Vector3(.021,.007,.003),12,Vector3(0,0,.217))
    tread_clip=_node("R2_NotchedBlueBackplate")
    back_plate_bead=_node("R2_BackPanel_WeldBead",tread_clip)
    for j in 5:
        var center:=Vector3(.0803,-.021+.0048*j,.011)
        var chip:=_box(back_plate_bead,center,Vector3(.0038,.007,.0049),12)
        chip.rotation.z=.19*sin(1.4*j)
    back_plate_bead.visible=false
    _sheet(tread_clip,[[-86,-54],[-72,-70],[36,-70],[36,-54],[80,-54],[80,24],[56,24],[56,56],[18,71.6],[-86,71.6]],0.,.010,0)
    _sheet(tread_clip,[[-83,-53],[-69,-66],[32,-66],[32,-50],[76,-50],[76,20],[51,20],[51,50],[16,65],[-83,65]],.010,.016,11)
    _sheet(tread_clip,[[-75,-29],[-60,-42],[35,-42],[35,44],[6,55],[-75,55]],.016,.019,6)
    _box(tread_clip,Vector3(-.08,.002,.016),Vector3(.011,.118,.005),10)
    _box(tread_clip,Vector3(-.008,-.047,.018),Vector3(.087,.010,.006),2)
    _box(tread_clip,Vector3(.058,-.023,.018),Vector3(.029,.015,.005),8)
    for j in 3:
        _box(tread_clip,Vector3(-.047+.027*j,.01,.021),Vector3(.013,.054,.004),0,Vector3(0.,0.,-.24))
        _box(tread_clip,Vector3(-.042+.03*j,-.031,.021),Vector3(.018,.006,.004),8,Vector3(0,0,-.24))
    for signum:float in [-1.,1.]:
        for edge:float in [-1.,1.]:
            _disc_at(patch_amber,Vector3(.044*signum,.076*edge,-.011),Vector3(.015,.004,.015),2).rotation.x=PI*.5
            _disc_at(tread_clip,Vector3(-.012+.050*signum,.042*edge,.022),Vector3(.013,.005,.013),10).rotation.x=PI*.5
    dropped=_node("TreadShoe")
    _box(dropped,Vector3.ZERO,Vector3(.36,.107,.27),0)
    for a in [-.12,.12]: _box(dropped,Vector3(a,.02,0),Vector3(.096,.12,.28),3)

func _batch_practicals(pivot: Node3D) -> void:
    # Keep rail and shelter shadows independent. Box/cylinder meshes differ
    # in vertex layout, so preserve their native format under a single pivot.
    var by_material: Dictionary={}
    var source:=pivot.find_children("*","MeshInstance3D",true,false)
    for piece:MeshInstance3D in source:
        if piece.mesh!=_unit and piece.mesh!=_disc:continue
        if pivot==wreck and rail.is_ancestor_of(piece):continue
        if pivot==shack and canopy.is_ancestor_of(piece):continue
        var id:=mats.find(piece.material_override)
        if id<0:continue
        var group:=Vector2i(id,0 if piece.mesh==_unit else (1 if piece.mesh==_disc else 2))
        var surface:SurfaceTool=by_material.get(group)
        if not surface:
            surface=SurfaceTool.new()
            surface.begin(Mesh.PRIMITIVE_TRIANGLES)
            by_material[group]=surface
        surface.append_from(piece.mesh,0,pivot.global_transform.affine_inverse()*piece.global_transform)
        piece.free()
    for id:Vector2i in by_material:
        var combined:Mesh=by_material[id].commit()
        _mesh(pivot,combined,Vector3.ZERO,Vector3.ONE,mats[id.x])

func _ferrule(node:Node3D,x0:float,x1:float,dia:float,color:int)->void:
    var rim:=_disc_at(node,Vector3((x0+x1)*.5,0.,0.),Vector3(dia,x1-x0,dia),color)
    rim.rotation.z=-PI*.5

func _tool_rest(at:Vector3,axis:Vector3)->Node3D:
    var c:=_node("PartsCaddy")
    c.global_transform=_tool_frame(at,at+axis.slide(Vector3.UP))
    _box(c,Vector3(.107,-.230,0.),Vector3(.219,.032,.163),0)
    _box(c,Vector3(.107,-.249,0.),Vector3(.215,.009,.154),2)
    for side:float in [-1.,1.]:
        _box(c,Vector3(.107+.078*side,-.230,0.),Vector3(.026,.026,.167),3)
    # One cantilever rest under the barrel; leave the handle end open
    # for the clamp and D02 fingers instead of swinging through the tray.
    var slope:=axis.normalized().y/axis.normalized().slide(Vector3.UP).length()
    var rear:=at.x<-1.01
    var x:=-.135 if rear else .095
    # Rear setup: support the 80 mm band on the sloping saddle.
    var seat:=x*slope-(.03995 if rear else .04494)
    _box(c,Vector3(x,(seat-.226)*.5,0.),Vector3(.034,.211+seat,.055),2)
    _box(c,Vector3(x,seat-.009,0.),Vector3(.042,.016,.061),0,Vector3(0.,0.,atan(slope)))
    # Keep the original open side clear as the handle returns at an angle.
    var side_height:=seat-(.00305 if rear else 0.)
    for z:float in [-1.,1.]:
        var low:=rear and z<0.
        _box(c,Vector3(x,side_height+(.0016 if low else .009),z*.047),Vector3(.031 if rear else .047,.016 if low else .031,.011),1,Vector3(0.,0.,atan(slope)))
    return c

func _fx() -> void:
    var dark:=_surface(Color(.065,.074,.091,.35),true,true)
    # This contact surface fades in; unlike VFX, it belongs behind the
    # shared game ink (-30), or the toe outlines vanish on the last frame.
    dark.render_priority=-31
    contact_shade=dark.duplicate() as StandardMaterial3D
    partner_shade=dark.duplicate() as StandardMaterial3D
    tip_shade=dark.duplicate() as StandardMaterial3D
    tip_contact=_mesh(pieces,_disc,Vector3.ZERO,Vector3(.175,.0015,.08),tip_shade)
    tip_contact.visible=false
    for i in MARK_IN.size():
        shadows.append(_mesh(pieces,_disc,Vector3.ZERO,MARK_IN[i],partner_shade if i==1 else contact_shade))
    work_shade=_mesh(shack,_unit,Vector3(0,S.FLOOR+.009,.31),Vector3(4.67,.008,3.37),dark)
    rig_shade=_mesh(pieces,_unit,Vector3.ZERO,Vector3(6.,.006,6.),dark)
    scanning=_node("Scan")
    var raymat:=_surface(Color(1.,.47,.15,.52),true,true)
    sweep=_mesh(scanning,_unit,Vector3.ZERO,Vector3.ONE,raymat)
    strip=_box(scanning,Vector3.ZERO,Vector3(1.88,.034,.048),5)
    for i in 3:
        var indicator:=_node("Mark%d"%i,scanning)
        for side in [-1.,1.]:
            _box(indicator,Vector3(0,side*.11,0),Vector3(.69,.043,.047),7)
            _box(indicator,Vector3(side*.32,0,0),Vector3(.052,.23,.05),4)
        marks.append(indicator)
    # Salvage pen: insulated grip, bent guard, interrupted ferrule,
    # ceramic sleeve and one long contrasting a ceramic nozzle fixed to the same rigid body.
    welder=_node("SalvagedWelder")
    _ferrule(welder,-.122,.100,.064,0)
    # Abused patchwork on the same rigid tool, not a pristine replacement.
    for s:float in [-1.,1.]:
        for j in 6:
            var angle:=.19*sin(j*4.4)
            _box(welder,Vector3(.004+.018*j,.016-.021*(j%2),.047*s),Vector3(.023,.013,.005),8 if j%3 else 12,Vector3(0.,angle,angle))
        _box(welder,Vector3(-.082,.029,.022*s),Vector3(.061,.016,.021),13,Vector3(.19,.02,.16))
        _box(welder,Vector3(.124,.016,.028*s),Vector3(.049,.015,.010),8,Vector3(.21,.067,.23))
    _pipe(welder,Vector3(-.144,.02,0),Vector3(-.103,.0621,.007),.014,8)
    _pipe(welder,Vector3(-.103,.0621,.007),Vector3(-.058,.061,.011),.011,0)
    _pipe(welder,Vector3(-.058,.061,.011),Vector3(-.019,.043,.013),.011,8)
    var whiff:=SphereMesh.new()
    whiff.radius=.5
    whiff.height=1.
    whiff.radial_segments=6
    whiff.rings=3
    for j in 8:
        var puff:=_mesh(pieces,whiff,Vector3.ZERO,Vector3.ONE,_surface(Color(.48,.551,.59,.19),true,true))
        bad_air.append(puff)
    for j in 7:loose_arc.append(_box(pieces,Vector3.ZERO,Vector3.ONE,4 if j%3==0 else 5))

    _ferrule(welder,-.132,-.095,.072,1)
    _ferrule(welder,-.143,-.128,.080,3)
    _ferrule(welder,-.159,-.141,.047,0)
    _box(welder,Vector3(-.172,-.005,0.),Vector3(.042,.023,.028),0,Vector3(0.,0.,.37))
    _box(welder,Vector3(-.196,-.020,0.),Vector3(.026,.015,.019),7,Vector3(0.,0.,.69))
    for i in 5:
        _ferrule(welder,-.090+.022*i,-.080+.022*i,.072,2 if i==2 else 1)
    _box(welder,Vector3(.041,0.,0.),Vector3(.096,.078,.073),0)
    _box(welder,Vector3(.038,.027,0.),Vector3(.10,.028,.08),1,Vector3(0.,.0,-.06))
    for z:float in [-.039,.039]:
        _box(welder,Vector3(.041,0.,z),Vector3(.062,.033,.009),3,Vector3(0.,0.,.07))
        _box(welder,Vector3(.027,0.,z*1.168),Vector3(.014,.015,.005),12)
    _ferrule(welder,.081,.100,.090,3)
    _ferrule(welder,.100,.118,.066,1)
    _ferrule(welder,.117,.126,.078,3)
    _ferrule(welder,.126,.149,.066,2)
    _ferrule(welder,.149,.156,.071,3)
    _ferrule(welder,.156,.172,.065,0)
    _box(welder,Vector3(.060,.050,0.),Vector3(.112,.019,.029),3,Vector3(0.,0.,-.126))
    _box(welder,Vector3(.025,.051,0.),Vector3(.027,.023,.035),2)
    # The socket and the handle form one rigid object, including in flight.
    nozzle=_node("CeramicNose",welder)
    nozzle.position=Vector3(COLLAR,0.,0.)
    _ferrule(nozzle,0.,.019,.082,4)
    _ferrule(nozzle,.019,.036,.067,3)
    _ferrule(nozzle,.036,.044,.062,0)
    _ferrule(nozzle,.044,.104,.049,5)
    for i in 3:_ferrule(nozzle,.052+.018*i,.058+.018*i,.054,2)
    _ferrule(nozzle,.104,.143,.042,3)
    _ferrule(nozzle,.143,.157,.036,2)
    _ferrule(nozzle,.157,.181,.031,4)
    _ferrule(nozzle,.181,Beats.TOOL_LENGTH-COLLAR,.017,1)
    case_a=_tool_rest(Beats.A_DOCK,Beats.A_REST)
    case_b=_tool_rest(Beats.B_DOCK,Beats.B_REST)
    # Shallow cantilever on the case side. The box itself is outboard of
    # D02's hand and the forearm does not have to cross the bent knee.
    _box(case_b,Vector3(.08,-.293,.0),Vector3(.068,.115,.08),2)
    _box(case_b,Vector3(.08,-.333,.089),Vector3(.067,.034,.205),2)
    _box(case_b,Vector3(.096,-.243,-.058),Vector3(.554,.036,.147),0)
    _box(case_b,Vector3(.346,-.153,-.102),Vector3(.026,.150,.034),2)
    _box(case_b,Vector3(.347,-.08245,-.102),Vector3(.028,.014,.043),8)
    arc_pin=_disc_at(pieces,Vector3.ZERO,Vector3.ONE,5)
    arc_pin.visible=false
    tack_wire=_box(pieces,Vector3.ZERO,Vector3.ONE,10)
    tack_arc=_box(pieces,Vector3.ZERO,Vector3.ONE,5)
    tack_wire.hide()
    tack_arc.hide()
    weld_light=OmniLight3D.new()
    weld_light.omni_range=1.1
    weld_light.light_color=Color("bbdfff")
    pieces.add_child(weld_light)
    for i in 17: sparks.append(_box(pieces,Vector3.ZERO,Vector3(.018,.065,.019),5 if i%3 else 4))
    var haze_mat:=_surface(Color(.8,.69,.55,.24),true,true)
    for i in 13: haze.append(_mesh(pieces,_disc,Vector3.ZERO,Vector3.ONE,haze_mat))

# The longer run-out places the shelter under the two background-only
# southern debris banks. Rack those scenery flats behind the freight pod,
# NOT the playing floor, HUD, actors, collider or the active main stage.
# Absolute rest frames, including a direct seek and a skip to the battle.
var _bay_flats:Array[Node3D]=[]
var _bay_home:Array[Vector3]=[]
func _stage_bay(active:bool)->void:
    for i in _bay_flats.size():
        if is_instance_valid(_bay_flats[i]):
            _bay_flats[i].position=_bay_home[i]+Vector3(0.,0.,5.31 if active else 0.)

func setup(c,options: Dictionary) -> void:
    var stage:Node3D=get_parent().stage
    for path in ["Extractors/South","Extractors/ApronEdge"]:
        var bank:=stage.get_node_or_null(path) as MeshInstance3D
        if not bank:continue
        _bay_flats.append(bank)
        _bay_home.append(bank.position)
    cast=c
    pieces=Node3D.new()
    pieces.name="FilmPracticals"
    add_child(pieces)
    _unit=BoxMesh.new()
    _disc=CylinderMesh.new()
    _disc.radial_segments=16
    _disc.rings=1
    _disc.height=1.
    for i in PALETTE.size(): mats.append(_surface(Color(PALETTE[i]),i>=4))
    for tone in ["854226","c5703b","b0afa2","307f87","382b27","945031","739092","78cded","ecc07c"]:
        mats.append(_surface(Color(tone)))
    _lighting(options)
    arrival_photo.mount(pieces)
    _station()
    _setpieces()
    get_parent().journey.set_up(self)
    cast.rescue.mount(self)
    # The shared character ID pass does not know about local props. Register
    # zero-ID depth blockers, not extra ink, so no silhouettes through cover.
    # Batch static pieces by pivot and material before the ID scan.
    for pivot in [offcut,refuge,shack,supply,verge,shard,slate,wreck,rail,spool,dropped,spindle,bent,patch_amber,tread_clip,raw_slot]:
        _batch_practicals(pivot)
    var depth:=Edges.new()
    depth.name="ViewEdges"
    pieces.add_child(depth)
    _opaque_props=false
    _fx()
    _stock()
    _hospital_bin()
    field_repair.mount(self)
    if not r2_shell.mount(cast.partner,cast.chase_drive,field_repair.legacy_bearing):push_warning("R319 movie Crate cut shell is unavailable")
    _batch_practicals(bent_holder)
    _batch_practicals(bent_nose)
    _make_ignition()
    pursuit_stage.mount(self)
    _register_film_depth_blockers()
    # Film-only reflections on the existing slit and the existing teeth.
    sorter_strip=_mesh(pieces,_unit,Vector3.ZERO,Vector3.ONE,_surface(Color("70dfff"),true))
    for k in 2:
        var rotor:=cast.salvage.find_child("Roller%d"%k,true,false) as Node3D
        if rotor==null:continue
        drum_nodes.append(rotor)
        var roll:=_node("WornPaint"+str(k))
        wear_bands.append(roll)
        for j in 6:
            var left:float=-.78+.307*j
            var theta:float=.73*k+j*1.266-.45
            var base:Vector3=Basis(Vector3.RIGHT,theta)*Vector3(left,0.,-.414)
            _box(roll,base,Vector3(.081,.095,.014),8 if j%3==0 else 2,Vector3(theta,0.,-.059))
    grade.name="CameraGrade"
    add_child(grade)
    grade.enter(cast,get_parent().camera,get_parent().stage,pieces)

func _register_film_depth_blockers() -> void:
    # Opaque practicals built after the prop-only setup still need depth.
    # Register only the private film solids in front of the clamp, tread
    # and jaws. Keep the shared yard, weld light, sparks and smoke unchanged.
    for pivot:Node3D in [welder, loose_stock, first_trim, fold_tray, return_pocket,
            waste_bank, field_repair.root, case_a, case_b,
            pursuit_stage.pile, pursuit_stage.chip,
            pursuit_stage.right_seat, pursuit_stage.tongue]:
        for part:MeshInstance3D in pivot.find_children("*","MeshInstance3D",true,false):
            if part in live_diode or not part.get_meta("FX_NO_OUTLINE",false):
                continue
            if not part.mesh or part.mesh is QuadMesh or part.mesh is PlaneMesh:
                continue
            # Classification happens before CameraGrade changes the opaque
            # material shader. Only authored, depth-writing solids opt in.
            var solid:=part.material_override as BaseMaterial3D
            if not solid or solid.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:
                continue
            if solid.blend_mode==BaseMaterial3D.BLEND_MODE_ADD or solid.no_depth_test or solid.albedo_color.a<.999:
                continue
            part.set_meta("sera_outline_occluder_only",true)
            part.set_meta("sera_cinema_rigid_id",true)
            if nozzle.is_ancestor_of(part):
                # Use the existing no-ink role on the foreground ceramic
                # nose so the nearby silhouette cannot dilate onto it. Do
                # not protect the stock: it also sits behind the clamp edge.
                part.set_meta("sera_outline_emissive_protect",true)

func _light(t: float, amount:float) -> void:
    var dusk := S.hold(t,25.,35.7,41.34,48.64)
    var alarm := S.hold(t,43.2,45.63,62.6,65.1)
    if _owned_env:
        env.fog_light_color=Color("b1aa96").lerp(Color("616b84"),dusk).lerp(Color("ac836b"),alarm)
        env.ambient_light_color=Color("c7d5df").lerp(Color("8497c2"),dusk)
        env.ambient_light_energy=lerpf(.68,.415,amount)-.15*dusk-.06*alarm
        env.fog_density=lerpf(.011,.0086,amount)
        env.adjustment_enabled=amount>.0001
        env.adjustment_contrast=1.+.085*amount
        env.adjustment_brightness=1.+.026*amount
        env.adjustment_saturation=1.+.035*amount
    if _owned_key:key.light_energy=lerpf(1.42,2.04,amount)-1.47*dusk-.29*alarm
    lamp.visible=t>=25. and t<54.
    lamp.light_energy=1.78*dusk*(1.-S.edge(t,42.75,44.19))+.29
    beacon.visible=t>=44.2 and t<62.45
    beacon.global_position=cast.salvage.global_position+Vector3(.33,3.95,2.6)
    beacon.light_energy=(.43+.39*sin(t*9.))*alarm*2.

func _scan(t:float)->void:
    scanning.visible=false
    var d:=S.remap(t,true)
    var wake:=S.hold(d,46.785,47.439,50.63,50.721)
    sorter_strip.visible=wake>.001
    if sorter_strip.visible:
        var body:Transform3D=(cast.joints.Optic as Node3D).global_transform
        sorter_strip.global_transform=body*Transform3D(Basis.from_scale(Vector3(1.016*wake,.039,.011)),Vector3(0.,-.086,-1.247))
    for i in wear_bands.size():
        var active:=d>=42. and d<56.74
        wear_bands[i].visible=active
        if active:wear_bands[i].global_transform=drum_nodes[i].global_transform

static func _tool_frame(at:Vector3,target:Vector3)->Transform3D:
    var x:=(target-at).normalized()
    var y:=Vector3.UP.slide(x).normalized()
    return Transform3D(Basis(x,y,x.cross(y)).orthonormalized(),at)

func _box_story(t:float)->void:
    supply.visible=t>=16.5 and t<35.
    case_a.visible=supply.visible and t>=23.04 and t<Beats.KIT_CUT
    case_b.visible=supply.visible and t>=Beats.KIT_CUT
    var carrying:=t<Beats.KIT_CUT
    # A and B are reverse setups of the same parts box. Its contents all
    # travel with it. Never recreate a second facing on the repair cut.
    var stand:=Beats.tool_dock(not carrying)
    var inventory:=Vector3(0.,S.FLOOR-Beats.A_DOCK.y,-.216)
    var partner:Node3D=cast.partner
    if t<S.BACK_CASE_CUT:
        supply.global_transform=partner.global_transform.orthonormalized()*Beats.case_mount()
    elif carrying:
        supply.global_transform=Beats.box_mark(t)
    else:
        supply.global_transform=Transform3D(stand.basis,Vector3(-1.088,S.FLOOR,-9.752))
    # Unfold the shallow ledge and its empty rest together (off screen
    # during the bank shot), not against the sensor while the bin is carried.
    # Unfold a shallow ledge beside the carrier. The same clamp, patch and iron
    # stay at the work mark. The rigid box itself clears both sets of tracks.
    if 24.453<=t and t<24.9:
        supply.global_position+=supply.global_basis*Vector3(.233,0.,.203)
    var shelf:=supply.global_transform
    if t>=S.BACK_CASE_CUT and carrying:supply.global_position+=Beats.box_side()
    var use_ledge:=t>=23.04 and carrying
    flap.visible=use_ledge
    flap.global_transform=shelf
    var hide_ears:=1. if t<23.04 else S.edge(t,22.976,23.296)
    for i in 2:
        case_handles[i].rotation.y=(1. if i==0 else -1.)*PI*.5*hide_ears
    if not use_ledge:shelf=supply.global_transform
    case_a.global_transform=shelf*Transform3D(Basis.IDENTITY,-inventory)
    case_hooks.visible=supply.visible and t<23.04
    case_hooks.global_transform=partner.global_transform.orthonormalized()
    scar_shin.visible=cast.player.visible
    if scar_shin.visible:
        var leg:Node3D=cast.bones.LowerLeg_L
        scar_shin.global_transform=leg.global_transform*Transform3D(Basis.IDENTITY,Aperture.WOUND)
        _splice(t)
    patch_amber.visible=t>=16.5
    if patch_amber.visible:
        var shin:Node3D=cast.bones.LowerLeg_L
        var spot:=shin.to_global(Aperture.WOUND)
        var facing:=shin.global_basis.orthonormalized()
        var stored:=shelf*Transform3D(Basis(Vector3.UP,PI-.09),Vector3(-.018,.423,.066))
        if t<Beats.GET_PLATE_A:
            patch_amber.global_transform=stored
        elif t>=28. and t<Beats.SHIN_LOCK:
            var reach:=S.edge(t,28.034,28.69)
            var lift:=S.hold(t,28.,28.186,28.218,28.576)
            var basis:=facing*Basis(Vector3.UP,.264*(1.-reach))*Basis(Vector3.RIGHT,.242*(1.-reach))
            var pose:=spot+Vector3(.390,.121,-.224)*(1.-reach)+Vector3(.0,.055,-.077)*lift
            patch_amber.global_transform=Transform3D(basis,pose)
        elif t<Beats.SHIN_LOCK:
            # The pinch is under the upper-right tab. Keep the front free.
            var close:=S.edge(t,27.77,Beats.SHIN_LOCK)
            var face:=Basis(Vector3.UP,.19)*Beats.tilt(NodePath("PlateLean"),t)
            var pose:=face.slerp(facing,close)
            var offset:Vector3=pose*Vector3(-.056,-.018,.015+.01285*S.edge(t,28.11,Beats.SHIN_LOCK))
            var held:=Transform3D(pose,cast.claw_world+offset)
            held.origin=held.origin.lerp(spot,S.edge(t,28.647,28.69))
            patch_amber.global_transform=stored.interpolate_with(held,S.edge(t,25.410,25.53))
        else:
            patch_amber.global_transform=Transform3D(facing,spot)

    if 26.147<=t and t<28.:patch_amber.global_transform=Beats.trim_plate(t)
    _trim_state(t)

# One oversized blank is sheared twice. The two pieces are
# never duplicated: pinned stock -> dropped pieces -> R2's claw -> box.
var slivers:Array[Node3D]=[]
var crimps:Array[Node3D]=[]
var press_mount:Node3D
var fold_tray:Node3D
var return_pocket:Node3D
var crimp_bar:MeshInstance3D
var stock_tabs:Array[Vector3]=[Vector3(-.092,.014,0.),Vector3(.005,-.121,0.)]

func _stock()->void:
    loose_stock=_node("UncutLaminate")
    first_trim=_node("OneEdgeSheared")
    _sheet(loose_stock,[[-119,-133],[78,-133],[78,68],[54,97],[-119,97]],-.006,.00816,4)
    _sheet(first_trim,[[-66,-52],[-45,-89],[-45,-133],[78,-133],[78,68],[54,97],[-38,97],[-60,68],[-66,36]],-.006,.00816,4)
    var shear_a:=_node("Trimming_long")
    var shear_b:=_node("Trimming_short")
    # Coordinates overlap only along the cut, in integer millimetres.
    _sheet(shear_a,[[-27,-147],[47,-147],[47,-103],[26,-66],[26,22],[32,54],[54,83],[-27,83]],-.006,.00816,4)
    _sheet(shear_b,[[-50,-12],[73,-12],[73,46],[37,32],[-50,32]],-.006,.00816,4)
    for sheet in [loose_stock,first_trim]:
        for j in 4:
            _box(sheet,Vector3(-.043+.019*j,-.050+.007*(j%2),-.006),Vector3(.021,.007,.003),12,Vector3(0,0,.217))
        _box(sheet,Vector3(.051,-.006,-.007),Vector3(.021,.118,.002),10)
    slivers=[shear_a,shear_b]
    # A yellow locator stone and overhung worn lead-in are attached to
    # the outside of the original toolbox, not directly to the patch.
    press_mount=_node("Fold_guide",supply)
    press_mount.position=Vector3(.14,.353,-.254)
    _box(press_mount,Vector3(.032,-.064,.063),Vector3(.123,.091,.095),2)
    _box(press_mount,Vector3(.066,-.012,.044),Vector3(.124,.035,.145),1)
    _box(press_mount,Vector3(.066,.005,.001),Vector3(.091,.042,.068),8)
    # Keep an open front, so the lower jaw can slide UNDER both pieces.
    fold_tray=_node("Offcut_tray",supply)
    fold_tray.position=Vector3(-.070,.426,-.411)+Beats.CHIP_LOAN-Beats.BOX_SIDE
    _box(fold_tray,Vector3(.091,-.00612,.012),Vector3(.138,.02196,.143),2)
    _box(fold_tray,Vector3(.159,.016,.012),Vector3(.008,.052,.143),8)
    _box(fold_tray,Vector3(.078,.006,-.059),Vector3(.117,.030,.013),13)
    _box(fold_tray,Vector3(.084,-.057,.060),Vector3(.048,.103,.096),2)
    # The near side of the same carrier is a deep, open return pocket.
    # Dark bed, rolled rim and the carrier's own patched wall. The other
    # ledge is for cutting, not a second place to abandon the trimmings.
    return_pocket=_node("ReturnPocket",supply)
    return_pocket.position=fold_tray.position+Vector3(.052,-.024,.226)
    _box(return_pocket,Vector3(0.,-.00755,0.),Vector3(.30,.015,.186),0)
    for s:float in [-1.,1.]:
        _box(return_pocket,Vector3(.143*s,.040,0.),Vector3(.014,.103,.186),1)
        _box(return_pocket,Vector3(.143*s,.096,0.),Vector3(.016,.010,.186),2)
        _box(return_pocket,Vector3(0.,.040,.087*s),Vector3(.272,.103,.012),1)
        _box(return_pocket,Vector3(0.,.096,.087*s),Vector3(.272,.010,.016),2)
    _box(return_pocket,Vector3(.030,-.0407,-.027),Vector3(.034,.0510,.111),2)
    _box(return_pocket,Vector3(.0,.034,-.095),Vector3(.182,.066,.006),13)
    _batch_practicals(return_pocket)
    crimp_bar=_box(press_mount,Vector3.ZERO,Vector3.ONE,2)
    for j in 2:
        var crimp:=_node("Guide_pad")
        _box(crimp,Vector3(.0,0.,0.),Vector3(.038,.058,.034),1)
        _box(crimp,Vector3(.008,.012,0.),Vector3(.048,.032,.024),10)
        _box(crimp,Vector3(-.018,-.014,0.),Vector3(.024,.038,.037),13)
        crimps.append(crimp)
    for n in [shear_a,shear_b,fold_tray]:_batch_practicals(n)

func _trim_state(t:float)->void:
    press_mount.visible=false
    loose_stock.global_transform=patch_amber.global_transform
    first_trim.global_transform=patch_amber.global_transform
    loose_stock.visible=patch_amber.visible and t<26.718
    first_trim.visible=patch_amber.visible and t>=26.718 and t<27.369
    patch_amber.visible=patch_amber.visible and t>=27.369
    fold_tray.visible=t>=26.147 and t<Beats.KIT_CUT
    return_pocket.visible=fold_tray.visible
    var bank:=patch_amber.global_transform
    for j in 2:
        crimps[j].visible=false
        var chip:=slivers[j]
        chip.visible=supply.visible
        if not chip.visible:continue
        var at:=26.718 if j==0 else 27.369
        var under:=Transform3D(bank.basis,bank*stock_tabs[j])
        if t<at:
            chip.visible=false
            chip.global_transform=under
            continue
        var seed:=Beats.trim_plate(at)
        var start:=Transform3D(seed.basis,seed*stock_tabs[j])
        var where:=fold_tray.global_transform*Transform3D(Basis.from_euler(Vector3(-1.57,.916,.0)),Vector3(.0069,.011,.015))
        if j==1:where=fold_tray.global_transform*Transform3D(Basis.from_euler(Vector3(-1.571,.372,.0)),Vector3(-.019,.02536,.028))
        var u:=S.stride(t,at,at+.179,.135)
        var drop:=start.interpolate_with(where,u)
        drop.origin.y=lerpf(start.origin.y,where.origin.y,u*u)+.014*sin(u*PI)
        drop.origin+=Beats.trim_base().basis*Vector3(-.024,0.,-.071)*sin(u*PI)
        # Both scrap tabs come from the same blank. Let the jaws flick them
        # away from the freshly cut edge FIRST; only then turn down on to the
        # tray. The flat blank used to pass through their backs in this shot.
        var parting:float=(1.-pow(1.-clampf((t-at)/.061,0.,1.),2.))*(1.-S.edge(t,at+.094,at+.140))
        var kick:=Vector3(-.047,.0,.0) if j==0 else Vector3(.0,-.034,.0)
        drop.origin+=bank.basis*kick*parting
        # Clear the turned-up outside lip, then settle the offcut into its nest.
        if j==0:drop.origin-=fold_tray.global_basis.x*.009*S.hold(t,at+.108,at+.135,at+.153,at+.178)
        var rock:=S.edge(t,at+.179,at+.244)
        drop.origin.y+=.013*sin(rock*PI)
        if t>=31.229 and t<Beats.KIT_CUT:
            var lip:=case_a.global_transform
            var seat:=lip*Beats.tray_wrist(31.229)
            # These are the SAME two sheets as 04AC; lift the stack once,
            # take it over the empty compartment, open, then show daylight
            # through the returning claw. Keep the dropout on one trajectory.
            var palm:=lip*Beats.tray_wrist(minf(t,31.295))
            drop=palm*seat.affine_inverse()*where
            if t>=31.295:
                var leave:=clampf((t-31.295)/.017,0.,1.)
                var bed:=return_pocket.global_position.y+.0061+.0143*j
                var pivot:=lip*Vector3(.04691,.08551,-.21603)
                var turn:=smoothstep(.16,.90,leave)
                var settle:=Basis(Vector3.UP,(.91-.055*j)*turn)
                drop.basis=settle*drop.basis
                drop.origin=pivot+settle*(drop.origin-pivot)
                drop.origin+=lip.basis*Vector3(.032*leave*(2.-leave),0.,-.021*turn)
                drop.origin.y=lerpf(drop.origin.y,bed,leave*leave)
                drop.origin.y+=(.0021+.001*j)*sin(PI*S.edge(t,31.312,31.318))
        elif t>=Beats.KIT_CUT:
            drop=Transform3D(where.basis.orthonormalized(),supply.to_global(Vector3(-.113+.023*j,.318+.019*j,-.042)))
        chip.global_transform=drop

func _splice(t:float)->void:
    # The same two ends and the same short sleeve remain present before,
    # during and after the edit; all controls are simple animation tracks.
    var phase:=Beats.prop(NodePath("Mate"),t)
    var shin_basis:=scar_shin.global_basis.orthonormalized()
    var a:=Beats.loose_amber(t,shin_basis)
    var tail_up:=Beats.amber_tail_up(t,shin_basis)
    var hang:=1.-S.edge(t,24.551,24.581)
    var b:=Beats.loose_blue(t,shin_basis)
    var lower_up:=Beats.blue_tail_up(t,shin_basis)
    var lower_hang:=1.-Beats.lower_guide(t)
    var extend:=S.hold(t,24.491,24.544,24.778,24.848)
    fine_mount.visible=extend>.001
    for section in cylinders:section.visible=fine_mount.visible
    if fine_mount.visible:
        var rig:=cast.partner.get_meta("sera_crate_rig") as Skeleton3D
        var wrist:Transform3D=(rig.global_transform*rig.get_bone_global_pose(rig.find_bone("WristJointL"))).orthonormalized()
        var base:=wrist*Vector3(.0,.0,.1475)
        var normal:=scar_shin.global_basis.orthonormalized()
        var target:=scar_shin.to_global(Beats.wire_tip(t,shin_basis))-normal.z*.078
        var seat:=(base+normal.z*.0056).lerp(target,extend)
        # The jaws unfold in front of the existing solid palm face. An
        # extension never starts inside the old uncut wrist mesh.
        var reach:=maxf(.001,S.edge(extend,.0,.258))
        fine_mount.global_transform=Transform3D(normal.scaled_local(Vector3(1.,1.,reach)),seat)
        var delta:=seat-base
        var along:=delta.normalized()
        var turn:=Basis(Quaternion(Vector3.UP,along))
        for k in 4:
            cylinders[k].visible=delta.dot(normal.z)>.001
            var r:=.039-.0065*k
            var length:=maxf(.001,delta.length()*.25)
            cylinders[k].global_transform=Transform3D(turn.scaled_local(Vector3(r,length,r)),base+delta*(float(k)+.5)*.25)
        var secure:=S.hold(t,24.534,24.551,24.755,24.777)
        var span:=lerpf(.0215,.01465,secure)
        for j in 2:
            pad_tips[j].position=Vector3(span*(-1. if j==0 else 1.),0.,0.)
    for j in 2:
        var u:float=1. if j==0 else -1.
        var start:=Vector3(-.006,.049*u,.032)
        var end:=a if j==0 else b
        var p:=start
        var route:Array[Vector3]=[p]
        for k in 12:
            # Two fixed eyelets feed cable. Each curved lead terminates
            # in a straight vertical section before entering the ferrule.
            var bend:=1.-clampf(phase.z,.0,1.)
            var straight:=.034*bend+.011
            if j==0:straight=maxf(straight,.043*(1.-S.edge(t,24.777,24.848)))
            var axis:=tail_up if j==0 else lower_up
            var probe:=end+axis*straight
            var q:Vector3
            if k<9:
                var loop:=Vector3((.017 if j==0 else -.013)*bend,.009*u*bend,-.051*bend)
                if j==0:loop=loop.lerp(Vector3(.006,-.004,-.104),hang)
                else:loop=loop.lerp(Vector3(-.023,.007,-.109),lower_hang)
                var axis_in:=start+loop
                var axis_out:=probe+axis*(.010*bend+.001+.022*hang if j==0 else .010*bend+.001)
                q=start.bezier_interpolate(axis_in,axis_out,probe,float(k+1)/9.)
            else:
                q=probe.lerp(end,float(k-8)/3.)
            var segment:MeshInstance3D=harness[j*12+k]
            var wide:float=.016 if k<10 else (.018 if k==10 else .010)
            var joint_delta:=q-p
            var turn:=Basis(Quaternion(Vector3.UP,joint_delta.normalized())) if joint_delta.length_squared()>.00000001 else Basis.IDENTITY
            segment.transform=Transform3D(turn.scaled_local(Vector3(wide,.0014+joint_delta.length(),wide)),(q+p)*.5)
            p=q
            route.append(p)
        # The leads pay back into the two fixed eyelets. These stripes
        # travel at constant distances from the tips, not normalized UVs.
        for band in 4:
            var stripe:=lead_stripes[4*j+band]
            stripe.visible=false
            var remaining:=.029+.032*band
            for loc in range(12,0,-1):
                var length:=route[loc].distance_to(route[loc-1])
                if length>=remaining and length>.0001:
                    var point:=route[loc].lerp(route[loc-1],remaining/length)
                    stripe.visible=point.distance_to(start)>.004
                    var mat:=Basis(Quaternion(Vector3.UP,(route[loc]-route[loc-1]).normalized()))
                    stripe.transform=Transform3D(mat.scaled_local(Vector3(.0173,.0037,.0173)),point)
                    break
                remaining-=length
    # The split fitting rides the bottom lead all the way to the mate.
    var sleeve_axis:=-lower_up
    var sleeve_origin:=b+sleeve_axis*.009
    var sleeve_basis:=Basis(Quaternion(Vector3.UP,sleeve_axis))
    for i in 5:
        var y:float=[-.009,.004,-.023,.010,-.028][i]
        var portion:float=1. if i<3 else phase.y
        sleeve_parts[i].visible=portion>.001
        var dia:float=[.024,.026,.026,.028,.028][i]
        var sy:float=[.030,.006,.006,.009,.009][i]
        sleeve_parts[i].transform=Transform3D(sleeve_basis.scaled_local(Vector3(dia,sy*maxf(portion,.0001),dia)),sleeve_origin+sleeve_axis*y)

func _exit_tree()->void:
    held_girder.dispose()
    if r2_shell:r2_shell.restore()
    shin_edit.restore()

var waste_bank:Node3D
var bent_holder:Node3D
var bent_nose:Node3D
var heap_overburden:Array[Node3D]=[]
var spent_tape:Array[MeshInstance3D]=[]
var worn_lamp:MeshInstance3D
var debrisA:Array[Node3D]=[]
var lugs_c:Node3D
var scrap_bin:Array[Node3D]=[]
func _hospital_bin()->void:
    waste_bank=_node("Broken_Tool_Heap")
    waste_bank.position=Beats.HEAP
    # The bank is made from the same riveted wheels and crooked strips as
    # the first approach. The two discarded tools remain buried on one lip.
    var mass:=_node("Collapsed_Junk_Bank",waste_bank)
    for j in 4:
        for k in 7-j:
            var x:float=-2.85+.72*k+.095*(j%2)
            var z:float=1.05+.32*j+.27*sin(1.15*k)
            var p:=Vector3(x,-.224+.436*j,z)
            var angle:=Vector3(.21*cos(j+2*k),.465*sin(2.49*j+.91*k),.17*cos(k*1.49))
            _box(mass,p,Vector3(.85,.61,.96),[1,0,2,8][(j*3+k)%4],angle)
            if (j+k)%3!=0:
                var wheel:=_disc_at(mass,p+Vector3(-.009,.16,-.451),Vector3(.715,.342,.715),2 if j%2 else 3)
                wheel.rotation=angle+Vector3(1.53,.12,0.)
                for k2 in 2:
                    var hub:=_disc_at(mass,wheel.position-wheel.basis.y.normalized()*(.199+.023*k2),Vector3(.501-.218*k2,.052,.501-.218*k2),1 if k2==0 else 0)
                    hub.rotation=wheel.rotation
            else:
                _box(mass,p+Vector3(.03,.16,-.44),Vector3(.68,.098,.316),3,angle)
                for fin in 5:
                    _box(mass,p+Vector3(-.29+.11*fin,-.084,-.461),Vector3(.039,.39,.124),0,Vector3(.05,.11,.17))
    for j in 6:
        var socket:=Vector3(-1.02-.225*j,.048+.16*j,.405+.13*j)
        _pipe(mass,socket,socket+Vector3(-1.38,.368,.048),.235+.066*(j%2),1 if j%2 else 13)
        _pipe(mass,socket,socket+Vector3(.014,-.003,.0),.142+.062*(j%2),0)
    # A pair of unrelated discarded castings bears the treads. The common
    # top is the measured sole plane, not a flat path up the side of the bank.
    var ledge:=_node("DiscardedCastings",waste_bank)
    ledge.position=Beats.HEAP_ACTOR-Beats.HEAP
    ledge.rotation.y=Beats.HEAP_YAW
    for signum:float in [-1.,1.]:
        var off:=.38898*signum
        for j in 3:
            var depth:=.330+.025*j
            var z:=-.261+.34*j
            var h:=.274+.036*cos(j+signum)
            _box(ledge,Vector3(off,-.03353-h*.5,z),Vector3(.272+.053*j,h,depth),[2,8,1][j],Vector3(0.,.039*signum*(j-1),0.))
            _box(ledge,Vector3(off,-.432,z),Vector3(.471,.307,.525),[0,1,13][j],Vector3(.11*signum,.22*sin(j),.063))
            _box(ledge,Vector3(off+.2*signum,-.161,z+.03),Vector3(.126,.123,.243),[3,0,13][j],Vector3(.18,.3*j,.219*signum))
        for j in 6:
            var rim:=Vector3(.896*signum,-.331+.068*sin(1.3*j),-.677+.276*j)
            _box(ledge,rim,Vector3(.486,.343,.380),[2,3,0,8][j%4],Vector3(-.276,.91*j,.33*signum))
    for j in 5:
        var off:=Vector3(.106-.175*j,-.211-.031*j,.768+.058*cos(j))
        _pipe(ledge,off,off+Vector3(.419,-.054,.127),.151 if j%2 else .207,1 if j%3 else 8)
    # Interlock the old castings below the sole, with one buried gearbox
    # through the open centre rather than two isolated, matching pedestals.
    _box(ledge,Vector3(-.051,-.361,.017),Vector3(.641,.31,1.634),1,Vector3(.052,.11,-.13))
    for k in 5:
        var old:=Vector3(-.164+.086*k,-.191-.019*cos(k*1.8),-.483+.183*k)
        _pipe(ledge,old,old+Vector3(.108,-.015,.61),.163,13 if k%2 else 2)
    for k in 4:
        _box(ledge,Vector3(-.782+.48*k,-.377,.742+.057*cos(k)),Vector3(.67,.365,.531),[2,0,8,1][k],Vector3(.118,-.34*sin(k),.17))
    mass.position.z=1.034
    for j in 14:
        _box(mass,Vector3(-1.787+.238*j,-.361+.08*cos(j),-.094+.37*cos(.91*j)),Vector3(.307,.553,.571),[1,8,0,13][j%4],Vector3(.284*cos(.42*j),.9*cos(j),.29*sin(j)))
    mass.scale=Vector3(1.093,1.335,1.098)
    _batch_practicals(mass)
    _batch_practicals(ledge)
    # Low strata and overturned strips partially bury both tool handles.
    for j in 23:
        var col:float=float(j%5)*.133-.654
        var row:float=float(j/5)*.088-.203
        var v:=Vector3(col,.032+.024*cos(j*2.5),row)
        _box(waste_bank,v,Vector3(.127+.089*absf(sin(.32*j)),.066,.087),[0,13,1,2,8][j%5],Vector3(.13*cos(j),.52*sin(j*1.65),.31*cos(j*2.804)))
    for j in 7:
        var v:=Vector3(-.411+.047*j,.083+.018*sin(4.*j),-.173+.037*(j%3))
        _pipe(waste_bank,v,v+Vector3(-.122,.009,.138),.041,[2,3,13][j%3])
    # The lip hides both tools until the clamp shuffles the loose panels.
    # Two slim leaning sheets screen the close view; the broken rim in the
    # high rear view is farther down the slope, outside the claw travel.
    var old_opaque:=_opaque_props
    _opaque_props=true
    for j in 2:
        var cover:=_node("HeapOverburden_%s"%j,waste_bank)
        heap_overburden.append(cover)
        var high:=.255 if j==0 else .324
        var span:=.376 if j==0 else .266
        _box(cover,Vector3.ZERO,Vector3(.038,high,span),8 if j==0 else 13)
        _box(cover,Vector3(-.031,.024,span*.39),Vector3(.035,high*.76,.046),1)
        _box(cover,Vector3(-.035,-high*.38,0.),Vector3(.043,.046,span*.79),2,Vector3(.018,0.,0.))
        for k in 3:
            _box(cover,Vector3(-.024,.067*sin(k*1.24),-.088+.080*k),Vector3(.017,.039,.061),[9,3,8][k],Vector3(.06*k,0.,0.))
        _batch_practicals(cover)
    var rim:=_node("HeapOverburden_2",waste_bank)
    rim.position=Vector3(.458,1.169,-.862)
    _box(rim,Vector3.ZERO,Vector3(.660,.535,.116),1)
    _box(rim,Vector3(-.147,-.384,.068),Vector3(.381,.347,.190),8,Vector3(-.32,.12,.076))
    _box(rim,Vector3(.176,-.047,-.070),Vector3(.323,.124,.060),13,Vector3(.031,-.124,.281))
    _box(rim,Vector3(.021,.120,-.063),Vector3(.493,.037,.022),0,Vector3(0.,0.,-.12))
    _batch_practicals(rim)
    _opaque_props=old_opaque
    # The picked tool has a gold throat and a ceramic nose. The reject's
    # broken collar and hanging socket stay together on the ground.
    bent_holder=_node("Broken_gray_pen",waste_bank)
    _ferrule(bent_holder,-.13,.072,.066,12)
    _ferrule(bent_holder,-.082,.043,.081,1)
    _ferrule(bent_holder,.079,.157,.063,8)
    _ferrule(bent_holder,.117,.123,.076,10)
    _ferrule(bent_holder,.140,.147,.072,0)
    _box(bent_holder,Vector3(.042,.033,0.),Vector3(.087,.041,.062),1)
    _box(bent_holder,Vector3(.024,.054,0.),Vector3(.058,.009,.039),13)
    _pipe(bent_holder,Vector3(.141,0,0),Vector3(.175,-.011,.011),.016,8)
    _pipe(bent_holder,Vector3(.141,-.004,-.007),Vector3(.183,-.035,-.013),.012,13)
    _pipe(bent_holder,Vector3(.157,.024,-.003),Vector3(.171,.013,-.011),.015,10)
    bent_nose=_node("BrokenSocket",waste_bank)
    _ferrule(bent_nose,-.042,.037,.056,1)
    _ferrule(bent_nose,-.021,.016,.071,13)
    _ferrule(bent_nose,.038,.086,.038,2)
    _ferrule(bent_nose,.087,.115,.011,3)
    for i in 5:
        var rod:=_box(waste_bank,Vector3.ZERO,Vector3(.035,.016,.158),2 if i%2 else 13, Vector3(.039*i,-.15-.129*i,.19))
        spent_tape.append(rod)
    var stray:=_node("Bent_scrap",waste_bank)
    stray.position=Vector3(-.456,.076,.257)
    stray.rotation=Vector3(.65,-.978,.018)
    _ferrule(stray,-.12,.09,.068,0)
    _ferrule(stray,-.014,.086,.084,2)
    _ferrule(stray,.061,.106,.083,13)
    _pipe(stray,Vector3(.102,0.,0.),Vector3(.15,-.153,.039),.038,3)
    for j in 3: _ferrule(stray,-.079+.02*j,-.07+.02*j,.078,1)
    # The live tool is on the forward lip of the pile, not under R2's
    # left track. This battered shaft gives the selected handle a rest.
    _box(waste_bank,Vector3(-.093,.136,.104),Vector3(.047,.1476,.078),13)
    _box(waste_bank,Vector3(-.174,.123,.052),Vector3(.041,.186,.064),1)
    _box(waste_bank,Vector3(.150,.122,.251),Vector3(.019,.176,.022),2)
    _box(waste_bank,Vector3(-.209,.148,-.226),Vector3(.052,.1848,.061),1)
    _box(waste_bank,Vector3(-.281,.143,-.343),Vector3(.044,.215,.050),8)
    _box(waste_bank,Vector3(-.122,-.065,.193),Vector3(.432,.069,.186),1,Vector3(.048,-.27,.011))
    # The dead tool is still one piece. A dry, broken contact is visible
    # between the rusted sheath and a bent ceramic nose.
    for i in 13:
        var ang:=i*2.17
        var spot:=Vector3(-.099+.018*i,.042*cos(ang),.042*sin(ang))
        _box(bent_holder,spot,Vector3(.036 if i%2 else .054,.007,.025),[8,13,9][i%3],Vector3(ang,.11,.03))
    _ferrule(bent_holder,-.127,-.108,.085,13)
    _ferrule(bent_holder,.007,.029,.086,8)
    _ferrule(bent_holder,.160,.189,.043,12)
    _box(bent_holder,Vector3(.175,.023,-.001),Vector3(.040,.014,.036),9,Vector3(0.,.12,-.06))
    _box(welder,Vector3(.132,.037,.0),Vector3(.059,.018,.034),0)
    worn_lamp=_box(welder,Vector3(.132,.048,0.),Vector3(.047,.006,.022),5)
    live_diode.append(worn_lamp)
    for z:float in [-.035,.035]:
        live_diode.append(_box(welder,Vector3(.134,.004,z),Vector3(.038,.011,.004),5))


func _sort_tools(t:float)->void:
    waste_bank.visible=t>=20.85 and t<31.55
    if not waste_bank.visible:return
    var elapsed:=Beats.pace_time(t)-Beats.pace_time(23.04)
    var open_reject:=S.edge(t,23.447,23.533)
    var open_iron:=S.edge(t,23.797,23.866)
    heap_overburden[0].position=Vector3(-.470,.484,-.235)+Vector3(-.055,-.371,-.168)*open_reject+Vector3.UP*.083*sin(PI*open_reject)
    heap_overburden[0].rotation=Vector3(.03,.0,.0).lerp(Vector3(.92,.0,.0),open_reject)
    heap_overburden[1].position=Vector3(-.574,.549,-.036)+Vector3(-.067,-.374,.248)*open_iron+Vector3.UP*.087*sin(PI*open_iron)
    heap_overburden[1].rotation=Vector3(-.04,.0,.0).lerp(Vector3(-.85,.0,.0),open_iron)
    var pull:=S.hold(t,23.541,23.593,23.653,23.704)
    var at:=Beats.HEAP+Vector3(-.158,.285,-.130)+Vector3(-.013,.108,-.015)*pull
    var axis:=Vector3(-.453,.033+.111*pull,-.891).normalized()
    bent_holder.global_transform=_tool_frame(at,at+axis)
    bent_nose.global_transform=bent_holder.global_transform*Transform3D(Basis(Vector3.BACK,-.096),Vector3(.229,0.,0.))
    if t>=23.04 and t<23.784:
        var sweep:=S.hold(t,23.04,23.091,23.397,23.473)
        var search:=bent_holder.global_transform
        search.origin+=sweep*Vector3(-.016+.041*sin(5.9*elapsed),.210+.038*cos(7.4*elapsed),.082*sin(8.3*elapsed))
        var take:=S.edge(t,23.709,23.784)
        var iron:=_tool_frame(Beats.HEAP+Vector3(-.023,.252,.149),Beats.HEAP+Vector3(-.86167,.288,-.39564))
        search=search.interpolate_with(iron,take)
        search.origin.y+=sin(PI*take)*.146
        cast.retained_grip(t,search,Transform3D.IDENTITY)
    for j in 5:
        var x:=S.edge(t,23.548,23.630) if j<2 else S.edge(t,23.869,23.956)
        var p:=Vector3(-.323-.104*(j%2)+.045*j,.158,-.010+.343*(1. if j>1 else 0.))
        var rake:=S.hold(t,23.04+.047*j,23.102+.047*j,23.153+.047*j,23.235+.047*j)
        p.x+=.059*sin(6.*elapsed+j*.7)*rake
        p.y+=.053*rake+.028*sin(PI*x)-.115*x
        p.z+=(-.119 if j<2 else .126)*x
        spent_tape[j].position=p
        spent_tape[j].rotation.x=.17-.87*x

const R2ServiceShell=preload("res://opening/cinema/r2_service_shell.gd")
var r2_shell:=R2ServiceShell.new()

const BackService=preload("res://opening/cinema/back_service.gd")

func _work_fx(t:float,shin:Transform3D)->void:
    # A pulse is born on the arc, not at the handle. Once born its world
    # origin is the point the nozzle touched THEN; it cannot follow a lift.
    var age:=Beats.pace_time(t)
    var first:=t<Beats.KIT_CUT
    var panel:=t>=Beats.PANEL_WELD and t<Beats.B_WELD
    var start:=Beats.A_WELD if first else (Beats.PANEL_WELD if panel else Beats.B_WELD)
    var finish:=Beats.A_END if first else (Beats.PANEL_END if panel else Beats.B_END)
    var at:=Beats.pace_time(start)
    for j in bad_air.size():
        var puff:=bad_air[j]
        puff.visible=false
        if t<start or t>finish+.72:continue
        var life:=.684
        var birth:=at+life*(floorf((age-at)/life-float(j)*.125)+float(j)*.125)
        if birth<at or birth>=Beats.pace_time(finish):continue
        var then:=Beats.pace_source(birth)
        var release:=Beats.patch_a(then,shin)
        if not first:
            # R00 is stationary across the torch and all visible smoke births.
            release=BackService.point(then,cast.partner) if panel else TrackWork.tack_point(then,cast.partner)
        var u:float=(age-birth)/life
        var r:=.013+.108*u
        puff.global_position=release+Vector3((-.065+.014*sin(7.*u+j))*u,.301*u,(.042+.025*sin(u*3.+1.1+j))*u)
        puff.scale=Vector3(r,r*1.39,r)
        puff.visible=true
        var mat:=puff.material_override as StandardMaterial3D
        mat.albedo_color=Color(.57,.631,.653,(1.-u)*.422)
    for j in loose_arc.size():
        var arc:=loose_arc[j]
        arc.visible=false
        if t<23.566 or t>=23.691:continue
        var hit:=(age-Beats.pace_time(23.566))-.011*j
        if hit>.31:hit-=.31
        if hit<0. or hit>.186:continue
        var point:=bent_holder.to_global(Vector3(.185,.030,-.012))
        var speed:=Vector3(-.622+.693*cos(j*2.9),1.10+.56*sin(j*2.31),-.458+.37*cos(j*.48))
        var end:=point+speed*hit+Vector3.DOWN*3.4*hit*hit
        var prev:=maxf(0.,hit-.047)
        _bar(arc,point+speed*prev+Vector3.DOWN*3.4*prev*prev,end,.0059)

# The ceramic nose touches first. The released grip rotates around that
# contact until the barrel and two worn edges are load-bearing. No toss,
# tracking glance, magnet to the stand, or resetting pose on a direct seek.
var contact_hull:=PackedVector3Array()
func _floor_pose(t:float)->Transform3D:
    if contact_hull.is_empty():
        for n:MeshInstance3D in welder.find_children("*","MeshInstance3D",true,false):
            if n in live_diode:continue
            var at:=welder.global_transform.affine_inverse()*n.global_transform
            for v:Vector3 in n.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:contact_hull.append(at*v)
    var set_basis:=Basis(Vector3(0.8313634272, -0.5013567701, -0.2397420555),Vector3(0.5416081323, 0.8275969836, 0.1474578083),Vector3(0.1244808403, -0.2524373483, 0.9595727921)).orthonormalized()
    var level:=Basis(Vector3.UP,.273637)*Basis(Vector3.BACK,.0221830565)*Basis(Vector3.RIGHT,.11012065)
    var elapsed:=Beats.pace_time(t)-Beats.pace_time(Beats.SET_DOWN)
    var u:=clampf(elapsed/.270,0.,1.)
    var tilt:=set_basis.slerp(level,u*u)
    var low:=INF
    if u<1.:
        for p in contact_hull:low=minf(low,(tilt*p).y)
    else:low=-.04291968
    var point:=Vector3(-1.1183724313, 0.1598389711, -10.2656822205)+(set_basis.x-tilt.x)*Beats.TOOL_LENGTH
    point.y=S.FLOOR-low+.000001
    return Transform3D(tilt,point)

func _weld(t:float)->void:
    var first:bool=t<Beats.KIT_CUT
    var second:bool=not first
    var panel:bool=t>=Beats.PANEL_TOOL_IN and t<Beats.PANEL_TOOL_OUT
    _sort_tools(t)
    welder.visible=t>=20.85 and t<35.
    nozzle.visible=welder.visible
    tip_contact.visible=false
    weld_light.visible=false
    arc_pin.visible=false
    tack_wire.hide()
    tack_arc.hide()
    welding=false
    if not welder.visible:
        for node in bad_air:node.visible=false
        for node in loose_arc:node.visible=false
        return
    var hand:Vector3=case_a.global_position if first else Beats.B_DOCK
    var axis:=Beats.kit_axis(t,first)
    if t<22.67:
        axis=(case_a.global_basis*Vector3(.879,-.475,0.)).normalized()
    if first and t>=Beats.GET_A and t<Beats.A_RELEASE:
        hand=Beats.jaw_path(t,(cast.bones.LowerLeg_L as Node3D).global_transform)
    if t<24.279:
        var pick:=S.edge(t,23.878,24.037)
        var lifted:=S.edge(t,23.907,23.997)
        hand=Beats.HEAP+Vector3(-.023,.252,.149)+Vector3(-.044,.334,-.019)*pick
        if t>=24.077:hand=cast.claw_world
        axis=Vector3(-.83867,.036,-.54464).normalized().slerp(Vector3(-.829,.23,-.51).normalized(),lifted)
        if t>=24.077:
            axis=Vector3(-.924,.251,.099).normalized().slerp(Beats.A_REST.normalized(),S.edge(t,24.058,24.221))
    var held:bool=(23.876<=t and t<24.300) or (Beats.GET_A<=t and t<Beats.A_RELEASE) or (Beats.GET_B<=t and t<Beats.SET_DOWN) or panel
    var diode_clock:=23.876 if t<Beats.GET_A else (Beats.GET_A if first else Beats.GET_B)
    if panel:diode_clock=Beats.PANEL_TOOL_IN
    var on:=held and fposmod(Beats.pace_time(t)-Beats.pace_time(diode_clock),.338)<.177
    for diode in live_diode:diode.visible=on
    var frame:=_tool_frame(hand,hand+axis)
    if panel or (second and t>=Beats.GET_B and t<Beats.SET_DOWN):
        frame=(cast.bones.Hand_R as Node3D).global_transform.orthonormalized()*cast.seated_iron()
    elif second and t>=Beats.SET_DOWN:
        frame=_floor_pose(t)
    welder.global_transform=frame
    if second and t>=33.962:
        var contact:=S.edge(t,33.962,34.12)
        var center:=frame*Vector3(.106,.0,.0)
        tip_contact.global_position=Vector3(center.x,S.FLOOR+.002,center.z)
        tip_contact.rotation.y=-atan2(frame.basis.x.z,frame.basis.x.x)
        tip_contact.scale=Vector3(.417,.001,.085)
        tip_shade.albedo_color=Color(.028,.041,.05,.32*contact)
        tip_contact.visible=contact>.001
    if 23.784<=t and t<24.453 or 24.9<=t and t<26.147 or 28.<=t and t<31.16:
        cast.retained_grip(t,frame,patch_amber.global_transform)
    # The nozzle is a fixed child of the handle. Its transform never changes.
    weld_point=frame*Vector3(Beats.TOOL_LENGTH,0.,0.)
    var live:bool=(first and t>=Beats.A_WELD and t<Beats.A_END) or (panel and t>=Beats.PANEL_WELD and t<Beats.PANEL_END) or (second and t>=Beats.B_WELD and t<Beats.B_END)
    if live:
        var shin:Node3D=cast.bones.LowerLeg_L
        var target:Vector3=Beats.patch_a(t,shin.global_transform) if first else (BackService.point(t,cast.partner) if panel else TrackWork.tack_point(t,cast.partner))
        var gap:=BackService.NOSE_CLEAR if panel else TrackWork.NOSE_CLEAR
        var projected:=weld_point if first else weld_point+frame.basis.x*gap
        welding=projected.distance_to(target)<(.004 if first else .0018)
        # At the tack, the ceramic ends before the seam; arc and smoke
        # start on the work instead of obscuring a hovering prop.
        if welding and second:
            var wire_tip:=weld_point+frame.basis.x*(gap-.0053)
            _bar(tack_wire,weld_point,wire_tip,.0012)
            _bar(tack_arc,wire_tip,target,.0023)
            weld_point=target
        if welding:
            var flash:=.47+.53*absf(sin(Beats.pace_time(t)*64.))
            weld_light.global_position=weld_point-.018*frame.basis.x
            weld_light.visible=true
            weld_light.light_energy=.16+.36*flash
            arc_pin.visible=true
            arc_pin.global_position=weld_point
            arc_pin.scale=Vector3.ONE*(.019+.024*flash)
    _work_fx(t,(cast.bones.LowerLeg_L as Node3D).global_transform)

# Only the light, heat and sparks are time-gated. B07 itself belongs to
# the rig; sample its authored rim markers after the final chest pose.
func _make_ignition()->void:
    ignition=_node("D02_Restart_Insert")
    ignition.visible=false
    var ink:=Shader.new()
    ink.code=FilmJet.FLAME_SHADER.code.replace("TIME","film_time").replace("shader_type spatial;","shader_type spatial;\nuniform float film_time;")
    var rear:Node3D=cast.bones.Chest.get_node("BOOSTER_D02")
    for name in ["D02_Nozzle_L","D02_Nozzle_R"]:
        throats.append(rear.get_node(name) as Node3D)
        var glow:=_disc_at(ignition,Vector3.ZERO,Vector3.ONE,5)
        flares.append(glow)
        var beam:=_node("FilmPlume",ignition)
        jets.append(beam)
        for core in [false,true]:
            var tint:=Color(.62,.92,1.) if core else Color(.066,.48,1.)
            var length:=.61 if core else .94
            var phase:=.35 if core else 0.
            var m:=FilmJet.attach_tube(beam,.021 if core else .042,length,tint,phase)
            m.shader=ink
            m.set_shader_parameter("tube_length",length)
            m.set_shader_parameter("phase_offset",phase)
            m.set_shader_parameter("flame_tint",tint)
            beam.get_child(beam.get_child_count()-1).set_meta("FX_NO_OUTLINE",true)
            jet_inks.append(m)
    var puff:=SphereMesh.new()
    puff.radial_segments=7
    puff.rings=3
    for _i in 6:
        var vapor:=_mesh(ignition,puff,Vector3.ZERO,Vector3.ONE,
            _surface(Color(.39,.43,.47,.0),true,true))
        vapor.set_meta("sera_outline_occluder_only",false)
        restart_smoke.append(vapor)
    pilot_light=OmniLight3D.new()
    pilot_light.omni_range=1.15
    ignition.add_child(pilot_light)
    for i in 18:
        spatters.append(_box(ignition,Vector3.ZERO,Vector3(.01,.01,.04),5 if i%3==0 else (4 if i%3==1 else 7)))

func _ignition_at(t:float)->void:
    ignition.visible=t>=70.94 and t<76.55
    if not ignition.visible:
        for fx in jets+spatters+flares+restart_smoke:fx.hide()
        pilot_light.visible=false
        pilot_light.light_energy=0.
        for m in jet_inks:
            m.set_shader_parameter("strength",0.)
            m.set_shader_parameter("burst",0.)
        return
    var now:=Beats.pace_time(t)
    # Light and the first pressure wave are ordinary seconds, not the
    # former overcranked insert clock. Retries keep their original dates.
    var burn:=now-Beats.pace_time(S.BOOST_LIGHT)
    var on:=smoothstep(.005,.132,burn)*(1.-S.edge(t,76.262,76.497))
    var launch:=smoothstep(.005,.20,burn)*(1.-smoothstep(.44,1.28,burn))+.85*S.hold(t,75.89,76.123,76.197,76.327)
    var spit:=0.
    var age:=100.
    var attempt:=0
    for j in MISFIRES.size():
        var tail:=now-Beats.pace_time(MISFIRES[j])
        if tail<0.:continue
        age=tail
        attempt=j
        spit=(1.-smoothstep(.025,.12+.018*j,age))*(.85+.065*j)
    if burn>=0.:
        age=burn
        attempt=MISFIRES.size()
        spit=0.
    # Sparks first, then a short weak jet and several broken puffs. Use the
    # film clock so seeks and slow shots do not get different FX histories.
    var cough:=smoothstep(.095,.126,age)*(1.-smoothstep(.178,.245,age)) if burn<0. else 0.
    var radius:=1. if attempt==MISFIRES.size() else .88+.078*attempt
    for i in 2:
        var pod:=throats[i]
        var side:=float(2*i-1)
        var port:=pod.global_position
        var base:=pod.global_basis.orthonormalized()
        var heat:=on+spit*(1. if i==attempt%2 else .32)
        flares[i].visible=heat>.08
        var disc:=base*Basis(Vector3.RIGHT,PI*.5)
        var size:=Vector3(.061,.006,.061)*maxf(.05,heat)
        flares[i].global_transform=Transform3D(disc.scaled_local(size),port)
        var exhaust:=jets[i]
        var retry:=cough*(.51 if i==attempt%2 else .22)
        exhaust.visible=on>.001 or retry>.015
        if exhaust.visible:
            var tilt:=Basis.looking_at(-Vector3(.16*side,.058-.693*S.hold(t,75.89,76.187,76.262,76.391),1.).normalized(),Vector3.UP)
            var path:=base.slerp(tilt,.86)
            var wide:=.72+.24*on
            var room:=.16+.66*S.edge(t,72.58,73.17)+.192*S.hold(t,75.72,76.12,76.188,76.34)
            if burn<0.:
                path=base
                wide=.73+.06*cough
                room=.23+.12*cough
            exhaust.global_transform=Transform3D(path.scaled_local(Vector3(wide,wide,room)),port)
        for j in 2:
            var m:=jet_inks[i*2+j]
            m.set_shader_parameter("film_time",now)
            m.set_shader_parameter("strength",maxf(on,retry))
            m.set_shader_parameter("burst",.124*launch)
    for i in restart_smoke.size():
        var smoke:=restart_smoke[i]
        var puff_age:=age-.135-.052*float(i%3)
        smoke.visible=burn<0. and puff_age>0. and puff_age<.27
        if not smoke.visible:continue
        var index:=(attempt+floori(float(i)/3.))%2
        var pod:=throats[index]
        var base:=pod.global_basis.orthonormalized()
        smoke.global_position=pod.global_position+base.z*(.06+.62*puff_age) \
            +Vector3.UP*(.36*puff_age)+base.x*.023*sin(float(i)*2.2)
        var radius_m:=.08+.33*puff_age
        smoke.scale=Vector3(radius_m,radius_m*1.21,radius_m)
        var mat:=smoke.material_override as StandardMaterial3D
        mat.albedo_color.a=.23*smoothstep(0.,.034,puff_age)*(1.-smoothstep(.06,.27,puff_age))
    for i in spatters.size():
        var m:=spatters[i]
        var dt:=age-.006*float((i*5)%7)
        var life:=.105+.016*float((i+2)%7)
        m.visible=dt>=0. and dt<life
        if not m.visible:continue
        var index:=attempt%2 if i%4 else (attempt+1)%2
        var origin:=throats[index].global_position
        var spin:=throats[index].global_basis.orthonormalized()
        var arc:=float(i)*2.403+float(attempt)*1.71
        var speed:=radius*(1.22+.36*float(i%5))
        var ray:=(spin*Vector3(cos(arc),sin(arc),1.08)).normalized()*speed
        var travel:=origin+ray*dt+Vector3.DOWN*2.44*dt*dt
        var trail:=(ray+Vector3.DOWN*4.88*dt).normalized()*(.044+.039*radius)
        # At birth a full streak would start inside the rear plate.
        # Grow from the rim until its entire tail is outside the housing.
        var tail:=travel-trail
        if (tail-origin).dot(spin.z)<0.:tail=origin
        _bar(m,tail,travel,.013*(1.-dt/life)+.003)
    pilot_light.visible=spit>.009 or on>.005
    var center:=throats[0].global_position.lerp(throats[1].global_position,.5)
    pilot_light.global_position=center+throats[0].global_basis.z.normalized()*.103
    pilot_light.light_color=Color("ffc879") if on<.001 else Color("80dfff")
    pilot_light.light_energy=1.85*spit+.78*on+1.28*launch

func _arc(t: float) -> void:
    var hit:Vector3=Vector3.ZERO
    var time:float=-9.
    var density:=1.
    if welding:
        hit=weld_point
        time=.044+fposmod(Beats.pace_time(t)*1.32,.141)
        density=.52
    elif B.roof_age(t)>.278 and B.roof_age(t)<.381:
        hit=Vector3(-2.656,.193,-10.045)
        time=(B.roof_age(t)-.278)*1.94
        density=.21
    elif t>=76.55 and t<77.25:
        hit=cast.rescue.strike_point()
        time=t-76.55
        density=1.38
    for i in sparks.size():
        var e:=time-i*(.003 if t>=76.55 and t<77.25 else .011)
        var a:=i*2.39996
        var spark:=sparks[i] as Node3D
        spark.visible=e>0. and e<.49+.11*sin(a)
        if not spark.visible:continue
        var v:=Vector3(cos(a)*1.5,1.59+.79*sin(2.*a),sin(a)*1.32)
        if t>=76.55 and t<77.25:
            v=Vector3(-1.31-.96*sin(a*.47),.57+2.81*sin(a),2.49+1.73*cos(a))
        spark.global_position=hit+(v*e-Vector3.UP*4.83*e*e)*density
        spark.rotation=Vector3(a,0.,6.7*e+a)
        spark.scale=Vector3(.005,.013+.033*absf(cos(43.*e+a)),.005) if welding else Vector3(.018,.065,.019)
        spark.visible=spark.position.y>S.FLOOR

# A pair of short, asymmetric sputters at the near end of the real
# visor. Reuse the existing 17 arc streaks. _arc resets them on every
# sample, so no particles are carried through a cut or a backwards seek.
func _sensor_arc(t:float)->void:
    if t<78.91 or t>79.445:return
    # End-of-strip seam sampled on NeckPitch at the two electrical faults.
    # Keep their world marks after birth, even while the head falls away.
    for i in sparks.size():
        var trail:=sparks[i] as MeshInstance3D
        var second:=i>=11
        var dt:=t-(79.06 if second else 78.91)-.005*float(i%11)
        var phase:=float(i)*2.39996
        var life:=.18+.13*absf(sin(phase*1.88))
        trail.visible=dt>0. and dt<life
        if not trail.visible:continue
        var origin:=Vector3(1.08684,.98195,1.86018) if second else Vector3(1.08603,.9542,1.87971)
        var v:=Vector3(-.30+1.33*cos(phase),.47+1.81*sin(phase),1.51+.92*cos(phase*1.71))
        if second:v*=.67
        var end:=origin+dt*v+Vector3.DOWN*5.1*dt*dt
        var direction:=(v+Vector3.DOWN*10.2*dt).normalized()
        var length:=minf(dt*v.length(),.041+.068*absf(cos(phase)))
        _bar(trail,end-direction*length,end,.005+.011*(1.-dt/life))

func _dust(t: float) -> void:
    var escape := S.hold(t,54.,54.38,62.53,63.27)
    var scale_fx := S.hold(t,8.8,9.61,14.36,15.5)+S.hold(t,44.,47.92,74.,76.13)
    for i in haze.size():
        var bit:=haze[i] as Node3D
        bit.visible=scale_fx>.01
        if not bit.visible:continue
        var a:=i*2.39996
        var age:=fposmod(t*.79+i*.173,1.)
        var dist:=.88+age*.95
        var w:=.08+.42*sin(PI*age)
        var loc:Vector3 = cast.salvage.global_position+Vector3((2.15+age*.82)*signf(sin(a)),.13+age*.54,cos(a)*3.2)
        if i%3==1 and escape>.01:
            loc=cast.partner.global_position+Vector3(.53*sin(a),.08+.35*age,-.23-dist*age)
            w*=.58
        if i%3==1 and t>=62.95 and t<63.95:
            # Ground stays still under both attempts. Two low scuffs trail off.
            age=clampf((t-(62.97 if i<6 else 63.42)-.023*(i%6))/.41,0.,1.)
            loc=Vector3(1.99+.08*age,.024+.085*age,1.78-.33*age+.055*sin(a))
            w=.135*sin(PI*age)
            bit.visible=w>.002
            if not bit.visible:continue
        bit.global_position=loc
        bit.scale=Vector3(w*1.9,w*.75,w*1.53)*maxf(.02,scale_fx)
        bit.rotation=Vector3(.13*sin(a),a,.27*cos(a))

func sample(t: float,after: bool) -> void:
    held_girder.present(true)
    var display:=t
    var cut:String=S.SHOTS[S.shot_index(display,after)][2]
    t=S.remap(t)
    set_meta(&"cinema_clock",t)
    pieces.visible=true
    verge.visible=t<25.
    refuge.visible=display>=61.29 and display<75.
    # The two background flats must not jump back when the pod leaves
    # the shot. Restore the yard on the existing cut after the run-out.
    _stage_bay(refuge.visible or cut=="10D")
    # The original steel offcut now belongs to the pile. It is not
    # dropped from an unrelated overhead point in the middle of a cut.
    pursuit_stage.bank(self,t)
    offcut.visible=true
    slate.visible=t<20.85
    shack.visible=t>=35. and t<65.5
    if shack.visible:
        # The outside ribs are caught by the approaching apron before the
        # swept body reaches the old roof mark, not after it overlays them.
        _bend_roof(B.roof_age(t))
    # The roadside wreckage is already there when the follow camera cuts
    # in; its old actor-clock gate showed it partway through the same shot.
    wreck.visible=(t>=54. or cut=="07D") and t<62.5
    rail.visible=false
    _box_story(t)
    # Seven real skinned links, never a second dummy track or painted front hub.
    dropped.visible=false
    hub_paint.visible=false
    spindle.visible=t<20.85
    spindle.position=Vector3(.31,0.,2.27)
    bent.visible=t<20.85
    bent.global_transform=Beats.seal_pose(t)
    r2_shell.apply(true)
    raw_slot.visible=t>=16.5
    # This is the reverse setup, not a loose panel suspended behind the
    # amber offer. Reveal the stock only when the matching rest is on set.
    tread_clip.visible=t>=Beats.KIT_CUT
    back_plate_bead.visible=t>=Beats.PANEL_END
    if raw_slot.visible:
        var r2:Node3D=cast.partner
        var mount:Transform3D=r2.global_transform.orthonormalized()*Transform3D(Basis(Vector3.UP,Beats.BACK_RIM),Beats.BACK_CENTRE)
        raw_slot.global_transform=mount
        if t<Beats.GET_PLATE_B:
            mount=Beats.PANEL_STAND
        elif t<Beats.LOCK_B:
            mount=(cast.bones.Hand_R as Node3D).global_transform.orthonormalized()*Beats.PANEL_GRASP
        tread_clip.global_transform=mount

    spool.visible=false
    if t<89.:
        # The same sort of ring is being quietly checked at the bench.
        # Keep it in the real working claw throughout this scene, rather
        # than letting the pair pose motionless beside an idle prop.
        spool.global_position=cast.claw_world+Vector3(-.027,-.011,.021)
        spool.rotation=Vector3(.75+.23*S.edge(t,39.1,39.67),.30+.16*S.edge(t,38.61,40.01),.18)
    else:
        spool.rotation=Vector3(PI/2,0,0)
        spool.global_position=cast.grip_world.lerp(cast.partner.global_position+Vector3(-.59,.37,-.01),S.edge(t,93.9,95.05))
    var film_weight:=grade.sample(t,after)
    var ink:=Color(.065,.074,.091,.35)
    contact_shade.albedo_color=Color("202329").lerp(ink,film_weight)
    partner_shade.albedo_color=Color(ink,.35*film_weight)
    for i in shadows.size():
        var actor: Node3D = [cast.player,cast.partner,cast.salvage][i]
        shadows[i].visible=actor.visible and (i!=1 or film_weight>.001)
        shadows[i].scale=(MARK_OUT[i] as Vector3).lerp(MARK_IN[i],film_weight)
        shadows[i].global_position=Vector3(actor.global_position.x,lerpf(-.026,S.FLOOR+.008,film_weight),actor.global_position.z)
    rig_shade.visible=t>42. and t<47.79
    rig_shade.global_position=Vector3(-.35,S.FLOOR+.009,-17.+S.edge(t,42.,45.62)*6.3)
    _light(t,film_weight)
    var shot_tone:Vector3=arrival_photo.sample(cut,key if _owned_key else null,env if _owned_env else null,lamp)
    grade.set_scene_tone(shot_tone * MiddleTone.at(cut))
    # Fixed wet-scrap reflection anticipates the right track contact.
    tread_bounce.visible=cut in ["08D","09A"]
    tread_bounce.light_energy=lerpf(.24,.41,S.edge(display,58.361,59.81)) if cut=="08D" else .64
    _scan(t)
    _weld(t)
    field_repair.sample(t,self)
    _ignition_at(display)
    _arc(t)
    _dust(t)
    pursuit_stage.sample(self,t,display)
    _sensor_arc(display)
    cast.rescue.sample(display,cast,self)

func release_for_battle() -> void:
    # The opening lesson borrows this exact actor and its carried offcut.
    # A distinct combat owner must not inherit the movie-only visual.
    held_girder.present(bool(cast.player.get_meta("opening_combat_owner",false)))
    r2_shell.apply(false)
    _stage_bay(false)
    _ignition_at(S.END)
    grade.leave()
    _light(S.END,0.)
    arrival_photo.sample("",key if _owned_key else null,env if _owned_env else null,lamp)
    pieces.hide()

# The actors' shelter remains one addressable prop, not a second crash set.
# Origami bends are driven by measured sections of the same rusty post.
func _roof()->void:
    canopy=_node("Canopy",shack)
    for k in 2:
        var foot:=_node("Gusset_"+str(k),canopy)
        steel_feet.append(foot)
        _box(foot,Vector3.ZERO,Vector3(.452,.295,.47),0)
        _box(foot,Vector3(0.,-.079,0.),Vector3(.52,.143,.54),12)
        for i in 2:
            _disc_at(foot,Vector3(-.183+.363*i,.146,.174),Vector3(.058,.038,.058),10)
        _batch_practicals(foot)
        for i in 4:
            var span:=_node("Stanchion_%s_%d"%[k,i],canopy)
            posts.append(span)
            _box(span,Vector3.ZERO,Vector3(.163,.845,.192),1)
            _box(span,Vector3(.019,.009,.129),Vector3(.249,.83,.073),16 if k==0 else 3)
            _box(span,Vector3(-.091,.007,-.008),Vector3(.022,.84,.039),12)
            _box(span,Vector3(.012,.303,.008),Vector3(.223,.116,.283),2)
            _box(span,Vector3(-.007,.316,.166),Vector3(.278,.058,.042),12)
            _box(span,Vector3(-.016,.246,.166),Vector3(.238,.026,.011),8)
            _box(span,Vector3(.066,.152,.172),Vector3(.037,.191+.076*sin(i*7.1),.013),13,Vector3(0.,0.,-.021))
            if k==0 and i in [0,1,2]:
                # Original faded safety side, with broken-up paint across
                # the flange. It follows the bent section, never the camera.
                _box(span,Vector3(.019,-.188,.169),Vector3(.209,.047,.009),16,Vector3(0.,0.,-.04+.039*i))
                _box(span,Vector3(-.040,-.128,.167),Vector3(.078,.021,.008),10)
            if (i+k)%3==0:
                _box(span,Vector3(-.089,-.179,-.023),Vector3(.036,.252,.217),8,Vector3(.092,0.,0.))
                _box(span,Vector3(-.108,-.179,-.023),Vector3(.031,.199,.172),14,Vector3(.092,0.,0.))
            for side:float in [-.095,.095]:
                var rivet:=_disc_at(span,Vector3(side,.314,.194),Vector3(.045,.03,.045),10)
                rivet.rotation.x=PI*.5
            _batch_practicals(span)
    for i in 5:
        var rib:=_node("Roof_%d"%i,canopy)
        ribs.append(rib)
        if i==2 or i==3:
            # Divide the two existing stock sheets along their old ribs.
            # Their dimensions, gray palette and patch do not change.
            var slices:Array[Node3D]=tin if i==3 else adjacent_tin
            for j in 8:
                var riv:=_node("Tear_%02d"%j,rib)
                slices.append(riv)
                riv.position.z=-.77+.22*j
                _roof_slice(riv,i,j)
                _batch_practicals(riv)
        else:
            _roof_slice(rib,i,-1)
            _batch_practicals(rib)
    for j in 32:
        var flake:=_node("Sheared_%02d"%j,canopy)
        shards.append(flake)
        _box(flake,Vector3.ZERO,Vector3(.137+.041*cos(j*1.73),.024,.144+.054*sin(j*.62)),[2,1,2,2,10,2][j%6])
        _box(flake,Vector3(.035,.01,0.),Vector3(.061,.02,.108),3 if j%5==0 else 14,Vector3(.12,.36,.62))
        _batch_practicals(flake)

func _roof_slice(n:Node3D,i:int,j:int)->void:
    # Every panel is the same overlapping stock. Cutting it along long
    # lengths breaks the original ribs, flange, patch and pitting; it does
    # not introduce clean paint, an outline of special color, or new bolts.
    var l:=1.760 if j<0 else .220
    var z:=0. if j<0 else -.77+.22*j
    _box(n,Vector3.ZERO,Vector3(.969,.043,l),2)
    for k in 5:
        var u:float=-.39+.192*k
        var dent:=.011 if (i==1 and k==2) or (i==4 and k==1) else 0.
        _box(n,Vector3(u,.038-dent,0.),Vector3(.086,.054,l),2)
        _box(n,Vector3(u-.05,.026-dent,0.),Vector3(.042,.054,l),2,Vector3(0.,0.,.542))
        _box(n,Vector3(u,-.026,0.),Vector3(.055,.031,l),1)
    _box(n,Vector3(.466,.017,.0),Vector3(.043,.057,l),12)
    for side:float in [-.362,.362]:
        _box(n,Vector3(side,-.041,0.),Vector3(.056,.055,l),1)
    var shift:=.169*cos(i*2.81)
    var lo:=maxf(z-l*.5,-.173)
    var hi:=minf(z+l*.5,.183)
    if hi>lo+1.e-5:
        var mark:=(lo+hi)*.5-z
        _box(n,Vector3(shift,-.065,mark),Vector3(.357,.029,hi-lo),13,Vector3(0.,.08,0.))
        _box(n,Vector3(shift,-.083,mark),Vector3(.286,.019,hi-lo),1,Vector3(0.,.064,0.))
    for mark:float in [-.752,.142,.746]:
        if absf(mark-z)>l*.5-.011:continue
        for side:float in [-.365,.359]:
            _disc_at(n,Vector3(side,.067,mark-z),Vector3(.047,.021,.047),10)
    # Narrow bottom flange and its underside lap appear on the exposed
    # ends of both unbroken and divided members.
    if j<0 or j==0:_box(n,Vector3(0.,-.053,-.854 if j<0 else -.084),Vector3(.979,.152,.134),0)

func _bend_roof(age:float)->void:
    var a:=B.buckle(57.2+age)
    var w:float=a.y
    var peel:float=a.z
    var machine_z:float=cast.salvage.global_position.z
    var apron_z:=machine_z+3.19
    work_shade.scale=Vector3(4.67-2.483*w,.008,3.37-1.74*peel)
    work_shade.position.x=.061-.787*w
    work_shade.position.z=.31+.851*w
    # The original stool and the dead case are loose scrap, too. They
    # clear the advancing sill rather than going through its lower lip.
    var fixture_age:=age+.902
    var loose:=S.edge(fixture_age,-.229,.232)
    roof_seat.position=Vector3(-.82,0.,-.077)+Vector3(-2.513,.039,2.11)*loose
    roof_seat.position.y+=.146*sin(PI*loose)
    roof_seat.position.z+=.711*S.edge(fixture_age,-.221,-.015)
    roof_seat.rotation.y=-.62*loose
    var case_swing:=S.edge(fixture_age,-.262,.061)
    scan_bin.position=Vector3(3.19,0.,-1.641)+Vector3(1.78,.01,.876)*case_swing
    # Let the sill first push the loose bin and the adjacent cabinet
    # parallel to its own motion, before either one spins off the side.
    scan_bin.position.z+=clampf((age+1.7573)/B.ROOF_FORCE_SPEED,0.,.699)*(1.-case_swing)
    scan_bin.position.y+=.11*sin(PI*case_swing)
    scan_bin.rotation.y=-.51*case_swing
    var hook:=S.edge(fixture_age,-.177,.234)
    roof_left_stock.position=Vector3(-1.95,0.,-.62)+Vector3(-2.204,.02,1.29)*hook
    roof_left_stock.position.y+=.116*sin(PI*hook)
    roof_left_stock.rotation=Vector3(-.009,.48,.19)*hook
    var slide:=S.edge(fixture_age,-.218,.170)
    roof_right_stock.position=Vector3(2.024,0.,-.46)+Vector3(2.93,.011,1.884)*slide
    roof_right_stock.position.z+=clampf((age+1.5778)/B.ROOF_FORCE_SPEED,0.,.628)*(1.-slide)
    roof_right_stock.position.y+=.05*sin(PI*slide)
    roof_right_stock.rotation=Vector3(.066,-.54,.214)*slide
    for k in 2:
        # One measured contact cue per side. Bent sections keep their own
        # overlap and remain in the final crushed state after the cut.
        var contact:=.242 if k==0 else .047
        var lag:=contact-.153
        var pressure:=S.edge(age,contact,contact+.451)
        var side:=(-1. if k==0 else 1.)
        var leap:=S.edge(age,contact+.038,contact+.474)
        # This is one damaged leg tearing out of its own pad. Shove the
        # far leg clear of the passage; don't carry it inside the machine.
        var lateral:=.96*leap if k==0 else 2.32*leap
        var sweep:float=(.225 if k==0 else .427)*pressure
        var remnant:=.81+sweep+(1.30 if k==0 else 1.61)*leap
        var shove:=maxf(0.,apron_z+.243-(shack.global_position.z+remnant))
        remnant+=minf(shove,1.8)*S.hold(age,.102+lag,.407+lag,.786+lag,1.176+lag)
        if k==1:
            remnant+=clampf((age+.066)/B.ROOF_FORCE_SPEED,0.,.175)*(1.-S.edge(age,.141,.55))
        var base:=Vector3(side*(1.96+lateral),.124-.013*pressure,remnant)
        var foot:Node3D=steel_feet[k]
        foot.position=base+Vector3(0.,.028-.083*pressure,0.)
        foot.rotation.x=-.217*pressure
        foot.scale=Vector3(1.+.19*pressure,1.-.709*pressure,1.+.041*pressure)
        # Asynchronous local crumples, a bent outside flange and a flattened
        # foot. Keep the shaft as four joined sections through the whole load.
        var prev:=base
        for j in 4:
            var crush:float=S.edge(age,lag+[.174,.212,.407,.489][j],lag+[.731,.844,.941,1.085][j])
            var lean:float=[-.054,.148,-.118,.219][j]*sin(crush*PI)
            var enddir:Vector3=[Vector3(.638,.089,.216),Vector3(.049,.123,-.556),Vector3(.587,.061,.473),Vector3(-.442,.179,.182)][j]
            var phi:float=crush*acos(enddir.normalized().y)
            var dst:=Vector3(side*enddir.x,0.,enddir.z).normalized()
            var length:=lerpf(.821,enddir.length(),crush)
            # The tops lag the foot at contact, then fold away from the moving
            # casing as the bent lower sections release; not into its cab.
            var head_fall:=S.hold(age,contact,contact+.217,contact+.568,contact+.947)
            var tip:=prev+length*(Vector3.UP*cos(phi)+dst*sin(phi))+Vector3(0.,0.,lean)
            tip+=Vector3(side*(.07+.079*j),.052*float(j),.068+.077*j)*head_fall
            var axis:Vector3=(tip-prev).normalized()
            var spin:float=crush*[.51,-.773,.298,-.481][j]
            var xdir:=Vector3.RIGHT.slide(axis).normalized().rotated(axis,spin)
            var sec:=Basis(xdir,axis,xdir.cross(axis)).orthonormalized()
            var flat:=crush*(.22+.109*float(j%2))
            var shape:=Vector3(1.+flat,prev.distance_to(tip)/.821,1.-flat)
            posts[k*4+j].transform=Transform3D(sec.scaled_local(shape),(prev+tip)*.5)
            prev=tip
    for i in 5:
        var n:Node3D=ribs[i]
        # The extreme-left discarded sheet is staggered a little farther
        # along its old rails; only its rear rim clears the wing's path.
        var rest:=Vector3(-1.99+i*.96,3.471-i*.04,.706+(.279 if i==0 else 0.))
        if i==2 or i==3:continue
        # Once touched, the loose flank sheets get swept outward. The
        # actual fall waits for the attached column, instead of crossing
        # the wings or being pulled into the housing.
        var catch_age:float=.026 if i<2 else (.053 if i==2 else .022)
        var phase:=S.edge(age,catch_age,.626+.058*i)
        var settle:=S.edge(age,.147+.036*i,.749+.051*i)
        var ruin:Vector3=[Vector3(-3.592,.148,.788),Vector3(-4.012,.185,1.483),Vector3(-3.174,.280,2.930),Vector3.ZERO,Vector3(4.404,.341,1.756)][i]
        n.position=rest.lerp(ruin,phase)
        var drift:=S.hold(age,catch_age,catch_age+.231,.474,.982)
        n.position+=Vector3(-.602 if i<3 else .619,.362,1.04)*drift
        # Run scraps up the apron face and out. This broad deflection is
        # sideward and the part then stays as the same flattened rib.
        var rear:=n.position.z+shack.global_position.z-.909
        n.position.z+=minf(2.4,maxf(0.,apron_z+.099-rear))*S.hold(age,.082,.377,.727,1.067)
        n.position.y=lerpf(rest.y,ruin.y,settle)
        n.rotation=Vector3(-.15,0.,-.04).lerp(Vector3(.087-.037*i,.224*sin(i*9.),-.356+.191*i),phase)
        n.rotation.x-=sin(PI*phase)*.292
        if i==0:
            n.rotation.z+=.30*phase
            n.rotation.x-=.12*phase
        if i==1:n.rotation.z+=.202*phase
        n.rotation.z+=sin(PI*phase)*(.357 if i in [1,2] else -.386)
    # The same solid piece falls from the failed cross-member. Its
    # low edge meets the receiving apron first, then the broad face rests
    # on it while the machine continues forward. It never bounces on dirt.
    var board:Node3D=ribs[3]
    board.global_transform=_loose_roof_pose(age,machine_z)
    for j in 8:
        var piece:Node3D=tin[j]
        var local_z:float=-.77+.22*j
        if j>=3:
            # The rear stock tips to the side when the inward edge is taken.
            # Nothing replaces it; the original rusty segments stay visible.
            var shear:float=1.867+.038*(j-3)
            var u:=clampf(inverse_lerp(shear,shear+.76+.027*(j-3),age),0.,1.)
            var depart:=S.edge(u,0.,1.)
            var from:=_loose_roof_pose(shear,B.roof_z(shear))*Transform3D(Basis.IDENTITY,Vector3(0.,0.,local_z))
            var rest:=Vector3(3.47+.35*(j-3),S.FLOOR+.117+.013*sin(float(j)),-7.153+.323*(j-3))
            var tilt:=Basis.from_euler(Vector3(.06*sin(float(j)),.29*j+1.22,.06*cos(float(j))))
            if age<shear:
                piece.transform=Transform3D(Basis.IDENTITY,Vector3(0.,0.,local_z))
            else:
                var landing:=from.origin.lerp(rest,S.edge(u,.07,.91))
                # The detached face rides the forward slope and drops
                # ahead of the moving casing, never sideways through it.
                var skim:=S.edge(u,0.,.417)
                var cave:=S.edge(u,.41,.98)
                var from_z:float=from.origin.z-B.roof_z(shear)
                var ahead:float=machine_z+lerpf(from_z,4.797,skim)
                landing.z=lerpf(ahead,rest.z,S.edge(u,.47,.93))
                landing.y=lerpf(from.origin.y-.167*skim,rest.y,cave)+.089*sin(PI*depart)
                piece.global_transform=Transform3D(from.basis.orthonormalized().slerp(tilt,depart),landing)
            # The crumpled tail follows the ridged front edge of the
            # receiver. The two leading lips and their roller keys stay put.
            piece.global_position.y+=.097*S.hold(age,1.824,2.025,2.126,2.353)*S.edge(float(j),3.04,6.45)
            piece.visible=true
            continue
        # The inward three slices are physically the leading lip. They stay
        # joined until they reach the roller, then bend at that leading seam.
        var snag:=S.edge(age,2.538+.046*j,2.917+.044*j)
        piece.position=Vector3(-.046*snag,.094*sin(PI*snag)*float(3-j),local_z)
        piece.rotation=Vector3(-.325*snag,.145*sin(PI*snag),.161*snag)
        var facing:=piece.global_basis.orthonormalized()
        var flange_z:=piece.global_position.z+.402*absf(facing.x.z)+.074*absf(facing.y.z)+.114*absf(facing.z.z)
        piece.visible=(age<2.39 or flange_z>machine_z+1.510+.009*j) and age<3.145
    _receive_adjacent(age,machine_z)
    for i in 32:
        var bit:Node3D=shards[i]
        # A few torn pieces, not a firework. The first piece cannot
        # appear until the marked board has met the real roller.
        var from_left:=i>=13 and i<19
        if i>=19:from_left=(i%2==1)
        bit.scale=Vector3(.30+.71*absf(sin(i*5.14)),.34+.72*absf(cos(i*.54)),.42+.55*absf(sin(i*1.04)))
        var start:float=2.768+.062*(i%8)+.015*sin(float(i))+( .248 if from_left else 0.)

        var sec:=maxf(0.,age-start)*.95
        bit.visible=sec>0. and sec<1.580
        if not bit.visible:continue
        var phi:float=i*2.39998
        var up:float=.19+.56*sin(phi)
        var old_z:=B.roof_z(start)
        var slot_x:float=-.785 if from_left else -.070
        var now:=Vector3(slot_x+.312*sin(4.3*phi),1.449,old_z+2.15)
        var thrown:float=(4.092+.483*sin(phi*4.))*sec
        var tail:=maxf(0.,sec-.315)
        now+=Vector3(cos(phi)*.626*sec,up*sec-.67*sec*sec-3.97*tail*tail,thrown)
        var delta:=now.z-machine_z
        var ramp_floor:=1.07*(1.-S.edge(delta,3.13,4.66))+.207+.049*pow(sin(phi+sec*6.),2.)
        var free:=S.edge(delta,4.62,5.08)
        now.y=maxf(lerpf(ramp_floor,S.FLOOR+.09,free),now.y)
        now.y=minf(now.y,1.745+.154*S.edge(delta,2.65,4.10))
        var inner:=lerpf(.446,1.341,S.edge(delta,2.86,4.68))
        now.x=clampf(now.x,-inner-(.615 if from_left else 0.),inner)
        bit.global_position=now
        bit.rotation=Vector3(phi+5.241*sec,-phi+6.23*sec,phi*2.761-8.355*sec)


func _loose_roof_pose(age:float,machine_z:float)->Transform3D:
    var fall:=S.edge(age,.218,1.35)
    var bank:=S.edge(age,.46,1.02)*(1.-S.edge(age,1.125,1.413))
    var seat:=S.edge(age,1.215,1.449)
    var drift:=S.edge(age,1.681,2.445)
    var take:=S.edge(age,2.447,2.928)
    var roof_mark:=Vector3(.270,3.351,-10.214)
    var seat_mark:=Vector3(.371,.74766,machine_z+3.626)
    var approach:=Vector3(.238,1.299,machine_z+2.367)
    var draw:=Vector3(.171,1.352,machine_z+2.061)
    var center:=roof_mark.lerp(seat_mark,pow(fall,1.2))
    center.z+=.386*S.hold(age,.507,.789,.885,1.190)
    center=center.lerp(approach,drift).lerp(draw,take)
    center.y+=.046*sin(PI*drift)+.0208*S.hold(age,1.687,1.835,1.912,2.131)+.0085*S.hold(age,1.06,1.198,1.298,1.35)
    var air:=Vector3(-.15,0.,-.04)
    var settle:=Vector3(.573,-.135,-.038)
    var angles:=air.lerp(settle,fall)+Vector3(-.238,.127,-.251)*bank
    angles=angles.lerp(settle,seat).lerp(Vector3(.257,-.196,.084),drift).lerp(Vector3(.201,-.097,.091),take)
    angles.x+=.158*sin(PI*drift)
    return Transform3D(Basis.from_euler(angles),center)

const SECOND_SHEET_LAG:=.342

func _adjacent_pose(age:float,machine_z:float)->Transform3D:
    var time:=age-SECOND_SHEET_LAG
    var fall:=S.edge(time,.246,1.392)
    var bank:=S.edge(time,.488,1.071)*(1.-S.edge(time,1.073,1.461))
    var settle:=S.edge(time,1.204,1.462)
    var drift:=S.edge(time,1.655,2.421)
    var take:=S.edge(time,2.432,2.948)
    var roof_mark:=Vector3(-.690,3.391,-10.214)
    var seat_mark:=Vector3(-.806,.72083,machine_z+3.651)
    var approach:=Vector3(-.729,1.294,machine_z+2.351)
    var draw:=Vector3(-.661,1.349,machine_z+2.067)
    var center:=roof_mark.lerp(seat_mark,pow(fall,1.24))
    center.z+=.353*S.hold(time,.503,.783,.904,1.207)
    center=center.lerp(approach,drift).lerp(draw,take)
    center.y+=.053*sin(PI*drift)+.022*S.hold(time,1.656,1.878,1.94,2.128)+.0087*S.hold(time,1.023,1.195,1.312,1.389)
    var received:=Vector3(.568,.105,.014)
    var angles:=Vector3(-.15,0.,-.04).lerp(received,fall)+Vector3(-.273,-.156,.238)*bank
    angles=angles.lerp(received,settle).lerp(Vector3(.242,.172,-.076),drift).lerp(Vector3(.202,.104,-.079),take)
    angles.x+=.134*sin(PI*drift)
    return Transform3D(Basis.from_euler(angles),center)

func _receive_adjacent(age:float,machine_z:float)->void:
    var time:=age-SECOND_SHEET_LAG
    var board:Node3D=ribs[2]
    board.global_transform=_adjacent_pose(age,machine_z)
    for j in 8:
        var piece:Node3D=adjacent_tin[j]
        var local_z:float=-.77+.22*j
        if j>=3:
            var shear:float=1.902+.039*(j-3)
            var u:=clampf(inverse_lerp(shear,shear+.728+.03*(j-3),time),0.,1.)
            var depart:=S.edge(u,0.,1.)
            var at:=shear+SECOND_SHEET_LAG
            var from:=_adjacent_pose(at,B.roof_z(at))*Transform3D(Basis.IDENTITY,Vector3(0.,0.,local_z))
            var rest:=Vector3(-3.62-.37*(j-3),S.FLOOR+.114+.012*sin(float(j)),-7.31+.35*(j-3))
            var tilt:=Basis.from_euler(Vector3(-.062*sin(float(j)),-.25*j-1.41,-.081*cos(float(j))))
            if time<shear:
                piece.transform=Transform3D(Basis.IDENTITY,Vector3(0.,0.,local_z))
            else:
                var landing:=from.origin.lerp(rest,S.edge(u,.069,.891))
                var skim:=S.edge(u,0.,.413)
                var cave:=S.edge(u,.409,.983)
                var from_z:float=from.origin.z-B.roof_z(at)
                var ahead:float=machine_z+lerpf(from_z,4.793,skim)
                landing.z=lerpf(ahead,rest.z,S.edge(u,.471,.932))
                landing.y=lerpf(from.origin.y-.156*skim,rest.y,cave)+.098*sin(PI*depart)
                piece.global_transform=Transform3D(from.basis.orthonormalized().slerp(tilt,depart),landing)
            piece.global_position.y+=.081*S.hold(time,1.72,1.968,2.10,2.334)*S.edge(float(j),3.04,6.45)
            piece.visible=true
            continue
        var snag:=S.edge(time,2.550+.046*j,2.944+.046*j)
        piece.position=Vector3(.061*snag,.088*sin(PI*snag)*float(3-j),local_z)
        piece.rotation=Vector3(-.279*snag,-.144*sin(PI*snag),-.14*snag)
        # A tiny side-and-up lift after the caught edge rides the roll.
        # It doesn't change the support point or make both pieces coincide.
        var spread:=.032*S.hold(time,2.516,2.594,2.677,2.731)
        var climb:=.0057*S.edge(time,2.402,2.495)
        climb+=.0161*S.hold(time,2.59,2.672,2.758,2.862)
        climb+=.0150*S.hold(time,2.674,2.754,2.761,2.829)
        piece.global_position+=Vector3(-spread,climb,0.)
        var facing:=piece.global_basis.orthonormalized()
        var flange_z:=piece.global_position.z+.402*absf(facing.x.z)+.074*absf(facing.y.z)+.114*absf(facing.z.z)
        piece.visible=(time<2.391 or flange_z>machine_z+1.516+.008*j) and time<3.172

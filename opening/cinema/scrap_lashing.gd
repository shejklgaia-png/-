## Static salvage hardware and renderer for the individually authored
## lashing take. Only the short loop of the tied leader takes up slack.
extends RefCounted

const START:=94.598
const FINISH:=94.848
const GRASP:=94.625
const SURGE:=94.682
const TIGHT:=94.806
const RoundTurn=preload("res://opening/cinema/round_turn_leader.gd")
const OptionalImport=preload("res://opening/cinema/optional_scene_import.gd")
const FINISHED_LEADER_PATH:="res://opening/cinema/assets/r319_finished_leader.glb"
# The fitted model has face groups but intentionally no UVs. Use the same
# physical opaque response as the loose strand, without a UV lookup.
const WOVEN_PAINT:="""
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
#include "res://shaders/sera_armor_cel.gdshaderinc"
uniform vec4 fiber : source_color = vec4(0.63,0.49,0.39,1.0);
uniform float fiber_metallic = 0.035;
uniform vec3 slack = vec3(0.0);
void vertex() {
    // Local depth is the weight down the loop. Pin the eye and both ends.
    VERTEX += slack * smoothstep(0.356,0.47,VERTEX.z) * (1.0-smoothstep(0.535,0.65,VERTEX.z));
}
void fragment() {
    // The loose strand and the completed wrap have no UV requirement.
    vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
    ALBEDO = sera_world_cel(fiber.rgb,n,0.60,0.24);
    ROUGHNESS = 0.84;
    METALLIC = fiber_metallic;
    SPECULAR = 0.28;
}
"""
const ANCHOR:=Vector3(.607,.337,.184)
const CHORDS:=7
const SPLICE:=77
const CORD:Animation=preload("res://opening/cinema/clips/R2_LashCord.tres")

var root:Node3D
var strand:MeshInstance3D
var tubes:=ArrayMesh.new()
var paints:Array[ShaderMaterial]=[]
var centerline:=PackedVector3Array()
var built_time:=-1.
var tied_length:=0.
var tied_path:=PackedVector3Array()
var finished_leader:Node3D
const TAUT:Animation=preload("res://opening/cinema/clips/R2_LastCinch.tres")
var finished_fibers:Array[ShaderMaterial]=[]
var last_slack:=Vector3.ZERO

func _fiber(program:Shader,color:Color,metal:=.035)->ShaderMaterial:
    var m:=ShaderMaterial.new()
    m.shader=program
    m.set_shader_parameter("fiber",color)
    m.set_shader_parameter("fiber_metallic",metal)
    return m

func _fairlead(a,parent:Node3D,pos:Vector3,r:float,label:String)->void:
    var eye:Node3D=a._node(label,parent)
    eye.position=pos
    for j in 12:
        var p:=TAU*j/12.
        var q:=TAU*(j+1)/12.
        var s:=Vector3(cos(p),sin(p),0.)*r
        var e:=Vector3(cos(q),sin(q),0.)*r
        var v:=e-s
        a._box(eye,(s+e)*.5,Vector3(v.length()+.006,.012,.020),2,Vector3(0.,0.,atan2(v.y,v.x)))

func setup(a,board:Node3D,fittings:Node3D)->void:
    root=a._node("RetainingCableBundle",board)
    var knot_program:=Shader.new()
    knot_program.code=WOVEN_PAINT
    for col:Color in [Color("424a4a"),Color("6d7169"),Color("a07d64"),Color("a19779"),Color("b7ac95"),Color("779d9d"),Color("a7775c"),Color("8c986b")]:
        paints.append(_fiber(knot_program,col,.12 if paints.size()<3 else .035))
    strand=MeshInstance3D.new()
    strand.name="TwinSalvagedCable"
    strand.mesh=tubes
    strand.set_meta("FX_NO_OUTLINE",true)
    strand.set_meta("sera_outline_occluder_only",true)
    root.add_child(strand)
    RoundTurn.fit_eye(a,fittings)
    _fairlead(a,fittings,ANCHOR+Vector3(.009,.010,-.032),.075,"FixedStandingEndEye")
    var end_line:=_points(FINISH)
    tied_path=RoundTurn.finished(end_line[SPLICE])
    for i in range(1,tied_path.size()):tied_length+=tied_path[i-1].distance_to(tied_path[i])
    # An editor/Android cold import can run before the GLB cache exists.
    # Do not make Director compilation depend on imported artwork.
    var baked:PackedScene
    if OptionalImport.has_scene(FINISHED_LEADER_PATH):
        baked=ResourceLoader.load(FINISHED_LEADER_PATH,"PackedScene") as PackedScene
    if baked!=null:
        finished_leader=baked.instantiate() as Node3D
    if finished_leader!=null:
        finished_leader.name="LockedRoundTurnAndHitches"
        var nodes:=finished_leader.find_children("*","MeshInstance3D",true,false)
        if finished_leader is MeshInstance3D:nodes.append(finished_leader)
        var palette:Dictionary={
            "SilicaBinder":_fiber(knot_program,Color("80583c")),
            "BraidHighlight":_fiber(knot_program,Color("9c7652")),
            "BraidShade":_fiber(knot_program,Color("714939")),
            "SeizedEnd":_fiber(knot_program,Color("674a34"))}
        for paint:ShaderMaterial in palette.values():finished_fibers.append(paint)
        for m:MeshInstance3D in nodes:
            m.set_meta("FX_NO_OUTLINE",true)
            m.set_meta("sera_outline_occluder_only",true)
            for i in m.mesh.get_surface_count():
                var original:=m.mesh.surface_get_material(i)
                var group:=original.resource_name if original!=null else ""
                m.set_surface_override_material(i,palette.get(group,palette["SilicaBinder"]))
        root.add_child(finished_leader)
        finished_leader.hide()
    pose(START)

func _points(t:float)->PackedVector3Array:
    var q:=clampf(t-START,0.,CORD.length)
    var lo:=0
    var hi:=CORD.track_get_key_count(0)-1
    while hi-lo>1:
        var n:=(hi+lo)/2
        if CORD.track_get_key_time(0,n)<=q:lo=n
        else:hi=n
    var a:PackedVector3Array=CORD.track_get_key_value(0,lo)
    var b:PackedVector3Array=CORD.track_get_key_value(0,hi)
    var ta:=CORD.track_get_key_time(0,lo)
    var tb:=CORD.track_get_key_time(0,hi)
    var x:=clampf(inverse_lerp(ta,tb,q),0.,1.)
    var v:=PackedVector3Array()
    v.resize(a.size())
    for k in v.size():v[k]=a[k].lerp(b[k],x)
    return v

func _wire_ends(end:Array,index:int,fixed:bool)->void:
    var tip:Vector3=end[0]
    var u:Vector3=end[2]
    var v:Vector3=end[3]
    var bend:=Vector3(.74,.29,-.62).normalized() if fixed else Vector3(-.81,.28,.52).normalized()
    for j in (3 if index else 4):
        var q:=TAU*j/(3. if index else 4.)+.42
        var dir:=u*cos(q)+v*sin(q)
        var p:=tip+dir*.007
        var w:=p+bend*.022+dir*.012
        var e:=w+(bend+dir*.55).normalized()*(.030+.008*j)
        _tube(PackedVector3Array([p,w,e]),.0034,paints[4+j%3])

func pose(t:float)->void:
    var set_knot:=t>=TIGHT
    if set_knot and finished_leader!=null and (t<FINISH or last_slack!=Vector3.ZERO):
        var slack:=TAUT.position_track_interpolate(0,clampf((t-TIGHT)*2.5/(FINISH-TIGHT),0.,TAUT.length))
        if not last_slack.is_equal_approx(slack):
            last_slack=slack
            for paint:ShaderMaterial in finished_fibers:paint.set_shader_parameter("slack",slack)
    var d:=FINISH if set_knot else clampf(t,START,FINISH)
    if d==built_time:return
    built_time=d
    centerline=_points(d)
    var jackets:=centerline.slice(0,SPLICE+1)
    var cord:=tied_path if set_knot else RoundTurn.staged(jackets[-1],tied_length)
    if finished_leader!=null:finished_leader.visible=set_knot
    centerline=jackets.slice(0,jackets.size()-1)
    centerline.append_array(cord)
    tubes.clear_surfaces()
    var d02:=_tube(jackets,.023,paints[0],.018)
    var other:=_tube(jackets,.017,paints[1],-.022)
    # A ferrule wears the braided leader to the pliant standing jacket.
    # The individual cut conductors are on the standing side of the splice.
    _tube(jackets.slice(SPLICE-2,SPLICE),.036,paints[7],-.003)
    _wire_ends(d02["near"],0,true)
    _wire_ends(other["near"],1,true)
    _wire_ends(d02["far"],0,false)
    _wire_ends(other["far"],1,false)
    if not set_knot or finished_leader==null:
        _tube(cord,RoundTurn.ROPE_RADIUS,paints[2])
        if set_knot:_braid(cord)
        if cord.size()>5:
            _tube(cord.slice(cord.size()-4,cord.size()-1),.0115,paints[3])

func _braid(cord:PackedVector3Array)->void:
    # Two highlighted thread courses on the soft body, not a second rope.
    var strands:Array[PackedVector3Array]=[PackedVector3Array(),PackedVector3Array()]
    var normal:=Vector3.ZERO
    var length:=0.
    for i in cord.size():
        var tang:Vector3=(cord[mini(i+1,cord.size()-1)]-cord[maxi(i-1,0)]).normalized()
        normal=(Vector3.UP if i==0 else normal).slide(tang).normalized()
        if normal.is_zero_approx():normal=Vector3.RIGHT.slide(tang).normalized()
        var across:=tang.cross(normal)
        if i>0:length+=cord[i].distance_to(cord[i-1])
        for j in 2:
            var q:=length*TAU/.047+PI*j
            strands[j].append(cord[i]+(cos(q)*normal+sin(q)*across)*.0103)
    _tube(strands[0],.00115,paints[4])
    _tube(strands[1],.00115,paints[3])

## One round of the cable, or a straight piece of it. The loose end is drawn anew
## for every picture of the take, so it goes in as whole arrays: vertex by vertex
## it cost three times as much as all the rest of the film's frame.
func _tube(points:PackedVector3Array,radius:float,material:Material,side:=0.)->Dictionary:
    var count:=points.size()
    var ring:=CHORDS*2
    var at:=PackedVector3Array()
    var way:=PackedVector3Array()
    at.resize(count*ring+2*(CHORDS+1))
    way.resize(at.size())
    var turns:=PackedVector2Array()
    var faces:=PackedVector2Array()
    for k in CHORDS+1:turns.append(Vector2.from_angle(TAU*k/CHORDS))
    for k in CHORDS:faces.append((turns[k]+turns[k+1]).normalized())
    var spread:=Vector3.ZERO
    var ends:=[]
    var n:=0
    for i in count:
        var axis:Vector3=(points[mini(count-1,i+1)]-points[maxi(0,i-1)]).normalized()
        if axis.is_zero_approx():axis=Vector3.FORWARD
        if i==0:spread=Vector3.UP.slide(axis)
        elif not spread.is_zero_approx():spread=spread.slide(axis)
        if spread.length_squared()<.0001:spread=Vector3.RIGHT.slide(axis)
        spread=spread.normalized()
        var across:=axis.cross(spread).normalized()
        var middle:=points[i]+spread*side
        var u:=spread*radius
        var v:=across*radius
        var from:=middle+u
        for k in CHORDS:
            var next:=turns[k+1]
            var to:=middle+u*next.x+v*next.y
            var face:=faces[k]
            var normal:=spread*face.x+across*face.y
            at[n]=from
            at[n+1]=to
            way[n]=normal
            way[n+1]=normal
            n+=2
            from=to
        if i==0 or i==count-1:ends.append([middle,-axis if i==0 else axis,spread,across])
    for end:Array in ends:
        at[n]=end[0]
        way[n]=end[1]
        n+=1
        for k in CHORDS:
            at[n]=(end[0] as Vector3)+((end[2] as Vector3)*turns[k].x+(end[3] as Vector3)*turns[k].y)*radius
            way[n]=end[1]
            n+=1
    var data:=[]
    data.resize(Mesh.ARRAY_MAX)
    data[Mesh.ARRAY_VERTEX]=at
    data[Mesh.ARRAY_NORMAL]=way
    data[Mesh.ARRAY_INDEX]=_faces(count)
    tubes.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
    tubes.surface_set_material(tubes.get_surface_count()-1,material)
    return {"near":ends[0],"far":ends[1]}

var _known_faces:={}
func _faces(count:int)->PackedInt32Array:
    if _known_faces.has(count):return _known_faces[count]
    var ring:=CHORDS*2
    var f:=PackedInt32Array()
    for i in count-1:
        for k in CHORDS:
            var a:=i*ring+k*2
            var c:=a+ring
            f.append_array([a,c,a+1,c,c+1,a+1])
    for e in 2:
        var hub:=count*ring+e*(CHORDS+1)
        for k in CHORDS:
            var one:=hub+1+k
            var two:=hub+1+(k+1)%CHORDS
            f.append_array([hub,one,two] if e==0 else [hub,two,one])
    _known_faces[count]=f
    return f

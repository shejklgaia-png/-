## Static salvage hardware and renderer for the individually authored
## lashing take. Nothing here decides a hand pose or calculates a knot.
extends RefCounted

const START:=94.598
const FINISH:=94.848
const GRASP:=94.625
const SURGE:=94.682
const TIGHT:=94.825
const RING:=Vector3(-.661,.762,.293)
const ANCHOR:=Vector3(.607,.337,.184)
const JAM:=Vector3(-.678,.657,.274)
const CHORDS:=7
const SPLICE:=77
const CORD:Animation=preload("res://opening/cinema/clips/R2_LashCord.tres")

var root:Node3D
var strand:MeshInstance3D
var tubes:=ImmediateMesh.new()
var paints:Array[StandardMaterial3D]=[]
var centerline:=PackedVector3Array()
var built_time:=-1.

func _coat(color:Color,metal:float)->StandardMaterial3D:
    var m:=StandardMaterial3D.new()
    m.albedo_color=color
    m.metallic=metal
    m.roughness=.84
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

func setup(a,board:Node3D)->void:
    root=a._node("RetainingCableBundle",board)
    for col:Color in [Color("424a4a"),Color("6d7169"),Color("a07d64"),Color("a19779"),Color("b7ac95"),Color("779d9d"),Color("a7775c"),Color("8c986b")]:
        paints.append(_coat(col,.12 if paints.size()<3 else .035))
    strand=MeshInstance3D.new()
    strand.name="TwinSalvagedCable"
    strand.mesh=tubes
    strand.set_meta("FX_NO_OUTLINE",true)
    strand.set_meta("sera_outline_occluder_only",true)
    root.add_child(strand)
    _fairlead(a,board,RING,.044,"ClosedGuideForBraidedLeader")
    _fairlead(a,board,ANCHOR+Vector3(.009,.010,-.032),.075,"FixedStandingEndEye")
    var lock:Node3D=a._node("WeldedStaticV",board)
    a._box(lock,Vector3(-.588,.627,.113),Vector3(.090,.026,.238),2)
    a._box(lock,Vector3(-.637,.633,.224),Vector3(.136,.024,.034),9)
    var groove:Node3D=a._node("V_Groove",lock)
    groove.position=Vector3(-.686,.657,.278)
    var down:=Vector3(-.650,-.609,.443).normalized()
    var face:=Vector3.BACK.slide(down).normalized()
    groove.basis=Basis(down.cross(face).normalized(),down,face)
    a._box(groove,Vector3(0.,0.,-.053),Vector3(.064,.040,.018),2)
    for side:float in [-1.,1.]:
        # Mouth opens more on the direction from which the leader is fed.
        var wall:=.035 if side>0. else -.022
        var tooth_x:=.030 if side>0. else -.017
        a._box(groove,Vector3(wall,0.,.003),Vector3(.006,.020,.015),3,Vector3(0.,0.,side*.13))
        for tooth in 2:
            a._box(groove,Vector3(tooth_x,.003-.006*tooth,.003),Vector3(.004,.003,.009),2)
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
    var d:=clampf(t,START,FINISH)
    if d==built_time:return
    built_time=d
    centerline=_points(d)
    var jackets:=centerline.slice(0,SPLICE+1)
    var cord:=centerline.slice(SPLICE-1)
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
    _tube(cord,.012,paints[2])
    if cord.size()>5:
        _tube(cord.slice(cord.size()-4,cord.size()-1),.015,paints[3])

static func _v(m:ImmediateMesh,p:Vector3,n:Vector3)->void:
    m.surface_set_normal(n)
    m.surface_add_vertex(p)

func _tube(points:PackedVector3Array,radius:float,material:Material,side:=0.)->Dictionary:
    var sides:=PackedVector3Array()
    var normals:=PackedVector3Array()
    var axes:=PackedVector3Array()
    var spread:=Vector3.ZERO
    for i in points.size():
        var axis:Vector3=(points[mini(points.size()-1,i+1)]-points[maxi(0,i-1)]).normalized()
        if axis.is_zero_approx():axis=Vector3.FORWARD
        if i==0:spread=Vector3.UP.slide(axis)
        elif not spread.is_zero_approx():spread=spread.slide(axis)
        if spread.length_squared()<.0001:spread=Vector3.RIGHT.slide(axis)
        spread=spread.normalized()
        normals.append(spread)
        sides.append(axis.cross(spread).normalized())
        axes.append(axis)
    tubes.surface_begin(Mesh.PRIMITIVE_TRIANGLES,material)
    for i in range(points.size()-1):
        for k in CHORDS:
            var v0:=TAU*float(k)/CHORDS
            var v1:=TAU*float(k+1)/CHORDS
            var a:=normals[i]*cos(v0)+sides[i]*sin(v0)
            var b:=normals[i]*cos(v1)+sides[i]*sin(v1)
            var c:=normals[i+1]*cos(v0)+sides[i+1]*sin(v0)
            var d:=normals[i+1]*cos(v1)+sides[i+1]*sin(v1)
            var n0:=(a+b).normalized()
            var n1:=(c+d).normalized()
            var x:=points[i]+normals[i]*side
            var y:=points[i+1]+normals[i+1]*side
            _v(tubes,x+radius*a,n0)
            _v(tubes,y+radius*c,n1)
            _v(tubes,x+radius*b,n0)
            _v(tubes,y+radius*c,n1)
            _v(tubes,y+radius*d,n1)
            _v(tubes,x+radius*b,n0)
    for at:int in [0,points.size()-1]:
        var sign0:=1. if at==0 else -1.
        var end:=points[at]+normals[at]*side
        for k in CHORDS:
            var v0:=sign0*TAU*float(k)/CHORDS
            var v1:=sign0*TAU*float(k+1)/CHORDS
            var n0:=-axes[at]*sign0
            _v(tubes,end,n0)
            _v(tubes,end+radius*(normals[at]*cos(v0)+sides[at]*sin(v0)),n0)
            _v(tubes,end+radius*(normals[at]*cos(v1)+sides[at]*sin(v1)),n0)
    tubes.surface_end()
    return {"near":[points[0]+normals[0]*side,-axes[0],normals[0],sides[0]],"far":[points[-1]+normals[-1]*side,axes[-1],normals[-1],sides[-1]]}


## Opening epilogue only. One stiff litter and a soft length of salvaged
## cable are different props. Only the soft material changes shape.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")

const SEAT:=94.575
const REACH:=94.598
const GRASP:=94.625
const SURGE:=94.682
const THREAD:=94.746
const REGRIP:=94.772
const TIGHT:=94.808
const RELEASE:=94.827
const FINISH:=94.848

const RING:=Vector3(-.624,.712,.319)
const ANCHOR:=Vector3(.607,.337,.184)
const CHORDS:=7
const BODY_RADIUS:=.023
const TWIN_RADIUS:=.017
const SPACING:=.025
const GRIP_PAD:=Vector3(.295,-.080,-.016)
const LO:=Vector3(-.683,.684,.205)
# Film fingertip pressure is a small authored adjustment to the same rig.
# The knot remains on the cable's story path, not in the hand hierarchy.
const PAD_TAKE:=[
    [94.617,0.],[94.622,0.],[94.626,-.017],[94.629,-.039],[94.632,-.026],
    [94.635,-.017],[94.647,-.014],[94.651,-.008],[94.654,-.010],[94.657,-.017],[94.662,-.012],
    [94.668,-.006],[94.674,-.002],[94.681,.001],[94.694,.001],[94.698,-.018],
    [94.705,-.018],[94.708,-.010],[94.710,.001],[94.713,.001],[94.724,.001],[94.727,-.016],
    [94.731,-.020],[94.737,-.021],[94.746,-.015],[94.750,-.010],[94.757,.0],
    [94.763,.0],[94.766,-.011],[94.7685,-.019],[94.770,-.015],[94.773,-.014],[94.779,-.016],[94.783,-.008],
    [94.787,.002],[94.794,.005],[94.802,.008],[94.814,.008],[94.820,.001],
    [94.825,-.008],[94.829,-.007],[94.840,.0]
]

var root:Node3D
var strand:MeshInstance3D
var tubes:=ImmediateMesh.new()
var paints:Array[StandardMaterial3D]=[]
var centerline:=PackedVector3Array()
var grasp_point:=Vector3.ZERO
var taut_length:=0.
var total_length:=0.
var built_state:=-1

func _coat(col:Color,shine:float)->StandardMaterial3D:
    var m:=StandardMaterial3D.new()
    m.albedo_color=col
    m.metallic=shine
    m.roughness=.82-.22*shine
    return m

func setup(a,board:Node3D)->void:
    root=a._node("RetainingCableBundle",board)
    for col:Color in [Color("4b5551"),Color("737770"),Color("8b5949"),Color("889bba"),Color("aea064"),Color("65907f"),Color("c4a37a"),Color("bcb4a2"),Color("b0a381")]:
        paints.append(_coat(col,.25 if paints.size()>=6 else .06))
    strand=MeshInstance3D.new()
    strand.name="TwinSalvagedCable"
    strand.mesh=tubes
    strand.set_meta("FX_NO_OUTLINE",true)
    strand.set_meta("sera_outline_occluder_only",true)
    root.add_child(strand)
    # Found flat iron bent into two simple open eyes. There is no sprung
    # slider and no driven locking piece on the litter.
    for s:float in [-1.,1.]:
        var p:=RING if s<0. else ANCHOR
        var eye:Node3D=a._node("ScrapFixedEye",board)
        eye.position=p+Vector3(s*.009,.010,-.032)
        var radius:=.091 if s<0. else .075
        # The work-side eye is a salvaged open hook; its cut lip gives
        # fingertips the same entrance as the standing cable bight.
        for j in 8:
            if s<0. and j not in [7,0,1]:continue
            var av:=TAU*j/8.
            var bv:=TAU*(j+1)/8.
            var e0:=Vector3(radius*cos(av),radius*sin(av),0.)
            var e1:=Vector3(radius*cos(bv),radius*sin(bv),0.)
            if s<0. and j==1:e1=e1.lerp(e0,.36)
            var dx:=e1-e0
            a._box(eye,(e0+e1)*.5,Vector3(dx.length()+.012,.021,.028),2,Vector3(0.,0.,atan2(dx.y,dx.x)))
    pose(SEAT)

static func grip_pad(t:float)->Vector3:
    for i in range(1,PAD_TAKE.size()):
        var left:Array=PAD_TAKE[i-1]
        var right:Array=PAD_TAKE[i]
        if t<=float(right[0]):
            var offset:=lerpf(float(left[1]),float(right[1]),S.edge(t,float(left[0]),float(right[0])))
            return GRIP_PAD-Vector3.RIGHT*offset
    return GRIP_PAD

static func opening(t:float)->float:
    # Show plate tips separate before contact and only then close around
    # the bundle. The gap opens again during the hand-over-hand move.
    var reach:=S.hold(t,REACH,94.615,GRASP,94.639)
    var offer:=S.hold(t,94.746,94.756,94.764,REGRIP)
    var let_go:=S.hold(t,94.818,94.829,94.845,FINISH)
    return .22+.36*reach+.49*offer+.44*let_go

static func retreat(t:float)->Vector3:
    var regrasp:=S.hold(t,THREAD,94.753,94.761,REGRIP)
    var release:=S.edge(t,94.826,94.846)
    return Vector3(-.052,.043,.058)*regrasp+Vector3(-.169,.12,-.039)*release

static func work_point(t:float)->Vector3:
    # The worn end has a near side, throat and far side. Once it emerges
    # the pre-set bight supports it while the single hand takes a fresh grip.
    var p:=LO.lerp(Vector3(-.747,.803,.432),S.edge(t,GRASP,94.675))
    p=p.lerp(Vector3(-.682,.818,.355),S.edge(t,94.676,94.714))
    p=p.lerp(Vector3(-.635,.744,.290),S.edge(t,94.714,94.734))
    p=p.lerp(Vector3(-.655,.737,.216),S.edge(t,94.734,THREAD))
    p=p.lerp(Vector3(-.713,.664,.167),S.edge(t,REGRIP,TIGHT))
    return p.lerp(Vector3(-.706,.678,.153),S.edge(t,TIGHT,RELEASE))

static func _polyline(v:PackedVector3Array)->PackedVector3Array:
    var a:=PackedVector3Array([v[0]])
    for j in range(1,v.size()-1):
        var p:=v[j]
        var prev:=v[j-1]-p
        var next:=v[j+1]-p
        var cut:=minf(.086,minf(prev.length(),next.length())*.27)
        var left:=p+prev.normalized()*cut
        var right:=p+next.normalized()*cut
        a.append(left)
        for k in range(1,5):
            var t:=float(k)/4.
            a.append(left.lerp(p,t).lerp(p.lerp(right,t),t))
    a.append(v[-1])
    return a

static func span(v:PackedVector3Array)->float:
    var total:=0.
    for j in range(1,v.size()):total+=v[j].distance_to(v[j-1])
    return total

func _route(t:float,grip:Vector3,tail_room:float,hand_axis:Vector3)->PackedVector3Array:
    var lift:=S.edge(t,94.626,SURGE)
    var tight:=S.edge(t,REGRIP,TIGHT)
    var loop:=S.edge(t,94.690,94.735)
    var draw:=S.edge(t,REGRIP,TIGHT)
    var p:=PackedVector3Array()
    # Raw cut end by the fixed eye, then broad, excess cable on the
    # far side. The same run shortens its slack loop as the hand pulls.
    p.append(ANCHOR+Vector3(-.012,.084,-.157))
    p.append(ANCHOR+Vector3(.001,.060,-.092))
    p.append(ANCHOR+Vector3(.010,.014,-.070))
    p.append(ANCHOR+Vector3(.012,.010,-.031))
    p.append(ANCHOR+Vector3(.013,.010,.051))
    p.append(ANCHOR+Vector3(.046,.015,.137))
    p.append(Vector3(.674,.228+.157*lift,.464))
    p.append(Vector3(.679,.096+.23*lift,.809))
    p.append(Vector3(.605,.032+.31*lift,1.229-.234*tight))
    p.append(Vector3(.379,.018+.31*lift,1.293-.313*tight))
    p.append(Vector3(.0,.018+.313*lift,1.327-.406*tight))
    p.append(Vector3(-.402,.018+.31*lift,1.292-.311*tight))
    p.append(Vector3(-.609,.027+.318*lift,1.245-.237*tight))
    p.append(Vector3(-.608,.076+.322*lift,.967-.146*tight))
    p.append(Vector3(-.609,.154+.319*lift,.622-.074*tight))
    p.append(Vector3(-.611,.208+.366*lift,.395-.049*tight))
    # Before the reach, store the working leg low along the outboard
    # corner. It does not cross Sera's elbow while she pushes the treads.
    p.append(Vector3(-.614,.335+.379*lift,.213+.188*loop))
    p.append(Vector3(-.616,.470+.257*lift,.143+.192*loop))
    # Clear the near face, pass through the purposefully oversized eye,
    # turn and pay out the surplus behind the knot.
    p.append(Vector3(-.615,.539+.206*lift,.159+.174*loop-.059*draw))
    var by:=S.hold(t,GRASP,94.633,94.812,RELEASE)
    var pinch:=1.-S.hold(t,94.738,THREAD,REGRIP,94.782)
    var held_axis:=Vector3(-.10,.08,-.99).slerp(hand_axis,pinch)
    var axis:=Vector3(.06,.10,-.99).slerp(held_axis,by)
    if axis.length_squared()<.05:axis=Vector3.FORWARD
    axis=axis.normalized()
    if by>.0001:p.append(grip-axis*.063*by)
    p.append(grip)
    var tangent:=axis.lerp(Vector3(-.105,.055,.992),S.edge(t,94.702,THREAD)).normalized()
    var over:=.68*S.edge(t,94.675,THREAD)+.32*S.edge(t,REGRIP,TIGHT)
    # The tip goes through along the eye's bore. On the far side it folds
    # to the outside of the rim before its exposed cores fall free.
    var feed:=S.edge(t,94.697,94.716)
    var fold:=S.edge(t,REGRIP,TIGHT)
    tangent=tangent.lerp(Vector3(-.12,.04,-.992),feed).normalized()
    var forward:=S.edge(t,94.631,94.679)*(1.-feed)
    forward*=1.-S.edge(t,94.736,THREAD)
    var drop:=Vector3(.045,-.185,-.982).lerp(Vector3(.03,.143,.989),forward).normalized()
    drop=drop.slerp(Vector3(-.04,-.39,-.92).normalized(),fold)
    var guide:=S.hold(t,94.771,94.779,94.785,94.798)
    var shoulder:=Vector3(.035,-.106,.015)*fold+Vector3(.043,-.022,.0)*guide
    var cinch:=Vector3(.05,-.43,-.90).normalized()
    tangent=tangent.slerp(cinch,fold)
    if tangent.length_squared()<.5:tangent=cinch
    p.append(grip+tangent*tail_room*.22+Vector3.UP*tail_room*.052*forward+shoulder)
    p.append(grip+drop*tail_room*.52+Vector3.UP*tail_room*.105*over+shoulder)
    p.append(grip+drop*tail_room*.79+Vector3.DOWN*tail_room*.41*over+shoulder)

    return _polyline(p)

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

func _fray(end:Array,index:int,curl:=0.,fixed:=false,late_bend:=0.)->void:
    var anchor:Vector3=end[0]
    var axis:Vector3=end[1]
    var n:Vector3=end[2]
    var cross0:Vector3=end[3]
    for j in range(3 if index else 4):
        var a:=1.31+TAU*j/(3. if index else 4.)
        var separation:=n*cos(a)+cross0*sin(a)
        var tip:=axis.lerp(Vector3(.04,-.35,.94),curl).normalized()
        if fixed:tip=Vector3(.58,.64,.50).normalized()
        # The springy cores turn out with the dropping jacket instead of
        # continuing vertically into the ground below the litter.
        var floor_pitch:=lerpf(-1.,-.24,late_bend)
        if tip.y<floor_pitch:
            var flat:=Vector3(tip.x,0.,tip.z).normalized()
            if flat.is_zero_approx():flat=Vector3.BACK
            tip=flat*sqrt(1.-floor_pitch*floor_pitch)+Vector3.UP*floor_pitch
        var direction:=(tip+.35*separation+Vector3.UP*.21*sin(a*2.1)).normalized()
        var r:=.0045+.0002*j
        var length:=.049+.014*j+.008*index
        var start:=anchor+separation*(.006 if index else .010)
        var bend:=start+tip*.031+separation*.017
        var finish:=bend+direction*length+Vector3.DOWN*(.006*j)
        _tube(PackedVector3Array([start,bend,finish]),r,paints[2+(j+index)%4])
        _tube(PackedVector3Array([finish,finish+direction*(.009+.002*j)]),r*.62,paints[6+j%2])

func pose(t:float,hand_axis:Vector3=Vector3.FORWARD)->void:
    var phase:=0 if t<GRASP else (2 if t>=RELEASE else 1)
    if phase!=1 and phase==built_state:return
    built_state=phase
    var mark:=clampf(t,SEAT,RELEASE)
    # The material is constrained to the standing bight, never dragged
    # by an imperfectly solved wrist while the glove is opening.
    var actual:=work_point(mark)
    grasp_point=actual
    # The gripped spot rides along the jacket as it feeds through the
    # eye. Excess paid out in the draw hangs from the finished knot,
    # never stretching the material or leaving slack around the load.
    taut_length=4.175
    var low:=.025
    var high:=1.12
    for k in 13:
        var mid:=(low+high)*.5
        if span(_route(mark,actual,mid,hand_axis))<taut_length:low=mid
        else:high=mid
    centerline=_route(mark,actual,(low+high)*.5,hand_axis)
    total_length=span(centerline)
    tubes.clear_surfaces()
    var rich:=_tube(centerline,BODY_RADIUS,paints[0],SPACING*.88)
    var rubbed:=_tube(centerline,TWIN_RADIUS,paints[1],-SPACING*.92)
    # A faded repair wrap stays on the work side and separates the two
    # dark jackets from R2's tread in the close insert.
    var patch:=PackedVector3Array()
    var left:=total_length-.294
    var right:=total_length-.243
    var covered:=0.
    for i in range(1,centerline.size()):
        var reach:=centerline[i-1].distance_to(centerline[i])
        if reach>.00001 and covered<=right and covered+reach>=left:
            if patch.is_empty():patch.append(centerline[i-1].lerp(centerline[i],clampf((left-covered)/reach,0.,1.)))
            patch.append(centerline[i-1].lerp(centerline[i],clampf((right-covered)/reach,0.,1.)))
        covered+=reach
    if patch.size()>1:_tube(patch,.047,paints[8],-.001)
    for end:String in ["near","far"]:
        var curl:=.83*S.hold(mark,94.650,94.654,94.658,94.670)
        curl=maxf(curl,.80*S.hold(mark,94.700,94.704,94.710,94.718))
        var late_bend:=S.edge(mark,94.806,94.815) if end=="far" else 0.
        _fray(rich[end],0,curl,end=="near",late_bend)
        _fray(rubbed[end],1,curl,end=="near",late_bend)

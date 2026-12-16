## Film practical: the short flexible braided leader only. The old cable
## jackets never enter either circular wrap. All coordinates are litter-local.
## Reference: Scout Adventures FS315082 p.03; MEBS 3120.2 Fig. 2-8–2-9.
extends RefCounted

const POST:=Vector3(-.674,.768,.318)
const BAR_RADIUS:=.018
const ROPE_RADIUS:=.0107
const FIRST_WRAP_Y:=.707
const RISE:=.080
const WRAP_RADIUS:=BAR_RADIUS+ROPE_RADIUS+.0014
const TURN_IN:=.36*PI
const TURN_OUT:=TURN_IN+3.*PI

static func fit_eye(a,board:Node3D)->void:
    var eye:Node3D=a._node("ClosedSteelLashingClevis",board)
    # Left post is the fixed cylindrical bearing; forged returns make a
    # genuinely closed eye. The inner return stays clear of the cord.
    a._pipe(eye,POST+Vector3.DOWN*.112,POST+Vector3.UP*.101,BAR_RADIUS*2.,9)
    for y:float in [-.111,.100]:
        a._box(eye,POST+Vector3(.072,y,0.),Vector3(.176,.033,.047),2)
        a._box(eye,POST+Vector3(.132,y,-.081),Vector3(.055,.029,.178),1)
        a._disc_at(eye,POST+Vector3(.126,y,-.168),Vector3(.032,.036,.037),9)
    a._box(eye,POST+Vector3(.144,-.005,-.131),Vector3(.059,.207,.055),2)
    a._box(eye,POST+Vector3(.143,-.002,-.198),Vector3(.062,.194,.154),1)
    a._box(eye,POST+Vector3(.163,-.102,-.269),Vector3(.098,.046,.060),2)
    a._box(eye,POST+Vector3(.159,.098,-.269),Vector3(.095,.046,.060),2)
    a._batch_practicals(eye)

static func post_point(u:float)->Vector3:
    var ph:=lerpf(TURN_IN,TURN_OUT,u)
    return Vector3(POST.x+cos(ph)*WRAP_RADIUS,FIRST_WRAP_Y+RISE*u,POST.z+sin(ph)*WRAP_RADIUS)

static func _cyl(center:Vector3,d:Vector3,e:Vector3,f:Vector3,x:float,phase:float,r:float)->Vector3:
    return center+d*x+r*(cos(phase)*e+sin(phase)*f)

static func _half(path:Curve3D,center:Vector3,d:Vector3,e:Vector3,f:Vector3,x:float,ph:float)->void:
    # A full same-handed hitch with its outboard feed over the return.
    # The last arc is under the feed at the same azimuth, not fused with it.
    for i in 40:
        var u:=i/39.
        var r:=lerpf(.049,.024,smoothstep(.10,.29,u))
        path.add_point(_cyl(center,d,e,f,x+.013*u,ph+TAU*u,r))

static func finished(splice:Vector3)->PackedVector3Array:
    var path:=Curve3D.new()
    path.bake_interval=.0036
    # The original jacket/ferrule is already tensioned at the splice.
    # Keep the standing branch straight through the two actual hitches.
    var start:=post_point(0.)
    path.add_point(splice)
    path.add_point(splice.lerp(start,.36))
    path.add_point(splice.lerp(start,.67))
    path.add_point(splice.lerp(start,.87))
    for i in 43:path.add_point(post_point(i/42.))
    var d:Vector3=(splice-start).normalized()
    var e:Vector3=Vector3.LEFT.slide(d).normalized()
    var f:Vector3=d.cross(e).normalized()
    # Same-handed half-hitches on the original standing limb. After
    # the first tuck the diagonal bridge climbs over the next tuck.
    var alpha:=.24
    var end:=post_point(1.)
    # First leave the loaded shank tangentially before turning down to
    # the hitches. Doubling back here would cross the last bearing turn.
    path.add_point(end+Vector3(.027,.015,-.014))
    path.add_point(end+Vector3(.032,.039,-.051))
    path.add_point(end+Vector3(-.046,.050,-.066))
    path.add_point(start+Vector3(-.115,.032,-.063))
    path.add_point(_cyl(start,d,e,f,.055,alpha-.18,.067))
    _half(path,start,d,e,f,.087,alpha)
    for i in range(1,15):
        var u:=i/15.
        var phi:=alpha+.93*u
        path.add_point(_cyl(start,d,e,f,lerpf(.100,.154,u),phi,lerpf(.024,.049,u)+.019*sin(u*PI)))
    _half(path,start,d,e,f,.154,alpha+.93)
    path.add_point(_cyl(start,d,e,f,.188,alpha+1.22,.024))
    path.add_point(_cyl(start,d,e,f,.225,alpha+1.62,.038))
    path.add_point(_cyl(start,d,e,f,.279,alpha+1.79,.051))
    return path.get_baked_points()

static func staged(splice:Vector3,target:float)->PackedVector3Array:
    # The same length of soft leader hangs loose outboard before tying.
    # It never lies on the track bearing faces or under the seated cargo.
    var path:=Curve3D.new()
    path.bake_interval=.010
    path.add_point(splice)
    for p:Vector3 in [
        Vector3(-.628,.151,.688),Vector3(-.667,.174,.612),
        Vector3(-.708,.218,.455),Vector3(-.709,.358,.360),
        Vector3(-.715,.579,.335),Vector3(-.729,.682,.341),
        Vector3(-.754,.707,.366),Vector3(-.778,.666,.409),
        Vector3(-.786,.543,.430),Vector3(-.781,.391,.425),
        Vector3(-.768,.228,.396),Vector3(-.744,.132,.367),
        Vector3(-.738,.110,.316),Vector3(-.730,.130,.256),
        Vector3(-.711,.193,.199),Vector3(-.695,.289,.178),
        Vector3(-.697,.418,.186),Vector3(-.713,.535,.219)
    ]:path.add_point(p)
    var points:=path.get_baked_points()
    if path.get_baked_length()<target:
        points.append(points[-1]+Vector3(-.08,.86,-.50).normalized()*(target-path.get_baked_length()))
        return points
    var clean:=PackedVector3Array([points[0]])
    var walking:=0.
    for i in range(1,points.size()):
        var step:=points[i].distance_to(points[i-1])
        if walking+step>=target:
            clean.append(points[i-1].lerp(points[i],(target-walking)/step))
            break
        walking+=step
        clean.append(points[i])
    return clean

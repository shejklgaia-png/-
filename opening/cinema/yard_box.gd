## The box in the yard and the plate that lies on it. The ground throws the wet
## plate about, it slides out from under her palm, tips over the edge of the
## box, falls and skids to where the two of them will reach for it. Seconds of
## the film, world coordinates, metres.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const LID:=.3835                       # top of the box
const LIP:=.552                        # its edge on the side the plate leaves by
const REST:=Vector3(.390,.403,2.400)
const TURNED:=.18
const JOLT:=8.31                       # the ground shakes, three times
const JOLT2:=8.59
const JOLT3:=8.79                      # and with the third the plate is away
const OVER:=9.020                      # its middle passes the edge
const GONE:=9.162                      # its last corner leaves the box
const DOWN:=9.331                      # its first corner meets the ground
const STILL:=9.76
const LIES:=Vector3(1.21,S.FLOOR+.0195,2.211)
const LIES_YAW:=1.053

# What of it can touch a surface: the corners of the laminate and the tip of
# its bent wire.
const CORNERS:=[Vector3(-.1585,-.0195,-.1465),Vector3(-.1585,-.0195,.1465),Vector3(.0905,-.0195,-.1465),
    Vector3(.1455,-.0195,-.0865),Vector3(.1455,-.0195,.1465),Vector3(.1665,.0161,-.1058)]

static func _under(basis:Basis)->float:
    var low:=INF
    for p:Vector3 in CORNERS:low=minf(low,(basis*p).y)
    return low

static func plate(s:float)->Transform3D:
    if s>=STILL:return Transform3D(Basis(Vector3.UP,LIES_YAW),LIES)
    if s<JOLT3:return _on_lid(s)
    var from:=_on_lid(JOLT3)
    var u:=s-JOLT3
    var x:=from.origin.x+1.85*u*u
    var tip:=.243*pow(clampf((s-OVER)/(GONE-OVER),0.,1.),1.805)
    var roll:=0.
    if s>GONE:
        x=.710+1.377*(minf(s,DOWN)-GONE)
        tip+=3.09*(minf(s,DOWN)-GONE)
        roll=.9*(minf(s,DOWN)-GONE)
    if s>DOWN:
        # The low edge stops it, the high one slaps down, all of it skids on.
        var q:=s-DOWN
        var k:=clampf(q/(STILL-DOWN),0.,1.)
        x+=(LIES.x-x)*k*(2.-k)
        var flat:=maxf(0.,1.-3.1*q-29.*q*q)
        tip*=flat
        roll*=flat
        tip-=.040*absf(sin(PI*(q-.139)/.085))*exp(-(q-.139)/.05) if q>.139 else 0.
    var far:=(x-from.origin.x)/(LIES.x-from.origin.x)
    var yaw:=lerpf(TURNED+.080,LIES_YAW,pow(far,1.15))
    var basis:=Basis(Vector3.BACK,-tip)*Basis(Vector3.RIGHT,-roll)*Basis(Vector3.UP,yaw)
    var y:=LID+.0195/cos(tip)-maxf(0.,x-LIP)*tan(tip)
    if s>GONE:
        var a:=s-GONE
        y=.3642-.84*a-4.905*a*a
        y=maxf(y,S.FLOOR-_under(basis))
    else:y+=.007*_hop(s,JOLT3,.07)
    return Transform3D(basis,Vector3(x,y,lerpf(from.origin.z,LIES.z,far)))

## On the lid: turned a little by her wiping, then thrown about.
static func _on_lid(s:float)->Transform3D:
    var x:float=Keys.at([[6.55,0.],[6.95,.005],[7.40,-.004],[7.85,.005],[8.20,.001],[JOLT,.001,"go"],[8.44,.030],[JOLT2,.032,"go"],[8.70,.060],[JOLT3,.064]],s)
    var z:float=Keys.at([[6.55,0.],[6.95,.010],[7.40,.003],[7.85,.011],[8.20,.006],[JOLT,.006],[8.44,.0],[JOLT3,-.004]],s)
    var yaw:float=Keys.at([[6.55,0.],[6.95,-.050],[7.40,.030],[7.85,-.045],[8.20,-.010],[JOLT,-.010,"go"],[8.44,.030],[JOLT2,.030,"go"],[8.70,.070],[JOLT3,.080]],s)
    var rattle:=.030*sin(s*71.)*(_after(s,JOLT)+_after(s,JOLT2))*(1.-smoothstep(JOLT3-.04,JOLT3,s))
    var hop:=.010*_hop(s,JOLT,.085)+.008*_hop(s,JOLT2,.075)
    return Transform3D(Basis(Vector3.RIGHT,rattle)*Basis(Vector3.UP,TURNED+yaw),
        Vector3(REST.x+x,LID+.0195+hop+absf(rattle)*.14,REST.z+z))

static func _hop(s:float,from:float,span:float)->float:
    var u:=clampf((s-from)/span,0.,1.)
    return 4.*u*(1.-u)

static func _after(s:float,from:float)->float:
    return exp(-(s-from)/.055) if s>=from else 0.

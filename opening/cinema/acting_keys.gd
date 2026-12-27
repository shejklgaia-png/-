## Keyed channels for the hand-made takes. Times are screen seconds.
##
## A row is [time, value]. Values are floats or Vector3s. Between rows the curve
## is a monotone cubic: it eases into every hold and turning point, runs through
## the keys of one continuous move, and never overshoots what was keyed.
## A third entry names a contact: "hit" arrives at speed and stops short, "land"
## arrives at speed and is stopped over the last few frames, "go" sets off at
## speed, "on" leaves at the speed it already had. Nothing starts or stops in one
## frame: at sixty of them a second that reads as a skip. The ends hold.
extends RefCounted
const GIVE:=.040             # half of the time a landing takes to stop, seconds
const JAR:=.020              # the same for a knock or a start

static func at(rows:Array,s:float)->Variant:
    var last:=rows.size()-1
    if s<=rows[0][0]:return rows[0][1]
    if s>=rows[last][0]:return rows[last][1]
    var lo:=0
    var hi:=last
    while hi-lo>1:
        var mid:=(lo+hi)>>1
        if s<rows[mid][0]:hi=mid
        else:lo=mid
    var a:Array=rows[lo]
    var b:Array=rows[hi]
    var before:Array=rows[lo-1] if lo>0 else []
    var beyond:Array=rows[hi+1] if hi<last else []
    if a[1] is Vector3:
        var out:=Vector3.ZERO
        for k in 3:out[k]=_piece(before,a,b,beyond,s,k)
        return out
    return _piece(before,a,b,beyond,s,-1)

static func _flag(row:Array)->String:
    return row[2] if row.size()>2 and row[2] is String else ""

static func _read(row:Array,k:int)->float:
    return float(row[1]) if k<0 else (row[1] as Vector3)[k]

static func _piece(before:Array,a:Array,b:Array,beyond:Array,s:float,k:int)->float:
    var h:float=b[0]-a[0]
    var pa:=_read(a,k)
    var pb:=_read(b,k)
    # What lands is there a moment early and has come to rest by its key; what
    # sets off is at speed a moment after its own.
    var stops:=minf(GIVE if _flag(b)=="land" else JAR,h*.25) if _flag(b) in ["hit","land"] else 0.
    var starts:=minf(JAR,h*.25) if _flag(a)=="go" else 0.
    h-=stops+starts
    s-=starts
    var slope:=(pb-pa)/h
    var leave:=0.
    var land:=0.
    if _flag(a) in ["go","on"]:leave=slope*1.7
    elif not _flag(a) in ["hit","land"] and not before.is_empty():leave=_tangent(before,a,b,k)
    if _flag(b) in ["hit","land"]:land=slope*1.9
    elif not _flag(b) in ["go","on"] and not beyond.is_empty():land=_tangent(a,b,beyond,k)
    var u:=clampf((s-float(a[0]))/h,0.,1.)
    var u2:=u*u
    var u3:=u2*u
    var p:=pa*(2.*u3-3.*u2+1.)+leave*h*(u3-2.*u2+u)+pb*(3.*u2-2.*u3)+land*h*(u3-u2)
    var near:=stops-absf(s-float(a[0])-h)
    if near>0.:p-=land*near*near/(4.*stops)
    var off:=starts-absf(s-float(a[0]))
    if off>0.:p+=leave*off*off/(4.*starts)
    return p

## The same curve for orientations: rows of [time, Basis].
static func turn(rows:Array,s:float)->Basis:
    var last:=rows.size()-1
    if s<=rows[0][0]:return rows[0][1]
    if s>=rows[last][0]:return rows[last][1]
    var hi:=1
    while s>=rows[hi][0]:hi+=1
    var near:Quaternion=(rows[hi-1][1] as Basis).get_rotation_quaternion()
    var four:=[]
    for i in range(maxi(0,hi-2),mini(last,hi+1)+1):
        var q:Quaternion=(rows[i][1] as Basis).get_rotation_quaternion()
        if q.dot(near)<0.:q=-q
        var flag:Array=rows[i].slice(2,3)
        four.append([[rows[i][0],Vector3(q.x,q.y,q.z)]+flag,[rows[i][0],q.w]+flag])
    var v:Vector3=at(four.map(func(r):return r[0]),s)
    return Basis(Quaternion(v.x,v.y,v.z,at(four.map(func(r):return r[1]),s)).normalized())

## Fritsch-Butland: zero at a turning point, the gentler side elsewhere.
static func _tangent(a:Array,b:Array,c:Array,k:int)->float:
    var h0:float=b[0]-a[0]
    var h1:float=c[0]-b[0]
    var d0:=(_read(b,k)-_read(a,k))/h0
    var d1:=(_read(c,k)-_read(b,k))/h1
    if d0*d1<=0.:return 0.
    var w0:=2.*h1+h0
    var w1:=h1+2.*h0
    return (w0+w1)/(w0/d0+w1/d1)

## A joint or a body settling after it stopped: starts at zero, dies out.
static func settle(s:float,from:float,size:float,period:float,fade:float)->float:
    if s<=from:return 0.
    return size*sin(TAU*(s-from)/period)*exp(-(s-from)/fade)

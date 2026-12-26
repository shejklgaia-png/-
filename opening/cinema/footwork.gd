## Steps for everything that is not the sprint: a walk, a hurried jog, a loaded
## drag, a turn on the spot. The pelvis follows a keyed path. Every boot comes
## down on one mark in the yard, rolls over it, and lets go at its keyed time;
## in between it swings from the one to the next. Times are screen seconds and
## nothing is remembered between frames.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const Stage=preload("res://opening/cinema/sera_stage.gd")
const Run=preload("res://opening/cinema/run_cycle.gd")
const SOLE:=Stage.SOLE
const TOE:=Stage.TOE
const HEEL:=Stage.HEEL
const HIP:=.174

var path:Array               # [s, Vector3(x, pelvis height, z)]
var turn:Array               # [s, degrees] facing
var gait:Array               # [s, 0 walk .. 1 jog]
var feet:={}                 # "L"/"R" -> [{down,up,at,yaw,peel,strike,lift,arc}]
var mids:Array=[]            # [s, +1 right / -1 left]: the body passes over that boot
var lane:=.150
var bob:=1.
var sway:=1.
var apart:=0.                # metres a swinging leg keeps from the one she stands on
var gentle:=false            # boots set down with care: no part of them starts or stops in one frame

## plants: [side, down, up, {at: Vector3 mark, yaw, peel, strike, lift, arc,
## pivot, roll, slap}]. Without a mark the boot is put where the hip passes over
## it. pivot: degrees it turns on its toe as it lets go, with the body turning
## over it. roll, slap: seconds it takes to let go, and to come down flat.
func _init(path_keys:Array,turn_keys:Array,gait_keys:Array,plants:Array,half_width:=.150)->void:
    path=path_keys
    turn=turn_keys
    gait=gait_keys
    lane=half_width
    feet={"L":[],"R":[]}
    for row:Array in plants:
        var more:Dictionary=row[3] if row.size()>3 else {}
        var side:String=row[0]
        var out:=1. if side=="R" else -1.
        var down:float=row[1]
        var up:float=row[2]
        var over:=_over(down,up,Keys.at(gait,(down+up)*.5) if up-down<.80 else 0.)
        var jog:float=Keys.at(gait,over)
        var yaw:float=more.get("yaw",yaw_at(over))
        var mark:Vector3
        if more.has("at"):mark=more.at
        else:
            var body:=ground(over)
            mark=body+Stage.facing(yaw_at(over))*Vector3(lane*out*lerpf(1.,.86,jog),0.,0.)
        feet[side].append({"down":down,"up":up,"at":mark,"yaw":yaw,"over":over,
            "peel":float(more.get("peel",lerpf(34.,40.,jog))),"strike":float(more.get("strike",lerpf(15.,4.,jog))),
            "lift":float(more.get("lift",.052)),"arc":float(more.get("arc",0.)),"pivot":float(more.get("pivot",0.)),
            "roll":float(more.get("roll",clampf((up-down)*.46,.05,.26))),"slap":float(more.get("slap",clampf((up-down)*.22,.03,.085)))})
        if not more.get("still",false):mids.append([over,out])
    mids.sort_custom(func(a,b):return a[0]<b[0])

## The moment the hips stand over this boot: midway in a walk, early in a jog
## that leans on ahead of its feet. A long plant belongs to a halt.
static func _over(down:float,up:float,jog:float)->float:
    var held:=up-down
    return down+held*lerpf(.44,.30,jog) if held<.80 else down+.30

func ground(s:float)->Vector3:
    var p:Vector3=Keys.at(path,s)
    return Vector3(p.x,0.,p.z)

func yaw_at(s:float)->float:
    return Keys.at(turn,s)

func velocity(s:float)->Vector3:
    return (ground(s+.035)-ground(s-.035))/.07

func pace(s:float)->float:
    return velocity(s).length()

## Forward (x) and sideways (y) acceleration in the frame she faces, m/s2.
func push(s:float)->Vector2:
    var a:=(velocity(s+.06)-velocity(s-.06))/.12
    var b:=Stage.facing(yaw_at(s)).inverse()*a
    return Vector2(-b.z,b.x)

## step: 0 over one boot .. 1 over the next. lead: +1 as the right boot comes
## down in front, -1 as the left does. over: +1 on the right boot, -1 on the left.
func beat(s:float)->Dictionary:
    var result:={"step":0.,"lead":0.,"over":0.}
    if mids.is_empty():return result
    var i:=0
    while i<mids.size() and mids[i][0]<=s:i+=1
    if i==0:
        result.over=float(mids[0][1])
        return result
    if i==mids.size():
        result.over=float(mids[i-1][1])
        return result
    var a:Array=mids[i-1]
    var b:Array=mids[i]
    var u:float=clampf((s-a[0])/maxf(.001,b[0]-a[0]),0.,1.)
    result.step=u
    result.over=lerpf(float(a[1]),float(b[1]),smoothstep(0.,1.,u))
    result.lead=sin(PI*u)*float(b[1])*(1. if a[1]!=b[1] else 0.)
    return result

## Pelvis with the rise and fall and the shift onto the loaded boot.
func hips(s:float)->Vector3:
    var p:Vector3=Keys.at(path,s)
    var b:=beat(s)
    var go:=smoothstep(.10,1.10,pace(s))
    var jog:float=Keys.at(gait,s)
    var walk_y:=.016*cos(TAU*(float(b.step)-.10))
    var jog_y:=-.030*cos(TAU*float(b.step))
    p.y+=lerpf(walk_y,jog_y,jog)*go*bob
    return p+Stage.facing(yaw_at(s))*Vector3(lerpf(.030,.018,jog)*float(b.over)*go*sway,0.,0.)

## World ankle of one boot.
func boot(s:float,side:String)->Transform3D:
    var rows:Array=feet[side]
    var n:=0
    while n<rows.size()-1 and s>=float(rows[n+1].down):n+=1
    var a:Dictionary=rows[n]
    if s<=float(a.up) or n==rows.size()-1:return _stand(a,s)
    var b:Dictionary=rows[n+1]
    var span:float=float(b.down)-float(a.up)
    var k:=clampf((s-float(a.up))/span,0.,1.)
    var jog:float=Keys.at(gait,(float(a.up)+float(b.down))*.5)
    if gentle:return _careful(a,b,s,k,span,1. if side=="R" else -1.)
    var walked:=_walk(a,b,s,k,span,1. if side=="R" else -1.)
    if jog<=.001:return walked
    var ran:=_jog(a,b,s,k,span,1. if side=="R" else -1.)
    if jog<.999:ran=Transform3D(Basis(walked.basis.get_rotation_quaternion().slerp(ran.basis.get_rotation_quaternion(),jog)),walked.origin.lerp(ran.origin,jog))
    return _clear(ran,smoothstep(0.,.15,k)*(1.-smoothstep(.84,1.,k)))

## Where the other boot stands, or stood last.
func _planted(side:String,s:float)->Vector3:
    var rows:Array=feet[side]
    var n:=0
    while n<rows.size()-1 and s>=float(rows[n+1].down):n+=1
    return _stand(rows[n],minf(s,float(rows[n].up))).origin

## A boot in the air keeps its toe, and its heel, off the ground. air: 0..1
static func _clear(at:Transform3D,air:float)->Transform3D:
    var low:=INF
    for edge:float in [-TOE,HEEL]:low=minf(low,(at*Vector3(0.,-SOLE,edge)).y)
    var spare:=low-S.FLOOR-.020*air
    at.origin.y+=(sqrt(spare*spare+pow(.016*air,2.))-spare)*.5
    return at

func _stand(r:Dictionary,s:float)->Transform3D:
    var u:=clampf(1.-(float(r.up)-s)/float(r.roll),0.,1.)
    var v:=clampf(1.-(s-float(r.down))/float(r.slap),0.,1.)
    var mark:Vector3=r.at
    var yaw:float=r.yaw
    if r.pivot!=0. and u>0.:
        var toe:=mark+Stage.facing(yaw)*Vector3(0.,0.,-TOE)
        yaw+=float(r.pivot)*smoothstep(0.,1.,u)
        mark=toe-Stage.facing(yaw)*Vector3(0.,0.,-TOE)
    if gentle:
        v=clampf(1.-(s-float(r.down))/(float(r.slap)*1.7),0.,1.)
        v=sqrt(smoothstep(0.,1.,v))
    return _tipped(mark,yaw,float(r.strike)*v*v-float(r.peel)*u*u*(1.6-.6*u))

## tilt: toe up over the heel edge, or, negative, heel up over the toe edge. A
## boot that steps back comes down on its toe and leaves over its heel: both
## its peel and its strike are negative.
static func _tipped(mark:Vector3,yaw:float,tilt:float)->Transform3D:
    return Stage.planted(mark,yaw,maxf(0.,-tilt),maxf(0.,tilt))

## The boot as it leaves the ground.
func _off(r:Dictionary)->Transform3D:
    return _stand(r,r.up)

## Low swing: toe leaves last, passes close to the ground, heel arrives first.
func _walk(a:Dictionary,b:Dictionary,s:float,k:float,span:float,out:float)->Transform3D:
    var from:=_off(a)
    var to:=_tipped(b.at,b.yaw,b.strike)
    var gone:=(from.origin-_stand(a,float(a.up)-.01).origin)/.01*span
    var way:=to.origin-from.origin
    way.y=0.
    var leave:=way.normalized()*clampf(gone.dot(way.normalized()),0.,way.length()*1.6) if way.length()>.01 else Vector3.ZERO
    var k2:=k*k
    var k3:=k2*k
    var p:=from.origin*(2.*k3-3.*k2+1.)+leave*(k3-2.*k2+k)+to.origin*(3.*k2-2.*k3)+way*.30*(k3-k2)
    var air:=sin(PI*k)
    # A folded leg travels under its own hip, whatever the width of the stance.
    var body:=hips(s)
    var facing:=Stage.facing(yaw_at(s))
    var across:float=(facing.inverse()*(p-body)).x
    p+=facing.x*(lerpf(across,HIP*out,.8*air)-across+float(b.arc)*out*air)
    if apart>0.:
        var past:=facing.inverse()*(p-_planted("L" if out>0. else "R",s))
        var short:=apart*(1.-smoothstep(.18,.55,absf(past.z)))*smoothstep(0.,.14,k)*(1.-smoothstep(.86,1.,k))-past.x*out
        p+=facing.x*out*(short+sqrt(short*short+.0004))*.5*air
    var pitch:float=Keys.at([[0.,-float(a.peel)],[.13,-float(a.peel)*1.06],[.46,-7.],[.66,2.],[.88,float(b.strike)],[1.,float(b.strike)]],k)
    var clear:float=Keys.at([[0.,0.,"go"],[.28,float(b.lift)],[.70,float(b.lift)*.62],[1.,0.,"hit"]],k)
    var yaw:=lerpf(float(a.yaw)+float(a.pivot),float(b.yaw),smoothstep(.1,.85,k))
    var t:=deg_to_rad(pitch)
    p.y=S.FLOOR+clear-minf(-SOLE*cos(t)+TOE*sin(t),-SOLE*cos(t)-HEEL*sin(t))
    return Transform3D(Stage.facing(yaw)*Basis(Vector3.RIGHT,t),p)

## The same swing set down with care. It is led by the edge that left the ground
## last and, in the end, by the one that comes down first: neither is dragged,
## and no part of the boot starts or stops in one frame.
func _careful(a:Dictionary,b:Dictionary,s:float,k:float,span:float,out:float)->Transform3D:
    var from:=_off(a)
    var to:=_tipped(b.at,b.yaw,b.strike)
    var last:=Vector3(0.,-SOLE,HEEL if float(a.peel)<0. else -TOE)
    var first:=Vector3(0.,-SOLE,-TOE if float(b.strike)<0. else HEEL)
    var there:=smoothstep(0.,1.,k)
    var go:=lerpf(there,k*k*k*(10.-15.*k+6.*k*k),.8)
    # The heel goes on rising as fast as it left, and the boot comes down level.
    var on:=1.+minf(.30,.15*span*1.4/(1.7*float(a.roll)))
    var pitch:float=Keys.at([[0.,-float(a.peel),"go"],[.15,-float(a.peel)*on],[.50,-7.*signf(a.peel)],[.72,2.*signf(b.strike)],[.94,float(b.strike)],[1.,float(b.strike)]],k)
    var clear:float=Keys.at([[0.,0.],[.30,float(b.lift)],[.64,float(b.lift)*.72],[1.,0.]],k)
    var t:=deg_to_rad(pitch)
    var turned:=Stage.facing(lerpf(float(a.yaw)+float(a.pivot),float(b.yaw),smoothstep(.1,.85,k)))*Basis(Vector3.RIGHT,t)
    var p:=(from*last).lerp(to*first,go)-turned*last.lerp(first,there)
    # A folded leg travels under its own hip, whatever the width of the stance.
    var air:=smoothstep(0.,.36,k)*(1.-smoothstep(.62,1.,k))
    var facing:=Stage.facing(yaw_at(s))
    var across:float=(facing.inverse()*(p-hips(s))).x
    p+=facing.x*(lerpf(across,HIP*out,.8*air)-across+float(b.arc)*out*air)
    # The lowest edge, the toe's or the heel's, changes from the one to the other
    # smoothly while the boot is up.
    var tilt:=(TOE+HEEL)*sin(t)
    var soft:=.030*air
    p.y=S.FLOOR+clear+SOLE*cos(t)-(TOE-HEEL)*sin(t)*.5+(sqrt(tilt*tilt+soft*soft)-soft*.5)*.5
    return Transform3D(turned,p)

## Folded swing of a jog, seen from the moving hip: heel up behind, knee
## through, boot reaching for the next mark.
func _jog(a:Dictionary,b:Dictionary,s:float,k:float,span:float,out:float)->Transform3D:
    var from:=_off(a)
    var to:=_tipped(b.at,b.yaw,b.strike)
    var here:=ground(s)
    var way:=Stage.facing(yaw_at(s))
    var off:=Stage.facing(yaw_at(a.up)).inverse()*(from.origin-ground(a.up))
    var on:=Stage.facing(yaw_at(b.down)).inverse()*(to.origin-ground(b.down))
    var speed:=pace((float(a.up)+float(b.down))*.5)
    var folded:float=lerpf(.36,.56,smoothstep(1.2,3.4,speed))
    var knee:float=lerpf(.31,.44,smoothstep(1.2,3.4,speed))
    var front:=lerpf(-on.z*.96,-on.z+.10,smoothstep(1.2,3.4,speed))
    var p0:=deg_to_rad(-float(a.peel))
    var keys:=[[0.,Vector3(off.z,off.y,p0)],[.17,Vector3(off.z+.05,lerpf(off.y,folded,.62),p0*1.25-.18)],
        [.33,Vector3(off.z*.72,folded,-1.05)],[.54,Vector3(lerpf(off.z,-front,.52),lerpf(folded,knee,.72),-.55)],
        [.76,Vector3(-front,knee,.06)],[.90,Vector3(lerpf(-front,on.z,.55),lerpf(knee,on.y,.62),.12)],
        [1.,Vector3(on.z,on.y,deg_to_rad(b.strike))]]
    var back:=velocity(a.up).length()*span
    var p:=Run._curve(k,keys,Vector3(back*.35,.55,p0*2.),Vector3(back*.75,-.85,0.))
    var x:=lerpf(off.x,on.x,smoothstep(.1,.9,k))+float(b.arc)*out*sin(PI*k)
    return Transform3D(Stage.facing(lerpf(float(a.yaw)+float(a.pivot),float(b.yaw),smoothstep(.1,.85,k)))*Basis(Vector3.RIGHT,p.z),
        Vector3(here.x,0.,here.z)+way*Vector3(x,p.y,p.x))

func legs(cast,s:float)->void:
    Stage.legs(cast,boot(s,"L"),boot(s,"R"))

## The sound of the take: one step for every boot that comes down in it.
## from: screen time of its zero. The level runs from the first to the last.
func sounds(from:float,first:float,last:float,kind:="walk")->Array:
    var rows:=[]
    for side:String in ["L","R"]:
        for r:Dictionary in feet[side]:
            if float(r.down)>0.:rows.append([float(r.down),side])
    rows.sort_custom(func(a,b):return a[0]<b[0])
    var result:=[]
    for i in rows.size():
        var level:=lerpf(first,last,float(i)/maxf(1.,rows.size()-1.))
        result.append([Beats.pace_source(from+rows[i][0]),"step",(1.02 if rows[i][1]=="R" else .93)+.012*float(i%3),level,kind])
    return result

## Everything the pace itself does to the trunk, in Stage degrees:
## [waist, torso, chest]. Leans into a start and out of a stop.
func carriage(s:float,upright:=1.)->Array:
    var b:=beat(s)
    var v:=pace(s)
    var a:=push(s)
    var jog:float=Keys.at(gait,s)
    var go:=smoothstep(.10,1.10,v)
    var lean:=(lerpf(3.,11.,jog)*go+lerpf(2.2,5.,jog)*v+clampf(rad_to_deg(atan(a.x/9.81))*.62,-20.,24.))*upright
    var bank:=clampf(rad_to_deg(atan(a.y/9.81))*.55,-10.,10.)
    var twist:=lerpf(5.5,8.,jog)*go*float(b.lead)
    var hike:=lerpf(2.6,3.4,jog)*go*float(b.over)
    return [Vector3(lean*.38,twist,-hike+bank*.4),Vector3(lean*.84,-twist*.35,bank*.8),Vector3(lean,-twist*1.25,hike*.55+bank)]

## The free right arm: forward with the left boot. [swing, out, elbow] degrees.
## In a jog the elbow stays closed and works mostly behind the ribs.
func pump(s:float)->Vector3:
    var b:=beat(s)
    var jog:float=Keys.at(gait,s)
    var v:=pace(s)
    var go:=smoothstep(.10,1.30,v)
    var fore:=-float(b.lead)
    var drive:=lerpf(32.,46.,smoothstep(1.4,3.4,v))
    return Vector3(lerpf(6.,lerpf(4.+fore*19.,8.+fore*drive,jog),go),lerpf(21.,lerpf(21.,27.,jog),go),lerpf(20.,lerpf(26.+8.*fore,93.-3.*fore,jog),go))

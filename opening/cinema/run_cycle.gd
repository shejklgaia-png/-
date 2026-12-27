## Sera's run for the film. The escape and the rescue share this one engine.
##
## A Track says where the pelvis travels and how far through the stride it is;
## every boot then lands on a fixed mark in the yard, stays there until its toe
## lets go, folds under the hip, drives the knee and reaches for the next mark.
## The knee is only ever a hinge inside its stop and the thigh is aimed without
## axial roll. Nothing here remembers the previous frame: any cut can be sought.
##
## turn counts full strides: n+0 is the right boot's touchdown, n+.5 the left's.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Stops=preload("res://opening/cinema/joint_limits.gd")
const Track=preload("res://opening/cinema/run_track.gd")

const SOLE:=.2343            # ankle over the flat sole
const TOE:=.332              # front edge of the sole, the last contact
const HEEL_OFF:=.44          # share of the plant after which the heel peels
const TOE_OFF:=-.52          # boot pitch as the toe leaves
const FOLD:=.494             # shortest hip-ankle line inside the knee stop
const EXTEND:=.800           # longest, a hair before the knee locks
const CLEAR:=.034            # width of the way round the other leg
# Metres over which the knee comes to either end of its travel. Stopped dead
# there, a leg swinging at a run jerks twice in every stride.
const GIVE_FOLD:=.060
const GIVE_END:=.014
const GIVE_HIP:=9.           # degrees, the same for the thigh

static func plant(g:Dictionary)->float:
    return float(g.travel)/float(g.stride)

## Cubic through keys [at, Vector3], with given end slopes.
static func _curve(u:float,keys:Array,begin:Vector3,finish:Vector3)->Vector3:
    var last:=keys.size()-1
    for i in last:
        var a:float=keys[i][0]
        var b:float=keys[i+1][0]
        if u>b and i<last-1:continue
        var pa:Vector3=keys[i][1]
        var pb:Vector3=keys[i+1][1]
        var ma:=begin if i==0 else (pb-Vector3(keys[i-1][1]))/(b-float(keys[i-1][0]))
        var mb:=finish if i==last-1 else (Vector3(keys[i+2][1])-pa)/(float(keys[i+2][0])-a)
        var h:=b-a
        var k:=clampf((u-a)/h,0.,1.)
        var k2:=k*k
        var k3:=k2*k
        return pa*(2.*k3-3.*k2+1.)+ma*h*(k3-2.*k2+k)+pb*(-2.*k3+3.*k2)+mb*h*(k3-k2)
    return keys[last][1]

## Boot over its fixed mark: the heel peels over the toe edge.
## Returns ankle z from the mark (+ is behind), ankle height and boot pitch.
static func _stance(k:float)->Vector3:
    var peel:=clampf((k-HEEL_OFF)/(1.-HEEL_OFF),0.,1.)
    var pitch:=TOE_OFF*peel*peel*(1.6-.6*peel)
    return Vector3(-TOE+TOE*cos(pitch)+SOLE*sin(pitch),S.FLOOR+SOLE*cos(pitch)-TOE*sin(pitch),pitch)

## Free boot, seen from the pelvis: z ahead is negative.
static func _swing(k:float,off:Vector3,on:Vector3,leave:Vector3,land:Vector3,g:Dictionary)->Vector3:
    var kick:float=g.kick
    var front:float=g.front
    var knee:float=g.knee
    # Fold no tighter than the knee allows while the boot passes the hip.
    var pass_y:=minf(.34,float(g.rest)-.02-FOLD)
    # It reaches no farther than the body still travels before it comes down, and
    # a hand's breadth. From farther out it was snatched back over the ground.
    var ground:=land.x/.85
    front=minf(front,ground*.22-on.x+.10)
    var late:=minf(front*.86,ground*.10-on.x+.06)
    return _curve(k,[[0.,off],
        [.16,Vector3(minf(off.x+.10,maxf(off.x,.62)),lerpf(off.y,kick,.58),-1.02)],
        [.31,Vector3(minf(off.x+.04,.46),kick,-1.16)],
        [.49,Vector3(.09,pass_y+.05,-.52)],
        [.64,Vector3(-.60*front,knee*.98,-.10)],
        [.78,Vector3(-front,knee,.20)],
        [.90,Vector3(-late,lerpf(on.y,knee,.42),.15)],
        [1.,on]],leave,land)

## World ankle transform of one boot.
static func boot(track,s:float,right:bool)->Transform3D:
    var turn:float=track.turn(s)+(0. if right else .5)
    var n:=floori(turn)
    var u:=turn-n
    var half:=n*2 if right else n*2-1
    var g:Dictionary=track.style(s)
    var load:float=track.plant(half,g)
    var shift:=0. if right else .5
    var td:float=track.when(n-shift,s)
    var spot:Vector3=track.mark(half,td)
    var faced:=Basis(Vector3.UP,track.yaw(td))
    if u<=load:
        var held:=_stance(u/load)
        return Transform3D(faced*Basis(Vector3.RIGHT,held.z),spot+faced*Vector3(0.,held.y,held.x))
    var swing:=1.-load
    var body_at:Vector3=track.at(s)
    var way:=Basis(Vector3.UP,track.yaw(s))
    var let_go:float=track.when(n-shift+load,s)
    var last:=_stance(1.)
    var from:Vector3=Basis(Vector3.UP,track.yaw(let_go)).inverse()*(spot+faced*Vector3(0.,last.y,last.x)-track.at(let_go))
    var td2:float=track.when(n+1-shift,s)
    var spot2:Vector3=track.mark(half+2,td2)
    var to:Vector3=Basis(Vector3.UP,track.yaw(td2)).inverse()*(spot2-track.at(td2))
    var off:=Vector3(from.z,from.y,last.z)
    var on:=Vector3(to.z,S.FLOOR+SOLE,0.)
    var e:=.002
    var gone:=(_stance(1.)-_stance(1.-e))/e/load*swing
    var ground:=float(g.stride)*swing
    var k:=(u-load)/swing
    var p:=_swing(k,off,on,Vector3(gone.x+ground,gone.y,clampf(gone.z,-5.,-1.2)),Vector3(ground*.85,-1.0,-.7),g)
    # It goes round the shin that carries her.
    var x:=lerpf(from.x,to.x,smoothstep(.15,.85,k))+(CLEAR if right else -CLEAR)*sin(PI*k)
    var foot_yaw:=lerp_angle(track.yaw(td),track.yaw(td2),smoothstep(.2,.8,k))
    return Transform3D(Basis(Vector3.UP,foot_yaw)*Basis(Vector3.RIGHT,p.z),body_at+way*Vector3(x,p.y,p.x))

## Pelvis height over one step: sinks onto the loaded leg, floats after toe-off.
static func height(phase:float,g:Dictionary)->float:
    return float(g.rest)-float(g.bob)*cos((phase-plant(g)*.5)*2.*TAU)

static func _bone(cast,name:StringName)->Node3D:
    return cast.bones[name] as Node3D

static func _mix(node:Node3D,aim:Basis,w:float)->void:
    node.global_basis=aim if w>=1. else Basis(node.global_basis.orthonormalized().get_rotation_quaternion().slerp(aim.orthonormalized().get_rotation_quaternion(),w))

static func body(cast,track,s:float,w:float,bend:=0.)->void:
    if w<=0.:return
    var phase:=fposmod(track.turn(s),1.)
    var g:Dictionary=track.style(s)
    var hips:=_bone(cast,&"Waist")
    var face:=_bone(cast,&"Head")
    var gaze:=face.global_basis.orthonormalized()
    # +1 as the right boot reaches forward, -1 as the left does.
    var side:=cos((phase-.03)*TAU)
    var load:=cos((phase-plant(g)*.5)*2.*TAU)
    var lean:=deg_to_rad(float(g.lean)+1.4*load+bend)
    var twist:float=g.twist
    var way:=Basis(Vector3.UP,track.yaw(s))
    # The pelvis rides over the loaded foot and opens with the leading thigh.
    var at:Vector3=track.at(s)+way*Vector3(.016*sin((phase+.06)*TAU),height(phase,g),0.)
    hips.global_position=hips.global_position.lerp(at,w)
    var roll:=.028*sin((phase+.10)*TAU)
    _mix(hips,way*Basis(Vector3.UP,side*twist)*Basis(Vector3.BACK,roll)*Basis(Vector3.RIGHT,-lean*.42),w)
    _mix(_bone(cast,&"Torso"),way*Basis(Vector3.UP,-side*twist*.55)*Basis(Vector3.RIGHT,-lean*.86),w)
    _mix(_bone(cast,&"Chest"),way*Basis(Vector3.UP,-side*twist*1.45)*Basis(Vector3.BACK,-roll*.7)*Basis(Vector3.RIGHT,-lean),w)
    face.global_basis=gaze

## knee: how far the free right boot has left the run for a raised knee.
const RAISED:=Vector3(0.,-.40,-.37)
static func legs(cast,track,s:float,w:float,knee:=0.)->void:
    if w<=0.:return
    for chain:Array in cast.rig.get("_leg_hinge_constraints"):
        if bool(chain[6]):continue
        var foot:Node3D=chain[5]
        var goal:=boot(track,s,foot.name==&"Foot_R")
        if knee>0. and foot.name==&"Foot_R":
            goal.origin=goal.origin.lerp((chain[0] as Node3D).global_position+Basis(Vector3.UP,track.yaw(s))*RAISED,knee)
        if w<1.:
            goal.origin=foot.global_position.lerp(goal.origin,w)
            goal.basis=Basis(foot.global_basis.orthonormalized().get_rotation_quaternion().slerp(goal.basis.get_rotation_quaternion(),w))
        var hip:=(chain[0] as Node3D).global_position
        goal.origin=hip+(goal.origin-hip).normalized()*_ease_span(goal.origin.distance_to(hip))
        fit(cast,chain,goal,false,GIVE_HIP)

## The legs of a recorded take, led into the run by the same rules: a knee hinge
## without twist in the thigh, that comes to neither end of its travel at speed.
static func settle(cast)->void:
    for chain:Array in cast.rig.get("_leg_hinge_constraints"):
        if bool(chain[6]):continue
        var hip:=(chain[0] as Node3D).global_position
        var goal:Transform3D=(chain[5] as Node3D).global_transform.orthonormalized()
        goal.origin=hip+(goal.origin-hip).normalized()*_ease_span(goal.origin.distance_to(hip),FOLD+.030,.030)
        fit(cast,chain,goal,false,GIVE_HIP)

static func _ease_span(span:float,fold:=FOLD,give:=GIVE_FOLD)->float:
    var low:=span-fold
    if low<give:return fold if low<=-give else fold+pow(low+give,2.)/(4.*give)
    var high:=span-EXTEND
    if high>-GIVE_END:return EXTEND if high>=GIVE_END else span-pow(high+GIVE_END,2.)/(4.*GIVE_END)
    return span

static func fit(cast,chain:Array,goal:Transform3D,set_down:=false,give:=0.)->void:
    var thigh:Node3D=chain[0]
    var foot:Node3D=chain[5]
    var line:=goal.origin-thigh.global_position
    var span:=line.length()
    if span>.001 and (span<FOLD or span>EXTEND):
        goal.origin=thigh.global_position+line/span*clampf(span,FOLD,EXTEND)
    # A folded knee may still leave little room: lift the toe, not the pelvis.
    var frame:=goal.basis.orthonormalized()
    var room:=goal.origin.y-S.FLOOR-.0005
    var span_toe:=sqrt(SOLE*SOLE+TOE*TOE)
    var most:=atan2(TOE,SOLE)
    if room<span_toe:most-=acos(clampf(room/span_toe,-1.,1.))
    else:most+=(room-span_toe)*8.
    var nose:=asin(clampf(frame.z.y,-1.,1.))
    if nose>maxf(most,0.) and not set_down:goal.basis=frame*Basis(Vector3.RIGHT,nose-maxf(most,0.))
    cast.rig._fit_hinge_ankle_goal(chain,goal,Quaternion.IDENTITY,Quaternion(Vector3.RIGHT,-1.))
    Stops.leg(thigh,chain[1],give)
    foot.global_basis=goal.basis
    Stops.euler(foot,Stops.ANKLE_MIN,Stops.ANKLE_MAX)

## Bent-arm pump in the plane of travel, opposite to the boot on its side.
static func arm(cast,track,s:float,right:bool,w:float)->void:
    if w<=0.:return
    var phase:=fposmod(track.turn(s),1.)
    var g:Dictionary=track.style(s)
    var out:=1. if right else -1.
    var side:="R" if right else "L"
    var swing:=-cos((phase-.02)*TAU)*out
    # Positive is behind the ribs. The elbow closes on the way forward.
    var pitch:=(.30-.86*swing)*float(g.arm)
    var flex:=1.76-.05*swing
    var way:=Basis(Vector3.UP,track.yaw(s))*Basis(Vector3.RIGHT,-deg_to_rad(float(g.lean))*.35)
    var upper:=way*Vector3((.36+.07*absf(swing))*out,-cos(pitch),sin(pitch)).normalized()
    var fore:=way*Vector3((.10-.24*maxf(0.,swing))*out,-cos(pitch-flex),sin(pitch-flex)).normalized()
    var pole:=upper.cross(fore).normalized()
    var a:=upper*out
    var b:=fore*out
    var hand:=Basis(b,pole,b.cross(pole)).orthonormalized()
    _mix(_bone(cast,StringName("UpperArm_"+side)),Basis(a,pole,a.cross(pole)).orthonormalized(),w)
    _mix(_bone(cast,StringName("Forearm_"+side)),hand,w)
    _mix(_bone(cast,StringName("Hand_"+side)),hand*Basis(Vector3.RIGHT,out*.14),w)

static func look(cast,yaw:float,pitch:float,w:float)->void:
    _mix(_bone(cast,&"Head"),Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch),w)

## Contact sheet for the authoring tool only.
static func preview(cast,phase:float,job:Dictionary)->void:
    var v:float=job.speed
    var track:=Track.new([[0.,v,0.],[6.,v,0.]],0.)
    var s:=track.when(3.+phase,2.)
    var home:=track.at(s)
    cast.player.global_position.z=home.z
    body(cast,track,s,1.)
    legs(cast,track,s,1.)
    arm(cast,track,s,true,1.)
    arm(cast,track,s,false,1.)
    look(cast,0.,-.08,1.)

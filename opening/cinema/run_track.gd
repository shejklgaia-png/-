## Where Sera runs and how far through the stride she is. See run_cycle.gd.
##
## Speed keys are integrated once into a table along Z. turn counts full strides: n+0 is the right boot's
## touchdown, n+.5 the left's.
extends RefCounted

## One row per ground speed (m/s).
## stride: metres per full cycle. travel: how far one loaded sole passes under
## the body. reach: ankle ahead of the pelvis at touchdown. kick/knee: height
## of the heel behind and of the driven boot; front: how far that boot opens.
## rest: pelvis height. lean in degrees, twist in radians.
const GAIT:=[
    [1.0,{"stride":.86,"travel":.45,"reach":.12,"kick":.40,"knee":.34,"front":.34,"rest":.846,"bob":.018,"lean":28.,"twist":.12,"arm":.80}],
    [2.2,{"stride":1.44,"travel":.68,"reach":.15,"kick":.50,"knee":.41,"front":.46,"rest":.858,"bob":.027,"lean":36.,"twist":.17,"arm":.95}],
    [3.3,{"stride":1.90,"travel":.80,"reach":.17,"kick":.57,"knee":.45,"front":.54,"rest":.878,"bob":.030,"lean":38.,"twist":.21,"arm":1.04}],
    [4.5,{"stride":2.79,"travel":.92,"reach":.23,"kick":.66,"knee":.47,"front":.63,"rest":.888,"bob":.037,"lean":44.,"twist":.22,"arm":1.12}],
    [6.9,{"stride":3.24,"travel":.94,"reach":.21,"kick":.63,"knee":.43,"front":.62,"rest":.872,"bob":.027,"lean":55.,"twist":.20,"arm":1.12}]]

static func gait(speed:float)->Dictionary:
    var last:=GAIT.size()-1
    if speed<=GAIT[0][0]:return GAIT[0][1]
    if speed>=GAIT[last][0]:return GAIT[last][1]
    var i:=0
    while speed>GAIT[i+1][0]:i+=1
    var w:float=(speed-GAIT[i][0])/(GAIT[i+1][0]-GAIT[i][0])
    var a:Dictionary=GAIT[i][1]
    var b:Dictionary=GAIT[i+1][1]
    var row:={}
    for key in a:row[key]=lerpf(a[key],b[key],w)
    return row

const STEP:=1./240.
var start:float
var finish:float
var z:=PackedFloat64Array()
var turns:=PackedFloat64Array()
var speeds:=PackedFloat64Array()
var side_keys:Array=[]
var heading:=0.
var prints:Dictionary={}     # half-turn index -> Vector2(x,ankle z) already on the ground
var holds:Dictionary={}      # half-turn index -> time its toe lets go, when not the gait's own
var lanes:=Vector2(-.165,.165)
var rise:=0.                 # metres the pelvis rides above the gait's own height
var steady:=1.               # share of the gait's own rise and twist she lets through

## keys: [time, m/s, strides per second or 0 for the gait's own].
## toward: -1 runs down the yard to the iron, +1 back to the container.
func _init(keys:Array,z0:=0.,turn0:=0.,toward:=-1.)->void:
    heading=0. if toward<0. else PI
    start=keys[0][0]
    finish=keys.back()[0]
    var at:=z0
    var turn:=turn0
    var count:=int(ceil((finish-start)/STEP))+1
    for i in count:
        var now:=_key(keys,start+i*STEP)
        z.append(at)
        turns.append(turn)
        speeds.append(now.x)
        var next:=_key(keys,start+(i+1)*STEP)
        at+=toward*(now.x+next.x)*.5*STEP
        turn+=(now.y+next.y)*.5*STEP

static func _key(keys:Array,s:float)->Vector2:
    var i:=0
    while i<keys.size()-2 and s>keys[i+1][0]:i+=1
    var w:=smoothstep(float(keys[i][0]),float(keys[i+1][0]),s)
    var v:=lerpf(keys[i][1],keys[i+1][1],w)
    var c:Array=[]
    for k:Array in [keys[i],keys[i+1]]:
        c.append(float(k[2]) if k[2]>0. else v/float(gait(v).stride))
    return Vector2(v,lerpf(c[0],c[1],w))

func _read(table:PackedFloat64Array,s:float)->float:
    var u:=(s-start)/STEP
    var last:=table.size()-1
    var i:=clampi(int(floor(u)),0,last-1)
    # Outside the keys the run simply continues at its end speed.
    return table[i]+(table[i+1]-table[i])*(u-i)

func at(s:float)->Vector3:
    return Vector3(side(s),0.,_read(z,s))
func side(s:float)->float:
    if side_keys.is_empty():return 0.
    for i in range(side_keys.size()-1):
        if s<=side_keys[i+1][0]:return lerpf(side_keys[i][1],side_keys[i+1][1],smoothstep(side_keys[i][0],side_keys[i+1][0],s))
    return side_keys.back()[1]
func yaw(_s:float)->float:return heading
func turn(s:float)->float:return _read(turns,s)
func speed(s:float)->float:
    var u:=clampf((s-start)/STEP,0.,speeds.size()-1.)
    var i:=mini(int(u),speeds.size()-2)
    return lerpf(speeds[i],speeds[i+1],u-i)
func style(s:float)->Dictionary:
    var g:=gait(speed(s)).duplicate()
    g.rest+=rise
    g.bob*=steady
    g.twist*=steady
    # The stride really covered at this moment, also while accelerating.
    var rate:=(turn(s+.004)-turn(s-.004))/.008
    if rate<=.01:return g
    g.stride=maxf(.3,speed(s)/rate)
    g.travel=minf(g.travel,.62*float(g.stride))
    return g

## Slide the whole run so that it is at z, on this part of the stride, at s.
func anchor(s:float,there:float,part:float)->void:
    var by:=there-_read(z,s)
    var ahead:=fposmod(part-_read(turns,s),1.)
    for i in z.size():
        z[i]+=by
        turns[i]+=ahead

func when(aim:float,near:float)->float:
    var a:=minf(start,near)-1.6
    var b:=maxf(finish,near)+1.6
    for i in 28:
        var m:=(a+b)*.5
        if turn(m)<aim:a=m
        else:b=m
    return (a+b)*.5

## Share of the cycle this touchdown stays loaded.
func plant(half:int,g:Dictionary)->float:
    if holds.has(half):return turn(holds[half])-half*.5
    return float(g.travel)/float(g.stride)

## Fixed ankle mark for one touchdown. half: 2*turn, even is the right boot.
func mark(half:int,s:float)->Vector3:
    if prints.has(half):
        var known:Vector2=prints[half]
        return Vector3(known.x,0.,known.y)
    var right:=posmod(half,2)==0
    var lane:=lanes.y if right else lanes.x
    return at(s)+Basis(Vector3.UP,yaw(s))*Vector3(lane,0.,-float(style(s).reach))

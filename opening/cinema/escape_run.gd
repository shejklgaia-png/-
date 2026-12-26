## 07C-09B. Out of the turn, side by side with Crate, then alone to the box.
##
## Two runs, joined on the 07D cut. The second is laid out backwards from the
## right boot that 09C already finds on the sill, so nothing after it moves.
## Clock: Beats.performance_time.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Run=preload("res://opening/cinema/run_cycle.gd")

const TURNED:=112.62         # first left boot down out of the turn
const SILL:=121.765          # right boot that carries the dive
const DIVE_CUT:=62.202       # display time of 09C
const PRESS_SPEED:=2.31      # the collector keeps the pace it had in 07C
const PRESS_CUT:=58.8358032786885   # 08D

static var _tracks:={}

static func bolt()->Run.Track:
    if not _tracks.has(&"bolt"):
        var track:=Run.Track.new([[TURNED,1.7,1.22],[113.12,3.2,1.55],[113.78,3.7,0.],[115.90,3.7,0.]],-7.900,.5,1.)
        track.side_keys=[[TURNED,-1.130],[114.2,-1.28]]
        track.prints={0:Vector2(-1.255,-8.366),1:Vector2(-.942,-7.760)}
        track.holds={0:112.72}
        _tracks[&"bolt"]=track
    return _tracks[&"bolt"]

static func course()->Run.Track:
    if not _tracks.has(&"course"):
        var from:=Beats.performance_time(Beats.PAIR_FROM)
        var track:=Run.Track.new([[from,3.15,1.38],[117.65,3.2,1.38],[118.35,4.0,1.42],[120.30,4.05,1.42],
            [120.90,4.9,1.52],[121.50,4.9,1.52],[121.82,4.5,1.52]],0.,0.,1.)
        track.steady=.7
        track.side_keys=[[from,-1.27],[117.80,-.70],[120.40,-.10],[121.80,-.04]]
        track.anchor(SILL,17.66,0.)
        track.prints={roundi(track.turn(SILL)*2.):Vector2(-.228,17.973)}
        _tracks[&"course"]=track
    return _tracks[&"course"]

static func _track(d:float,s:float)->Run.Track:
    if d<Beats.PAIR_FROM:return bolt() if s>TURNED else null
    return course() if d<DIVE_CUT else null

static func _into(s:float)->float:
    return S.edge(s,TURNED,TURNED+.15)

## Puts the figure on her new course; her ground shadow goes with her.
## True while this run owns the body.
static func carry(cast,d:float)->bool:
    var s:=Beats.performance_time(d)
    var track:=_track(d,s)
    if track==null:return false
    var by:Vector3=track.at(s)-(cast.bones.Waist as Node3D).global_position
    cast.player.global_position+=Vector3(by.x,0.,by.z)*_into(s)
    return true

## After every recorded take. The face keeps its keyed acting.
static func pose(cast,d:float)->void:
    var s:=Beats.performance_time(d)
    var track:=_track(d,s)
    if track==null:return
    var w:=_into(s)
    Run.body(cast,track,s,w)
    Run.legs(cast,track,s,w)
    Run.arm(cast,track,s,true,w)
    Run.arm(cast,track,s,false,w)

## Ground the collector gains on them while they run side by side.
static func press(d:float)->float:
    if d<=Beats.PAIR_FROM or d>=PRESS_CUT:return 0.
    return PRESS_SPEED*(Beats.performance_time(d)-Beats.performance_time(Beats.PAIR_FROM))

## [display time, right boot, first run]. Every sole that takes her weight.
static func touchdowns()->Array:
    var result:=[]
    var from:=Beats.performance_time(Beats.PAIR_FROM)
    for track:Run.Track in [bolt(),course()]:
        var first:=track==bolt()
        var a:=TURNED-.01 if first else from
        var b:=from if first else SILL+.01
        for half in range(ceili(track.turn(a)*2.),floori(track.turn(b)*2.)+1):
            var s:float=track.when(half*.5,a)
            result.append([Beats.pace_source(s),posmod(half,2)==0,first])
    return result

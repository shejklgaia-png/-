extends RefCounted
## The picture sinks and bounces when something heavy meets the ground, and it
## trembles while the machine is close. Up and down only, as in the Bittaran fight
## (docs/agent/RULES_EFFECTS_ja.md): shares of the picture's height, so a near and
## a far lens show the same blow. Times are screen seconds, taken from the sound.
const Beats := preload("res://opening/cinema/story_beats.gd")
const BOUNCES := 7.5
const FADE := 9.0
const LENGTH := .62
const BLOWS := [
    # 01B-02B. It comes nearer; at the third the plate is off the box.
    [6.45,.003], [6.89,.004], [7.35,.006], [8.31,.010], [8.59,.012], [8.79,.020],
    [12.12,.018], # passes behind the steel sheet
    [17.24,.010], # and goes on
    [99.69,.020], # 06A: stops behind them
    # 07C. The roof goes into the rolls. Three small ones, so the beam that comes
    # down before the lens is the one that is felt.
    [112.58,.008], [113.89,.012], [115.20,.008], [115.90,.032],
    [118.56,.014], [118.89,.008], # 09A: the track parts, the box lands
    [136.86,.010], # 10CX: the thruster lights
    [141.75,.036], # 11A: the girder meets the claw
    [142.36,.028], [142.57,.008], # 11A2: Crate comes down, then the front of him
    [161.00,.008], # 13Off: the machine turns away
    # Setting the girder down, at 144.66 and 163.34, moves nothing (asked for).
]
## In, out, share, seconds to rise, seconds to go.
const TREMBLES := [
    [8.0,21.2,.0030,7.0,4.5],
    [95.5,99.69,.0022,4.0,.1],
    [99.69,105.05,.0042,.1,.05],
    [112.04,116.37,.0040,1.0,.05],
    [116.37,119.9,.0032,.05,1.3],
    [158.1,162.9,.0024,.8,3.0],
]

## How far the picture sinks at this moment, as a share of its height.
static func sink(authored:float)->float:
    var now:=Beats.screen_time(authored)
    var drop:=0.
    for blow:Array in BLOWS:
        var since:float=now-blow[0]
        if since<0. or since>LENGTH:continue
        drop+=blow[1]*exp(-FADE*since)*cos(TAU*BOUNCES*since)*(1.-smoothstep(LENGTH*.7,LENGTH,since))
    var blur:=0.
    for bed:Array in TREMBLES:
        if now<bed[0] or now>bed[1]:continue
        blur+=bed[2]*smoothstep(0.,bed[3],now-bed[0])*smoothstep(0.,bed[4],bed[1]-now)
    if blur>0.:
        # A clear bounce comes first; the trembling waits under it.
        blur*=1.-clampf(absf(drop)/.012,0.,1.)
        drop+=blur*(.62*sin(TAU*9.3*now)+.38*sin(TAU*6.1*now+1.7))
    return drop

## Tips the lens up by just that much. Nothing in the scene moves.
static func apply(camera:Camera3D,authored:float)->void:
    var drop:=sink(authored)
    if absf(drop)<.00005:return
    camera.rotate_object_local(Vector3.RIGHT,atan(2.*drop*tan(deg_to_rad(camera.fov)*.5)))

## Movie-only Foley R01 plus the original low approach and weather beds.
## Cues follow the authored playhead, never wall-clock shot lengths. No music here.
extends Node
const Beats = preload("res://opening/cinema/story_beats.gd")
const Foley = preload("res://opening/audio/foley.gd")
const ReunionRun = preload("res://opening/cinema/reunion_run.gd")
const Takes = preload("res://opening/cinema/staged_takes.gd")
const Detail = preload("res://opening/cinema/foley_detail.gd")
var _detail := Detail.new()
const RATE := 16000
const SOUNDS := {"bell":2.9,"bow":3.81,"arc":.72,"scan":.73,"roll":2.31,"thud":1.05,"chip":.36,"step":.4,"wind":3.0,"vent":.552}
const STREAM_ROOT := "res://opening/cinema/audio/"
# Four approved legacy stems; retained as fallbacks if Foley is not imported.
# Rain remains owned by OpeningWeather.
const FILM_STEMS := {"arc":"weld","roll":"tremor","thud":"tremor","step":"foot"}
const CUES := [
    [4.98,"thud",.90,-25.],
    [5.18,"thud",.99,-22.], [5.39,"thud",1.03,-18.], [5.59,"thud",1.10,-14.],
    [5.87,"thud",1.14,-11.], [6.07,"thud",1.18,-8.], [6.23,"thud",1.23,-14.],
    [7.74,"roll",.71,-8.], [8.24,"thud",.7,-4.], [10.23,"roll",.79,-6.],
    [11.84,"thud",.69,-8.], [13.12,"roll",.74,-10.],
    [29.77,"arc",1.1,-15.], [29.94,"arc",1.2,-14.],
    [30.10,"arc",1.01,-16.],
    [42.05,"thud",.59,-5.],
    [43.21,"roll",.64,-6.], [45.22,"roll",.75,-8.],
    [53.46,"thud",.61,-4.], [54.25,"roll",1.,-6.], [56.25,"roll",.95,-6.], [89.907,"roll",.616,-16.],
    [90.30,"roll",.745,-15.], [90.721,"thud",.64,-12.], [90.781,"roll",.79,-12.],
    [91.046,"roll",.8,-15.5], [91.324,"roll",.78,-20.],
    [91.982,"roll",.711,-32.], ]

# Rescue positions are SCREEN seconds. Effects that do not correspond to
# a character footfall or heavy-machine ground vibration stay silent.
const RESCUE_FROM := 61.29
const RESCUE_TO := 81.84
const RESCUE_SCREEN_CUES := [
    [39.015,"roll",.66,-25.], [40.837,"roll",.71,-22.], [41.57,"roll",.74,-17.],
    [42.08,"roll",.77,-12.], [47.35,"step",.884,-19.], [47.59,"step",.979,-17.],
    [47.97,"step",.874,-17.], [48.31,"step",1.14,-19.], [48.824,"step",.852,-19.],
    [49.294,"step",1.146,-19.], [49.707,"step",.911,-19.], [50.12,"step",1.,-17.],
    [50.714,"thud",.61,-8.], [50.924,"roll",1.08,-8.], [64.840,"step",.948,-19.], [65.193,"step",1.084,-21.], [S.JUMP_END,"step",1.14,-19.], [78.037,"step",1.06,-10.], [78.372,"step",.94,-12.],
    [81.245,"step",.94,-17.], [81.79,"step",.88,-14.]
]
# Authored media seconds, not projected playback seconds. No effect is
# inferred from a cut, and none is added to the held airborne pose.
const R01_CONTACTS := [
    # 07C: frames of the solved crash (30 a second) put on this clock. Rear post,
    # sheets, rear beam down, front post, iron in the rolls, front beam on the lens.
    [50.7455,"stress",1.06,-20.0,1], [50.773,"crush",1.0,-15.0,1], [50.8445,"crush",1.06,-19.0,2],
    [50.8994,"scatter",0.92,-18.0,1], [50.9159,"thud",0.72,-9.0], [50.9192,"fall",1.0,-14.0,1],
    [50.9819,"crush",0.84,-18.0,1], [51.0368,"plate",0.97,-21.0,3], [51.0863,"stress",0.9,-17.0,1],
    [51.1192,"crush",0.78,-14.0,2], [51.1632,"scatter",1.02,-21.0,2], [51.2127,"crush",0.7,-15.0,1],
    [51.2621,"fall",0.86,-13.0,2],
    [59.90,"snap",1.,-15.,1], # 09A: S.remap(62.56,true), lip catches the right tread
    [71.265,"skid",.92,-19.,2], # 10CG: palm moves the door on its rail, no latch click
    [72.313,"cough",1.,-18.,1], [72.401,"cough",1.,-18.,2],
    [72.467,"cough",1.,-17.,3], [72.516,"cough",1.,-17.,4],
    [S.BOOST_LIGHT,"light",1.,-15.,1], # ignition, not a sustained motor bed
    [S.RESCUE_HIT,"impact",1.,-12.,2],
    [S.CRATE_LAND,"land",1.,-15.,1],
]
const BeatTime=preload("res://opening/cinema/story_beats.gd")
const B=preload("res://opening/cinema/blocking.gd")
const RescueRun=preload("res://opening/cinema/rescue_run.gd")
const EscapeRun=preload("res://opening/cinema/escape_run.gd")
const S=preload("res://opening/cinema/score.gd")
var screen_cues:=[]
var footfalls:=[]

static func step_cues()->Array:
    var result:=[]
    for row:Array in B.PATHS:
        if float(row[0])==63.95:continue # replaced by the real entry foot pins
        if float(row[0])>=S.END:continue # post-battle run has its own measured contacts
        var period:=float(row[2])/float(row[3])
        for n in int(row[3])*2:
            # Right, then left. Phase zero is the end of the transfer arc.
            var right:=n%2==0
            var distance:=(.5-B.LEFT_START+.5*n)*period
            var sprint:bool=row.size()>6
            if sprint:
                distance=(.5+.5*n-.5*float(row[6]))*period
            var time:=B.at_distance(row,distance,.36)
            if row[0]==54. and time>=63.95:continue
            if RescueRun.counted(time):continue
            var power:=smoothstep(.1,.225,float(row[4]))
            var pitch:=.875 if right else 1.
            if not right and time<29.5:pitch=.79
            result.append([S.remap(time,true),"step",pitch,lerpf(-14.,-9.5,power)])
    for touch:Array in RescueRun.touchdowns():
        result.append([touch[0],"step",.90 if touch[1] else .96,-11.])
    # Fixed cinematic foot placements, shared by editor and after-battle replay.
    for contact:Array in ReunionRun.FOOTFALLS:
        result.append([contact[0],"step",contact[1],contact[2],contact[3]])
    for n in 9:
        result.append([95.73+1.11*(.435+.517*n)/4.713,"step",.884 if n%2==0 else .937,-15.-1.241*n])
    for path:NodePath in [NodePath("LeftPin"),NodePath("RightPin")]:
        var track:=B.LEAVE.find_track(path,Animation.TYPE_POSITION_3D)
        for j in range(1,B.LEAVE.track_get_key_count(track)):
            var at:=B.LEAVE.track_get_key_time(track,j)-BeatTime.THROW_SEC
            if at>=BeatTime.WALK_SEC-.01:continue
            result.append([BeatTime.walk_source(at),"step",.92 if str(path)=="LeftPin" else 1.03,lerpf(-16.,-21.,at/BeatTime.WALK_SEC)])
    # Shared with the planted left turn and the following native run pins.
    var turn_contact:=BeatTime.pace_source(BeatTime.pace_time(B.ESCAPE_CUE)+B.TURN_LEFT_SEAT)
    result.append([turn_contact,"step",.952,-21.,"walk"])
    for touch:Array in EscapeRun.touchdowns():
        var time:float=touch[0]
        var cue:=[time,"step",.91 if touch[1] else 1.03,-17. if time>=59.84 and time<61.29 else -11.]
        if touch[2]:cue.append("run")
        result.append(cue)
    for side in [B.ENTRY_L,B.ENTRY_R]:
        var i:=0
        for contact:Array in side:
            if contact[0]>63.:result.append([contact[0],"step",.88 if side==B.ENTRY_R else 1.,-10. if contact[0]<62.59 else -15.])
            i+=1
    # The staged takes say themselves when a boot comes down.
    result=result.filter(func(cue:Array)->bool:return not Takes.owns(float(cue[0]),float(cue[0])>=S.END))
    result.append_array(Takes.footfalls())
    # A distance outside an authored gait span can yield an infinite
    # time. It was never audible; do not register it as a movie footfall.
    result=result.filter(func(cue:Array)->bool:
        var t:=float(cue[0])
        return is_finite(t) and t>=0. and t<=S.OUT)
    result.sort_custom(func(a:Array,b:Array)->bool:return a[0]<b[0])
    return result

var muted := false
var samples := {}
var _r01_samples := {}
var _arc_stops := {}
var _resume_point := -1.
var pool := []
var next := 0
var tremor_bed:AudioStreamPlayer

func _rumble_loop()->AudioStreamWAV:
    # Integer cycles over two seconds for a seamless loop.
    var loop:=AudioStreamWAV.new()
    loop.format=AudioStreamWAV.FORMAT_16_BITS
    loop.mix_rate=RATE
    loop.loop_mode=AudioStreamWAV.LOOP_FORWARD
    loop.loop_end=RATE*2
    var pcm:=PackedByteArray()
    pcm.resize(RATE*4)
    for i in RATE*2:
        var t:=float(i)/RATE
        var p:=TAU*t
        var texture:=.74+.16*cos(4.5*p)+.10*sin(8.*p)
        var sample:float=texture*(.29*sin(44.*p)+.20*sin(57.5*p)+.17*sin(84.*p)+.14*sin(112.*p)+.09*sin(143.5*p))
        pcm.encode_s16(i*2,int(clampf(sample,-1.,1.)*32760.))
    loop.data=pcm
    return loop

func _approach_bed(t:float)->void:
    var level:=Beats.approach_level(t)
    if level<=0.:
        if tremor_bed.playing:tremor_bed.stop()
        return
    if not tremor_bed.playing:tremor_bed.play()
    tremor_bed.volume_db=linear_to_db(level*.42)
    tremor_bed.pitch_scale=lerpf(.83,1.13,level)

func _voice(id: String, seconds: float) -> AudioStreamWAV:
    var clip := AudioStreamWAV.new()
    clip.format=AudioStreamWAV.FORMAT_16_BITS
    clip.mix_rate=RATE
    var pcm := PackedByteArray()
    var frames:=int(seconds*RATE)
    pcm.resize(frames*2)
    var seed_gen := RandomNumberGenerator.new()
    seed_gen.seed=8194
    var lp:=0.
    var mid:=0.
    for i in frames:
        var t:=float(i)/RATE
        var u:=t/seconds
        var n:=seed_gen.randf_range(-1.,1.)
        lp=lerpf(lp,n,.032)
        mid=lerpf(mid,n,.24)
        var value:=0.
        var p:=TAU*t
        match id:
            "bell": value=(.52*sin(p*293.665)+.25*sin(p*587.26)+.13*sin(p*1175.6))*exp(-1.55*t)*minf(1.,t*126.)
            "bow": value=(.34*sin(73.416*p)+.21*sin(146.83*p)+.19*sin(147.39*p)+.08*sin(220.27*p))*pow(sin(PI*u),1.32)
            "arc": value=(.44*n+.23*sin(1250.*p+4.*n))*maxf(.02,sin(p*22.1))*pow(sin(PI*u),.6)
            "scan": value=(.44*sin(p*(445.+u*176.))+.18*sin(p*(890.+u*352.)))*pow(sin(PI*u),2.)
            "roll": value=(lp*1.36+mid*.17+.31*sin(p*48.)+.14*sin(p*74.3))*sin(PI*u)*(.75+.25*sin(9.4*p))
            "thud": value=(.64*sin(p*(44.+39.*exp(-t*14.)))+.7*mid)*exp(-6.*t)
            "chip": value=(.27*sin(p*774.)+.38*sin(p*1141.)+.3*n)*exp(-17.*t)
            "step": value=(.38*sin(p*85.)+.61*mid+.17*sin(p*404.))*exp(-14.*t)
            "vent":
                # Worn bellows, not a voice. A dry two-band intake, a tiny
                # valve tick and a rolling lower exhale with a dying motor.
                var draw:=smoothstep(.00,.12,u)*(1.-smoothstep(.22,.345,u))
                var give:=smoothstep(.346,.443,u)*pow(1.-smoothstep(.477,.998,u),1.56)
                var joint:=pow(maxf(0.,1.-absf(u-.349)/.034),2.)
                var blade:=.049*sin(p*(309.-74.*u))+.033*sin(p*(154.-36.*u))
                value=draw*(.31*(n-mid)+.51*(mid-lp)+.07*lp)
                value+=joint*(.09*n+.16*sin(p*1018.))
                value+=give*(.16*(n-mid)+.70*(mid-lp)+.42*lp+blade)
            "wind": value=lp*(.91+.29*sin(TAU*u))+.042*sin(p*54.)
        value*=minf(1.,t*280.)*minf(1.,(seconds-t)*111.)
        pcm.encode_s16(i*2,int(clampf(value,-1.,1.)*30560.))
    clip.data=pcm
    if id=="wind":
        clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
        clip.loop_end=frames
    return clip

func setup(silent: bool=false) -> void:
    muted=silent
    if muted: return
    # Pick each boot recording once, in picture order. Compressed shots can
    # put a whole run in a few milliseconds of source time. A seek must still
    # give the same feet and avoid repeating a sample on successive steps.
    footfalls.clear()
    var last_take := {}
    for cue: Array in step_cues():
        var t := float(cue[0])
        if Beats.trimmed(t):
            continue
        var take := _r01_take(cue)
        var family := str(take[0])
        var count := 5 if family == "run" else (3 if family == "toe" else 4)
        if last_take.get(family, 0) == take[1]:
            take[1] = 1 + int(take[1]) % count
        last_take[family] = take[1]
        var gain := float(cue[3])
        if t >= S.END:
            gain -= 1.0 if family == "carry" else 1.4
            if absf(Beats.screen_time(t) - 163.34) < 0.04:
                gain -= 5.0 # the girder touches down as the right foot pivots
        elif t >= 72.29 and t < S.BOOST_LIGHT:
            gain -= 2.6
        footfalls.append([t, "step", cue[2], gain, take])
    screen_cues.clear()
    for cue in CUES:
        var anchor:float=cue[0]
        var screen_time:=S.remap(anchor,true)
        if screen_time < RESCUE_FROM or screen_time >= RESCUE_TO:
            screen_cues.append([screen_time,cue[1],cue[2],cue[3]])
    screen_cues.append_array(RESCUE_SCREEN_CUES.filter(func(cue:Array)->bool:return cue[1]!="step" or not Takes.owns(float(cue[0]),float(cue[0])>=S.END)))
    screen_cues.append_array(R01_CONTACTS)
    screen_cues.append_array(Takes.contacts())
    _detail.setup(self, screen_cues)
    _weld_pass_cues(Beats.PANEL_WELD,Beats.PANEL_END,[2,3,1,3,2],-17.)
    _weld_pass_cues(Beats.B_WELD,Beats.B_END,[4,5,6,4,6,5,4,6],-16.8)
    screen_cues.sort_custom(func(a:Array,b:Array)->bool:return a[0]<b[0])
    # Fixed input score. Reuse the native baked PCM bank across battle and
    # repeated editorial previews instead of synthesising it on the phone.
    for id in FILM_STEMS:
        var path:=STREAM_ROOT+str(id)+".res"
        var clip:=load(path) as AudioStreamWAV if ResourceLoader.exists(path) else null
        samples[id]=clip if clip else _voice(id,SOUNDS[id])
    # Allow the added Foley to overlap the ten short collapse tails.
    for i in 14:
        var player:=AudioStreamPlayer.new()
        add_child(player)
        pool.append(player)
    tremor_bed=AudioStreamPlayer.new()
    add_child(tremor_bed)
    tremor_bed.stream=_rumble_loop()

func _r01_take(cue: Array) -> Array:
    var t := float(cue[0])
    var id := str(cue[1])
    var key := roundi(t*1000.)
    if cue.size()>4:
        if id=="weld-pass": return ["weld",int(cue[4])]
        if id!="step": return [id,int(cue[4])]
        if cue[4] is Array: return cue[4]
        # Spread timed gait takes even on a constant, divisible cadence.
        var gait_key:=key+floori(float(key)/13.)
        match str(cue[4]):
            "run": return ["run",1+posmod(gait_key,5)]
            "toe": return ["toe",1+posmod(gait_key,3)]
            "walk":
                # Footwork.sounds gives left steps a pitch below one. Only the
                # left boot drags in the approach, before Crate mends the leg.
                var hurt := t < S.BACK_CASE_CUT and float(cue[2]) < 1.
                return ["limp" if hurt else "walk",1+posmod(gait_key,4)]
            "carry": return ["carry",1+posmod(key,4)]
    match id:
        "arc":
            if t>=Beats.PANEL_WELD and t<Beats.PANEL_END:return ["weld",2]
            if t<Beats.B_WELD:
                return ["weld",1+clampi(roundi((t-Beats.A_WELD)/.165),0,2)]
            return ["weld",4+clampi(roundi((t-Beats.B_WELD)/.155),0,2)]
        "roll":
            return ["roll",1+posmod(key,3)]
        "thud":
            return ["tremor",1+posmod(key,4)]
        "step":
            if t>=95.73: return ["carry",1+posmod(key,4)]
            # 47.35–50.12 are controlled backsteps, not sprinting.
            if (t>=54. and t<61.29) or (t>=71.51 and t<=S.JUMP_END):
                return ["run",1+posmod(key,5)]
            if t<29.5 and float(cue[2])<.87: return ["limp",1+posmod(key,4)]
            return ["walk",1+posmod(key,4)]
    return [id,1]

func _sample_for(cue: Array) -> AudioStreamWAV:
    var id := str(cue[1])
    var take := _r01_take(cue)
    var key := "%s_%02d" % [take[0],take[1]]
    if not _r01_samples.has(key):
        _r01_samples[key]=Foley.clip(take[0],take[1])
    var source := _r01_samples[key] as AudioStreamWAV
    # New effects are optional, never papered over with unrelated sounds.
    return source if source != null else samples.get("arc" if id=="weld-pass" else id) as AudioStreamWAV

# Reuse the original short recordings under the two slow shots. Place
# the starts on the projected clock; the original contact end still gates them.
func _weld_pass_cues(start:float,finish:float,takes:Array,level:float)->void:
    var at:=Beats.pace_time(start)
    var duration:=Beats.pace_time(finish)-at
    for i in takes.size():
        var phase:=float(i)/float(takes.size())
        var stamp:=start if i==0 else Beats.pace_source(at+duration*phase)
        var gain:=1.6 if i==takes.size()-1 else 0.
        screen_cues.append([stamp,"weld-pass",.99+.015*float(i%3),level-gain,takes[i]])

func _weld_gate(d: float) -> float:
    if d>=Beats.PANEL_WELD and d<Beats.PANEL_END:return Beats.PANEL_END
    return Beats.A_END if d<Beats.B_WELD else Beats.B_END

func _one_shot(cue: Array, at := 0.) -> void:
    var clip := _sample_for(cue)
    var rate := float(cue[2])
    if clip==null or at*rate>=clip.get_length():return
    # Keep all effects in the bounded one-shot pool, off the gameplay graph.
    for shift in pool.size():
        var candidate:=(next+shift)%pool.size()
        if not (pool[candidate] as AudioStreamPlayer).playing:
            next=candidate
            break
    var p:=pool[next] as AudioStreamPlayer
    next=(next+1)%pool.size()
    _arc_stops.erase(p)
    if cue[1] in ["arc","weld-pass"]: _arc_stops[p]=_weld_gate(float(cue[0]))
    p.stream=clip
    p.pitch_scale=rate
    var trim := 0.0
    match str(cue[1]):
        "roll", "thud": trim = -4.6 if float(cue[3]) > -14.0 else -2.0
        "arc", "weld-pass": trim = -3.5
        "cough": trim = 4.3 + 0.3 * (int(cue[4]) - 1)
        "weld": trim = -2.0
        "plate", "taps", "fit", "tool", "box", "plug", "snip", "latch", "release", "clamp", "pick": trim = -1.7
        "spin", "skid", "servo", "wire", "scrap": trim = -2.6
        "jet", "light": trim = -1.2
        "impact": trim = 2.0
        "step": trim = -1.0
    p.volume_db=float(cue[3]) + trim
    p.play(at*rate)

func resume_at(t: float) -> void:
    if muted: return
    _approach_bed(t)
    _detail.follow(t)
    if is_equal_approx(t,_resume_point): return
    _resume_point=t
    # A paused seek cannot retroactively trigger a contact. Rehydrate only
    # an existing continuous roll, using its actual projected age.
    var now:=Beats.screen_time(t)
    for cue in screen_cues:
        if cue[1]!="roll" or float(cue[0])>=t:continue
        if t>=S.END and cue[0]<S.END:continue
        if Beats.trimmed(float(cue[0])):continue
        var age:=now-Beats.screen_time(float(cue[0]))
        if age<0. or age>4.:continue
        _one_shot(cue,age)

func advance(old: float,t: float) -> void:
    if muted: return
    _approach_bed(t)
    # The outgoing shot shares its last timestamp with the reunion. The
    # return stem starts in resume_at(S.END), after the handoff.
    if not (old < S.END and t == S.END):
        _detail.follow(t)
    for p in _arc_stops.keys():
        if t>=float(_arc_stops[p]):
            p.stop()
            _arc_stops.erase(p)
    for cue in screen_cues:
        if old < cue[0] and cue[0] <= t and not Beats.trimmed(cue[0]):
            if cue[1] in ["arc","weld-pass"] and t>=_weld_gate(float(cue[0])):continue
            _one_shot(cue)
    for cue in footfalls:
        if old < cue[0] and cue[0] <= t: _one_shot(cue)

func stop_all() -> void:
    _resume_point=-1.
    _arc_stops.clear()
    _detail.stop_all()
    if is_instance_valid(tremor_bed):tremor_bed.stop()
    for p in pool:p.stop()

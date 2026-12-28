## The takes that are performed from their contacts. While one of them owns the
## frame, the older per-shot corrections keep out of the body.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Find=preload("res://opening/cinema/yard_find.gd")
const Hide=preload("res://opening/cinema/yard_hide.gd")
const Meet=preload("res://opening/cinema/yard_meet.gd")
const Door=preload("res://opening/cinema/door_take.gd")
const Drop=preload("res://opening/cinema/mend_drop.gd")
const Box=preload("res://opening/cinema/mend_box.gd")
const Wire=preload("res://opening/cinema/mend_wire.gd")
const Plate=preload("res://opening/cinema/mend_plate.gd")
const Weld=preload("res://opening/cinema/mend_weld.gd")
const Tidy=preload("res://opening/cinema/mend_tidy.gd")
const Mend=preload("res://opening/cinema/mend_back.gd")
const Pack=preload("res://opening/cinema/pack_up.gd")
const Rest=preload("res://opening/cinema/roof_rest.gd")
const Scan=preload("res://opening/cinema/roof_scan.gd")
const Snatched=preload("res://opening/cinema/snatched.gd")
const Refuge=preload("res://opening/cinema/refuge_take.gd")
const Falls=preload("res://opening/cinema/crate_falls.gd")
const Beside=preload("res://opening/cinema/beside_him.gd")
const Down=preload("res://opening/cinema/stands_down.gd")
const Return=preload("res://opening/cinema/haul_run.gd")
const Deck=preload("res://opening/cinema/haul_deck.gd")
const Tall=preload("res://opening/cinema/haul_back.gd")
const Load=preload("res://opening/cinema/haul_load.gd")
const Home=preload("res://opening/cinema/haul_home.gd")
const Yard=preload("res://opening/cinema/haul_set.gd")
const Stage=preload("res://opening/cinema/crate_stage.gd")

## Before the older code runs: a take also moves bones that code never writes.
static func clear(cast)->void:
    Stage.release(cast)

static func owns(t:float,after:bool)->bool:
    if after:return Down.owns(t) or Return.owns(t) or Deck.owns(t) or Tall.owns(t) or Load.owns(t) or Home.owns(t)
    return Find.owns(t) or Hide.owns(t) or Meet.owns(t) or Door.owns(t) or Drop.owns(t) or Box.owns(t) or Wire.owns(t) or Plate.owns(t) or Weld.owns(t) or Tidy.owns(t) or Mend.owns(t) or Pack.owns(t) or Rest.owns(t) or Scan.owns(t) or Snatched.owns(t) or Refuge.owns(t) or Beside.owns(t)

static func play(cast,t:float,after:bool)->bool:
    if after:return false
    if Find.owns(t):
        Find.pose(cast,t)
        return true
    if Hide.owns(t):
        Hide.pose(cast,t)
        return true
    if Meet.owns(t):
        Meet.pose(cast,t)
        return true
    if Door.owns(t):
        Door.pose(cast,t)
        return true
    if Drop.owns(t):
        Drop.pose(cast,t)
        return true
    if Box.owns(t):
        Box.pose(cast,t)
        return true
    if Wire.owns(t):
        Wire.pose(cast,t)
        return true
    if Plate.owns(t):
        Plate.pose(cast,t)
        return true
    if Weld.owns(t):
        Weld.pose(cast,t)
        return true
    if Tidy.owns(t):
        Tidy.pose(cast,t)
        return true
    if Mend.owns(t):
        Mend.pose(cast,t)
        return true
    if Pack.owns(t):
        Pack.pose(cast,t)
        return true
    if Rest.owns(t):
        Rest.pose(cast,t)
        return true
    if Scan.owns(t):
        Scan.pose(cast,t)
        return true
    if Snatched.owns(t):
        Snatched.pose(cast,t)
        return true
    if Refuge.owns(t):
        Refuge.pose(cast,t)
        return true
    if Beside.owns(t):
        Beside.pose(cast,t)
        return true
    return false

## From the door to the end of the fight he has a take of his own, whoever has
## her: hanging, falling, going out, and lying there.
static func has_him(t:float)->bool:
    return Falls.owns(t)

static func partner(cast,t:float)->void:
    if Falls.owns(t):Falls.pose(cast,t)

## The girder while it lies where she let it fall, or null.
static func girder(cast,t:float)->Variant:
    return Beside.girder(cast,t)

## Where Crate stands while she works, and the metres of tread he has run.
static func crate(t:float)->Array:
    if Home.owns(t):return [Home.frame(Home.clock(t))*Yard.nest(.4),Yard.ONTO.length()]
    return Load.crate(Load.clock(t))

## The frame they will ride home on.
static func frame(t:float)->Transform3D:
    if Home.owns(t):return Home.frame(Home.clock(t))
    return Load.seat(Load.clock(t))

## After the battle homeward.gd sets the yard first and then asks for the body.
static func haul(cast,t:float)->void:
    if Down.owns(t):Down.pose(cast,t)
    elif Return.owns(t):Return.pose(cast,t)
    elif Deck.owns(t):Deck.pose(cast,t)
    elif Tall.owns(t):Tall.pose(cast,t)
    elif Load.owns(t):Load.pose(cast,t)
    elif Home.owns(t):Home.pose(cast,t)

## The two boards, the fingers and the loose scrap at that moment, or nothing
## where the older code still has them: {deck, back, fingers, heap}.
static func boards(t:float)->Dictionary:
    if Return.owns(t):return {"deck":Yard.deck_in_heap(),"back":Yard.back_in_heap(),"fingers":0.,"heap":0.}
    if Deck.owns(t):
        var s:=Deck.clock(t)
        return {"deck":Deck.deck(s),"back":Yard.back_in_heap(),"fingers":Deck.fingers(s),"heap":Deck.heap(s)}
    if Tall.owns(t):
        var s:=Tall.clock(t)
        return {"deck":Yard.seat(),"back":Tall.panel(s),"fingers":Tall.fingers(s),"heap":Deck.heap(99.)}
    if Load.owns(t):
        var q:=Load.clock(t)
        return {"deck":Load.seat(q),"back":Load.seat(q),"fingers":Load.fingers(q),"heap":Deck.heap(99.)}
    if Home.owns(t):return {"deck":frame(t),"back":frame(t),"fingers":0.,"heap":Deck.heap(99.)}
    return {}

## The loose pieces that lie on the tall panel, in the whole of the yard after
## the battle: {number in the heap: where it is}.
static func lids(t:float)->Dictionary:
    return Tall.lids(Tall.clock(t))

## Boots on the ground in these takes, for the sound script.
static func footfalls()->Array:
    var rows:=Find.steps().sounds(0.,-24.,-17.)
    # Some clips start with the last planted pose of their neighbour. The
    # right boot at 11.8 is a real touchdown authored in Find's manual kneel.
    rows.append_array(Hide.dash().sounds(0.,-14.,-13.).filter(func(cue:Array)->bool:
        return Hide.owns(cue[0]) or is_equal_approx(Beats.pace_time(cue[0]),11.8)))
    rows.append_array(Hide.walk().sounds(0.,-17.,-15.).filter(func(cue:Array)->bool:
        return Hide.owns(cue[0]) and Beats.pace_time(cue[0])>=Hide.UP))
    rows.append_array(Meet.steps().sounds(0.,-15.,-15.).filter(func(cue:Array)->bool:return Meet.owns(cue[0])))
    rows.append_array(Door.steps().sounds(_zero(Door.IN),-15.,-13.))
    rows.append_array(Mend.steps().sounds(_zero(Mend.CUT),-20.,-19.))
    rows.append_array(Pack.steps().sounds(_zero(Pack.CUT),-16.,-21.).filter(func(cue:Array)->bool:return Pack.owns(cue[0])))
    rows.append_array(Rest.steps().sounds(0.,-19.,-19.).filter(func(cue:Array)->bool:return Rest.owns(cue[0])))
    var bolt:=Beats.pace_source(Scan.RUN)
    rows.append_array(Scan.steps().sounds(0.,-18.,-15.).filter(func(cue:Array)->bool:return cue[0]>=Scan.CUT and cue[0]<bolt-.002))
    for touch:Array in Scan.EscapeRun.touchdowns():
        if touch[2]:rows.append([touch[0],"step",.91 if touch[1] else 1.03,-11.,"run"])
        # From up behind the snag she is a long way off.
        else:rows.append([touch[0],"step",.91 if touch[1] else 1.03,-17. if touch[0]>=Snatched.SNAG and touch[0]<Snatched.OVERHEAD else -11.])
    rows.append_array(Refuge.steps().sounds(0.,-13.,-18.).filter(func(cue:Array)->bool:return cue[0]>=Refuge.CUT))
    rows.append_array(Beside.dash().sounds(0.,-14.,-13.,"run"))
    rows.append_array(Beside.walk().sounds(0.,-15.,-15.).filter(func(cue:Array)->bool:return cue[0]>=Beats.pace_source(Beside.UP)))
    rows.append_array(Down.steps().sounds(0.,-17.,-14.).filter(func(cue:Array)->bool:return cue[0]<Down.LAST))
    rows.append_array(Return.steps().sounds(_zero(Return.CUT),-13.5,-16.5,"run"))
    rows.append_array(Return.departure().sounds(_zero(Return.CUT)+Return.PILE,-16.5,-18.5,"run"))
    # The cut from tug to walk carries the same right foot into the new take.
    rows.append_array(Deck.tug().sounds(_zero(Deck.CUT),-19.,-19.).filter(func(cue:Array)->bool:
        return Deck.clock(cue[0])<Deck.CARRY))
    rows.append_array(Deck.walk().sounds(_zero(Deck.CUT),-19.,-20.))
    rows.append_array(Tall.run().sounds(_zero(Tall.CUT),-16.5,-18.5,"run"))
    rows.append_array(Tall.tug().sounds(_zero(Tall.CUT),-19.,-19.))
    rows.append_array(Tall.walk().sounds(_zero(Tall.CUT),-19.,-20.))
    rows.append_array(Load.over_there().sounds(_zero(Load.CUT),-17.,-18.))
    rows.append_array(Load.shove().sounds(_zero(Load.CUT),-19.,-19.))
    rows.append_array(Load.braced().sounds(_zero(Load.CUT),-22.,-22.))
    rows.append_array(Home.steps().sounds(_zero(Home.CUT),-16.,-26.,"carry"))
    return rows.filter(func(cue:Array)->bool:return owns(cue[0],float(cue[0])>=89.))

## Where a body, not a boot, meets the metal in plain sight, and where the
## girder she lets go of comes down.
static func contacts()->Array:
    return [[Beats.pace_source(Refuge.WALL),"brace",1.,-15.,1],
        [Beats.pace_source(Beside.LETS_GO+Beside.FALL),"drop",1.,-16.,1],
        [Beats.pace_source(Down.LETS_GO+Down.FALL),"drop",1.,-15.,1]]

static func _zero(cut:float)->float:
    return Beats.pace_time(cut)

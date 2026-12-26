## The takes that are performed from their contacts. While one of them owns the
## frame, the older per-shot corrections keep out of the body.
extends RefCounted
const Beats=preload("res://opening/cinema/story_beats.gd")
const Door=preload("res://opening/cinema/door_take.gd")
const Drop=preload("res://opening/cinema/mend_drop.gd")
const Box=preload("res://opening/cinema/mend_box.gd")
const Wire=preload("res://opening/cinema/mend_wire.gd")
const Plate=preload("res://opening/cinema/mend_plate.gd")
const Weld=preload("res://opening/cinema/mend_weld.gd")
const Tidy=preload("res://opening/cinema/mend_tidy.gd")
const Mend=preload("res://opening/cinema/mend_back.gd")
const Pack=preload("res://opening/cinema/pack_up.gd")
const Stage=preload("res://opening/cinema/crate_stage.gd")

## Before the older code runs: a take also moves bones that code never writes.
static func clear(cast)->void:
    Stage.release(cast)

static func owns(t:float,after:bool)->bool:
    if after:return false
    return Door.owns(t) or Drop.owns(t) or Box.owns(t) or Wire.owns(t) or Plate.owns(t) or Weld.owns(t) or Tidy.owns(t) or Mend.owns(t) or Pack.owns(t)

static func play(cast,t:float,after:bool)->bool:
    if after:return false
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
    return false

## Boots on the ground in these takes, for the sound script.
static func footfalls()->Array:
    var rows:=Door.steps().sounds(_zero(Door.IN),-15.,-13.)
    rows.append_array(Mend.steps().sounds(_zero(Mend.CUT),-20.,-19.))
    rows.append_array(Pack.steps().sounds(_zero(Pack.CUT),-16.,-21.))
    return rows.filter(func(cue:Array)->bool:return owns(cue[0],float(cue[0])>=89.))

static func _zero(cut:float)->float:
    return Beats.pace_time(cut)

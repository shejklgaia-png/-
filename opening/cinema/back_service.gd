## The plate is already held by its own lips. This is a short tack on the
## lower visible side seam; the running gear remains a separate operation.
extends RefCounted

const S=preload("res://opening/cinema/score.gd")
const B=preload("res://opening/cinema/story_beats.gd")
const Stage=preload("res://opening/cinema/crate_stage.gd")
const NOSE_CLEAR:=.020
const AXIS:=Vector3(.866269,-.227966,-.444533)
const ROLL:=0.

static func panel_frame(crate:Node3D)->Transform3D:
    return Stage.mount(crate)*Transform3D(Basis(Vector3.UP,B.BACK_RIM),B.BACK_CENTRE)

static func local_seam(t:float)->Vector3:
    var pass_s:=S.edge(t,B.PANEL_WELD,B.PANEL_END)
    return Vector3(.0796,lerpf(-.022,-.002,pass_s),.0101)

static func point(t:float,crate:Node3D)->Vector3:
    return panel_frame(crate)*local_seam(t)

static func torch(t:float,crate:Node3D)->Transform3D:
    var axis:=AXIS.normalized()
    var high:=Vector3.UP.slide(axis).normalized()
    var rotate:=Basis(axis,high,axis.cross(high)).rotated(axis,ROLL)
    var drift:=.025*(1.-S.edge(t,B.PANEL_TOOL_IN,B.PANEL_WELD))+.039*S.edge(t,B.PANEL_END,B.PANEL_TOOL_OUT)
    return Transform3D(rotate,point(t,crate)-axis*(B.TOOL_LENGTH+NOSE_CLEAR+drift))

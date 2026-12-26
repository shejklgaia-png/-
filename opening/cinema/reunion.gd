## The confrontation starts on staged film marks, never on a mid-combat
## camera, recovery pose or elevated root. This is not a gameplay teleport.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const B=preload("res://opening/cinema/blocking.gd")
const Down=preload("res://opening/cinema/stands_down.gd")
var actor:=Transform3D.IDENTITY
var machine:=Transform3D.IDENTITY
var turn:=0.
var dropped:=Vector3.ZERO
func configure()->void:
    actor=Transform3D(Basis(Vector3.UP,B.heading(S.END)),B.player(S.END))
    machine=Transform3D(Basis(Vector3.UP,PI),B.salvage(S.END)+Down.MARK)
    var toward:=S.HOME-actor.origin
    toward.y=0.
    if toward.length_squared()>.07:
        var want:=Basis.looking_at(toward).get_euler().y
        turn=clampf(angle_difference(actor.basis.get_euler().y,want),-2.78,2.78)
    # Store beside the original pose, not the moving hand or global zero.
    dropped=actor*Vector3(.7,0.,-.25)
    dropped.y=S.FLOOR+.089

func transform_at(t:float)->Transform3D:
    if t<=S.END:return actor
    var center:=actor.origin
    center.y*=1.-S.edge(t,89.,89.58)
    var yaw:=turn*S.edge(t,89.11,90.01)
    return Transform3D(Basis(Vector3.UP,yaw)*actor.basis,center)

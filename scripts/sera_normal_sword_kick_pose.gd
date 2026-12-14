extends RefCounted
## Pose-only SERA prototype overlay. The native hit frames and movement
## are unchanged. First and second drives keep their original kicking leg.
static func align(rig:Node3D,posed:Dictionary,legs:Array)->void:
    var clip:=str(rig.get("current_clip"))
    if clip not in ["Kick_l","Kick_r"]:return
    var phase:=float(rig.get("clip_time"))/maxf(.01,float(rig.get("animations")[clip]["length"]))
    var first:=smoothstep(.185,.245,phase)*(1.-smoothstep(.273,.337,phase))
    var second:=smoothstep(.497,.578,phase)*(1.-smoothstep(.62,.706,phase))
    var w:=maxf(first,second)
    if w<.0001:return
    var right:bool=(clip=="Kick_l")== (first>second)
    var suffix:="_R" if right else "_L"
    var thigh:=posed.get("Thigh"+suffix) as Node3D
    var knee:=posed.get("LowerLeg"+suffix) as Node3D
    var foot:=posed.get("Foot"+suffix) as Node3D
    var spine:=posed.get("Torso") as Node3D
    var chest:=posed.get("Chest") as Node3D
    var head:=posed.get("Head") as Node3D
    if not (thigh and knee and foot and spine and chest and head):return
    var hip:=thigh.global_position
    var old_kick:=(foot.global_position-hip).normalized()
    var axis:=(knee.global_position-hip).normalized()
    var face:=head.global_basis.orthonormalized()
    var base_thigh:=thigh.global_basis.orthonormalized()
    var base_knee:=knee.quaternion
    var horizontally:=Vector3(old_kick.x,0.,old_kick.z).normalized()
    var full_leg:=knee.position.length()+foot.position.length()+.205
    var floor_limit:=clampf((hip.y-.11)/full_leg,.22,.79)
    var dip:=clampf(-old_kick.y*.45+.34,.29,floor_limit)
    var line:=(horizontally*sqrt(1.-dip*dip)+Vector3.DOWN*dip).normalized()
    var from_body:=hip-spine.global_position
    var radius:=chest.position.length()
    var native:=from_body.normalized()
    # Smallest change of direction that allows a straight body-to-foot line.
    # The tangent accounts for the actual side-mounted hip, not the waist centre.
    var reach_cone:=asin(clampf(radius/from_body.length(),.02,.96))*.88
    var toward:=native.angle_to(line)
    var into_cone:=maxf(0.,toward-reach_cone)
    if into_cone>0.:
        line=line.slerp(native,minf(into_cone,deg_to_rad(44. if clip=="Kick_r" and first>second else 36.))/toward).normalized()
    var hip_axis:=axis.slerp(line,.99).normalized()
    var correction:=Quaternion(axis,hip_axis)
    thigh.global_basis=Basis(Quaternion.IDENTITY.slerp(correction,w))*base_thigh
    for row:Array in legs:
        if row[0]!=thigh or bool(row[6]):continue
        var thigh_bind:Quaternion=row[2]
        var knee_bind:Quaternion=row[3]
        var axis_bind:Vector3=row[4]
        var delta:Quaternion=(thigh_bind.inverse()*thigh.quaternion).normalized()
        var twist:Quaternion=rig.call("_leg_axis_twist",delta,axis_bind)
        thigh.quaternion=(thigh_bind*delta*twist.inverse()).normalized()
        var hinge:Quaternion=rig.call("_leg_axis_twist",(knee_bind.inverse()*base_knee).normalized(),Vector3.RIGHT)
        knee.quaternion=(knee_bind*hinge.slerp(Quaternion(Vector3.RIGHT,deg_to_rad(-2.5)),w)).normalized()
        break
    var shin:=(foot.global_position-knee.global_position).normalized()
    var toe:=foot.global_basis*Vector3(0.,-.045,-.195).normalized()
    var ankle:=Quaternion(toe.normalized(),shin)
    var max_turn:=deg_to_rad(78.)
    var ankle_weight:=minf(1.,max_turn/maxf(.001,ankle.get_angle()))*w
    foot.global_basis=Basis(Quaternion.IDENTITY.slerp(ankle,ankle_weight))*foot.global_basis.orthonormalized()
    # The silhouette extends across the waist instead of folding at
    # the hip. Preserve yaw and keep the face keyed; only the posing cone changes.
    var base:=spine.global_position
    var arm:=chest.global_position-base
    var r:=arm.length()
    var offset:=hip-base
    var away:=-shin
    var m:=offset.dot(away)
    var det:=m*m+r*r-offset.length_squared()
    var desired:=away
    if det>.0001:
        var k:=-m+sqrt(det)
        if k>0.:desired=(offset+away*k).normalized()
    else:
        desired=(away+offset*.75).normalized()
    var lean:=Quaternion(arm.normalized(),desired)
    var side_lean:=minf(1.,deg_to_rad(79. if clip=="Kick_r" and first>second else 66.)/maxf(.001,lean.get_angle()))
    spine.global_basis=Basis(Quaternion.IDENTITY.slerp(lean,side_lean*w))*spine.global_basis.orthonormalized()
    # Share the remaining lean across the ribs, not the neck.
    var rib_dir:=(chest.global_basis.y.normalized())
    var rib:=Quaternion(rib_dir,away)
    var rib_w:=minf(.63,deg_to_rad(26.)/maxf(.001,rib.get_angle()))
    chest.global_basis=Basis(Quaternion.IDENTITY.slerp(rib,rib_w*w))*chest.global_basis.orthonormalized()
    head.global_basis=face

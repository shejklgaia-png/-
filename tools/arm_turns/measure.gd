extends SceneTree
# 大剣と長剣の構えと技で、腕の配分をする前の骨の向きと、手から見た剣の位置を書き出す。
# godot --headless --path . -s res://tools/arm_turns/measure.gd -- 出力.json 機体の記号 NORMAL（または GHEAVY FLOW ROYAL）
const Rig = preload("res://scripts/sera_rig.gd")
const SLOTS := ["head", "torso", "arms", "legs", "booster", "weapon_r", "weapon_l"]
const DT := 1.0 / 60.0
var player: CharacterBody3D
var rig: Node3D
var gear: RefCounted
var rejected := []
const Bank = preload("res://assets/arms/poses.gd")
const HR = preload("res://scripts/sera_hand_equipment_rules.gd")

func new_rig(ids: Array) -> void:
    if player != null:
        player.queue_free()
        await process_frame
    player = CharacterBody3D.new()
    root.add_child(player)
    rig = Rig.new()
    rig.set_meta("sera_combat_neck_fit", true)
    rig.position.y = 0.195
    player.add_child(rig)
    rig.enable_v107_locomotion()
    await process_frame
    rig.set_process(false)
    gear = rig.equipment_handler
    wear(ids)

func wear(ids: Array) -> void:
    for k in ids.size():
        gear.select_part(SLOTS[k], ids[k], false)
        if gear.current_for(SLOTS[k]) != ids[k]:
            rejected.append([SLOTS[k], ids[k], gear.current_for(SLOTS[k])])
    idle(30)

func idle(n: int) -> void:
    for i in n:
        rig.set_moving(false, false, Vector2(0, 1), false)
        rig._process(DT)

func run(deg: float, n: int, boost := false, each := Callable()) -> void:
    var a := deg_to_rad(deg)
    for i in n:
        var speed: Vector3 = rig.v107_move_velocity(Vector3(sin(a), 0, -cos(a)) * 4.0625, 4.0625, DT, boost)
        rig.set_moving(true, boost, Vector2(sin(a), cos(a)), false)
        rig.set_run_gait_speed(speed.length())
        rig._process(DT)
        if each.is_valid():
            each.call(i)

var log := []
func q(b: Basis) -> Array: var r := b.orthonormalized().get_rotation_quaternion(); return [snappedf(r.x,1e-4),snappedf(r.y,1e-4),snappedf(r.z,1e-4),snappedf(r.w,1e-4)]
var blade: Node3D
func note() -> void:
    var row := [rig.current_clip, snappedf(rig.clip_time,1e-4)]; var body: Basis = rig.find_child("Chest",true,false).global_basis.orthonormalized()
    for s in ["R","L"]:
        var u: Node3D = rig.find_child("UpperArm_"+s,true,false); var f: Node3D = rig.find_child("Forearm_"+s,true,false); var h: Node3D = rig.find_child("Hand_"+s,true,false); var j: RefCounted = gear.split_joints
        var U: Transform3D = (u.get_parent() as Node3D).global_transform*j.source(u); var F: Transform3D = U*j.source(f); var H: Transform3D = F*j.source(h)
        var w := H.orthonormalized().affine_inverse()*blade.global_transform
        row.append([q(F.basis.orthonormalized().inverse()*H.basis.orthonormalized()),q(U.basis.orthonormalized().inverse()*F.basis.orthonormalized()),q(body.inverse()*F.basis.orthonormalized()),q(w.basis),[snappedf(w.origin.x,1e-4),snappedf(w.origin.y,1e-4),snappedf(w.origin.z,1e-4)],[snappedf(f.position.length(),1e-4),snappedf(h.position.length(),1e-4)]])
    # 胸から見た肩の場所
    var chest: Transform3D = rig.find_child("Chest",true,false).global_transform; var spots := []
    for s in ["R","L"]:
        var u: Node3D = rig.find_child("UpperArm_"+s,true,false); var o: Vector3 = chest.affine_inverse()*((u.get_parent() as Node3D).global_transform*gear.split_joints.source(u)).origin
        spots.append([snappedf(o.x,1e-4),snappedf(o.y,1e-4),snappedf(o.z,1e-4)])
    row.append(spots)
    # 胸から見た頭
    var top := chest.orthonormalized().affine_inverse()*(rig.find_child("Head",true,false) as Node3D).global_transform.orthonormalized()
    row.append([q(top.basis),[snappedf(top.origin.x,1e-4),snappedf(top.origin.y,1e-4),snappedf(top.origin.z,1e-4)]]); log.append(row)
## 部品と、骨から見た部品の置き方
func pieces(bone: Node3D, slot: String, but: Node3D = null) -> Array:
    var out := []
    for m: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
        if m.mesh != null and m.is_visible_in_tree() and str(m.get_meta("sera_equipment_slot",""))==slot and bone.is_ancestor_of(m) and (but==null or not but.is_ancestor_of(m)):
            out.append([m, bone.global_transform.orthonormalized().affine_inverse()*m.global_transform])
    return out
func play(n: int) -> void:
    for i in n: rig._process(DT); note()
func until_done(limit := 200) -> void:
    var last: String = rig.current_clip
    for i in limit:
        rig._process(DT); note()
        if rig.current_clip != last or rig.clip_finished(last): return
## 1つの技の前に来る技。無ければ構えから
func before(name: String) -> Array:
    for k: String in Bank.CLIPS:
        if k.begins_with(name.get_slice("_",0)+"_") :
            for w in Bank.CLIPS[k].next:
                if Bank.CLIPS[k].next[w][0]==name: return [k]
    return []
func _initialize() -> void:
    await process_frame
    var a := OS.get_cmdline_user_args(); var out := {}; var combo: String = a[2]
    HR.combo_slots={"GREAT":combo,"LONG":combo}
    for s in a[1].split(","):
        await new_rig([s,s,s,s,"NONE","LSA" if combo=="ROYAL" else "GS","NONE"]); idle(60); blade=null; var best := 0.0
        for m: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
            if m.mesh != null and m.is_visible_in_tree() and str(m.get_meta("sera_equipment_slot",""))=="weapon_r" and m.mesh.get_aabb().get_longest_axis_size()>best: best=m.mesh.get_aabb().get_longest_axis_size(); blade=m
        var seqs := {}
        if combo=="NORMAL":
            var clips: Array = rig.HeavySword.CLIPS
            for n in [3,1,2]: # 3段を通し、1段と2段で止めた戻りも書く
                idle(40); log=[]; play(4)
                for c in clips.slice(0,n): rig.start_strike(c); until_done()
                rig.finish_attack(false,false,true); play(70); seqs["%d段"%n]=log
        else:
            for k: String in Bank.CLIPS:
                if not k.begins_with(combo+"_"): continue
                idle(50); log=[]; play(4); var p := before(k)
                if not p.is_empty():
                    rig.start_strike("Claw_0_"+p[0]); play(int(Bank.CLIPS[p[0]].cancel))
                rig.start_strike("Claw_0_"+k); until_done(); rig.finish_attack(false,false,true); play(70); seqs[k]=log
        log=[]; run(0,30); note(); run(0,30,true); note(); seqs["hold"]=log
        if combo=="NORMAL": # ほかの連撃の構え
            for other in ["GHEAVY","FLOW"]:
                HR.combo_slots={"GREAT":other,"LONG":other}
                await new_rig([s,s,s,s,"NONE","GS","NONE"]); idle(60); blade=null
                for m: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
                    if m.mesh != null and m.is_visible_in_tree() and str(m.get_meta("sera_equipment_slot",""))=="weapon_r" and (blade==null or m.mesh.get_aabb().get_longest_axis_size()>blade.mesh.get_aabb().get_longest_axis_size()): blade=m
                log=[] # 待機、走り、ブーストの1周り。前へと横へ
                for i in 12: idle(8); note()
                for b in [false,true]:
                    for way in [0,90]:
                        run(way,20,b)
                        for i in 16: run(way,3,b); note()
                seqs["構え_"+other]=log
            HR.combo_slots={"GREAT":combo,"LONG":combo}
        # 胸の部品の三角形（胸の骨から見た座標、mm）
        var bone: Node3D = rig.find_child("Chest",true,false); var tri := []
        for m: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
            if m.mesh != null and m.is_visible_in_tree() and str(m.get_meta("sera_equipment_slot",""))=="torso" and bone.is_ancestor_of(m) and String(m.get_parent().name).ends_with("Chest"):
                var x := bone.global_transform.affine_inverse()*m.global_transform
                for p in m.mesh.get_faces(): var v := x*p*1000.0; tri.append_array([roundi(v.x),roundi(v.y),roundi(v.z)])
        # 頭の三角形(mm)と、腕の外側の点（右の骨から見た座標(m)。軸に沿った3cmごと、まわりを8つに分けて、一番外）
        var neck: Vector3 = rig.find_child("Neck",true,false).position; var head := []; var skin := {}
        for one in pieces(rig.find_child("Head",true,false),"head"):
            for p in one[0].mesh.get_faces(): var v: Vector3 = one[1]*p*1000.0; head.append_array([roundi(v.x),roundi(v.y),roundi(v.z)])
        for k in [["UpperArm_R","Forearm_R"],["Forearm_R","Hand_R"],["Hand_R",""]]:
            var far := {}
            for one in pieces(rig.find_child(k[0],true,false),"arms",rig.find_child(k[1],true,false) if k[1]!="" else null):
                for p in one[0].mesh.get_faces():
                    var v: Vector3 = one[1]*p; var i := Vector2i(floori(v.x/0.03), floori((atan2(v.z,v.y)/TAU+0.5)*7.999))
                    if not far.has(i) or Vector2(v.y,v.z).length()>Vector2(far[i].y,far[i].z).length(): far[i]=v
            var list := []
            for v: Vector3 in far.values(): list.append([snappedf(v.x,1e-3),snappedf(v.y,1e-3),snappedf(v.z,1e-3)])
            skin[k[0].get_slice("_",0)]=list
        out[s]={"worn":gear.current_for("weapon_r"),"seq":seqs,"chest":tri,"head":head,"skin":skin,"neck":[neck.x,neck.y,neck.z]}
    FileAccess.open(a[0],FileAccess.WRITE).store_string(JSON.stringify(out)); print("OK ",a[1]); quit()

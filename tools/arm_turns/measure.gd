extends SceneTree
# 大剣の構えと3段の動きで、腕の配分をする前の骨の向きと、手から見た剣の位置を書き出す。
# godot --headless --path . -s res://tools/arm_turns/measure.gd -- 出力.json 機体の記号 GS
const Rig = preload("res://scripts/sera_rig.gd")
const SLOTS := ["head", "torso", "arms", "legs", "booster", "weapon_r", "weapon_l"]
const DT := 1.0 / 60.0
var player: CharacterBody3D
var rig: Node3D
var gear: RefCounted
var rejected := []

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
    # 胸から見た肩の場所（chest.py が使う。build.py は読まない）
    var chest: Transform3D = rig.find_child("Chest",true,false).global_transform; var spots := []
    for s in ["R","L"]:
        var u: Node3D = rig.find_child("UpperArm_"+s,true,false); var o: Vector3 = chest.affine_inverse()*((u.get_parent() as Node3D).global_transform*gear.split_joints.source(u)).origin
        spots.append([snappedf(o.x,1e-4),snappedf(o.y,1e-4),snappedf(o.z,1e-4)])
    row.append(spots)
    log.append(row)
func play(n: int) -> void:
    for i in n: rig._process(DT); note()
func until_done(limit := 200) -> void:
    var last: String = rig.current_clip
    for i in limit:
        rig._process(DT); note()
        if rig.current_clip != last or rig.clip_finished(last): return
func _initialize() -> void:
    await process_frame
    var a := OS.get_cmdline_user_args(); var out := {}
    for s in a[1].split(","):
        await new_rig([s,s,s,s,"NONE",a[2],"NONE"]); idle(60); blade=null; var best := 0.0
        for m: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
            if m.mesh != null and m.is_visible_in_tree() and str(m.get_meta("sera_equipment_slot",""))=="weapon_r" and m.mesh.get_aabb().get_longest_axis_size()>best: best=m.mesh.get_aabb().get_longest_axis_size(); blade=m
        var seqs := {}; var clips: Array = rig.HeavySword.CLIPS
        log=[]; play(4); 
        for c in clips: rig.start_strike(c); until_done()
        rig.finish_attack(false,false,true); play(70); seqs["combo"]=log
        for n in [1,2]:
            idle(40); log=[]
            for c in clips.slice(0,n): rig.start_strike(c); until_done()
            rig.finish_attack(false,false,true); play(70); seqs["ret%d"%n]=log
        log=[]; run(0,30); note(); run(0,30,true); note(); seqs["hold"]=log
        # 胸の部品の三角形（胸の骨から見た座標、mm）
        var bone: Node3D = rig.find_child("Chest",true,false); var tri := []
        for m: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
            if m.mesh != null and m.is_visible_in_tree() and str(m.get_meta("sera_equipment_slot",""))=="torso" and bone.is_ancestor_of(m) and String(m.get_parent().name).ends_with("Chest"):
                var x := bone.global_transform.affine_inverse()*m.global_transform
                for p in m.mesh.get_faces(): var q := x*p*1000.0; tri.append_array([roundi(q.x),roundi(q.y),roundi(q.z)])
        out[s]={"worn":gear.current_for("weapon_r"),"seq":seqs,"chest":tri}
    FileAccess.open(a[0],FileAccess.WRITE).store_string(JSON.stringify(out)); print("OK ",a[1]); quit()

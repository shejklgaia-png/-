extends SceneTree
## オープニングを60分の1秒ずつ止め、battle.gd と同じ形で肩・上腕・頭を書き出す。画面の中の跳ねは world に入れる
## -- 出力.json [始めの秒 終わりの秒]
func _initialize() -> void:
    await process_frame
    var args := OS.get_cmdline_user_args()
    var host := Node3D.new()
    root.add_child(host)
    await process_frame
    var film: Node = load("res://opening/cinema/director.gd").new()
    host.add_child(film)
    if not film.setup({"muted": true, "screening_only": true}):
        print("始められない: ", film.setup_error)
        quit(1)
        return
    var beats: GDScript = load("res://opening/cinema/story_beats.gd")
    var score: GDScript = load("res://opening/cinema/score.gd")
    var bones: Dictionary = film.cast.bones
    var pad := (bones.Shoulder_R as Node3D).find_child("SPLIT_D02_ShoulderArmor_R", true, false) as Node3D
    if pad == null: # 2026-12-28 に戻した元の形では、肩の骨に付く部品
        var found := (bones.Shoulder_R as Node3D).find_children("D02_arms__Shoulder_R__*", "MeshInstance3D", false, false)
        pad = found[0] if not found.is_empty() else bones.UpperArm_R
    var watched := {"肩当て": pad}
    for joint in ["Head", "Hand_R", "Forearm_R", "Foot_L", "Foot_R", "LowerLeg_L", "LowerLeg_R", "Waist"]:
        watched[joint] = bones[joint]
    for prop: Node3D in host.find_children("*Girder*", "Node3D", true, false):
        watched[String(prop.name)] = prop
    var log := {}
    var world := {}
    var from := int(float(args[1]) * 60.0) if args.size() > 1 else 0
    var to := int(float(args[2]) * 60.0) if args.size() > 2 else int(beats.screen_time(score.OUT) * 60.0)
    for frame in range(from, to):
        film.seek_to(beats.screen_source(frame / 60.0))
        var cut := "%s" % score.SHOTS[film.shot_index][2]
        var inv := (bones.Chest as Node3D).global_transform.orthonormalized().affine_inverse()
        var row := _flat(inv * (bones.Head as Node3D).global_transform)
        for part: Node3D in [pad, bones.UpperArm_R, pad, bones.UpperArm_R]:
            row.append_array(_flat(inv * part.global_transform))
        if not log.has(cut):
            log[cut] = []
            world[cut] = {"start": frame / 60.0, "names": watched.keys(), "rows": []}
        log[cut].append(row)
        var line := []
        for part: Node3D in watched.values():
            line.append_array(_flat(part.global_transform))
        world[cut].rows.append(line)
    var f := FileAccess.open(args[0], FileAccess.WRITE)
    f.store_string(JSON.stringify({"film": log, "_world": world}))
    f.close()
    quit()

func _flat(t: Transform3D) -> Array:
    var q := t.basis.orthonormalized().get_rotation_quaternion()
    return [t.origin.x, t.origin.y, t.origin.z, q.x, q.y, q.z, q.w]

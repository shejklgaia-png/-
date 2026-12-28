extends "res://tools/blowback/hit.gd"
## 機体や武器を替えながら、吹っ飛びとノックダウンの全コマを測る
## sets=WHT,KRG  weapons=AMB:AMB,GS:-   from=front,back,left,right
var floor_y := -0.0335
var cache := {}
func pts(m: MeshInstance3D) -> PackedVector3Array:
    if not cache.has(m.mesh):
        var seen := {}
        for s in m.mesh.get_surface_count():
            var a: Array = m.mesh.surface_get_arrays(s)
            if a.is_empty() or not a[0] is PackedVector3Array: continue
            for v: Vector3 in a[0]: seen[v.snapped(Vector3.ONE * 0.004 / maxf(0.01, m.global_basis.x.length()))] = true
        cache[m.mesh] = PackedVector3Array(seen.keys())
    return cache[m.mesh]
func low(ms: Array) -> float:
    var y := INF
    for m in ms:
        if not is_instance_valid(m) or not m.is_visible_in_tree() or m.mesh == null: continue
        var g: Transform3D = m.global_transform
        var r := g.basis.transposed() * Vector3.UP
        for v in pts(m): y = minf(y, r.dot(v) + g.origin.y)
    return y
func run() -> void:
    var gear: RefCounted = game.rig.equipment_handler
    var rig: Node3D = game.rig
    var Table := load("res://assets/sera_blowback_data.gd")
    for w: String in opt.get("weapons", "AMB:AMB").split(","):
        gear.call("select_part", "weapon_r", w.get_slice(":", 0), false)
        if w.get_slice(":", 1) != "-": gear.call("select_part", "weapon_l", w.get_slice(":", 1), false)
        for set_: String in opt.get("sets", "WHT").split(","):
            var got := []
            for s in ["head","torso","arms","legs"]: got.append(gear.call("select_part", s, set_, false))
            game._load_part_stats()
            for i in 90:
                await get_tree().physics_frame
                hush()
            for from: String in opt.from.split(","):
                for clip in opt.get("clips", "Blowback,Knockdown,Falldown").split(","):
                    await one(set_, w, from, clip, gear, rig, Table, got)
func one(set_: String, w: String, from: String, clip: String, gear: RefCounted, rig: Node3D, Table, got: Array) -> void:
    game.player_hp = 800.0
    if "guard_break_remaining" in game: game.guard_break_remaining = 0.0
    game.shield = 100.0
    await place()
    for i in 40:
        await get_tree().physics_frame
        hush()
    var dir := -ahead
    if from == "left": dir = Vector3.UP.cross(ahead) * -1.0
    if from == "right": dir = Vector3.UP.cross(ahead)
    if from == "back": dir = ahead
    if clip != "Blowback":
        game.keyboard_guard_held = true
        for i in 25:
            await get_tree().physics_frame
            hush()
        game.shield = 5.0
        game._on_enemy_projectile_hit(game.player.global_position, dir, false, 1, false, 1.5)
        if clip == "Falldown":
            for i in 25:
                await get_tree().physics_frame
                hush()
            game.guard_break_hits = 9
            game._on_enemy_projectile_hit(game.player.global_position, dir, false, 1, false, 0.2)
    else:
        game.incoming_blow = true
        game._on_enemy_projectile_hit(game.player.global_position, dir, false, 1, false, 1.5)
        game.incoming_blow = false
    game.keyboard_guard_held = false
    var body: Array = gear.visible_meshes_for("head") + gear.visible_meshes_for("torso") + gear.visible_meshes_for("arms") + gear.visible_meshes_for("legs")
    var kit := {"剣": gear.visible_meshes_for("weapon_r"), "盾": gear.visible_meshes_for("weapon_l"), "背": gear.visible_meshes_for("booster")}
    var foot := {}
    for uid in rig.bones:
        var n := String(rig.bones[uid].name)
        if n in ["Foot_L","Foot_R","LowerLeg_L","LowerLeg_R"]: foot[n] = body.filter(func(m): return nearest(m, rig) == n)
    if opt.get("tree", "") != "":
        for m in kit["剣"] + kit["盾"]: print("T ", w, " ", m.name, " in ", rig.get_path_to(m.get_parent()), " ", snappedf(low([m]), 0.01))
    if opt.get("cost", "") != "":
        var b = rig.blowback
        var n := 0
        for d in [b._tips, b._shins, b._arms.L, b._arms.R, b._held.L, b._held.R]:
            for k in d: n += d[k].size()
        for i in 30: await late
        var t0 := Time.get_ticks_usec()
        for i in 100:
            b.conform(clip, 0.65, -0.0335)
            b.ground(clip, 0.65, -0.0335, 0.0)
        var worst_take := 0
        var total := 0
        for piece in body + kit["剣"] + kit["盾"]:
            var t1 := Time.get_ticks_usec()
            b._take([piece, "torso"], 2000)
            worst_take = maxi(worst_take, Time.get_ticks_usec() - t1)
            total += Time.get_ticks_usec() - t1
        print("TAKE ", worst_take, " total ", total, " us ", (body + kit["剣"]).size())
        print("COST ", set_, " ", clip, " 点", n, " ", (Time.get_ticks_usec() - t0) / 100000.0, "ms")
    var worst := {"体": [INF, 0]}
    for k in kit: worst[k] = [INF, 0]
    var kneel := {}
    var last := {}
    var jump := [0.0, 0, ""]
    var rise := [0.0, 0]
    var hips: Node3D = rig.bones.values().filter(func(b): return String(b.name) == 'Waist')[0]
    var y0 := hips.global_position.y
    var i := CLIPS.find(clip)
    var n: int = Table.COUNTS[i] + 14
    var ended := -1
    var slid := {"L": 0.0, "R": 0.0}
    var at := {}
    var wrist := [0.0, 0]
    var held_hand: Quaternion = rig.blowback._joint("Hand_R").quaternion.normalized()
    for t in n:
        await late
        hush()
        for uid in rig.bones:
            var q: Quaternion = rig.bones[uid].quaternion.normalized() if rig.bones[uid].transform.basis.determinant() > 0.0 else Quaternion.IDENTITY
            if last.has(uid):
                var d := rad_to_deg(q.angle_to(last[uid]))
                var step: Vector3 = (last[uid].inverse() * q).normalized().get_axis() * wrapf((last[uid].inverse() * q).normalized().get_angle(), -PI, PI) if d > 0.05 else Vector3.ZERO
                if last.has("v" + uid) and t > 4 and opt.get("jerk", "") != "":
                    var k := rad_to_deg((step - last["v" + uid]).length())
                    if k > float(opt.jerk): print("J ", set_, " ", clip, " ", t, " ", rig.bones[uid].name, " %.0f" % k)
                last["v" + uid] = step
                if t > 1 and d > jump[0]: jump = [d, t, String(rig.bones[uid].name)]
            last[uid] = q
        if opt.get("dump", "") != "" and t >= int(opt.get("t0", "0")) and t <= int(opt.get("t1", "999")) and clip == opt.get("dclip","Knockdown"):
            for uid in rig.bones:
                if String(rig.bones[uid].name) in opt.dump.split(","): print("D ", t, " ", rig.current_clip, " ", rig.bones[uid].name, " ", (rig.bones[uid].quaternion.get_euler() * 57.3).round(), " y%.3f" % rig.position.y)
        for side in ["L", "R"]:
            var pad = rig.blowback._joint("Shoulder_" + side).get_node_or_null("SPLIT_%s_ShoulderArmor_%s" % [set_, side])
            if pad != null and opt.get("pads", "") != "":
                var arm_: Node3D = rig.blowback._joint("UpperArm_" + side)
                var ax := (Vector3.LEFT if side == "L" else Vector3.RIGHT)
                var lag := rad_to_deg((pad.global_basis.orthonormalized() * ax).angle_to(arm_.global_basis.orthonormalized() * ax))
                var q2: Quaternion = pad.quaternion.normalized()
                var hop := rad_to_deg(q2.angle_to(last["pad" + side])) if last.has("pad" + side) else 0.0
                last["pad" + side] = q2
                print("P ", clip, " ", t, " ", side, " 腕との差%.0f 1コマ%.0f 腕の振り%.0f" % [lag, hop, rad_to_deg(arm_.quaternion.normalized().get_angle())])
        var dy := absf(hips.global_position.y - y0)
        if t > 1 and dy > rise[0]: rise = [dy, t]
        y0 = hips.global_position.y
        for side in ["L", "R"]:
            if t >= n - 14 or rig.blowback._planted(i, side, float(t)) >= 0.999:
                var p: Vector3 = rig.blowback._seen("Foot_" + side)
                if not at.has(side): at[side] = p
                var d := Vector2(p.x - at[side].x, p.z - at[side].z).length()
                if d > slid[side]:
                    slid[side] = d
            else: at.erase(side)
        var off := rad_to_deg(rig.blowback._joint("Hand_R").quaternion.normalized().angle_to(held_hand))
        if off > wrist[0] and t < n - 14: wrist = [off, t]
        if ended < 0 and not game.damage_reaction_active: ended = t
        if t % 3 != 0: continue
        var c: float = Table.CLEAR[i][mini(t, Table.COUNTS[i] - 1)]
        var b := (low(body) - floor_y - c) * 100.0
        if t > 3 and t < Table.COUNTS[i] and b < worst["体"][0]: worst["体"] = [b, t]
        for k in kit:
            var y := (low(kit[k]) - floor_y) * 100.0
            if y < worst[k][0]: worst[k] = [y, t]
        if (clip == "Blowback" and t in [30, 37, 50]) or (clip == "Knockdown" and t in [42, 78, 126]) or (clip == "Falldown" and t in [75, 105]):
            kneel[t] = " ".join(foot.keys().map(func(f): return "%s%.0f" % [f.replace("LowerLeg_", "s").replace("Foot_", "f"), (low(foot[f]) - floor_y) * 100.0]))
    print("G ", set_, " ", w, " ", from, " ", clip, "" if got.count(false) == 0 else " 装備不可%s" % [got], " 終%d" % ended, " | ", " ".join(worst.keys().map(func(k): return "%s%.0f@%d" % [k, worst[k][0], worst[k][1]])), " | 滑L%.1fR%.1fcm 手首%.0f@%d | 跳%.0f@%d%s 上下%.0fcm@%d | " % [slid.L * 100.0, slid.R * 100.0, wrist[0], wrist[1], jump[0], jump[1], jump[2], rise[0] * 100.0, rise[1]], kneel)
const CLIPS := ["Blowback", "Knockdown"]
func nearest(m: Node, rig: Node3D) -> String:
    var p := m.get_parent()
    while p != null and p != rig:
        if String(p.name) in Load.BONES: return String(p.name)
        p = p.get_parent()
    return ""
const Load := preload("res://assets/sera_blowback_data.gd")

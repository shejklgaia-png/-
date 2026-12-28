extends Node
## 本物の攻撃を受けた時の飛び方。 a=敵から見た立つ角度(0=正面) r=距離 face=体の向き(敵を向く時0) want=kick|sweep|stomp  shoot=1 で上から撮る
signal late
var o := {"a":"0","r":"3.4","face":"0","want":"sweep","shoot":"0","cam":"top","out":"/tmp/blowback","level":"hard","len":"130","secs":"40","hold":"0","fall":"0"}
var game: Node; var eye := Camera3D.new(); var shots := []; var lift := 13.0; var mid := Vector3.ZERO; var up := Vector3.FORWARD
func flat(v: Vector3) -> Vector3: return Vector3(v.x,0,v.z)
func _ready() -> void:
    process_priority = 4096
    for x in OS.get_cmdline_user_args(): o[x.get_slice("=",0)] = x.get_slice("=",1)
    var T := load("res://scripts/bittaran_tuning.gd"); T.set("_picked", o.level)
    RenderingServer.render_loop_enabled = false
    game = load("res://scenes/bittaran_battle_world.tscn").instantiate(); add_child(game)
    if game.has_method("begin_mission_battle"): game.call("begin_mission_battle")
    eye.fov = 40.0; add_child(eye)
    for i in 30: await get_tree().physics_frame
    var yaw := deg_to_rad(float(o.a)); var hit := -1; var count := 0
    for f in int(float(o.secs)*60):
        var kind := str(game.bittaran_attack_frame.get("kind"))
        if hit < 0:
            # ほしい攻撃が来るまで、ほかの攻撃は当てない
            if kind != o.want and game.bittaran_attacks != null: game.bittaran_attacks.set("hit_consumed", true)
            var way := Vector3.BACK.rotated(Vector3.UP, game.target.rotation.y + yaw)
            if kind != o.want:
                game.player.global_position = flat(game.target.global_position) + way*float(o.r)
                game.player.rotation.y = atan2(way.x, way.z) + deg_to_rad(float(o.face))
        if hit < 0 and o.fall != "0": game.guard_break_remaining = 1.0; game.guard_break_hits = 99 if o.fall == "1" else -99
        await get_tree().physics_frame
        if hit < 0 and game.damage_reaction_active and kind == o.want:
            hit = f; if o.shoot == "1": FileAccess.open(o.out + "/hit.txt", FileAccess.WRITE).store_string(str(count))
            var out := flat(game.player.global_position - game.target.global_position); var d: Vector3 = game.damage_knockback_direction
            mid = flat(game.target.global_position) + out.normalized()*3.6; up = -out.normalized()
            start = game.player.global_position
            print("SHOT hf=%d mx=%.3f mz=%.3f ux=%.4f uz=%.4f" % [f, mid.x, mid.z, up.x, up.z])
            print("F %s a%s r%s 体%s | %s | 外側との差 %.0f度 | 体から見て飛ぶ向き %.0f度" % [o.want, o.a, o.r, o.face, game.damage_blow, rad_to_deg(d.signed_angle_to(out, Vector3.UP)), rad_to_deg((-flat(game.player.global_basis.z)).signed_angle_to(d, Vector3.UP))])
            var cam := get_viewport().get_camera_3d().global_basis
            print("動いた前: 画面の左と飛ぶ向き %.0f度(90=手前か奥) 画面の手前と飛ぶ向き %.0f度" % [rad_to_deg(flat(-cam.x).angle_to(d)), rad_to_deg(flat(cam.z).angle_to(d))])
            if o.shoot == "0":
                var w: Node3D
                for uid: String in game.rig.bones:
                    if String((game.rig.bones[uid] as Node3D).name) == "Waist": w = game.rig.bones[uid]
                var was := w.global_basis.get_rotation_quaternion(); var most := 0.0; var at := 0; var face := 0.0; var say := ""
                for i in 110:
                    await get_tree().physics_frame
                    var q := w.global_basis.get_rotation_quaternion(); var g := rad_to_deg(q.angle_to(was)); was = q
                    if g > most: most = g; at = i
                    if i < 12: say += " %.0f" % g
                    if i == 34: face = rad_to_deg(flat(w.global_basis.y).signed_angle_to(-game.damage_knockback_direction, Vector3.UP))
                print("  腰の1コマの回り 最大%.0f度@%d | 34コマ目の頭の向きと敵の側との差 %.0f度" % [most, at, face], say)
                var b := flat(game.player.global_position - start)
                print("  動いた %.2fm 外側との差 %.0f度 敵から %.1f→%.1fm" % [b.length(), rad_to_deg(b.angle_to(out)), out.length(), flat(game.player.global_position-game.target.global_position).length()]); break
        var hf := int(o.get("hf","-1"))
        if o.shoot == "1" and f >= hf - 45:
            count += 1
            if count > int(o.len): break
            mid = Vector3(float(o.mx),0,float(o.mz)); up = Vector3(float(o.ux),0,float(o.uz))
            if count == 1: DirAccess.make_dir_recursive_absolute(o.out)
            if o.cam == "top": eye.look_at_from_position(mid + Vector3.UP*lift, mid, up); eye.make_current()
            if o.cam != "game":
                for layer in game.find_children("*", "CanvasLayer", true, false): layer.visible = false
            RenderingServer.render_loop_enabled = true; await RenderingServer.frame_post_draw
            var im := get_viewport().get_texture().get_image(); RenderingServer.render_loop_enabled = false
            im.save_jpg("%s/f_%04d.jpg" % [o.out, count-1], .93)
            var c := get_viewport().get_camera_3d(); 
            marks.append([count-1, c.unproject_position(game.player.global_position), c.unproject_position(start), c.unproject_position(flat(game.target.global_position)), c.unproject_position(start + push*3.0)])
    if hit < 0: print("F %s a%s r%s 当たらない" % [o.want, o.a, o.r])
    if marks: FileAccess.open(o.out + "/m.txt", FileAccess.WRITE).store_string("\n".join(marks.map(func(m): return "%d %f %f %f %f %f %f %f %f" % [m[0], m[1].x, m[1].y, m[2].x, m[2].y, m[3].x, m[3].y, m[4].x, m[4].y])))
    get_tree().quit()
var start := Vector3.ZERO; var marks := []
var push: Vector3:
    get: 
        if game.damage_knockback_direction.length() > .5: _push = game.damage_knockback_direction
        return _push
var _push := Vector3.ZERO

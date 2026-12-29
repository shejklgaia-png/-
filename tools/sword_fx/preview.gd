extends Node
## コンボ画面の見本(assets/arms/previews/)を、ゲームの訓練からそのまま撮る。12コマ/秒、1コマ160px。
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 640x640 --fixed-fps 60 res://tools/sword_fx/preview.tscn -- only=RUSH out=/tmp/previews
## 出た out/名前.png をwebp(品質80)にして置き、表示されるコマ数を sera_combo_info.gd の FRAMES に合わせる。
const RUNS := { # 名前: [武器, 種類, 最後の段, 1行のコマ数]
    "NORMAL_GREAT": ["GS", "GREAT", 2, 6], "NORMAL_LONG": ["LSA", "LONG", 2, 6], "NORMAL_KATANA": ["K", "KATANA", 1, 5],
    "GHEAVY": ["GS", "GREAT", 2, 9], "FLOW": ["GS", "GREAT", 2, 9], "ROYAL": ["LSA", "LONG", 2, 9], "RUSH": ["TBA", "TWIN", 1, 9], "QUICK": ["TBA", "TWIN", 4, 10],
    "IAI": ["K", "KATANA", 1, 7], "KHEAVY": ["K", "KATANA", 2, 9], "BREACH": ["PBA", "PILE", 0, 4]}
const CELL := 160
const MAX_CELLS := 90
const CHARGE_TICKS := 50
var game: Node
var side := Camera3D.new()
var clock: RefCounted = preload("res://tools/capture_common/shot_clock.gd").new()
signal late

func _process(_delta: float) -> void:
    if game != null and game.is_node_ready():
        # 機体の左前。標的が画面の左に来る
        var ahead: Vector3 = game.target.position - game.player.position
        ahead = Vector3(ahead.x, 0.0, ahead.z).normalized()
        var left := Vector3.UP.cross(ahead)
        var at: Vector3 = game.player.get_global_transform_interpolated().origin
        at.y = 1.35
        side.look_at_from_position(at + left * 6.6 + ahead * 2.6 + Vector3.UP * 0.4, at)
    late.emit()

func _ready() -> void:
    process_priority = 4096
    var opt := {"out": "user://previews", "only": "RUSH"}
    for a in OS.get_cmdline_user_args():
        opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
    DirAccess.make_dir_recursive_absolute(opt["out"])
    game = load("res://scenes/main_world.tscn").instantiate()
    add_child(game)
    side.fov = 33.0
    add_child(side)
    side.make_current()
    clock.pause() # 保存するコマだけ描く
    for i in 20:
        await get_tree().physics_frame
    if game.enemy_shooter != null:
        game.enemy_shooter.free()
        game.enemy_shooter = null
    for name in String(opt["only"]).split(","):
        var run: Array = RUNS[name]
        var rules: GDScript = load("res://scripts/sera_hand_equipment_rules.gd")
        rules.combo_slots[run[1]] = rules.NORMAL if name.begins_with("NORMAL") else name
        var gear: RefCounted = game.rig.equipment_handler
        for slot in ["head", "torso", "arms", "legs"]:
            gear.call("select_part", slot, "WHT", false)
        gear.call("select_part", "weapon_l", "AMB", false)
        gear.call("select_part", "weapon_r", run[0], false)
        game._load_part_stats()
        game._cancel_attack()
        game._reset_target_after_respawn()
        game.player.position = Vector3(game.target.position.x, 0.0, game.target.position.z + 5.0)
        for i in 60:
            await get_tree().physics_frame
        var cells: Array[Image] = []
        game.energy = 99999.0
        game._start_attack()
        var tick := 0
        var charged := 0
        while cells.size() < MAX_CELLS:
            await late
            side.make_current()
            game.energy = 99999.0
            for layer in game.find_children("*", "CanvasLayer", true, false):
                layer.visible = false
            for ui in game.find_children("*", "Control", false, false):
                ui.visible = false
            if tick > 10 and game.combat_state == game.CombatState.IDLE:
                break
            if game.combat_state == game.CombatState.STRIKE and game._arms_floating():
                # タップで溜める技は、少し溜まった所で斬る
                charged += 1
                if charged == CHARGE_TICKS:
                    game._start_attack()
            elif game.combat_state == game.CombatState.STRIKE and game.strike_index < run[2] and not game.combo_queued:
                charged = 0
                game._start_attack()
            if tick % 5 == 0:
                clock.draw()
                await RenderingServer.frame_post_draw
                var shot := get_viewport().get_texture().get_image()
                clock.rest()
                var edge := mini(shot.get_width(), shot.get_height())
                shot = shot.get_region(Rect2i((shot.get_width() - edge) / 2, (shot.get_height() - edge) / 2, edge, edge))
                shot.resize(CELL, CELL, Image.INTERPOLATE_LANCZOS)
                shot.convert(Image.FORMAT_RGB8)
                cells.append(shot)
            tick += 1
        var wide: int = run[3]
        var sheet := Image.create(CELL * wide, CELL * ceili(float(cells.size()) / wide), false, Image.FORMAT_RGB8)
        for i in cells.size():
            sheet.blit_rect(cells[i], Rect2i(0, 0, CELL, CELL), Vector2i(i % wide, i / wide) * CELL)
        sheet.save_png("%s/%s.png" % [opt["out"], name])
        print("PREVIEW ", name, " ", cells.size())
    get_tree().quit()

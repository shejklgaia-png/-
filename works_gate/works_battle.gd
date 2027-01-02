extends "res://scripts/bittaran_battle.gd"
## 白色工廠のビットタラン戦。見た目だけを、多い面数で作り直した物に替える。
## 動き、技、当たり、ダメージ、調整の数値は、全部 bittaran_battle.gd のまま。元の部品は描かずに残し、計算はそちらを使う。
const START_ZOOM := 2.0        ## 初めから寄って戦う
## 旧白色工廠版と100万版だけの固定装備。ハイは自機の装備を変更しない。
const LOADOUT := {"head": "WHT", "torso": "WHT", "arms": "WHT", "legs": "WHT", "booster": "WHT", "weapon_r": "WR04", "weapon_l": "WL03"}


var _shadow: MultiMeshInstance3D
var _skin: RefCounted
var _works: Node3D


func _begin_tuning() -> void:
    BittaranTuning.begin(not SeraSave.validation_mode, "works", START_ZOOM)


## 画面の表示。見た目は同じまま、描く回数の少ない版へ替える
func _build_overlay() -> void:
    super._build_overlay()
    _change_script(touch_ui, preload("res://works_gate/works_touch_overlay.gd"))
    _change_script(clean_training_hud, preload("res://works_gate/works_vitals_hud.gd"))


## 元を継いだ版へ替える。もう入っている値は、そのまま引き継ぐ
func _change_script(node: Control, version: GDScript) -> void:
    var kept := {}
    for property: Dictionary in (node.get_script() as GDScript).get_script_property_list():
        if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
            kept[property.name] = node.get(property.name)
    node.set_script(version)
    for key: String in kept:
        node.set(key, kept[key])
    node.queue_redraw()


func _dress_player_rig() -> void:
    rig.set_meta("sera_fixed_loadout", LOADOUT)
    rig.ready.connect(func() -> void: preload("res://works_gate/works_player_look.gd").dress(rig, self), CONNECT_ONE_SHOT)


func _new_boss_visual() -> Node3D:
    return preload("res://works_gate/works_boss_visual.gd").new()


func _new_boss_skin() -> RefCounted:
    _skin = preload("res://works_gate/works_boss_skin.gd").new()
    return _skin


func _new_leg_wreck() -> Node3D:
    return preload("res://works_gate/works_leg_wreck.gd").new()


func _new_hit_burst() -> Node3D:
    return preload("res://works_gate/works_hit_burst.gd").new()


func _new_ground_fx() -> Node3D:
    return preload("res://works_gate/works_ground_fx.gd").new()


func _make_battle_stage() -> Node3D:
    _works = preload("res://works_gate/works_stage.gd").make(self)
    return _works


## 足元の影。元の楕円は置き場所の印だけを残し(元の処理が動かす)、体の形をした影に替える。
func _add_round_ground_shadow(node_name: String, holder: Node3D, local_position: Vector3) -> void:
    if not battle_lighting:
        super._add_round_ground_shadow(node_name, holder, local_position)
        return
    var mark := Node3D.new()
    mark.name = node_name
    mark.position = local_position
    holder.add_child(mark)


func _ready() -> void:
    set_meta(&"sera_tiled_ink", true)      # 輪郭線を、機体の近くの升目だけで塗る(sera_combat_ink.gd)
    super._ready()
    if battle_lighting:
        _shadow = _new_shadow()
        add_child(_shadow)
    _dress_railgun()
    if battle_lighting:
        _shadow.add_caster(rig)
        _shadow.add_caster(bittaran_visual_r5)
    preload("res://works_gate/works_optics.gd").run(self, _skin)
    var jet: Node3D
    if battle_lighting:
        jet = preload("res://works_gate/works_floor_glow.gd").run(self, _works.get("_floor_look"), _skin)
    preload("res://works_gate/works_warmup.gd").run(camera, [hit_burst, bittaran_dirt_fx, bittaran_railgun, boss_death_particles, jet])


func _new_shadow() -> MultiMeshInstance3D:
    return preload("res://works_gate/works_shadow.gd").new()


func _dress_railgun() -> void:
    preload("res://works_gate/works_railgun_look.gd").dress(bittaran_railgun)


## 撃破で飛び散る破片。数、速さ、続く長さは元のまま。橙の四角を、塗装と鋼の割れた板に替える。
func _build_boss_death_particles() -> void:
    super._build_boss_death_particles()
    var kit := _wreck_shard()
    kit.generate_normals()
    var paint := ShaderMaterial.new()
    paint.shader = preload("res://works_gate/works_shard.gdshader")
    kit.set_material(paint)
    boss_death_particles.mesh = kit.commit()
    boss_death_particles.scale_amount_min = 0.10
    boss_death_particles.scale_amount_max = 0.42
    boss_death_particles.angle_min = -180.0
    boss_death_particles.angle_max = 180.0
    var tones := Gradient.new()
    tones.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
    tones.offsets = PackedFloat32Array([0.0, 0.42, 0.66, 0.90])
    tones.colors = PackedColorArray([Color("#dfe2e6"), Color("#8d959d"), Color("#3a424c"), Color("#fff6dc")])
    boss_death_particles.color_initial_ramp = tones


## 割れた板1枚。両面の6角
func _wreck_shard() -> SurfaceTool:
    var kit := SurfaceTool.new()
    kit.begin(Mesh.PRIMITIVE_TRIANGLES)
    kit.set_smooth_group(-1)
    var rim := [Vector3(-0.95, 0.0, -0.30), Vector3(-0.20, 0.10, -0.62), Vector3(0.80, 0.0, -0.42), Vector3(1.0, -0.08, 0.20), Vector3(0.15, 0.06, 0.58), Vector3(-0.70, -0.04, 0.36)]
    for side: float in [1.0, -1.0]:
        var tip := Vector3(0.05, 0.22 * side, -0.02)
        for i in 6:
            var pair := [rim[i], rim[(i + 1) % 6]] if side < 0.0 else [rim[(i + 1) % 6], rim[i]]
            for p: Vector3 in [tip, pair[0], pair[1]]:
                kit.add_vertex(p)
    return kit

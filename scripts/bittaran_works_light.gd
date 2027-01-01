extends Node
## 白色工廠の二戦だけ。時計、当たり、照準には書き込まない。
const Areas := preload("res://scripts/sera_battle_areas.gd")
const LOW := "res://scenes/bittaran_battle.tscn"
const HIGH := "res://works_gate/works_slim_bittaran_battle.tscn"
const LOW_GROUND := preload("res://shaders/bittaran_works_floor.gdshader")
const HIGH_GROUND := preload("res://works_gate/bittaran_works_floor.gdshader")
var _floor: ShaderMaterial
var _high: bool
var _world: Node3D
var _gun: Node3D
var _hit: Node
var _dust: Node3D
var _metals: Array[ShaderMaterial] = []
var _last_arc := Vector4.ZERO
var _last_flash := Vector4.ZERO
var _last_beam := Vector4.ZERO
var _ball: MeshInstance3D
var _ray: MeshInstance3D
var _arm: Node3D
var _mouth: Vector3
var _wave: MeshInstance3D

static func install(world: Node3D) -> void:
    var scene := Areas.scene_of(world)
    if scene != LOW and scene != HIGH:
        return
    var stage := world.get("battle_stage") as Node3D
    if stage == null:
        return
    var own: Node = new()
    own.name = "BittaranWorksLight"
    own._world = world
    own._high = scene == HIGH
    own.process_priority = 105
    world.add_child(own)

func _ready() -> void:
    var stage: Node3D = _world.get("battle_stage")
    _gun = _world.get("bittaran_railgun")
    _hit = _world.get("hit_burst")
    _dust = _world.get("bittaran_dirt_fx")
    if _gun != null:
        _ball = _gun.get("muzzle_flash")
        _ray = _gun.get("inner_beam")
        _arm = _gun.get("elevation")
        _mouth = Vector3(0.0, 0.0, float(_gun.get("muzzle_local_z")))
    if _dust != null:
        _wave = _dust.get("_wave")
    if _high:
        _floor = stage.get("_floor_look")
        _floor.shader = HIGH_GROUND
        _floor.set_shader_parameter("horizon", Vector3(0.46,0.54,0.58))
        _floor.set_shader_parameter("top", Vector3(0.16,0.23,0.30))
        for paint: ShaderMaterial in [stage.get("_look"),stage.get("_move")]:
            paint.set_shader_parameter("horizon", Vector3(0.46,0.54,0.58))
    else:
        var ground: MeshInstance3D = stage.get("_ground")
        _floor = ground.material_override
        _floor.shader = LOW_GROUND
        _floor.set_shader_parameter("haze_color", Vector3(0.415,0.49,0.525))
        _floor.set_shader_parameter("haze_range", stage.get("area")["haze"])
        var sun := _world.get_node("KeyLight") as DirectionalLight3D
        sun.light_color = Color("fff4e1")
        sun.light_energy = 1.23
        var env := (_world.get_node("WorldEnvironment") as WorldEnvironment).environment
        env.ambient_light_color = Color("9ab6dc")
        env.ambient_light_energy = 0.49
        # 既存の装甲材質だけを登録。光源の数が変わるときのシェーダーの切替を避ける。
        var skin: RefCounted = _world.get("target_parts").get("skin")
        if skin != null:
            for group: Array in skin.get("_skins").values():
                for mat: ShaderMaterial in group:
                    mat.set_shader_parameter(&"works_active", true)
                    _metals.append(mat)

func _process(_delta: float) -> void:
    var flash := Vector4.ZERO
    var beam := Vector4.ZERO
    var point := Vector3.ZERO
    var strength := 0.0
    var arc := false
    var blue := false
    var use_existing := false
    if not _world.get("_mission_entry_pending") and not _world.get("_returning_to_nexus") and _world.get("_validation_result") == null:
        if is_instance_valid(_wave) and _wave.visible and float(_dust.get("_wave_age")) < 0.21:
            point = _wave.global_position + Vector3.UP * 0.36
            strength = 0.72 * (1.0 - float(_dust.get("_wave_age")) / 0.21)
        if is_instance_valid(_hit) and float(_hit.get("elapsed")) < 0.145:
            use_existing = _high
            point = _hit.get("origin")
            point += (_world.get("camera").global_position - point).normalized() * 0.23
            strength = 1.0 - float(_hit.get("elapsed")) / 0.145
        if is_instance_valid(_gun) and _gun.get("ready_to_fire"):
            arc = is_instance_valid(_ray) and _ray.is_visible_in_tree()
            if arc or (is_instance_valid(_ball) and _ball.is_visible_in_tree()):
                var arm := _arm.get_global_transform_interpolated()
                var way := -arm.basis.z.normalized()
                var mouth := arm * _mouth
                point = mouth + way * 0.14
                strength = 0.91 if arc else clampf(_ball.scale.x,0.0,1.0) * 0.85
                blue = true
                use_existing = _high or arc
                if arc and way.y < -0.02:
                    var length := -mouth.y / way.y
                    if length > 0.0 and length <= 45.0:
                        var end := mouth + way * length
                        var axis := Vector2(way.x,way.z).normalized()
                        if axis == Vector2.ZERO:
                            axis = Vector2.RIGHT
                        beam = Vector4(end.x,end.z,axis.x,axis.y)
    # ハイでは命中・溜めの既存の反射、発射中は床との交点を優先。
    if strength > 0.0 and not use_existing:
        var height := clampf(point.y, 0.0, 10.0)
        var gain := strength / (1.0 + 0.055 * height * height)
        flash = Vector4(point.x, point.z, height, gain if blue else -gain)
    # 灯りが消えた時に1度だけゼロを送る。停止中の床の再設定を避ける。
    if flash != _last_flash:
        _floor.set_shader_parameter(&"arc_pool",flash)
        _last_flash = flash
    if beam != _last_beam:
        _floor.set_shader_parameter(&"beam_pool",beam)
        _last_beam = beam
    if not _high:
        var spot := Vector4(point.x, point.y, point.z, strength if blue else -strength)
        if spot != _last_arc:
            for mat: ShaderMaterial in _metals:
                mat.set_shader_parameter(&"works_arc", spot)
            _last_arc = spot

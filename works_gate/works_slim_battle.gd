extends "res://works_gate/works_million_battle.gd"
## 100万最適化版。100万版の戦いのまま、読む形と、効果の粒の形だけを替える。
## 決め方: 幅1440の画面で、1画素 = 0.46mm × カメラからの距離(m)。輪郭のずれは半画素まで。


func _dress_player_rig() -> void:
    rig.set_meta("sera_fixed_loadout", LOADOUT)
    rig.ready.connect(func() -> void: preload("res://works_gate/works_slim_player_look.gd").dress(rig, self), CONNECT_ONE_SHOT)


func _make_battle_stage() -> Node3D:
    _works = preload("res://works_gate/works_slim_stage.gd").make(self)
    return _works


func _new_boss_skin() -> RefCounted:
    _skin = preload("res://works_gate/works_slim_boss_skin.gd").new()
    return _skin


func _new_ground_fx() -> Node3D:
    return preload("res://works_gate/works_slim_ground_fx.gd").new()


func _dress_railgun() -> void:
    preload("res://works_gate/works_slim_railgun_look.gd").dress(bittaran_railgun)


func _ready() -> void:
    super._ready()
    var blade: Node3D = preload("res://works_gate/works_slim_slash.gd").attach(sword_trail)
    preload("res://works_gate/works_warmup.gd").run(camera, [blade])

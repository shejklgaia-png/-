extends "res://works_gate/works_battle.gd"
## 白色工廠のビットタラン戦の、100万ポリゴン版。20万版との違いは、形の細かさだけ。
## 割り振り(20万版の5倍): セラと剣と盾 10万 / ビットタラン 30万 / 舞台 45万 / 効果 15万。
## 動き、技、当たり、数値、カメラ、塗りの計算、描く回数の減らし方は、全部20万版(works_battle.gd)のまま。


func _dress_player_rig() -> void:
    rig.set_meta("sera_fixed_loadout", LOADOUT)
    rig.ready.connect(func() -> void: preload("res://works_gate/works_million_player_look.gd").dress(rig, self), CONNECT_ONE_SHOT)


func _new_boss_skin() -> RefCounted:
    _skin = preload("res://works_gate/works_million_boss_skin.gd").new()
    return _skin


func _new_hit_burst() -> Node3D:
    return preload("res://works_gate/works_million_hit_burst.gd").new()


func _new_ground_fx() -> Node3D:
    return preload("res://works_gate/works_million_ground_fx.gd").new()


func _make_battle_stage() -> Node3D:
    _works = preload("res://works_gate/works_million_stage.gd").make(self)
    return _works


func _new_shadow() -> MultiMeshInstance3D:
    return preload("res://works_gate/works_million_shadow.gd").new()


func _dress_railgun() -> void:
    preload("res://works_gate/works_million_railgun_look.gd").dress(bittaran_railgun)


## 割れた板。同じ6角の輪郭のまま、縁に厚みと欠けを付ける(12 → 96三角形)
func _wreck_shard() -> SurfaceTool:
    var kit := SurfaceTool.new()
    kit.begin(Mesh.PRIMITIVE_TRIANGLES)
    kit.set_smooth_group(-1)
    var rim := [Vector3(-0.95, 0.0, -0.30), Vector3(-0.20, 0.10, -0.62), Vector3(0.80, 0.0, -0.42), Vector3(1.0, -0.08, 0.20), Vector3(0.15, 0.06, 0.58), Vector3(-0.70, -0.04, 0.36)]
    var edge: Array[Vector3] = []
    for i in 6:
        for k in 2:
            var p: Vector3 = (rim[i] as Vector3).lerp(rim[(i + 1) % 6], k * 0.5)
            edge.append(p * (1.0 if k == 0 else 0.93 + 0.05 * float(i % 3)))
    for side: float in [1.0, -1.0]:
        var tip := Vector3(0.05, 0.22 * side, -0.02)
        for i in 12:
            var j := (i + 1) % 12
            var a := edge[i]
            var b := edge[j]
            var mid_a := a.lerp(tip, 0.16) + Vector3(0.0, 0.055 * side, 0.0)
            var mid_b := b.lerp(tip, 0.16) + Vector3(0.0, 0.055 * side, 0.0)
            var in_a := a.lerp(tip, 0.62) + Vector3(0.0, 0.035 * side, 0.0)
            var in_b := b.lerp(tip, 0.62) + Vector3(0.0, 0.035 * side, 0.0)
            for t: Array in [[a, b, mid_b], [a, mid_b, mid_a], [mid_a, mid_b, in_b if i % 2 == 0 else in_a], [in_a, in_b, tip]]:
                for k: int in ([0, 1, 2] if side < 0.0 else [0, 2, 1]):
                    kit.add_vertex(t[k])
            for t: Array in [[mid_a, in_b, in_a] if i % 2 == 0 else [mid_b, in_b, in_a]]:
                for k: int in ([0, 1, 2] if side < 0.0 else [0, 2, 1]):
                    kit.add_vertex(t[k])
    return kit

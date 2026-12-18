extends RefCounted
## SERA 13 R4. Drive only the six B08 plates after SERA's modular loader has
## flattened them to the back socket. The GLB scene itself uses its own pivots.
const CENTERS := [
    Vector3(0.20475,-0.02508675,0.08931049),
    Vector3(0.23205,-0.34200675,0.09942974),
    Vector3(0.30485,-0.60054675,0.15504524),
]
const OPEN := Vector3(21,13,-8)
var plates := {}
var deployment := 0.0
var target := 0.0

func advance(active: bool, delta: float) -> void:
    target = 1.0 if active else 0.0
    var next := move_toward(deployment, target, maxf(delta, 0.0) / 0.24)
    if not is_equal_approx(next, deployment):
        deployment = next
        set_open(deployment)

func reset() -> void:
    target = 0.0
    deployment = 0.0
    set_open(0.0)

func bind(booster_pieces: Array) -> bool:
    plates.clear()
    for part in booster_pieces:
        if not part is MeshInstance3D:
            continue
        var label := str(part.get_meta("sera_paint_region_id",""))
        if label.begins_with("booster__Chest__S13_"):
            plates[label.trim_prefix("booster__Chest__S13_")] = part
    for side in ["L","R"]:
        for key in ["A","B","C"]:
            if not plates.has(key+"_"+side):
                plates.clear()
                return false
    set_open(0.0)
    return true

func set_open(weight: float) -> void:
    set_angles(OPEN * clampf(weight,0.0,1.0))

func set_angles(degrees: Vector3) -> void:
    var a := degrees.clamp(Vector3(0,-12,-32),Vector3(40,38,28))
    for side in ["L","R"]:
        var sg := -1.0 if side=="L" else 1.0
        var axis := Vector3(-1.0,0.0,sg).normalized()
        var chain := Transform3D.IDENTITY
        for i in range(3):
            var c: Vector3 = CENTERS[i] * Vector3(sg,1,1)
            var rot := Basis(axis,deg_to_rad(a[i]))
            chain *= Transform3D(rot,c-rot*c)
            var part := plates.get(["A","B","C"][i]+"_"+side) as MeshInstance3D
            if is_instance_valid(part):
                part.transform=chain

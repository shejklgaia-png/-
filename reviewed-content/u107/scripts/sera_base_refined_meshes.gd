extends RefCounted
## Registry of the single-mesh castings used by the BASE refinement of
## 2026-12-24. Shapes are authored in the two builder files; every kind is
## built once, shared by all instances and stored in the static bake cache.
const StaticBake = preload("res://scripts/sera_static_bake.gd")
const Sculpt = preload("res://scripts/sera_base_sculpt.gd")
const Facilities = preload("res://scripts/sera_base_refined_facilities.gd")
const Yard = preload("res://scripts/sera_base_refined_yard.gd")
const SOURCES: Array = ["res://scripts/sera_base_sculpt.gd",
    "res://scripts/sera_base_refined_meshes.gd",
    "res://scripts/sera_base_refined_facilities.gd",
    "res://scripts/sera_base_refined_yard.gd"]

static var _cache: Dictionary = {}


# Albedo multiplier matching the vertex paint scale in the builder.
static func paint_tint() -> Color:
    return Color(Sculpt.GAIN, Sculpt.GAIN, Sculpt.GAIN).linear_to_srgb()


static func make(kind: String) -> ArrayMesh:
    if _cache.has(kind):
        return _cache[kind] as ArrayMesh
    var path := StaticBake.cache_path("poly" + kind.replace("_", "-"),
        SOURCES + ["res://scripts/sera_base_architecture.gd"], kind, ".res")
    var baked := StaticBake.load_mesh(path)
    if baked != null:
        _cache[kind] = baked
        return baked
    var b := Sculpt.new()
    b.neutral_gain = 1.28
    if not Facilities.build(b, kind):
        var small: bool = kind.begins_with("rf_y_") or kind.begins_with("rf_s_") or kind.begins_with("rf_heap_")
        b.neutral_gain = 1.0
        b.accent_gain = 0.80 if small else 1.0
        if not Yard.build(b, kind):
            push_error("Unknown refined BASE shape: " + kind)
            return null
    var mesh: ArrayMesh = b.finish()
    _cache[kind] = mesh
    StaticBake.save_mesh(path, mesh)
    return mesh

extends "res://scripts/sera_base_sculpt.gd"
## Casting builder for the full-size facility worksites. Same solids as the
## BASE builder; own palette (the worksites are seen from 40m in daylight,
## not from the BASE overview), self-lit paints and a walkable footprint.
const PALETTE := {
    # quiet field behind the machines
    "wall": "#2b3a47", "wall_hi": "#3c4d5b", "dark": "#1f2a34", "void": "#0f161d", "rubber": "#20262c",
    # machine shells
    "hull_lo": "#4d5d6b", "hull": "#7a8b98", "hull_hi": "#a2b0b9", "bone": "#d3dbda", "steel": "#8f9ba3",
    # work deck
    "plate": "#46535f", "plate_b": "#4f5d69", "plate_c": "#3f4b56", "groove": "#232d36", "mark": "#a9b4b8",
    # accents
    "joint": "#a08a5c", "mast": "#b39a5e", "crane": "#857650", "gold_dim": "#655f50", "caution": "#ab9660",
    "blue": "#566874", "blue_hi": "#7f909a", "rust": "#5c6268", "brick": "#70757a", "stone": "#a6a9a8",
    "stone_lo": "#7f858a", "olive": "#717c84",
    # names used by shared BASE part builders
    "armor": "#7a8b98", "armor_light": "#a2b0b9", "slate": "#4d5d6b", "edge": "#8f9ba3", "trim": "#33414d",
    "gold": "#a08a5c", "white": "#d3dbda", "crate": "#6d7c89",
}
const LAMPS := {
    "cyan_lamp": "#8fe6ff", "white_lamp": "#f2fcff", "amber_lamp": "#ffc880", "melt_lamp": "#ffb049",
    "glow_hi": "#8a7449", "glow_lo": "#5a5344",
    "red_lamp": "#ff6a4a",
}
static var _paints: Dictionary = {}


static func paint_of(tint: String) -> Color:
    if not _paints.has(tint):
        # Display colour, not linear: the worksite shaders grade paint in the
        # Compatibility renderer's display space (see sera_armor_cel).
        _paints[tint] = Color(str(LAMPS[tint] if LAMPS.has(tint) else PALETTE.get(tint, "#ff00ff")))
    return _paints[tint]


func _paint(tint: String, tone: float, normal: Vector3) -> Color:
    var c: Color = paint_of(tint)
    if LAMPS.has(tint):
        # Alpha 0 selects the self-lit branch of sera_worksite_paint.
        return Color(clampf(c.r * tone, 0, 1), clampf(c.g * tone, 0, 1), clampf(c.b * tone, 0, 1), 0.0)
    var light: float = 1.0 if spinning else (0.92 + 0.22 * maxf(normal.y, 0.0)
        - 0.30 * maxf(-normal.y, 0.0) + 0.06 * maxf(normal.z, 0.0)
        - 0.16 * maxf(normal.x, 0.0) - 0.02 * maxf(-normal.x, 0.0))
    var k: float = tone * light / GAIN
    return Color(clampf(c.r * k, 0.0, 1.0), clampf(c.g * k, 0.0, 1.0), clampf(c.b * k, 0.0, 1.0), 1.0)


# Plan rectangles touched below head height, for CRATE's route planner. A
# merged casting has one large AABB, which would close open floor.
func footprint(cell: float = 0.25, head: float = 2.30) -> Array:
    var filled: Dictionary = {}
    var whole := AABB(_points[0], Vector3.ZERO)
    for p in _points:
        whole = whole.expand(p)
    if whole.size.x <= 2.4 and whole.size.z <= 2.4:
        # Compact bodies keep their exact plan (the dock is planned to 0.1m).
        return [whole]
    for i in range(0, _points.size(), 3):
        var box := AABB(_points[i], Vector3.ZERO).expand(_points[i + 1]).expand(_points[i + 2])
        if box.end.y <= 0.075 or box.position.y >= head:
            continue
        for x in range(floori(box.position.x / cell), floori((box.end.x - 0.001) / cell) + 1):
            for z in range(floori(box.position.z / cell), floori((box.end.z - 0.001) / cell) + 1):
                filled[Vector2i(x, z)] = true
    var result: Array = []
    var keys: Array = filled.keys()
    keys.sort_custom(func(a, b): return a.y < b.y if a.y != b.y else a.x < b.x)
    for key in keys:
        if not filled.has(key):
            continue
        var wide: int = 1
        while filled.has(Vector2i(key.x + wide, key.y)):
            wide += 1
        var deep: int = 1
        while true:
            var solid := true
            for x in range(wide):
                if not filled.has(Vector2i(key.x + x, key.y + deep)):
                    solid = false
                    break
            if not solid:
                break
            deep += 1
        for z in range(deep):
            for x in range(wide):
                filled.erase(Vector2i(key.x + x, key.y + z))
        result.append(AABB(Vector3(key.x, 0, key.y) * cell, Vector3(wide * cell, head, deep * cell)))
    return result


func finish() -> ArrayMesh:
    var mesh: ArrayMesh = super.finish()
    mesh.set_meta("nav_boxes", footprint())
    return mesh


# Upright stencil digits on the local XY plane, facing +Z.
func digits(at: Vector3, height: float, text: String, tint: String, tone: float = 1.0) -> void:
    var w: float = height * 0.52
    var t: float = height * 0.15
    var pitch: float = w + height * 0.20
    var x0: float = -pitch * float(text.length() - 1) * 0.5
    # segments: top, upper right, lower right, bottom, lower left, upper left, middle
    var on := {"0": [0, 1, 2, 3, 4, 5], "1": [1, 2], "2": [0, 1, 6, 4, 3], "3": [0, 1, 6, 2, 3]}
    for i in range(text.length()):
        var c := at + Vector3(x0 + pitch * float(i), 0, 0)
        for s in on[text[i]]:
            match int(s):
                0: decal(c + Vector3(0, (height - t) * 0.5, 0), Vector2(w, t), tint, tone)
                1: decal(c + Vector3((w - t) * 0.5, height * 0.25, 0), Vector2(t, height * 0.5), tint, tone)
                2: decal(c + Vector3((w - t) * 0.5, -height * 0.25, 0), Vector2(t, height * 0.5), tint, tone)
                3: decal(c + Vector3(0, -(height - t) * 0.5, 0), Vector2(w, t), tint, tone)
                4: decal(c + Vector3(-(w - t) * 0.5, -height * 0.25, 0), Vector2(t, height * 0.5), tint, tone)
                5: decal(c + Vector3(-(w - t) * 0.5, height * 0.25, 0), Vector2(t, height * 0.5), tint, tone)
                6: decal(c, Vector2(w, t), tint, tone)


# Work deck: one slab, broad plates, painted border. No outline inside.
func deck(center: Vector2, span: Vector2, cols: int, rows: int, drop: float, seed_value: int) -> void:
    var c := Vector3(center.x, 0, center.y)
    box(c + Vector3(0, -drop * 0.5 - 0.02, 0), Vector3(span.x - 0.6, drop, span.y - 0.6), "groove", 0.0, 0.0, "groove")
    var inner: Vector2 = span - Vector2(1.3, 1.3)
    var pitch := Vector2(inner.x / float(cols), inner.y / float(rows))
    for row in range(rows):
        for col in range(cols):
            var at := c + Vector3(-inner.x * 0.5 + pitch.x * (float(col) + 0.5), 0.0, -inner.y * 0.5 + pitch.y * (float(row) + 0.5))
            var pick: int = posmod(row * 7 + col * 5 + seed_value * 3 + (row * col) % 3, 5)
            var tint: String = ["plate", "plate_b", "plate", "plate_c", "plate_b"][pick]
            face(_plate(at, pitch - Vector2(0.14, 0.14), 0.22), Vector3.UP, tint)
    # Raised kerb: light line that states the edge of the work level.
    for s in [-1.0, 1.0]:
        box(c + Vector3(s * (span.x * 0.5 - 0.25), -drop * 0.5 + 0.01, 0), Vector3(0.50, drop + 0.02, span.y), "hull_lo", 0.0, 0.0, "hull")
        box(c + Vector3(0, -drop * 0.5 + 0.01, s * (span.y * 0.5 - 0.25)), Vector3(span.x - 1.0, drop + 0.02, 0.50), "hull_lo", 0.0, 0.0, "hull")


static func _plate(at: Vector3, size: Vector2, cut: float) -> Array:
    var x: float = size.x * 0.5
    var z: float = size.y * 0.5
    return [at + Vector3(-x + cut, 0, z), at + Vector3(x - cut, 0, z), at + Vector3(x, 0, z - cut), at + Vector3(x, 0, -z + cut),
        at + Vector3(x - cut, 0, -z), at + Vector3(-x + cut, 0, -z), at + Vector3(-x, 0, -z + cut), at + Vector3(-x, 0, z - cut)]


# Flat paint on the deck.
func stripe(a: Vector2, z: Vector2, width: float, tint: String, y: float = 0.012, tone: float = 1.0) -> void:
    var along: Vector2 = (z - a).normalized()
    var n := Vector2(-along.y, along.x) * width * 0.5
    face([Vector3(a.x + n.x, y, a.y + n.y), Vector3(z.x + n.x, y, z.y + n.y), Vector3(z.x - n.x, y, z.y - n.y),
        Vector3(a.x - n.x, y, a.y - n.y)], Vector3.UP, tint, tone)


# Chevron kerb on the deck surface, running along X.
func kerb(at: Vector3, width: float, depth: float, count: int) -> void:
    push(at, Vector3(-PI * 0.5, 0, 0))
    hazard(Vector3.ZERO, Vector2(width, depth), count, "caution", "dark")
    pop()

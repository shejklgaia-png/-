extends RefCounted
## Reference-style armored deck: panel seams, bolts, gutters, hazard routing,
## drainage grates and laid power cables. Low relief on filler plates is stamped into one mipmapped sheet.
const StaticBake = preload("res://scripts/sera_static_bake.gd")
const DeckLayout = preload("res://scripts/sera_base_deck_layout.gd")
# Runtime outdoor deck. The steel sheet repeats the original 27 x 27
# authored cells, including the wear, conduit clamps and painted lane.
# No equipment, moving cable, board or worksite is baked into this layer.
const CORNERS := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
const STEEL_SHEET := "res://assets/base/deck_steel.res"
const PAD_SHEET := "res://assets/base/deck_pads.res"
const STEEL_METERS := 81.0
const STEEL_GAIN := 2.4  ## 床を枠線の黒から離し、施設が床へ沈まないようにする
const SITE_ORDER := ["NEXUS", "LABO", "SCRAP_COLLECTOR", "SMELTER",
    "RECYCLER", "GENERATOR", "STORAGE", "BUILD_TERMINAL"]

static func _draw_sheet(parent: Node3D, label: String, path: String,
        vertices: PackedVector3Array, uv: PackedVector2Array, gain := 1.0) -> void:
    if vertices.is_empty():
        return
    var normals := PackedVector3Array()
    normals.resize(vertices.size())
    normals.fill(Vector3.UP)
    var indices := PackedInt32Array()
    for i in range(0,vertices.size(),4):
        indices.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_TEX_UV] = uv
    arrays[Mesh.ARRAY_INDEX] = indices
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    var draw := MeshInstance3D.new()
    draw.name = label
    draw.mesh = mesh
    var surface := ShaderMaterial.new()
    surface.shader = preload("res://shaders/sera_base_deck_lighting.gdshader")
    surface.set_shader_parameter("baked_sheet", load(path))
    surface.set_shader_parameter("use_baked_sheet", true)
    surface.set_shader_parameter("deck_gain", gain)
    draw.material_override = surface
    draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(draw)

static func draw_floor(parent: Node3D, sites: Array[Dictionary],
        radius: int, step: float) -> void:
    var vertices := PackedVector3Array()
    var uv := PackedVector2Array()
    for corner: Vector2 in CORNERS:
        var point := (corner - Vector2.ONE * 0.5) * 256.0
        vertices.append(Vector3(point.x, -0.04, point.y))
        uv.append(point / STEEL_METERS + Vector2.ONE * 0.5)
    _draw_sheet(parent, "GridPlateBatch_Ground", STEEL_SHEET, vertices, uv, STEEL_GAIN)

    # Reserve the exact same footprint as the placement editor. Clipped
    # pieces retain the UVs of the entire pad, without duplicating drains.
    var bounds := {}
    for site in sites:
        var span: Vector2 = site["minimum"]
        var center: Vector2 = site["at"]
        bounds[site["id"]] = Rect2(center - span * 0.5, span)
    vertices.clear()
    uv.clear()
    for piece in DeckLayout.site_panels(radius, step, sites):
        var key: String = piece["site"]
        var slot := maxi(0, SITE_ORDER.find(key))
        var rect: Rect2 = bounds[key]
        var center: Vector2 = piece["center"]
        var span: Vector2 = piece["size"]
        for corner: Vector2 in CORNERS:
            var point := center + (corner - Vector2.ONE * 0.5) * span
            var fraction := (point - rect.position) / rect.size
            var cell := Vector2(slot % 4, floori(slot / 4.0))
            vertices.append(Vector3(point.x, -0.03, point.y))
            uv.append((cell * 256.0 + Vector2.ONE * 4.0 + fraction * 248.0) / Vector2(1024,512))
    _draw_sheet(parent, "GridPlateBatch_Sites", PAD_SHEET, vertices, uv)

# Source layout and detail builders below are retained for baking sheets.
const PALETTE = {
    # Detail must support silhouette separation; bright blue-gray seams are distracting.
    "seam": "#11171b", "edge": "#40474a", "bolt": "#596267",
    "grate": "#0b1114", "grille": "#353c40", "caution": "#d7a951",
    "cable": "#0f171b", "pipe": "#60594a", "mark": "#67614b",
    "site_edge": "#555751"
}
const DETAIL_RADIUS: int = 13
const PANEL_STEP: float = 3.0

static func _put(groups: Dictionary, feature: String, at: Vector3,
        size: Vector3, tint: String, yaw: float = 0.0) -> void:
    var key: String = feature + "|" + tint
    if not groups.has(key):
        groups[key] = []
    (groups[key] as Array).append(Transform3D(
        Basis(Vector3.UP, yaw).scaled_local(size), at))

static func _line(groups: Dictionary, feature: String, a: Vector3,
        b: Vector3, width: float, color: String) -> void:
    var direction: Vector3 = b - a
    if direction.length_squared() < 0.000001:
        return
    var basis := Basis(Quaternion(Vector3.UP, direction.normalized()))
    # Use the same unit cube as the other meshes; local Y is the segment axis.
    basis = basis.scaled_local(Vector3(width, direction.length(), width))
    var key: String = feature + "|" + color
    if not groups.has(key):
        groups[key] = []
    (groups[key] as Array).append(Transform3D(basis, (a + b) * 0.5))

# Each cell has a 6 px gutter. The six long plate formats each use seven
# wear styles. Short fillers only have two seam tones and corner fasteners.
const TILE := 128
const BORDER := 6
const INNER := TILE - 2 * BORDER
const FORMATS := [Vector2(3,3), Vector2(3,6), Vector2(6,3),
    Vector2(6,6), Vector2(3,9), Vector2(9,3)]
const RELIEF_PATH := "res://assets/base/deck_relief.res"
const REGION_METERS := 42.0
const STEEL := [Color("#1e2326"), Color("#252729"), Color("#292b2a"),
    Color("#27292c"), Color("#21262a"), Color("#302c29")]

static func stamp_uv(size: Vector2, center: Vector2, style: int) -> Vector2:
    var wear: int = posmod(style, 7)
    var radius: float = DETAIL_RADIUS * PANEL_STEP + 5.0
    # Cell 63 keeps only the beveled perimeter on distant or narrow panels.
    var cell := 63
    if maxf(absf(center.x),absf(center.y)) <= radius and minf(size.x,size.y) >= 0.65:
        if minf(size.x,size.y) < 2.8:
            var strip := 0 if maxf(size.x,size.y) < 2.2 else (1 if size.y > size.x else 2)
            cell = 48 + strip * 2 + (0 if wear < 2 else 1)
        else:
            var row := FORMATS.find((size + Vector2.ONE * DeckLayout.GAP).snapped(Vector2(3,3)))
            cell = maxi(0,row) * 8 + wear
    return (Vector2(cell % 8, floori(cell / 8.0)) * TILE + Vector2.ONE * BORDER) / (TILE * 8.0)

# Worker-side value data only. Give each region its own indexed surface so
# Godot can cull it by its exact bounds, including plates spanning a boundary.
# UV is the original six steel crops, UV2 selects low relief on the sheet.
static func prepare(panels: Array[Dictionary], crop: bool, linear: bool,
        bounds: Rect2) -> Dictionary:
    var regions: Dictionary = {}
    var pads: Array = []
    for panel in panels:
        var at: Vector2 = panel["center"]
        var size: Vector2 = panel["size"]
        if not str(panel["site"]).is_empty():
            pads.append(Transform3D(Basis.IDENTITY.scaled_local(Vector3(size.x,0.30,size.y)),
                Vector3(at.x,-0.18,at.y)))
            continue
        if bounds.has_area() and not bounds.intersects(Rect2(at - size * 0.5, size)):
            continue
        var key := Vector2i((at / REGION_METERS).round())
        if not regions.has(key):
            regions[key] = []
        regions[key].append(panel)
    var chunks: Dictionary = {}
    for key in regions:
        var group: Array = regions[key]
        chunks[key] = _region_arrays(group, crop, linear)
    return {"panels": panels, "pads": pads, "chunks": chunks}

static func _region_arrays(group: Array, crop: bool, linear: bool) -> Array:
    var vertices := PackedVector3Array()
    var normals := PackedVector3Array()
    var steel_uv := PackedVector2Array()
    var relief_uv := PackedVector2Array()
    var colors := PackedColorArray()
    var indices := PackedInt32Array()
    var count: int = group.size() * 4
    vertices.resize(count)
    normals.resize(count)
    normals.fill(Vector3.UP)
    steel_uv.resize(count)
    relief_uv.resize(count)
    colors.resize(count)
    indices.resize(group.size() * 6)
    for i in range(group.size()):
        var panel: Dictionary = group[i]
        var at: Vector2 = panel["center"]
        var span: Vector2 = panel["size"]
        var k: int = panel["tint"]
        var tint: Color = STEEL[k]
        if linear:
            tint = tint.srgb_to_linear()
        tint *= Color(0.98,0.98,0.98)
        var offset := Vector2(0.17 * (k % 3),0.21 * floorf(k / 3.0)) if crop else Vector2.ZERO
        var scale_uv := Vector2(0.93 + 0.07 * (k % 3),0.96 + 0.06 * floorf(k / 3.0)) if crop else Vector2.ONE
        var stamp := stamp_uv(span, at, int(panel["style"]))
        var first := 4 * i
        for j in range(4):
            var corner: Vector2 = CORNERS[j]
            var point := at + (corner - Vector2.ONE * 0.5) * span
            vertices[first+j] = Vector3(point.x,-0.03,point.y)
            colors[first+j] = tint
            steel_uv[first+j] = offset + corner * scale_uv
            relief_uv[first+j] = stamp + corner * (float(INNER) / (TILE * 8.0))
        indices[6*i] = first
        indices[6*i+1] = first + 1
        indices[6*i+2] = first + 2
        indices[6*i+3] = first
        indices[6*i+4] = first + 2
        indices[6*i+5] = first + 3
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_COLOR] = colors
    arrays[Mesh.ARRAY_TEX_UV] = steel_uv
    arrays[Mesh.ARRAY_TEX_UV2] = relief_uv
    arrays[Mesh.ARRAY_INDEX] = indices
    return arrays

static func decorate(floor: Node3D, panels: Array[Dictionary], budget: Variant = null) -> void:
    var root := Node3D.new()
    root.name = "DeckDetailGeometry"
    floor.add_child(root)
    var groups: Dictionary = {}
    # One source of truth: follow each actual panel outline rather than
    # drawing ghost seams on the old uniform 3m lattice.
    for panel in panels:
        if str(panel["site"]).is_empty():
            continue
        if budget != null:
            await budget.checkpoint("worksite detail")
        var center: Vector2 = panel["center"]
        var size: Vector2 = panel["size"]
        # Exact site cuts can leave narrow steel strips. Do not put bolts or
        # decorative seams outside those strips or across adjacent panels.
        if minf(size.x,size.y)<0.65:
            continue
        var cx: float = center.x
        var cz: float = center.y
        var edge_x: float = size.x * 0.5 - 0.085
        var edge_z: float = size.y * 0.5 - 0.085
        for side in [-1.0, 1.0]:
            _put(groups, "PanelSeams",
                Vector3(cx + side * edge_x, -0.016, cz),
                Vector3(0.026, 0.023, maxf(0.45, size.y - 0.20)), "site_edge")
            _put(groups, "PanelSeams",
                Vector3(cx, -0.014, cz + side * edge_z),
                Vector3(maxf(0.45, size.x - 0.20), 0.023, 0.026), "site_edge")
            for corner in [-1.0, 1.0]:
                _put(groups, "DeckBolts",
                    Vector3(cx + side * (edge_x - 0.12), 0.008,
                        cz + corner * (edge_z - 0.12)),
                    Vector3(0.095, 0.045, 0.095), "bolt")
        # Large one-piece foundations remain a single uninterrupted
        # steel slab. Maintenance drains sit at their margins only, not
        # through equipment, hatches, doorways or CRATE routes.
        for side in [-1.0, 1.0]:
            var drain_x: float = cx + side * (edge_x - 0.34)
            _put(groups, "DockEdgeDrain",
                Vector3(drain_x, -0.002, cz),
                Vector3(0.24, 0.041, 2.15), "grate")
            for slit in range(5):
                _put(groups, "DockVentSlits",
                    Vector3(drain_x, 0.029, cz - 0.83 + slit * 0.41),
                    Vector3(0.075, 0.022, 0.19), "grille")
            for end in [-1.0, 1.0]:
                _put(groups, "DockAnchorShoes",
                    Vector3(cx + side * (edge_x - 0.33), 0.017,
                        cz + end * (edge_z - 0.33)),
                    Vector3(0.34, 0.055, 0.29), "site_edge")
        # Additional perimeter fasteners emphasize a single steel slab.
        for ix in range(1, maxi(1, floori(size.x / 1.50))):
            var at_x: float = cx - size.x * 0.5 + float(ix) * 1.50
            for side in [-1.0, 1.0]:
                _put(groups, "FacilityPanelBolts",
                    Vector3(at_x, 0.009, cz + side * edge_z),
                    Vector3(0.105, 0.046, 0.105), "bolt")
        for iz in range(1, maxi(1, floori(size.y / 1.50))):
            var at_z: float = cz - size.y * 0.5 + float(iz) * 1.50
            for side in [-1.0, 1.0]:
                _put(groups, "FacilityPanelBolts",
                    Vector3(cx + side * edge_x, 0.009, at_z),
                    Vector3(0.105, 0.046, 0.105), "bolt")
    # Short, broken work-lane fragments instead of a complete rectangular
    # plaza outline. Vary the rhythm and position slightly: the middle is
    # informal transit space, not a giant perfectly empty fenced courtyard.
    for i in range(-15, 16):
        var p: float = float(i) * 1.05
        if posmod(i * 7 + 3, 6) in [0, 2, 4]:
            _put(groups, "CautionStripes",
                Vector3(-4.75 + sin(float(i) * 0.37) * 0.24, 0.020, p),
                Vector3(0.12, 0.028, 0.53), "caution", -0.09)
        if posmod(i * 3 + 5, 7) in [0, 2, 3, 5]:
            _put(groups, "CautionStripes",
                Vector3(4.85 + cos(float(i) * 0.41) * 0.31, 0.020, p + 0.33),
                Vector3(0.12, 0.028, 0.52), "caution", 0.10)
    for i in range(17):
        var x: float = -17.0 + float(i) * 2.0
        # Omit most of the horizontal strokes so the path remains hinted,
        # with deliberate gaps rather than a continuous central square.
        if posmod(i * 5 + 1, 7) in [0, 2, 4] and (x < -5.0 or x > 12.0):
            _put(groups, "CautionStripes",
                Vector3(x, 0.022, 5.90 + sin(float(i)) * 0.23),
                Vector3(0.68, 0.025, 0.10), "caution", 0.08)
        if posmod(i * 7 + 3, 8) in [0, 1, 4, 6]:
            _put(groups, "CautionStripes",
                Vector3(x, 0.022, -7.70 + cos(float(i)) * 0.18),
                Vector3(0.64, 0.025, 0.10), "caution", -0.07)
    # Conduits follow the deck edges; keep the LABO and CRATE central lane clear.
    for side in [-1.0, 1.0]:
        var x: float = side * 10.20
        _line(groups, "PowerConduits", Vector3(x, 0.08, -18.0),
            Vector3(x, 0.08, 16.0), 0.105, "cable")
        _line(groups, "PowerConduits", Vector3(x + side * 0.20, 0.08, -18.0),
            Vector3(x + side * 0.20, 0.08, 16.0), 0.075, "pipe")
        for j in range(-9, 10):
            _put(groups, "ConduitClamps", Vector3(x + side * 0.10,
                0.086, float(j) * 1.72), Vector3(0.42, 0.09, 0.14), "bolt")
    # A small faded directional emblem, not a plaza-sized outline.
    # Place it on the free traffic deck between NEXUS and the lower LABO.
    for side in [-1.0, 1.0]:
        _line(groups, "DeckMarkings", Vector3(side * 0.16, 0.028, -2.40),
            Vector3(side * 0.69, 0.028, -1.90), 0.07, "mark")
        _line(groups, "DeckMarkings", Vector3(side * 0.69, 0.028, -1.90),
            Vector3(side * 0.16, 0.028, -1.34), 0.07, "mark")
    for key_variant in groups.keys():
        var key: String = str(key_variant)
        var fields: PackedStringArray = key.split("|")
        var poses: Array = groups[key]
        var mesh := BoxMesh.new()
        mesh.size = Vector3.ONE
        var multi := MultiMesh.new()
        multi.transform_format = MultiMesh.TRANSFORM_3D
        multi.mesh = mesh
        if budget != null:
            await budget.checkpoint("floor detail batch")
        multi.instance_count = poses.size()
        StaticBake.fill_static_transforms(multi, poses)
        var material := StandardMaterial3D.new()
        material.albedo_color = Color(PALETTE[fields[1]])
        material.metallic = 0.25
        material.roughness = 0.83
        var draw := MultiMeshInstance3D.new()
        draw.name = fields[0] + "_" + fields[1]
        draw.multimesh = multi
        draw.material_override = material
        draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        root.add_child(draw)

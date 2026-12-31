extends RefCounted
## The scrap eater has 112 painted parts on 79 joints. Drawn one by one they cost
## a call each, three times over: picture, shadow and outline. Here they are four
## meshes, and the vertex shader puts every part on its joint. The parts stay in
## the tree as empty boxes with their own paint, so wear, hits and the fight still
## speak to them by name.
const TABLE := """uniform vec4 joint[72];
void to_joint(inout vec3 at, inout vec3 way, vec2 tag) {
    int row = int(tag.y + 0.5) * 3;
    vec4 a = joint[row], b = joint[row + 1], c = joint[row + 2], v = vec4(at, 1.0);
    at = vec3(dot(a, v), dot(b, v), dot(c, v));
    way = vec3(dot(a.xyz, way), dot(b.xyz, way), dot(c.xyz, way));
}
"""
const IDS := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
uniform int mesh_id_base = 1;
uniform bool use_part_ids = true;
uniform float player_tag = 0.0;
uniform int role_code = 1;
varying flat vec3 encoded_id;
%s
void vertex() {
    vec3 way = vec3(0.0);
    to_joint(VERTEX, way, UV2);
    int index = ((mesh_id_base + (use_part_ids ? int(UV2.x + 0.5) : 0)) * 1733) %% 4096;
    encoded_id = vec3(float(index %% 64) / 63.0, float(role_code) / 8.0 + player_tag, float((index / 64) %% 64) / 63.0);
}
void fragment() { ALBEDO = encoded_id; }
"""
const SHADE := """shader_type spatial;
render_mode unshaded, cull_disabled;
%s
void vertex() { to_joint(VERTEX, NORMAL, UV2); }
void fragment() { ALBEDO = vec3(0.0); }
"""
const STATE := &"sera_wear_state"
static var _shaders: Dictionary = {}

var _groups: Array[Dictionary] = []
var _root: Node3D
var _stale := true


## The painted shader with its per-part numbers read from tables instead.
static func _welded(source: Shader) -> Shader:
    if _shaders.has(source): return _shaders[source]
    var code := source.code
    for swap: Array in [
            ["uniform vec4 sera_wear_state = vec4(1.0, 1.0, 0.0, 0.0022);", TABLE + "uniform vec4 part_state[64];\nuniform vec4 part_low[64];\nuniform vec4 part_high[64];\nvarying flat vec4 sera_wear_state;\nvarying flat float sera_struck;"],
            ["uniform vec3 sera_wear_min = vec3(0.0);", "varying flat vec3 sera_wear_min;"],
            ["uniform vec3 sera_wear_max = vec3(0.0);", "varying flat vec3 sera_wear_max;"],
            ["    sera_wear_normal = NORMAL;\n", """    sera_wear_normal = NORMAL;
    int part = int(UV2.x + 0.5);
    sera_wear_state = part_state[part];
    sera_wear_min = part_low[part].xyz;
    sera_wear_max = part_high[part].xyz;
    sera_struck = part_low[part].w;
    to_joint(VERTEX, NORMAL, UV2);
    UV2 = vec2(0.0); // the paint reads its own marks (panel grooves) from here
"""],
            ["    ALBEDO = clamp(shaded, vec3(0.0), vec3(1.0));", "    shaded = mix(shaded, vec3(0.88, 0.24, 0.06), 0.35 * sera_struck);\n    ALBEDO = clamp(shaded, vec3(0.0), vec3(1.0));"]]:
        if code.count(swap[0]) != 1:
            push_error("scrap eater: the paint has changed, no " + str(swap[0]).left(40))
            return null
        code = code.replace(swap[0], swap[1])
    var out := Shader.new()
    out.code = code
    _shaders[source] = out
    return out


func setup(root: Node3D) -> void:
    _root = root
    for key: String in ["ids", "shade"]:
        if _shaders.has(key): continue
        var made := Shader.new()
        made.code = (IDS if key == "ids" else SHADE) % TABLE
        _shaders[key] = made
    for node: MeshInstance3D in root.find_children("SE_Weld*", "MeshInstance3D", true, false):
        var g := {"node": node, "links": [], "parts": [], "boxes": [], "tints": []}
        for path: NodePath in node.get_meta("links"): g.links.append(root.get_node(path))
        for link in g.links: g.boxes.append(null)
        for path: NodePath in node.get_meta("parts"):
            var part := root.get_node(path) as MeshInstance3D
            var at: int = g.links.find(part.get_parent())
            g.parts.append(part)
            g.boxes[at] = part.mesh.get_aabb() if g.boxes[at] == null else (g.boxes[at] as AABB).merge(part.mesh.get_aabb())
            part.set_meta(&"rolling_surface", self) # told of every change of wear
        var paint := (g.parts[0] as MeshInstance3D).material_override.duplicate() as ShaderMaterial
        paint.shader = _welded(paint.shader)
        node.material_override = paint
        node.set_meta(&"sera_id_parts", g.parts.size())
        node.mesh.set_meta(&"sera_id_mesh", node.get_meta("ids"))
        g.ids = ShaderMaterial.new()
        g.ids.shader = _shaders.ids
        node.set_meta(&"sera_id_paint", g.ids)
        if node.has_meta("shade"):
            g.shade = ShaderMaterial.new()
            g.shade.shader = _shaders.shade
            var cast := MeshInstance3D.new()
            cast.name = "Shade"
            cast.mesh = node.get_meta("shade")
            cast.material_override = g.shade
            cast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
            cast.set_meta("sera_skip_common_id_outline", true)
            node.add_child(cast)
            g.cast = cast
        _groups.append(g)


func invalidate_wear() -> void:
    _stale = true


## After the joints are set: once a frame, for all three passes.
func pose() -> void:
    var home := _root.global_transform.affine_inverse()
    for g: Dictionary in _groups:
        var table := PackedVector4Array()
        var box: AABB
        for i in g.links.size():
            var link: Node3D = g.links[i]
            if not link.is_visible_in_tree():
                table.append_array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]) # nothing left of it
                continue
            var at := home * link.global_transform
            var b := at.basis
            table.append_array([Vector4(b.x.x, b.y.x, b.z.x, at.origin.x), Vector4(b.x.y, b.y.y, b.z.y, at.origin.y), Vector4(b.x.z, b.y.z, b.z.z, at.origin.z)])
            box = at * (g.boxes[i] as AABB) if box.size == Vector3.ZERO else box.merge(at * (g.boxes[i] as AABB))
        table.resize(72)
        var node: MeshInstance3D = g.node
        node.custom_aabb = box
        (node.material_override as ShaderMaterial).set_shader_parameter("joint", table)
        g.ids.set_shader_parameter("joint", table)
        if g.has("cast"):
            g.cast.custom_aabb = box
            g.shade.set_shader_parameter("joint", table)
        var struck := false
        for part: MeshInstance3D in g.parts:
            if part.material_overlay != null: struck = true
        if _stale or struck != g.get("struck", false): _paint(g)
        g.struck = struck
    _stale = false


func _paint(g: Dictionary) -> void:
    var state := PackedVector4Array()
    var low := PackedVector4Array()
    var high := PackedVector4Array()
    for part: MeshInstance3D in g.parts:
        var own := part.material_override as ShaderMaterial
        var box := part.mesh.get_aabb()
        state.append(own.get_shader_parameter(STATE))
        low.append(Vector4(box.position.x, box.position.y, box.position.z, 1.0 if part.material_overlay != null else 0.0))
        high.append(Vector4(box.end.x, box.end.y, box.end.z, 0.0))
    var paint := (g.node as MeshInstance3D).material_override as ShaderMaterial
    paint.set_shader_parameter("part_state", state)
    paint.set_shader_parameter("part_low", low)
    paint.set_shader_parameter("part_high", high)

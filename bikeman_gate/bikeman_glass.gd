extends RefCounted
## このボスだけの塗り。装甲は分割線の溝つき、材質名が「_glass」で終わる面は前後の窓。共通の塗りより先に付ける。
const GLASS := preload("res://bikeman_gate/bikeman_glass.gdshader")
const PAINT := preload("res://bikeman_gate/bikeman_paint.gdshader")
const LINES := "res://bikeman_gate/BIKEMAN_LINES.png"
static var _lines: Texture2D


static func dress(mesh: MeshInstance3D) -> void:
    for i in mesh.mesh.get_surface_count():
        var plain := mesh.mesh.surface_get_material(i) as StandardMaterial3D
        if plain == null:
            continue
        var glass := plain.resource_name.ends_with("_glass")
        if not glass and lines() == null:
            continue # 溝の絵が無い時は共通の塗りのまま
        var paint := ShaderMaterial.new()
        paint.shader = GLASS if glass else PAINT
        paint.resource_name = plain.resource_name
        paint.set_shader_parameter("source_texture", plain.albedo_texture)
        if not glass:
            paint.set_shader_parameter("groove_texture", lines())
        mesh.set_surface_override_material(i, paint)


static func lines() -> Texture2D:
    if _lines == null:
        if FileAccess.file_exists(LINES):
            var image := Image.new()
            if image.load_png_from_buffer(FileAccess.get_file_as_bytes(LINES)) == OK:
                image.generate_mipmaps()
                _lines = ImageTexture.create_from_image(image)
        if _lines == null and ResourceLoader.exists(LINES, "Texture2D"):
            _lines = ResourceLoader.load(LINES, "Texture2D") as Texture2D
    return _lines

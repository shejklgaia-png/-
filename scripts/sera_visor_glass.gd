extends RefCounted
## 透けるバイザーの材質。GLB の材質名が「_glass」で終わる部品だけに使う。

const SHADER := preload("res://shaders/sera_visor_glass.gdshader")
static var _made: Dictionary = {}


static func dress(source: Material) -> Material:
    var plain := source as StandardMaterial3D
    if plain == null or not plain.resource_name.ends_with("_glass"):
        return source
    if not _made.has(plain):
        var glass := ShaderMaterial.new()
        glass.shader = SHADER
        glass.resource_name = plain.resource_name
        glass.set_shader_parameter("source_texture", plain.albedo_texture)
        _made[plain] = glass
    return _made[plain]


## 塗装画面では、ガラスを1つの区分「アクセント」として塗る。
static func is_glass(mat: Material) -> bool:
    var made := mat as ShaderMaterial
    return made != null and made.shader == SHADER

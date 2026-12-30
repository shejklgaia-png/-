extends RefCounted
## 奥行きのあるガラス。GLB の材質名の終わりが「_deepgem」(宝石)「_deepdome」(黒い丸いガラス)「_deeplamp」(奥で光る灯り)の部品だけに使う。使う側は sera_visor_depth.gd の dress を通す。
## どれも不透明な1枚の面の中に奥行きを描くので、半透明の重ね描きは増えない。

const KINDS := {
    "_deepgem": preload("res://shaders/sera_deep_gem.gdshader"),
    "_deepdome": preload("res://shaders/sera_deep_dome.gdshader"),
    "_deeplamp": preload("res://shaders/sera_deep_lamp.gdshader"),
}
static var _made: Dictionary = {}


static func dress(source: Material) -> Material:
    var plain := source as StandardMaterial3D
    if plain == null:
        return source
    for tail: String in KINDS:
        if plain.resource_name.ends_with(tail):
            if not _made.has(plain):
                var glass := ShaderMaterial.new()
                glass.shader = KINDS[tail]
                glass.resource_name = plain.resource_name
                glass.set_shader_parameter("tint", plain.albedo_color)
                if plain.albedo_texture != null:
                    glass.set_shader_parameter("source_texture", plain.albedo_texture)
                _made[plain] = glass
            return _made[plain]
    return source


## この仕組みで作ったガラスか。
static func is_glass(shader: Shader) -> bool:
    return KINDS.values().has(shader)


## 塗装の区分。宝石はキーカラー、黒い丸いガラスはフレーム、灯りはアクセント。
static func zone(shader: Shader) -> String:
    return {KINDS["_deepgem"]: "key", KINDS["_deepdome"]: "frame"}.get(shader, "accent")

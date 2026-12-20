## The same scenery node stays mounted for the film, lesson, retry and coda.
## Lighting, atmosphere, actor shadows, physical boundaries and HUD belong to
## the director/game. The stage itself never processes a frame.
extends Node3D

const Mill=preload("res://opening/cinema/foundry/foundry.gd")
const FINISH := preload("res://opening/environment/yard_finish.gdshader")
const PAD := preload("res://opening/environment/yard_pad.gdshader")
const WEAR := preload("res://shaders/sera_surface_wear.gdshaderinc")
const WEAR_MARKER := '#include "res://shaders/sera_surface_wear.gdshaderinc"'
const FLOOR_Y := -0.0335
const CENTRE := Vector3(0.0,FLOOR_Y,-5.0)
const RADIUS := 11.5

## The Compatibility renderer's global instance-variable bank is shared by all
## actors, including equipment. The stage already has one draw per sector. Keep
## the actual common wear code but store its four fixed values on each batch
## material, not in that bank. The source Shader and ShaderInclude are untouched.
static func _sector_shader(source: Shader) -> Shader:
    var result := Shader.new()
    var local_wear := WEAR.code.replace("instance uniform ", "uniform ")
    result.code = source.code.replace(WEAR_MARKER,local_wear)
    return result

func _ready() -> void:
    var finish := _sector_shader(FINISH)
    var pad := _sector_shader(PAD)
    for n in $Extractors.get_children():
        var piece := n as MeshInstance3D
        if piece == null: continue
        var mat := ShaderMaterial.new()
        mat.shader = pad if piece.name == &"Apron" else finish
        mat.set_shader_parameter("mill_patina",Mill.mask(piece.name==&"Apron"))
        var bb := piece.mesh.get_aabb()
        var seed := float(posmod(str(piece.get_meta("sera_wear_id")).hash(),997))*.137
        mat.set_shader_parameter("sera_wear_state",Vector4(1.,float(piece.get_meta("sera_wear_age")),seed,.025))
        mat.set_shader_parameter("sera_wear_material",0)
        mat.set_shader_parameter("sera_wear_min",bb.position)
        mat.set_shader_parameter("sera_wear_max",bb.end)
        if piece.name == &"Apron" and $Extractors.has_meta("yard_ground_occlusion"):
            mat.set_shader_parameter("yard_contact",$Extractors.get_meta("yard_ground_occlusion"))
        piece.material_override = mat

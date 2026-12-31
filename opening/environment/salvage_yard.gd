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
const Catalog := preload("res://scripts/sera_prototype_catalog.gd")
## High-model mode, film only: finer meshes on the same nodes, materials and
## draws. They hold what the film's own shots can show and nothing else, so the
## fight, whose camera goes anywhere, plays on the plain ones.
const FINE := {"Extractors":"res://opening/environment/yard_road_high.scn","Heaps":"res://opening/environment/yard_shell_high.scn"}
var _fine:Dictionary[MeshInstance3D,Array]={}
var _is_fine:=false

## The Compatibility renderer's global instance-variable bank is shared by all
## actors, including equipment. The stage already has one draw per sector. Keep
## the actual common wear code but store its four fixed values on each batch
## material, not in that bank. The source Shader and ShaderInclude are untouched.
static func _sector_shader(source: Shader) -> Shader:
    var result := Shader.new()
    var local_wear := WEAR.code.replace("instance uniform ", "uniform ")
    if source == FINISH:
        local_wear = SIGHT + local_wear.replace(WEAR_PLACE,WEAR_PLACE+SIGHT_TEST)
    result.code = source.code.replace(WEAR_MARKER,local_wear)
    return result

## The fight's camera swings out over the verges. Whole loose pieces standing
## between it and her, or it and the collector, are left out while they do. UV
## and UV2 of the loading yard hold the ball round the piece a corner is part of.
const WEAR_PLACE := "    sera_wear_position = VERTEX;\n"
const SIGHT := """
uniform float sight_open = 0.;
uniform vec3 sight_eye;
uniform vec3 sight_her;
uniform vec3 sight_it;
bool sight_barred(vec3 at, float ball, vec3 goal, float room) {
    vec3 way = goal-sight_eye;
    float t = clamp(dot(at-sight_eye,way)/dot(way,way),0.,.94);
    // Overhead pipes and girders are long; a heap's ground is wide but low and stays.
    float reach = at.y > 2.2 ? min(ball,16.) : min(ball,4.5);
    return distance(at,sight_eye+way*t) < reach*.85+.45+room*t;
}
"""
const SIGHT_TEST := """
    if (sight_open > .5) {
        vec3 piece = vec3(UV.x,UV2.x,UV.y);
        if (sight_barred(piece,UV2.y,sight_her,.9) || sight_barred(piece,UV2.y,sight_it,2.4)) VERTEX = vec3(0.,-9.,0.);
    }
"""

func open_sight(eye: Vector3, her: Vector3, it: Vector3) -> void:
    _show_fine(false)
    for mat in _verges:
        mat.set_shader_parameter("sight_eye",eye)
        mat.set_shader_parameter("sight_her",her)
        mat.set_shader_parameter("sight_it",it)
        mat.set_shader_parameter("sight_open",1.)

func close_sight() -> void:
    for mat in _verges:mat.set_shader_parameter("sight_open",0.)

## Two places share the one floor. The film searches and mends among the heaps
## (Heaps). The roof, the chase, the fight and everything after it play in the
## loading yard (Extractors): the haul road comes in from -Z, the containers
## stand at +Z. The loading yard is what a fight or a retry finds on its own.
var place:=&"loading"
var _floor:ShaderMaterial
var _verges:Array[ShaderMaterial]=[]

func _ready() -> void:
    var finish := _sector_shader(FINISH)
    var pad := _sector_shader(PAD)
    var slabs := $Heaps/Apron as MeshInstance3D
    $Heaps.remove_child(slabs)
    slabs.owner = null
    $Extractors.add_child(slabs)
    for n in $Extractors.get_children()+$Heaps.get_children():
        var piece := n as MeshInstance3D
        if piece == null: continue
        var mat := ShaderMaterial.new()
        mat.shader = pad if piece == slabs else finish
        mat.set_shader_parameter("mill_patina",Mill.mask(piece == slabs))
        var bb := piece.mesh.get_aabb()
        var seed := float(posmod(str(piece.get_meta("sera_wear_id")).hash(),997))*.137
        mat.set_shader_parameter("sera_wear_state",Vector4(1.,float(piece.get_meta("sera_wear_age")),seed,.025))
        mat.set_shader_parameter("sera_wear_material",0)
        mat.set_shader_parameter("sera_wear_min",bb.position)
        mat.set_shader_parameter("sera_wear_max",bb.end)
        if piece == slabs: _floor = mat
        elif piece.get_parent() == $Extractors and piece.name not in [&"ApronEdge",&"Skyline"]: _verges.append(mat)
        piece.material_override = mat
    if Catalog.high_models_only: _load_fine()
    _dress()

func _load_fine() -> void:
    for at:String in FINE:
        if not ResourceLoader.exists(FINE[at]): continue
        var yard := (load(FINE[at]) as PackedScene).instantiate()
        get_node(at).set_meta("yard_water",yard.get_meta("yard_water"))
        for n in yard.get_children():
            var piece := get_node_or_null(NodePath(at+"/"+n.name)) as MeshInstance3D
            if piece: _fine[piece] = [piece.mesh,(n as MeshInstance3D).mesh]
        yard.free()
    _show_fine(true)

func _show_fine(on:bool) -> void:
    if on == _is_fine: return
    _is_fine = on
    for piece in _fine: piece.mesh = _fine[piece][int(on)]

## The film calls this on every frame it draws; the fight never does.
func set_place(which:StringName) -> void:
    _show_fine(not _fine.is_empty())
    if which == place: return
    place = which
    _dress()

func _dress() -> void:
    var loading := place == &"loading"
    for piece in $Extractors.get_children():
        if piece.name != &"Apron": piece.visible = loading
    $Heaps.visible = not loading
    _floor.set_shader_parameter("loading_yard",1. if loading else 0.)
    _floor.set_shader_parameter("yard_contact",($Extractors if loading else $Heaps).get_meta("yard_ground_occlusion"))

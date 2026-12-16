extends RefCounted
## Temporary finish on the three existing Standard-A display pieces.
## No new item, geometry, UV edits, stats, saved paint or changes to shared materials.
## Call after equipment selection. The held, ground and combat views can share one rig.
const Styling = preload("res://scripts/sera_fullbody_material_preview.gd")
const Wear = preload("res://scripts/sera_surface_wear.gd")

const ORIGINAL := &"op_scrap_original"
const WEAR_META := [&"sera_wear_age", &"sera_wear_material", &"sera_wear_id",
        &"sera_wear_applied_state", &"sera_wear_applied_profile"]
const WEAR_PARAMS := [&"sera_wear_state", &"sera_wear_material", &"sera_wear_min", &"sera_wear_max"]

const FINISH := [Vector2(0.68, 0.58), Vector2(0.82, 0.31), Vector2(0.91, 0.06)]

# Standard.bbmodel reuses the name "Blade" three times; Godot uniquifies these
# on load. Identify the authored display pieces by their original BB offsets.
static func _index(piece: MeshInstance3D) -> int:
    if piece == null or piece.mesh == null or piece.name == &"Swordeffect":
        return -1
    if str(piece.get_meta("sera_equipment_set", "A")) != "A" or (
            bool(piece.get_meta("FX_NO_OUTLINE", false))):
        return -1
    var offsets := [0.0, 0.65, 1.04]
    for i in range(offsets.size()):
        if piece.position.distance_squared_to(Vector3(0, 0, offsets[i])) < 0.000001:
            return i
    return -1


static func _snapshot(piece: MeshInstance3D) -> Dictionary:
    var data := {"material": piece.material_override, "meta": {}, "params": {}}
    for key in WEAR_META:
        if piece.has_meta(key):
            data.meta[key] = piece.get_meta(key)
    for key in WEAR_PARAMS:
        data.params[key] = piece.get_instance_shader_parameter(key)
    return data


static func apply_to_sword(sword: Node3D) -> int:
    if not is_instance_valid(sword):
        return 0
    var processed := 0
    for child in sword.get_children():
        var piece := child as MeshInstance3D
        var index := _index(piece)
        if index < 0:
            continue
        if piece.has_meta(ORIGINAL):
            processed += 1
            continue
        var original: Dictionary = _snapshot(piece)
        if piece.material_override is StandardMaterial3D:
            Styling.apply_to_subtree(piece, true, true)
        var current := piece.material_override as ShaderMaterial
        if current == null or current.shader == null or not (
                current.shader.resource_path.begins_with(Wear.SHADER_PREFIX)):
            piece.material_override = original.material
            continue
        var local := current.duplicate() as ShaderMaterial
        # Keep the game shader, culling, opaque palette, next pass and cel-strength option.
        local.set_shader_parameter("source_texture", _finish_atlas())
        local.set_shader_parameter("source_tint", Color.WHITE)
        local.set_shader_parameter("texture_uv_scale", Vector2(1.0, 1.0/3.0))
        local.set_shader_parameter("texture_uv_offset", Vector2(0.0, float(index)/3.0))
        local.set_shader_parameter("force_armor", true)
        for key in ["paint_all","paint_armor","paint_mechanism","paint_lens"]:
            local.set_shader_parameter(key, Color.TRANSPARENT)
        local.set_shader_parameter("finish_all", FINISH[index])
        local.set_shader_parameter("paint_use_mask", false)
        local.set_shader_parameter("character_cel", true)
        piece.material_override = local
        piece.set_meta(ORIGINAL, original)
        piece.set_meta("sera_wear_id", "opening_scrap_%d" % index)
        piece.set_meta("sera_wear_material", 2 if index == 2 else 0)
        Wear.set_mesh(piece, 1, 4 if index == 2 else 5)
        processed += 1
    return processed


static func restore_sword(sword: Node3D) -> int:
    if not is_instance_valid(sword):
        return 0
    var count := 0
    for child in sword.get_children():
        var piece := child as MeshInstance3D
        if piece == null or not piece.has_meta(ORIGINAL):
            continue
        var original: Dictionary = piece.get_meta(ORIGINAL)
        piece.material_override = original.material
        for key in WEAR_META:
            if original.meta.has(key):
                piece.set_meta(key, original.meta[key])
            elif piece.has_meta(key):
                piece.remove_meta(key)
        for key in WEAR_PARAMS:
            piece.set_instance_shader_parameter(key, original.params[key])
        piece.remove_meta(ORIGINAL)
        count += 1
    return count


# Three strips, one for each unchanged Standard A display fragment. The source
# maps top/sides/underside at U=[4..28,36..60,68..92]/96 and V=[4..28]/32.
# The side island is shared by four faces, so its markings are non-directional.
# Only allocate once. Opaque RGB8, 243 KiB, no new draw call or shader.
static var _atlas: ImageTexture
const EDGE := Color("c2c8c4")
const SOOT := Color("34383b")
const PITTING := Color("4b3730")
const OXIDE := Color("955737")
const PAINT := Color("c28a42")

static func _box(img: Image, x:int, y:int, w:int, h:int, color:Color) -> void:
    var region := Rect2i(x,y,w,h).intersection(Rect2i(0,0,72,72))
    if region.has_area():
        img.fill_rect(region,color)

static func _stud(img: Image, x:int, y:int) -> void:
    _box(img,x-3,y-2,7,5,SOOT)
    _box(img,x-2,y-3,5,7,SOOT)
    _box(img,x-2,y-2,5,4,Color("788082"))
    _box(img,x-1,y-2,3,1,EDGE)
    _box(img,x-1,y,3,1,SOOT)

static func _field_tile(part:int, panel:int, random:RandomNumberGenerator) -> Image:
    var img := Image.create(72,72,false,Image.FORMAT_RGB8)
    var under := panel == 2
    var side := panel == 1
    var steel := Color("858e90") if not (side or under) else Color("777e80")
    img.fill([steel,PAINT,Color("493e39")][part])
    if part == 0 and not side:
        # Broad broken strips of paint and a cooler exposed metal band.
        _box(img,0,0,11,72,Color("525b60"))
        _box(img,10,0,1,72,SOOT)
        _box(img,11,0,1,72,Color("9fa8a9"))
        _box(img,53,0,2,72,Color("6c757b"))
        _box(img,55,0,17,72,Color("adb5b6"))
        _box(img,67,0,5,72,EDGE)
        _box(img,0,0,55,4,Color("525352"))
        for y in 10:
            var x := 9 + 2*y
            _box(img,x,y+5,9,1,PAINT)
            _box(img,x+13,y+5,4,1,Color("bd884d"))
        for y in [23,46]:
            _box(img,0,y,10,1,SOOT)
    elif part == 1 and not side:
        _box(img,0,0,72,5,Color("885635"))
        _box(img,0,57,72,6,Color("986024"))
        _box(img,0,64,72,8,SOOT)
        _box(img,21,26,31,21,Color("755238"))
        _box(img,22,24,29,21,Color("444949"))
        # Paired ochre repair-shop mark, repeated on the shin tile.
        for y in 15:
            _box(img,28+int(y/3.0),27+y,4,1,PAINT)
            _box(img,37+int(y/3.0),27+y,4,1,PAINT)
    elif part == 2:
        for y in range(2,72,10):
            _box(img,0,y,72,2,SOOT)
            _box(img,0,y+2,72,1,Color("736459"))
        _box(img,0,3,72,6,Color("727672"))
        _box(img,0,64,72,6,Color("666e6c"))
    if side and part != 2:
        _box(img,0,0,72,6,EDGE)
        _box(img,0,62,72,10,Color("555a5a"))
        _box(img,0,60,72,2,SOOT)
        _box(img,0,8,4,54,Color("6b5845"))
        _box(img,66,8,6,54,Color("6b5845"))
    # Staggered shallow rubs and oxide blooms collect along the edges,
    # not an evenly distributed high-frequency noise layer.
    var bright := Color("d6dbd6")
    for i in (11 if part==2 else 28):
        var x := random.randi_range(0,71)
        var y := random.randi_range(0,71)
        if i%3==0: x=random.randi_range(0,8)+(63 if i%2 else 0)
        if i%3==1: y=random.randi_range(0,6)+(65 if i%2 else 0)
        var rust := i%3==0 and part!=2
        var span := random.randi_range(2,8)
        for j in range(-2,3):
            var width := maxi(1,span-abs(j)*2+random.randi_range(-1,1))
            var c := (OXIDE if abs(j)>0 else PITTING) if rust else (steel if j<0 else EDGE)
            _box(img,x+random.randi_range(-2,1),y+j,width,1,c)
        _box(img,x+1,y,2,1,SOOT)
    for i in 12:
        var x := random.randi_range(4,66)
        var y := random.randi_range(3,64)
        for j in random.randi_range(3,11):
            var px := x + int(j*0.55)
            var py := y + j
            _box(img,px,py,1,1,SOOT)
            if i%2==0:_box(img,px+1,py,1,1,bright)
    if part==0 and not side:
        _stud(img,5,8)
        _stud(img,5,35)
        _stud(img,5,62)
    elif part==1 and not side:
        _stud(img,8,33)
        _stud(img,63,33)
    elif part==1:
        _box(img,25,22,20,27,SOOT)
        _box(img,27,24,16,21,Color("626966"))
    return img

static func _finish_atlas() -> ImageTexture:
    if _atlas != null:
        return _atlas
    var random := RandomNumberGenerator.new()
    random.seed=332910
    var image := Image.create(288,288,false,Image.FORMAT_RGB8)
    image.fill(SOOT)
    for part in 3:
        for panel in 3:
            var tile := _field_tile(part,panel,random)
            var p := Vector2i(12+96*panel,12+96*part)
            image.blit_rect(tile, Rect2i(0,0,72,72),p)
            for side in 2:
                var edge := 71*side
                var target := -1+73*side
                image.blit_rect(tile,Rect2i(edge,0,1,72),p+Vector2i(target,0))
                image.blit_rect(tile,Rect2i(0,edge,72,1),p+Vector2i(0,target))
    _atlas=ImageTexture.create_from_image(image)
    return _atlas

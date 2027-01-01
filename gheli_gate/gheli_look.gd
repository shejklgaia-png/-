extends RefCounted
## キラービーの見た目の仕上げ。塗り(apply_imported_character_surfaces)と輪郭線(ViewEdges)の前に、model へ1回だけ付ける。
## 部品は関節ごとに1枚の形にまとめてあり、輪郭線は UV2.y の部品番号ごとに引く。線の番号は、軽くした形(名前の終わりが _ink)で描く。
## ガラスは不透明のまま、奥の座席や灯りを見る向きから計算して見せる。
const INK = preload("res://gheli_gate/gheli_ink.gdshader")
const GLASS = preload("res://gheli_gate/gheli_glass.gdshader")
const PLATE = preload("res://gheli_gate/gheli_plate.gdshader")
const HOSE = preload("res://gheli_gate/gheli_hose.gdshader")


static func attach(model: Node3D) -> void:
    var pane := ShaderMaterial.new()
    pane.shader = GLASS
    var pipe := ShaderMaterial.new()       # ホースだけは、つやのある塗り
    pipe.shader = HOSE
    var grooves := _grooves(model)
    for node in model.find_children("*_form", "MeshInstance3D", true, false):
        var form := node as MeshInstance3D
        if form.name in [&"Canopy_form", &"Lens_form"]:
            form.material_override = pane
            if form.name == &"Canopy_form":      # 風防の線は、胴の線の形の中で桟と一緒に描く。ここでは何も描かせない
                var none := ArrayMesh.new()
                var arrays := []
                arrays.resize(Mesh.ARRAY_MAX)
                arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
                none.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
                form.mesh.set_meta(&"sera_id_mesh", none)
            continue
        # 線の番号は、軽い形(_ink)の UV2.y にだけ入れてある。見える形の UV2.y は、共通の分割線の溝が使うので 0 のまま
        var numbered := form.get_parent().get_node_or_null(String(form.name).replace("_form", "_ink")) as MeshInstance3D
        var uv := (numbered if numbered != null else form).mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2] as PackedVector2Array
        var last := 0.0
        for q in uv:
            last = maxf(last, q.y)
        var ink := ShaderMaterial.new()
        ink.shader = INK
        form.set_meta(&"sera_id_parts", int(last) + 1)
        form.set_meta(&"sera_id_paint", ink)
        if form.name == &"Body_form" and grooves != null:      # 胴の分割線は、溝のノーマルマップ
            var plate := ShaderMaterial.new()
            plate.shader = PLATE
            plate.set_shader_parameter("source_texture", (form.get_active_material(0) as BaseMaterial3D).albedo_texture)
            plate.set_shader_parameter("line_texture", grooves)
            form.material_override = plate
        if form.name.begins_with("Hose_"):
            pipe.set_shader_parameter("source_texture", (form.get_active_material(0) as BaseMaterial3D).albedo_texture)
            form.material_override = pipe
        var light := form.get_parent().get_node_or_null(String(form.name).replace("_form", "_ink")) as MeshInstance3D
        if light != null:
            form.mesh.set_meta(&"sera_id_mesh", light.mesh)
            light.get_parent().remove_child(light)
            light.free()


## 溝の絵は、風防の材質に預けてある(風防は自分の塗りで描くので、そこでは使わない)
static func _grooves(model: Node3D) -> ImageTexture:
    var host := model.find_child("Canopy_form", true, false) as MeshInstance3D
    var kept := host.get_active_material(0) as BaseMaterial3D if host != null else null
    if kept == null or kept.normal_texture == null:
        return null
    var image := kept.normal_texture.get_image()
    if image.is_compressed():
        image.decompress()
    image.convert(Image.FORMAT_RGB8)
    image.generate_mipmaps()
    return ImageTexture.create_from_image(image)

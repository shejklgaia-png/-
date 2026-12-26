extends RefCounted
## Shared by the export and the bake: the original facilities as triangle
## soup, in one fixed order.
const SOURCE := "res://scrap_yard/world/origin_3_facilities.glb"
const BUILDINGS := {"NEXUS": "SERA_Nexus_Equivalent", "LABO": "SERA_Labo_Equivalent", "STORAGE": "SERA_Scrap_Storage", "EXIT": "SERA_Wasteland_Exit"}
# Layer of the paint array for each catalogue paint; lamps glow on their own.
const LAYERS := {"01": 0, "02": 1, "03": 2, "04": 3, "05": 4, "06": 5, "07": 6, "08": 7, "09": 8, "10": 9, "17": 10, "11": 11, "12": 11, "14": 11, "15": 11, "16": 11, "18": 11}


# One entry per paint of every part: local triangles in the building's frame.
static func soup(building: Node3D) -> Array[Dictionary]:
    var rows: Array[Dictionary] = []
    for node in building.find_children("*", "MeshInstance3D", true, false):
        var draw := node as MeshInstance3D
        var place := Transform3D.IDENTITY
        var walk: Node = draw
        while walk != building:
            place = (walk as Node3D).transform * place
            walk = walk.get_parent()
        for s in range(draw.mesh.get_surface_count()):
            var arrays: Array = draw.mesh.surface_get_arrays(s)
            var paint := draw.get_active_material(s) as BaseMaterial3D
            var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
            var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
            var points := PackedVector3Array()
            var marks := PackedVector2Array()
            for i: int in arrays[Mesh.ARRAY_INDEX]:
                points.append(place * at[i])
                marks.append(uv[i])
            var part: String = String(draw.get_parent().name)
            rows.append({"part": part, "paint": paint.resource_name, "code": paint.resource_name.left(2), "colour": paint.albedo_color, "texture": paint.albedo_texture,
                "both_sides": paint.cull_mode == BaseMaterial3D.CULL_DISABLED, "points": points, "uv": marks})
    return rows

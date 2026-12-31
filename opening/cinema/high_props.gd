extends RefCounted
## ハイモデル版の映像の小物。既にある節はそのまま(位置、回る所、表示の切り替え、
## 輪郭の印)、形だけを細かい物へ差し替える。通常版では呼ばれず、資材も読まない。
## 形の鍵は、親の名前、点の数、外形の箱、塗りの色。合わない物は元の形のまま。
## 頂点: COLOR=塗り、UV2.x=1 入れてある法線で描く、UV2.y=焼いた隅の影。
const ART := "res://opening/cinema/clips/HighProps.res"

static func dress(root: Node3D) -> int:
    var lib := load(ART) as MeshLibrary
    if lib == null: return 0
    var by_count := {}
    for key: Array in lib.get_meta(&"keys"): by_count.get_or_add(key[0], []).append(key)
    var paints := {}
    var done := 0
    for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
        var old := part.mesh as ArrayMesh
        var coat := part.material_override as StandardMaterial3D
        if old == null or old.get_surface_count() != 1 or coat == null or coat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue
        var found: Array = _find(by_count.get(old.surface_get_array_len(0), []), String(part.get_parent().name), old.get_aabb(), coat.albedo_color)
        if found.is_empty(): continue
        done += 1
        if found[4] < 0:
            part.mesh = null
            continue
        part.mesh = lib.get_item_mesh(found[4])
        part.material_override = _paint(paints, coat, found[3])
    return done

static func _find(list: Array, owner: String, box: AABB, tint: Color) -> Array:
    var best := []
    var near := maxf(.002, box.size.length() * .0015)
    for key: Array in list:
        if key[1] != "" and key[1] != owner: continue
        var hue: Color = key[5]
        if absf(hue.r - tint.r) + absf(hue.g - tint.g) + absf(hue.b - tint.b) > .02: continue
        var want: AABB = key[2]
        var gap := maxf(want.position.distance_to(box.position), want.end.distance_to(box.end))
        if gap < near:
            near = gap
            best = key
    return best

## 塗りは頂点の色。暗い塗りは8ビットで段が出るので、明るさの倍率を色に持たせる。
static func _paint(cache: Dictionary, coat: StandardMaterial3D, gain: float) -> StandardMaterial3D:
    var key := [gain, coat.metallic, coat.roughness, coat.metallic_specular]
    if not cache.has(key):
        var skin := StandardMaterial3D.new()
        skin.albedo_color = Color(gain, gain, gain)
        skin.vertex_color_use_as_albedo = true
        skin.metallic = coat.metallic
        skin.roughness = coat.roughness
        skin.metallic_specular = coat.metallic_specular
        cache[key] = skin
    return cache[key]

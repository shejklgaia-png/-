extends RefCounted
## 戦闘だけで使う、軽い輪郭線の塗り。引く線は sera_bittaran_visible_mesh_id_ink.gdshader と1点も違わない。
## 元の塗りは拠点・NEXUS・戦闘の全部の決まりを持ち、周りの点を1つずつ調べる。戦闘にあるのは機体(役1と、一部の装備の役6)と、番号の無い背景だけなので、
## 要る判定だけにして、調べる場所を表示の倍率から先に決めておく。使えるのは、内側の線が0、部品の境目が1以下、倍率が0.5以上の時だけ。
const SEAM_LIMIT := 1.001

static var _made := {}    # 倍率と太さ -> Shader。戦闘のたびに組み立て直さない


static func fits(scale: Vector2, inside: float, outside: float, seam: float) -> bool:
    return inside < 0.001 and seam > 0.001 and seam <= SEAM_LIMIT and outside >= seam and minf(scale.x, scale.y) >= 0.5


static func shader(scale: Vector2, outside: float) -> Shader:
    var key := "%.6f/%.6f/%.4f" % [scale.x, scale.y, outside]
    if not _made.has(key):
        var made := Shader.new()
        made.code = code(scale, outside)
        _made[key] = made
    return _made[key]


## 太さ outside の円に入る点。元の塗りの sera_in_disk と同じ式。
static func disk(scale: Vector2, outside: float) -> Array[Vector2i]:
    var reach := clampi(ceili(outside / maxf(0.125, minf(scale.x, scale.y))), 1, 16)
    var step := scale.min(Vector2(outside, outside))
    var spots: Array[Vector2i] = []
    for y in range(-reach, reach + 1):
        for x in range(-reach, reach + 1):
            if (x != 0 or y != 0) and (Vector2(x, y) * step).length_squared() <= outside * outside + 0.001:
                spots.append(Vector2i(x, y))
    return spots


## 円を、はみ出さない2×2、2×1、1×1で覆う。つなぎ目を1回読むと、覆った点の平均が分かる。
static func cover(spots: Array[Vector2i]) -> Array[Rect2i]:
    var inside := {Vector2i.ZERO: true}
    var left := {}
    for p in spots:
        inside[p] = true
        left[p] = true
    var reads: Array[Rect2i] = []
    for size: Vector2i in [Vector2i(2, 2), Vector2i(2, 1), Vector2i(1, 2), Vector2i(1, 1)]:
        var most := size.x * size.y
        for least in range(most, 1 if most > 2 else 0, -1):
            for p in spots:
                for from: Vector2i in [p, p - Vector2i(size.x - 1, 0), p - Vector2i(0, size.y - 1), p - size + Vector2i.ONE]:
                    var fresh := 0
                    var fit := true
                    for y in size.y:
                        for x in size.x:
                            var q := from + Vector2i(x, y)
                            fit = fit and inside.has(q)
                            fresh += int(left.has(q))
                    if not fit or fresh < least:
                        continue
                    reads.append(Rect2i(from, size))
                    for y in size.y:
                        for x in size.x:
                            left.erase(from + Vector2i(x, y))
    return reads


static func code(scale: Vector2, outside: float) -> String:
    var spots := disk(scale, outside)
    var far := ""
    var close := ""
    for read in cover(spots):
        var at := Vector2(read.position) + Vector2(read.size - Vector2i.ONE) * 0.5
        far += "        most = max(most, green(at + vec2(%.1f, %.1f) * px));\n" % [at.x, at.y]
        close += "            one = green(at + vec2(%.1f, %.1f) * px); ink = ink || (one > 0.1275 && one < 0.16); unsure = unsure || one < 0.1235 || one > 0.16;\n" % [at.x, at.y]
    var each := ""
    for p in spots:
        each += "                one = texelFetch(mesh_id_texture, clamp(spot + ivec2(%d, %d), ivec2(0), edge), 0).g; ink = ink || (one > 0.14 && one < 0.3);\n" % [p.x, p.y]
    var seam := ""
    for p: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
        var x: String = {-1: "less.x", 0: "spot.x", 1: "more.x"}[p.x]
        var y: String = {-1: "less.y", 0: "spot.y", 1: "more.y"}[p.y]
        seam += "        low = min(low, rank(ivec2(%s, %s), here.g, %s));\n" % [x, y, p.x == 0 or p.y == 0]
    return CODE.replace("//FAR", far).replace("//CLOSE", close).replace("//EACH", each).replace("//SEAM", seam)


const CODE := """shader_type spatial;
// 番号の絵: 赤と青=部品の番号、緑=0 背景 / 0.125 相手 / 0.156 自機 / 0.75 役6の装備
render_mode unshaded, fog_disabled, blend_mix, cull_disabled, depth_test_disabled, depth_draw_never;
uniform sampler2D mesh_id_texture : filter_linear, repeat_disable;
uniform vec4 ink_color : source_color = vec4(0.090196, 0.129412, 0.184314, 1.0);
uniform vec4 ink_screen_bounds = vec4(0.0);
uniform vec4 player_contact_bounds = vec4(0.0);

void vertex() {
    // 機体が映る四角の中だけを塗る。外には線が無い。
    vec2 uv = mix(ink_screen_bounds.xy, ink_screen_bounds.zw, VERTEX.xy + 0.5);
    POSITION = vec4(uv * 2.0 - 1.0, 1.0, 1.0);
}

float green(vec2 uv) {
    return textureLod(mesh_id_texture, uv, 0.0).g;
}

// 同じ区分の部品なら番号、違えば大きな数。番号の大きい側だけに、境目の線を1点引く。
// 役6の装備は、上下左右で役1に接する所にも引く。
float rank(ivec2 spot, float side, bool straight) {
    vec3 id = texelFetch(mesh_id_texture, spot, 0).rgb;
    if (abs(id.g - side) < 0.015) {
        return id.r + id.b * 256.0;
    }
    return straight && side > 0.3 && id.g > 0.06 && id.g < side ? -1.0 : 1000.0;
}

void fragment() {
    vec2 size = vec2(textureSize(mesh_id_texture, 0));
    vec2 px = 1.0 / size;
    vec2 floored = floor(SCREEN_UV * size);
    vec2 at = (floored + 0.5) * px;
    ivec2 edge = ivec2(size) - 1;
    ivec2 spot = clamp(ivec2(floored), ivec2(0), edge);
    // 番号は、補間なしで読む(補間つきだと、点の真ん中でも値が1つずれる機種がある)。
    vec3 here = texelFetch(mesh_id_texture, spot, 0).rgb;
    bool ink = false;
    if (here.g < 0.06) {
        float most = 0.0;
//FAR
        ink = most > 0.01;
    } else {
        float low = 1000.0;
        ivec2 less = max(spot - 1, ivec2(0));
        ivec2 more = min(spot + 1, edge);
//SEAM
        ink = low < here.r + here.b * 256.0 - 0.002;
        // 相手の体の上に、自機の外側の線を引く。
        if (!ink && here.g < 0.14 && SCREEN_UV.x >= player_contact_bounds.x && SCREEN_UV.x <= player_contact_bounds.z &&
                SCREEN_UV.y >= player_contact_bounds.y && SCREEN_UV.y <= player_contact_bounds.w) {
            float one;
            bool unsure = false;
//CLOSE
            if (!ink && unsure) {      // 背景や役6が混じって平均では決められない所だけ、1点ずつ見る
//EACH
            }
        }
    }
    if (!ink) {
        discard;
    }
    ALBEDO = ink_color.rgb;
    ALPHA = ink_color.a;
}
"""

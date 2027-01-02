extends RefCounted
## 戦闘だけで使う、軽い輪郭線の塗り。引く線は sera_bittaran_visible_mesh_id_ink.gdshader と1点も違わない。
## 元の塗りは拠点・NEXUS・戦闘の全部の決まりを持ち、周りの点を1つずつ調べる。戦闘にあるのは機体(役1と、一部の装備の役6)と、番号の無い背景だけなので、
## 要る判定だけにして、調べる場所を表示の倍率から先に決めておく。使えるのは、内側の線が0、部品の境目が1以下、倍率が0.5以上の時だけ。
const SEAM_LIMIT := 1.001
## 升目(tiled)の1辺。番号の絵の点で数える。線を探す四角の6割ほどは、機体から離れた背景で、線が出ない。
## 四角を1枚の板で塗る代わりに升目の板へ分け、機体が近くに無い升目は、頂点の段階で消す。引く線は同じ。
## 残った升目の板も、線が届く所まで縮める。背景の点は、周りを外側から散らして数か所ずつ読み、機体が見つかった所でやめる(背景を読む回数は約3分の1)。
const TILE := 32
const STEP := 8        # 何回読むごとに、もう見つかったかを見るか。8なら、同時に使う記憶が32以下で済む(スマホのGPUは、この境目を下回ると倍の画素を同時に進める)

static var _made := {}    # 倍率と太さ -> Shader。戦闘のたびに組み立て直さない


static func fits(scale: Vector2, inside: float, outside: float, seam: float) -> bool:
    return inside < 0.001 and seam > 0.001 and seam <= SEAM_LIMIT and outside >= seam and minf(scale.x, scale.y) >= 0.5


static func shader(scale: Vector2, outside: float, tiled := false, dense := false) -> Shader:
    var key := "%.6f/%.6f/%.4f/%s/%s" % [scale.x, scale.y, outside, tiled, dense]
    if not _made.has(key):
        var made := Shader.new()
        made.code = code(scale, outside, tiled, dense)
        _made[key] = made
    return _made[key]


## 番号の絵を覆う升目の板。頂点 = 升目の中の角、UV = 何番目の升目か
static func tiles(size: Vector2i) -> ArrayMesh:
    var corners := PackedVector3Array()
    var spots := PackedVector2Array()
    var order := PackedInt32Array()
    for y in ceili(float(size.y) / TILE):
        for x in ceili(float(size.x) / TILE):
            var from := corners.size()
            corners.append_array([Vector3(-0.5, -0.5, 0.0), Vector3(0.5, -0.5, 0.0), Vector3(0.5, 0.5, 0.0), Vector3(-0.5, 0.5, 0.0)])
            for k in 4:
                spots.append(Vector2(x, y))
            order.append_array([from, from + 1, from + 2, from, from + 2, from + 3])
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = corners
    arrays[Mesh.ARRAY_TEX_UV] = spots
    arrays[Mesh.ARRAY_INDEX] = order
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    return mesh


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


## 読む場所を、外側から向きを散らして並べる。線になる点が、早く見つかる
static func scatter(left: Array[Vector2]) -> Array[Vector2]:
    var line: Array[Vector2] = []
    var gaps: Array[float] = []
    for p in left:
        gaps.append(1000.0 + p.length_squared())
    while line.size() < left.size():
        var next := left[gaps.find(gaps.max())]
        line.append(next)
        for i in left.size():
            gaps[i] = minf(gaps[i], left[i].distance_squared_to(next)) if left[i] != next else -1.0
    return line


## 周りを STEP 回ずつ読む式。unfound = まだ見つかっていない時の条件
static func by_steps(spots: Array, unfound: String, read: String) -> String:
    var out := ""
    for i in spots.size():
        if i % STEP == 0:
            out += "%sif (%s) {\n" % ["" if i == 0 else "}\n", unfound]
        out += "    " + read % [spots[i].x, spots[i].y] + "\n"
    return out + "}\n"


## 4画素の円。中心を除く48点を、2×2が12回、端の2×1または1×2が4回で覆う。
## 半整数の座標で隣の点を同時に読む。円の外の点はどの平均にも入れない。
const DISK_FOUR: Array[Vector2] = [
    Vector2(-2.5, -1.5), Vector2(-2.5, 1.5), Vector2(-1.5, -2.5),
    Vector2(-1.5, 0.5), Vector2(-1.5, 2.5), Vector2(-0.5, -1.5),
    Vector2(0.5, 1.5), Vector2(1.5, -2.5), Vector2(1.5, -0.5),
    Vector2(1.5, 2.5), Vector2(2.5, -1.5), Vector2(2.5, 1.5),
    Vector2(-3.5, 0), Vector2(3.5, 0), Vector2(0, -3.5), Vector2(0, 3.5),
]

static func code(scale: Vector2, outside: float, tiled := false, dense := false) -> String:
    var spots := disk(scale, outside)
    var reach := 1      # 端数の丸めの分
    for p in spots:
        reach = maxi(reach, maxi(absi(p.x), absi(p.y)) + 1)
    var far := ""
    var close := ""
    var middles: Array[Vector2] = []
    if dense and spots.size() == 48 and spots.all(func(p: Vector2i): return p.length_squared() <= 16):
        middles = DISK_FOUR
    else:
        for read in cover(spots):
            middles.append(Vector2(read.position) + Vector2(read.size - Vector2i.ONE) * 0.5)
    var each := ""
    # 重機は矩形のまま、タイル版と同じく線が確定した時点で以後の読取りを省く。
    if tiled or dense:
        middles = scatter(middles)
        far = by_steps(middles, "most <= 0.01", "most = max(most, green(at + vec2(%.1f, %.1f) * px));")
        close = "            float low = 1.0;\n            float most = 0.0;\n            float own = 0.0;\n"
        close += by_steps(middles, "own <= 0.1275", "one = green(at + vec2(%.1f, %.1f) * px); low = min(low, one); most = max(most, one); own = max(own, one < 0.16 ? one : 0.0);")
        close += "            ink = own > 0.1275;\n            unsure = low < 0.1235 || most > 0.16;\n"
        each = "                own = 0.0;\n"
        each += by_steps(spots, "own <= 0.14", "one = green(at + vec2(%.1f, %.1f) * px); own = max(own, one < 0.3 ? one : 0.0);")
        each += "                ink = own > 0.14;\n"
    else:
        for p in middles:
            far += "        most = max(most, green(at + vec2(%.1f, %.1f) * px));\n" % [p.x, p.y]
            close += "            one = green(at + vec2(%.1f, %.1f) * px); ink = ink || (one > 0.1275 && one < 0.16); unsure = unsure || one < 0.1235 || one > 0.16;\n" % [p.x, p.y]
        for p in spots:
            each += "                one = texelFetch(mesh_id_texture, clamp(spot + ivec2(%d, %d), ivec2(0), edge), 0).g; ink = ink || (one > 0.14 && one < 0.3);\n" % [p.x, p.y]
    var seam := ""
    var diagonal := ""
    for p: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
        var x: String = {-1: "less.x", 0: "spot.x", 1: "more.x"}[p.x]
        var y: String = {-1: "less.y", 0: "spot.y", 1: "more.y"}[p.y]
        if p.x == 0 or p.y == 0:
            seam += "        low = min(low, rank(ivec2(%s, %s), here.g, true));\n" % [x, y]
        else:
            diagonal += "            low = min(low, rank(ivec2(%s, %s), here.g, false));\n" % [x, y]
    # 上下左右で既に境界なら、斜めの4点で判定は覆らない。
    seam += "        if (low >= cutoff) {\n" + diagonal + "        }\n"
    var place := (TILE_VERTEX if tiled else WHOLE_VERTEX).replace("TILE", str(TILE)).replace("REACH", str(reach)).replace("READS", str(TILE / 2 + reach))
    return CODE.replace("//VERTEX", place).replace("//NEAR", "near_player > 0.5 && " if tiled else "").replace("//FAR", far).replace("//CLOSE", close).replace("//EACH", each).replace("//SEAM", seam)


const WHOLE_VERTEX := """void vertex() {
    // 機体が映る四角の中だけを塗る。外には線が無い。
    vec2 uv = mix(ink_screen_bounds.xy, ink_screen_bounds.zw, VERTEX.xy + 0.5);
    POSITION = vec4(uv * 2.0 - 1.0, 1.0, 1.0);
}"""

const TILE_VERTEX := """varying flat float near_player;
uniform vec2 tile_origin = vec2(0.0);

void vertex() {
    // 機体が映る四角の中の、線が届く範囲に機体がある升目だけを塗る。点のつなぎ目を1つおきに読むと、4点ずつ、もれなく調べられる。
    vec2 size = vec2(textureSize(mesh_id_texture, 0));
    vec2 tile = UV + tile_origin;
    vec2 low = max(tile * TILE.0 / size, ink_screen_bounds.xy);
    vec2 high = min((tile + 1.0) * TILE.0 / size, ink_screen_bounds.zw);
    bool found = false;
    bool own = false;      // 自機があるかもしれない。どの平均も相手の値(0.1255)か0なら、無いと言い切れる(相手の縁は背景が混じるので、ある側に入れる)
    if (low.x < high.x && low.y < high.y) {
        vec2 first = tile * TILE.0 - REACH.0 + 1.0;
        // 元と同じ2画素間隔の格子から、対角の2点を先に見る。
        // どちらも機体なら、線の余白を足すと升目全体を覆う。
        // 自機の有無も確定した時だけ、残りの読み取りを省く。
        float left_sample = green((first + vec2(REACH.0 * 2.0)) / size);
        float right_sample = green((first + vec2(TILE.0 - 2.0)) / size);
        bool filled = min(left_sample, right_sample) > 0.01;
        bool player_seen = min(left_sample, right_sample) < 0.1235 || max(left_sample, right_sample) > 0.1275;
        bool apart = high.x + 1.0 / size.x < player_contact_bounds.x || low.x - 1.0 / size.x > player_contact_bounds.z;
        if (filled && (player_seen || apart)) {
            found = true;
            own = player_seen;
        } else {
            vec2 body_low = vec2(100000.0);      // 機体がある範囲
            vec2 body_high = vec2(-100000.0);
            for (int y = 0; y < READS; y++) {
                for (int x = 0; x < READS; x++) {
                    vec2 at = first + vec2(float(x), float(y)) * 2.0;
                    float one = green(at / size);
                    if (one > 0.01) {
                        body_low = min(body_low, at);
                        body_high = max(body_high, at);
                        own = own || one < 0.1235 || one > 0.1275;
                    }
                }
            }
            found = body_low.x < body_high.x + 1.0;
            low = max(low, (body_low - 1.0 - REACH.0) / size);
            high = min(high, (body_high + 1.0 + REACH.0) / size);
            found = found && low.x < high.x && low.y < high.y;
        }
    }
    near_player = own ? 1.0 : 0.0;
    vec2 uv = mix(low, high, VERTEX.xy + 0.5);
    POSITION = found ? vec4(uv * 2.0 - 1.0, 1.0, 1.0) : vec4(-2.0, -2.0, 1.0, 1.0);
}"""

const CODE := """shader_type spatial;
// 番号の絵: 赤と青=部品の番号、緑=0 背景 / 0.125 相手 / 0.156 自機 / 0.75 役6の装備
render_mode unshaded, fog_disabled, blend_mix, cull_disabled, depth_test_disabled, depth_draw_never;
uniform sampler2D mesh_id_texture : filter_linear, repeat_disable;
uniform vec4 ink_color : source_color = vec4(0.090196, 0.129412, 0.184314, 1.0);
uniform vec4 ink_screen_bounds = vec4(0.0);
uniform vec4 player_contact_bounds = vec4(0.0);

float green(vec2 uv) {
    return textureLod(mesh_id_texture, uv, 0.0).g;
}

//VERTEX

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
        float cutoff = here.r + here.b * 256.0 - 0.002;
//SEAM
        ink = low < cutoff;
        // 相手の体の上に、自機の外側の線を引く。
        if (//NEAR!ink && here.g < 0.14 && SCREEN_UV.x >= player_contact_bounds.x && SCREEN_UV.x <= player_contact_bounds.z &&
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

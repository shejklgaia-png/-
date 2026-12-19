extends MeshInstance3D
## The Studio ribbon in world space. Record actual flight, not the
## preview's fixed translation. Hit stop pauses both clock and sampling.
const Order = preload("res://scripts/render_order_policy.gd")
const BANDS := "res://assets/wr05/radiance.png"
const Motion = preload("res://assets/wr05/poses.gd")
const Timing = preload("res://scripts/sera_wr05_timing.gd")
const START := [5,39,105]
const PEAK = Motion.HIT
const DIM := [15,50,119]
const FADE = Timing.END
const SPAN := [5.65,6.02,7.52]
const WIDTH := [0.98,0.91,1.26]
const LIFE := [8.0,8.0,10.0]
const POWER := [1.0,1.03,1.14]
var geo := ImmediateMesh.new()
var material := ShaderMaterial.new()
var tips := PackedVector3Array()
var inward := PackedVector3Array()
var times := PackedFloat32Array()
var floor_point := Vector3.INF

func _ready() -> void:
    top_level = true
    global_transform = Transform3D.IDENTITY
    mesh = geo
    material.shader = preload("res://assets/wr05/trail.gdshader")
    material.render_priority = Order.SLASH_SURFACE
    var lut: Texture2D
    if ResourceLoader.exists(BANDS, "Texture2D"):
        lut = ResourceLoader.load(BANDS) as Texture2D
    if lut == null:
        var img := Image.new()
        if img.load_png_from_buffer(FileAccess.get_file_as_bytes(BANDS)) == OK:
            lut = ImageTexture.create_from_image(img)
    material.set_shader_parameter("bands",lut)
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_to_group("no_outline")
    set_meta("no_outline",true)
    visible = false

func clear_arc() -> void:
    visible = false
    geo.clear_surfaces()
    tips.clear()
    inward.clear()
    times.clear()
    floor_point = Vector3.INF

func _put(p: Vector3, u: float, v: float, power: float, kind := 0) -> void:
    geo.surface_set_uv(Vector2(u,v))
    geo.surface_set_uv2(Vector2(power,float(kind)))
    geo.surface_add_vertex(p)

func draw_arc(stage: int, f: float, blade: PackedVector3Array) -> void:
    if f < START[stage] or f >= FADE[stage] or blade.size() != 2:
        if visible or not times.is_empty():
            clear_arc()
        return
    if not times.is_empty() and f <= times[-1]+0.0001:
        return
    tips.append(blade[1])
    inward.append((blade[0]-blade[1]).normalized())
    times.append(f)
    while times.size() > 2 and (times[1] < f-LIFE[stage] or times.size() > 64):
        tips.remove_at(0)
        inward.remove_at(0)
        times.remove_at(0)
    if times.size() < 2:
        return
    var dim := 1.0-smoothstep(DIM[stage],FADE[stage],f)
    var power: float = POWER[stage]*smoothstep(START[stage],PEAK[stage],f)*dim
    var reach: float = SPAN[stage]*(0.63+0.37*dim)
    var dist := 0.0
    var last_tip := Vector3.ZERO
    var last_base := Vector3.ZERO
    var last_u := 1.0
    geo.clear_surfaces()
    geo.surface_begin(Mesh.PRIMITIVE_TRIANGLES,material)
    for i in range(times.size()-1,-1,-1):
        if i < times.size()-1:
            dist += tips[i].distance_to(tips[i+1])
        var u := clampf(1.0-maxf((f-times[i])/maxf(0.001,minf(LIFE[stage],f-START[stage])),dist/reach),0,1)
        var span: float = WIDTH[stage]*(0.08+0.92*pow(u,0.61))*(0.55+0.45*dim)
        var edge := tips[i]-inward[i]*0.155*span
        var base := tips[i]+inward[i]*0.845*span
        if i < times.size()-1:
            _put(last_tip,last_u,0,power)
            _put(last_base,last_u,1,power)
            _put(edge,u,0,power)
            _put(edge,u,0,power)
            _put(last_base,last_u,1,power)
            _put(base,u,1,power)
        last_tip = edge
        last_base = base
        last_u = u
        if u <= 0.0:
            break
    # Ground accent only. Actor hits still use the game's contact sparks.
    if stage == 2 and f >= 185.0 and blade[1].y < 0.15:
        if not floor_point.is_finite():
            floor_point = Vector3(blade[1].x,0.01,blade[1].z)
        var t := (f-185.0)/9.0
        for i in 14:
            var angle := i*2.4
            var dir := Vector3(cos(angle),0.18+0.09*(i%3),sin(angle))
            var head := floor_point+dir*(0.15+t)*(0.55+0.19*(i%4))
            var side := dir.cross(Vector3.UP)*0.025*(1.0-t)
            _put(head+side,0,0,1.5*(1.0-t),1)
            _put(head-side,0,0,1.5*(1.0-t),2)
            _put(head-dir*0.22,0,0,0.0,1)
    geo.surface_end()
    visible = true

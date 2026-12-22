extends Node3D
## Live strokes through real extrema of the posed Argent. No animator, timer, collision or target query.
## Host owns time; phase = displayed frame / (frames - 1). Call after the final world pose.
const FRAMES := [0, 119, 125, 159, 131, 128, 187, 222, 138, 262, 119, 212, 205, 125, 190]
const MAX_LANES := 3
const CAP := 14
const LIFETIME := 0.165
# Local points are actual vertices of the canonical Argent rigid meshes (authored units).
const K := Vector3(0,.009,4.06)
const WL := Vector3(3.779,.043,-1.011)
const WR := Vector3(-3.779,.043,-1.011)
const TL := Vector3(-.394,-.787,1.274)
const TR := Vector3(.394,-.787,1.274)
# Name, local point, maximum full line width (m), maximum wake length (m), frame windows [inclusive].
const BINDS := {
 14:[["Wing_L",WL,.12,1.65,[38,53,71,108,124,143]],["Wing_R",WR,.12,1.65,[38,53,71,108,124,143]]],
 1:[["Talon_R",Vector3(0.351680,-0.782080,1.274000),.13,1.50,[48,64]]],
 2:[["Talon_L",Vector3(-0.351680,-0.782080,1.274000),.14,1.75,[53,71]]],
 3:[["Talon_L",Vector3(-0.351680,-0.782080,1.274000),.14,1.50,[58,75]],["Talon_R",Vector3(0.351680,-0.782080,1.274000),.14,1.55,[102,119]]],
 4:[["Talon_L",TL,.18,1.80,[33,49,58,77]],["Talon_R",TR,.085,1.2,[55,75]]],
 5:[["Wing_L",WL,.13,2.4,[22,54,64,112]],["Wing_R",WR,.13,2.4,[22,54,64,112]]],
 6:[["Wing_L",WL,.14,3.3,[12,50,54,135,143,166]],["Wing_R",WR,.14,3.3,[12,50,54,135,143,166]],["Talon_L",TL,.09,1.2,[156,177]]],
 7:[["Wing_L",WL,.17,3.0,[24,65,119,182]],["Wing_R",WR,.12,2.25,[30,61,128,177]]],
 8:[["Wing_L",WL,.18,2.3,[35,59,64,96]],["Talon_R",TR,.08,1.0,[40,67]]],
 9:[["Wing_R",WR,.10,1.55,[30,58]],["Talon_L",TL,.14,1.4,[53,84]]],
 10:[["Talon_L",Vector3(-0.3659999370574951,-0.6884400248527527,0.7089999914169312),0.145,1.700,[47, 76]],["Talon_R",Vector3(0.3659999370574951,-0.6884400248527527,0.7089999914169312),0.093,0.920,[50, 80]]],
 11:[["Talon_L",Vector3(-0.351680,-0.782080,1.274000),.16,1.95,[132,156]]],
 13:[["Talon_L",Vector3(0.4463200569152832,-0.6145200133323669,0.7089999914169312),0.152,1.760,[48, 84]],["Talon_R",Vector3(-0.3822000026702881,-0.49191999435424805,0.3540000021457672),0.095,0.940,[50, 87]]],
 12:[["Wing_L",Vector3(3.593,-.029,-.928),.22,5.25,[16,101,164,191]],["Wing_R",Vector3(-3.593,-.029,-.928),.22,5.25,[16,101,164,191]]]
}
class Lane:
    var part:Node3D
    var anchor:Vector3
    var width:float
    var reach:float
    var windows:Array
    var points:=PackedVector3Array()
    var stamps:=PackedFloat32Array()
    var gains:=PackedFloat32Array()
    var head:=0
    var count:=0
    var seeded:=false
    var last:=Vector3.ZERO
    func _init() -> void:
        points.resize(CAP); stamps.resize(CAP); gains.resize(CAP)
    func reset() -> void:
        head=0; count=0; seeded=false
    func append(p:Vector3,t:float,g:float) -> void:
        points[head]=p; stamps[head]=t; gains[head]=g
        head=(head+1)%CAP; count=mini(count+1,CAP)

var _parts := {}
var _lanes:Array[Lane]=[]
var _n:=0
var _id:=0
var _t:=0.0
var _prev_phase:=-1.0
var _mesh:=ImmediateMesh.new()
var _visual:=MeshInstance3D.new()
var _mat:=StandardMaterial3D.new()
var _built:=false
var _open:=false

func _ready() -> void:
    name="KiteMotionTrails"
    add_child(_visual)
    _visual.name="WorldStrokes"
    _visual.top_level=true
    _visual.global_transform=Transform3D.IDENTITY
    _visual.mesh=_mesh
    _visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    _mat.cull_mode=BaseMaterial3D.CULL_DISABLED
    _mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    _mat.vertex_color_use_as_albedo=true
    _mat.vertex_color_is_srgb=true
    for i in MAX_LANES: _lanes.append(Lane.new())
    _visual.hide()

func bind_parts(parts: Dictionary) -> void:
    stop()
    _parts=parts

func begin_attack(attack_number:int) -> void:
    stop()
    if not BINDS.has(attack_number): return
    _id=attack_number
    for row:Array in BINDS[attack_number]:
        var part:=_parts.get(row[0]) as Node3D
        if part==null: continue
        var l:=_lanes[_n]
        l.part=part; l.anchor=row[1]; l.width=row[2]; l.reach=row[3]; l.windows=row[4]
        _n+=1

func stop() -> void:
    for l in _lanes: l.reset()
    _id=0; _n=0; _t=0.0; _prev_phase=-1.0
    if _built: _mesh.clear_surfaces()
    _built=false
    if is_instance_valid(_visual): _visual.hide()

# During the hit chain the authored pose can be held while its world root moves.
# Keep valid suspended lines; discard a detached world-space ribbon once (2.5 cm).
func discard_detached_ram_tail() -> void:
    if _id != 12 or not _built: return
    for i in _n:
        var l := _lanes[i]
        if not l.seeded or l.count < 2: continue
        if l.points[posmod(l.head-1,CAP)].distance_squared_to(l.part.to_global(l.anchor)) <= 0.000625: continue
        for lane in _lanes: lane.reset()
        _mesh.clear_surfaces()
        _built=false
        _visual.hide()
        return

func sample_motion(phase:float,delta:float) -> void:
    if _id==0 or delta<=0.0 or is_equal_approx(phase,_prev_phase): return
    if phase<_prev_phase or delta>0.19:
        for l in _lanes: l.reset()
    _prev_phase=phase
    _t+=delta
    var f:=clampf(phase,0.0,1.0)*float(FRAMES[_id]-1)
    for i in _n:
        var l:=_lanes[i]
        while l.count>0 and _t-l.stamps[posmod(l.head-l.count,CAP)]>=LIFETIME:
            l.count-=1
        if not l.part.is_visible_in_tree():
            l.reset()
            continue
        var active:=false
        for j in range(0,l.windows.size(),2):
            if f>=l.windows[j] and f<=l.windows[j+1]:
                active=true
                break
        if not active:
            l.seeded=false
            continue
        var p:=l.part.to_global(l.anchor)
        if not l.seeded:
            l.reset(); l.last=p; l.seeded=true
            continue
        var d:=p.distance_to(l.last)
        if d>maxf(2.5,l.reach*1.6):
            l.reset(); l.last=p; l.seeded=true
            continue
        var speed:=d/maxf(delta,.001)
        if speed>0.42 and d>.002:
            var gain:=clampf((speed-.35)/3.6,0.24,1.0)
            if l.count==0: l.append(l.last,_t-minf(delta,.06),gain)
            l.append(p,_t,gain)
        l.last=p
    var cam:=get_viewport().get_camera_3d()
    if _built: _mesh.clear_surfaces()
    _built=false; _open=false
    if cam!=null:
        for i in _n: _draw_lane(_lanes[i],cam)
    if _open:
        _mesh.surface_end(); _built=true
    _visual.visible=_built

func _draw_lane(l:Lane,cam:Camera3D) -> void:
    if l.count<2: return
    var travelled:=0.0
    var eye:=cam.global_position
    var camera_back:=cam.global_basis.z
    var ortho:=cam.projection==Camera3D.PROJECTION_ORTHOGONAL
    var next_side:=Vector3.ZERO
    for n in range(1,l.count):
        var a:=posmod(l.head-n,CAP)
        var b:=posmod(l.head-n-1,CAP)
        var p:=l.points[a]; var q:=l.points[b]
        var step:=p.distance_to(q)
        if step<.0001: continue
        var fraction:=minf(1.,(l.reach-travelled)/step)
        if fraction<=0.: break
        var tang:=(q-p)/step
        var sight:=camera_back if ortho else (eye-p).normalized()
        var side:=tang.cross(sight)
        if side.length_squared()<.0001: side=cam.global_basis.x
        side=side.normalized()
        if not next_side.is_zero_approx() and side.dot(next_side)<0.: side=-side
        var prev_side:=side if next_side.is_zero_approx() else (next_side+side).normalized()
        next_side=side
        var ga:=(1.-clampf((_t-l.stamps[a])/LIFETIME,0,1))*(1.-travelled/l.reach)
        travelled+=fraction*step
        var gb:=(1.-clampf((_t-lerpf(l.stamps[a],l.stamps[b],fraction))/LIFETIME,0,1))*(1.-travelled/l.reach)
        if n==l.count-1: gb=0.
        if ga<.008: break
        var hi:=(0.30+0.70*ga)*sqrt(l.gains[a])*l.width*.70
        var lo:=(0.30+0.70*gb)*sqrt(l.gains[b])*l.width*.70
        var pa:=p; var pb:=p.lerp(q,fraction)
        var ra:=prev_side*hi; var rb:=side*lo
        var ca:=Color(.79,.96,1.,ga*.98*sqrt(l.gains[a]))
        var cb:=Color(.65,.92,1.,gb*.98*sqrt(l.gains[b]))
        var oa:=Color(.19,.69,.83,ga*.57*sqrt(l.gains[a]))
        var ob:=Color(.13,.46,.66,gb*.57*sqrt(l.gains[b]))
        if not _open:
            _mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_mat);_open=true
        _point(pa-ra,oa); _point(pa,ca); _point(pb,cb)
        _point(pa-ra,oa); _point(pb,cb); _point(pb-rb,ob)
        _point(pa,ca); _point(pa+ra,oa); _point(pb+rb,ob)
        _point(pa,ca); _point(pb+rb,ob); _point(pb,cb)
        if fraction<1.: break

func _point(p:Vector3,c:Color) -> void:
    _mesh.surface_set_color(c)
    _mesh.surface_add_vertex(p)

extends Node3D
## Live strokes through real extrema of the posed KITE. No animator, timer, collision or target query.
## Host owns time. Call after the final world pose.
const MAX_LANES := 3
const CAP := 14
const LIFETIME := 0.165
# Part, maximum full line width (m), maximum wake length (m). Points come from the motion bank.
const BINDS := {
 1:[["ToeC_R",.16,2.2]],
 2:[["ToeC_L",.20,3.2]],
 3:[["ToeC_L",.17,2.6],["ToeC_R",.16,2.2]],
 4:[["ToeC_L",.15,2.2],["Wing_L",.12,2.0],["Wing_R",.12,2.0]],
 5:[["Wing_L",.16,3.0],["Wing_R",.16,3.0]],
 6:[["Wing_L",.19,3.4],["Wing_R",.19,3.4]],
 7:[["Wing_L",.16,3.0],["Wing_R",.16,3.0]],
 8:[["Wing_L",.20,3.2],["Hand_L",.10,1.6]],
 9:[["ToeC_L",.12,1.6]],
 10:[["Wing_L",.15,2.6],["Wing_R",.15,2.6]],
 11:[["ToeC_R",.20,3.2]],
 12:[["Wing_L",.19,3.6],["Wing_R",.19,3.6]],
 13:[["ToeC_R",.17,2.6]],
 14:[["Hand_R",.16,2.4]],
}
class Lane:
    var part:Node3D
    var anchor:Vector3
    var width:float
    var reach:float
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
var _tips := {}
var _lanes:Array[Lane]=[]
var _n:=0
var _id:=0
var _t:=0.0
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

func bind_parts(parts: Dictionary, tips: Dictionary) -> void:
    stop()
    _parts=parts.duplicate()
    _tips=tips.duplicate()

func begin_attack(attack_number:int) -> void:
    stop()
    if not BINDS.has(attack_number): return
    _id=attack_number
    for row:Array in BINDS[attack_number]:
        var part:=_parts.get(row[0]) as Node3D
        if part==null: continue
        var l:=_lanes[_n]
        l.part=part; l.anchor=_tips[row[0]]; l.width=row[1]; l.reach=row[2]
        _n+=1

func stop() -> void:
    for l in _lanes: l.reset()
    _id=0; _n=0; _t=0.0;
    if _built: _mesh.clear_surfaces()
    _built=false
    if is_instance_valid(_visual): _visual.hide()

func sample_motion(active:bool,delta:float) -> void:
    if _id==0 or delta<=0.0: return
    if delta>0.19:
        for l in _lanes: l.reset()
    _t+=delta
    for i in _n:
        var l:=_lanes[i]
        while l.count>0 and _t-l.stamps[posmod(l.head-l.count,CAP)]>=LIFETIME:
            l.count-=1
        if not l.part.is_visible_in_tree():
            l.reset()
            continue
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

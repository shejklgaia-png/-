extends Node3D
## Live strokes through real extrema of the posed KITE. No animator, timer, collision or target query.
## Host owns time. Call after the final world pose. A stroke ends at the tip as it is drawn (interpolated between
## two physics ticks), so it never runs ahead of the blade.
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const MAX_LANES := 3
const CAP := 18
const LIFETIME := 0.24
# Part, maximum full line width (m), maximum wake length (m). Points come from the motion bank.
# Only the part that strikes leaves a line, and only while it is at speed.
const BINDS := {
 1:[["Wing_L",0.49,6.1]],
 2:[["Wing_R",0.49,6.1]],
 3:[["ToeC_R",0.36,3.8]],
 4:[["ToeC_L",0.36,3.1],["ToeC_R",0.44,4.3]],
 5:[["Wing_L",0.40,5.1],["Wing_R",0.40,5.1]],
 6:[["Wing_R",0.44,5.4]],
 7:[["Wing_L",0.44,5.4]],
 8:[["Wing_L",0.44,5.1],["Wing_R",0.44,5.1]],
 9:[["Hand_L",0.44,3.8],["Hand_R",0.44,3.8]],
 10:[["Hand_R",0.33,3.4]],
 11:[["ToeC_R",0.54,3.4]],
 12:[["Hand_L",0.49,3.4],["Hand_R",0.49,3.4]],
 13:[["Hand_R",0.54,4.1],["Hand_L",0.54,4.1]],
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
    var open:=false
    var gain:=0.0
    var last:=Vector3.ZERO
    func _init() -> void:
        points.resize(CAP); stamps.resize(CAP); gains.resize(CAP)
    func reset() -> void:
        head=0; count=0; seeded=false; open=false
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
## 光はどれも同じ設定(半透明・深度を書かない)で、枠線より後に描く
var _mat:=Shots.light(Color.WHITE,false)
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
    _visual.set_meta(&"sera_skip_common_id_outline",true)
    _mat.cull_mode=BaseMaterial3D.CULL_DISABLED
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
        l.open=false
        if not active:
            if l.seeded: l.append(l.last,_t-delta,l.gain)
            l.seeded=false
            continue
        var p:=l.part.to_global(l.anchor)
        if not l.seeded:
            l.reset(); l.last=p; l.seeded=true; l.gain=0.0
            continue
        var d:=p.distance_to(l.last)
        if d>maxf(2.5,l.reach*1.6):
            l.reset(); l.last=p; l.seeded=true
            continue
        var speed:=d/maxf(delta,.001)
        if speed>0.42 and d>.002:
            l.gain=clampf((speed-.35)/3.6,0.24,1.0)
            l.append(l.last,_t-minf(delta,.06),l.gain)
            l.open=true
        l.last=p

func _process(_delta:float) -> void:
    if _id==0 and not _built: return
    var cam:=get_viewport().get_camera_3d()
    if _built: _mesh.clear_surfaces()
    _built=false; _open=false
    if cam!=null:
        for i in _n: _draw_lane(_lanes[i],cam)
    if _open:
        _mesh.surface_end(); _built=true
    _visual.visible=_built

func _draw_lane(l:Lane,cam:Camera3D) -> void:
    var points:=PackedVector3Array(); var ages:=PackedFloat32Array(); var gains:=PackedFloat32Array()
    if l.open and l.part.is_visible_in_tree():
        points.append(l.part.get_global_transform_interpolated()*l.anchor); ages.append(0.0); gains.append(l.gain)
    for n in range(1,l.count+1):
        var k:=posmod(l.head-n,CAP)
        points.append(l.points[k]); ages.append(_t-l.stamps[k]); gains.append(l.gains[k])
    if points.size()<2: return
    var travelled:=0.0
    var eye:=cam.global_position
    var camera_back:=cam.global_basis.z
    var ortho:=cam.projection==Camera3D.PROJECTION_ORTHOGONAL
    var next_side:=Vector3.ZERO
    for b in range(1,points.size()):
        var a:=b-1
        var p:=points[a]; var q:=points[b]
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
        var ga:=(1.-clampf(ages[a]/LIFETIME,0,1))*(1.-travelled/l.reach)
        travelled+=fraction*step
        var gb:=(1.-clampf(lerpf(ages[a],ages[b],fraction)/LIFETIME,0,1))*(1.-travelled/l.reach)
        if b==points.size()-1: gb=0.
        if ga<.008: break
        ga=sqrt(ga); gb=sqrt(gb)          # 尾の先まで見えるように、始めは濃いまま、終わりで急に消える
        var hi:=(0.30+0.70*ga)*sqrt(gains[a])*l.width*.70
        var lo:=(0.30+0.70*gb)*sqrt(gains[b])*l.width*.70
        var pa:=p; var pb:=p.lerp(q,fraction)
        var ra:=prev_side*hi; var rb:=side*lo
        var ca:=Color(.86,.95,1.,ga*.95*sqrt(gains[a]))
        var cb:=Color(.78,.91,1.,gb*.95*sqrt(gains[b]))
        var oa:=Color(.42,.66,.80,ga*.42*sqrt(gains[a]))
        var ob:=Color(.34,.52,.66,gb*.42*sqrt(gains[b]))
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

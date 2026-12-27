extends RefCounted
## Fit the hand around a known mounted grip, not the other way round.
## Wrist/cuff fixed; four articulated digit chains follow their base mounts.
const BodyShape=preload("res://scripts/sera_body_shape.gd")
const Profiles=preload("res://scripts/sera_palm_grip_profiles.gd")
static var _indices:Dictionary={}
static var _regions:Dictionary={}

static func prepare(key:String,role:String,base:Mesh)->Dictionary:
    var data:Dictionary=Profiles.SETS.get(key,{})
    if data.is_empty() or not data.fits.has(role):return {}
    if not _indices.has(key):
        var positional:Dictionary={}
        var rows:Array=data.points
        for i in range(0,rows.size(),4):
            positional[Vector3i(rows[i],rows[i+1],rows[i+2])]=rows[i+3]
        _indices[key]=positional
    var id:=base.get_instance_id()
    if not _regions.has(id):
        var v:PackedVector3Array=base.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
        var expected:Array=data.groups.get(v.size(),[])
        var units:=20000./BodyShape.mesh_hand(base)
        var bank:Array=[]
        if not expected.is_empty():
            for i in expected.size():bank.append(PackedInt32Array())
            var map:Dictionary=_indices[key]
            for j in v.size():
                var stamp:=Vector3i((v[j]*units).round())
                var part:int=map.get(stamp,-1)
                if part<0:
                    bank.clear()
                    break
                bank[part].append(j)
            for i in bank.size():
                if bank[i].size()!=expected[i]:
                    bank.clear()
                    break
        _regions[id]=bank
    var bank:Array=_regions[id]
    if bank.is_empty():return {}
    return {"parts":bank,"scale":data.fits[role].scale,"thumb":data.fits[role].thumb,
        "frame":data.frame,"roots":data.finger_roots}

static func _fade(at:float,frame:Vector3)->float:
    return smoothstep(frame.x,frame.y,at)

static func _fit(p:Vector3,ratio:Vector3,frame:Vector3)->Vector3:
    var delta:=(p-Vector3(frame.x,frame.z,0.))*(ratio-Vector3.ONE)
    return p+delta*_fade(p.x,frame)

static func _gradient(p:Vector3,ratio:Vector3,frame:Vector3)->Basis:
    var t:=clampf((p.x-frame.x)/(frame.y-frame.x),0.,1.)
    var w:=_fade(p.x,frame)
    var d:=6.*t*(1.-t)/(frame.y-frame.x)
    var s:=ratio-Vector3.ONE
    return Basis(Vector3(1.+s.x*(w+(p.x-frame.x)*d),(p.y-frame.z)*s.y*d,p.z*s.z*d),
        Vector3(0.,1.+s.y*w,0.),Vector3(0.,0.,1.+s.z*w))

static func apply(v:PackedVector3Array,n:PackedVector3Array,t:PackedFloat32Array,fit:Dictionary,
        root:Vector3,strength:float)->Vector3:
    var frame:Vector3=fit.frame
    var ratio:=Vector3.ONE.lerp(fit.scale,strength)
    var groups:Array=fit.parts
    for j:int in groups[1]:
        var point:=v[j]
        var jac:=_gradient(point,ratio,frame)
        v[j]=_fit(point,ratio,frame)
        if n.size()==v.size():n[j]=(jac.inverse().transposed()*n[j]).normalized()
        if t.size()==4*v.size():
            var tangent:=(jac*Vector3(t[4*j],t[4*j+1],t[4*j+2])).normalized()
            t[4*j]=tangent.x
            t[4*j+1]=tangent.y
            t[4*j+2]=tangent.z
    var thumb_shift:=_fit(root,ratio,frame)-root
    for j:int in groups[2]:v[j]+=thumb_shift
    for i in 4:
        var anchor:Vector3=fit.roots[i]
        var shift:=_fit(anchor,ratio,frame)-anchor
        for j:int in groups[i+3]:v[j]+=shift
    # Group 0 is the wrist interface. Its geometry normals and all wearable
    # transforms remain exactly the same as before the palm fit.
    return thumb_shift

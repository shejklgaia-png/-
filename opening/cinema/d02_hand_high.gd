## The film grips on the finer hand of the high-model D02. Every grip is keyed as
## rigid folds about the pins of the original hand. The finer hand has other pins,
## longer fingers and a flat rest, so each phalanx is first laid along the old
## one, then carries the same fold about its own pin. The palm never moves.
extends RefCounted

const Data:=preload("res://assets/hand_shapes.gd")
const Shapes:=preload("res://scripts/sera_hand_shapes.gd")
const HAND:="D02_HI"
const BASE:=&"film_hand_base"
## The original shells at rest: thumb, then index, middle, ring and little.
const OLD_PINS:=[Vector3(.039,-.008,-.061),Vector3(.048,-.044,-.074),Vector3(.064,-.080,-.057),
    Vector3(.128,-.010,-.0549),Vector3(.179,-.008,-.0549),Vector3(.209,-.030,-.0549),
    Vector3(.128,-.010,-.0183),Vector3(.187,-.008,-.0183),Vector3(.218,-.030,-.0183),
    Vector3(.128,-.010,.0183),Vector3(.187,-.008,.0183),Vector3(.218,-.030,.0183),
    Vector3(.128,-.010,.0549),Vector3(.179,-.008,.0549),Vector3(.209,-.030,.0549)]
const OLD_WAY:=[Vector3(.24,-.92,-.33),Vector3(.38,-.84,.40),Vector3(.10,-.80,.59),
    Vector3(1.,0.,0.),Vector3(.80,-.60,0.),Vector3(.20,-.98,0.),
    Vector3(1.,0.,0.),Vector3(.72,-.69,0.),Vector3(.05,-1.,0.),
    Vector3(1.,0.,0.),Vector3(.72,-.69,0.),Vector3(.07,-1.,0.),
    Vector3(1.,0.,0.),Vector3(.83,-.55,0.),Vector3(.20,-.98,0.)]

static func owns(mesh:Mesh)->bool:
    return mesh!=null and mesh.has_meta(BASE)

## Fifteen shells for the callers that count them. The points live in the table.
static func shells()->Array:
    var out:=[]
    for i in 15:out.append(PackedInt32Array())
    return out

## Lay the finer hand down like the old one. Nothing happens on the original.
static func fit(hand:Node3D)->void:
    var part:=hand.find_child("D02_arms__Hand_R__Ceramic_and_Frame",true,false) as MeshInstance3D
    if part==null or part.mesh==null or not part.has_meta("sera_high_model") or owns(part.mesh):return
    if not Data.HANDS.has(HAND):return
    var flat:=part.mesh
    var folds:Array[Transform3D]=[]
    folds.resize(15)
    folds.fill(Transform3D.IDENTITY)
    part.mesh=_shape(flat,folds,part.transform)

static func bend(neutral:Mesh,folds:Array[Transform3D],space:Transform3D)->ArrayMesh:
    return _shape(neutral.get_meta(BASE),folds,space)

## Shell order here is thumb first. The table keeps the thumb last.
static func _pin(shell:int)->Vector3:
    return Data.HANDS[HAND].pins[(shell+12)%15]

static var _way:Array=[]
static func _ways(flat:Mesh,who:PackedInt32Array)->Array:
    if not _way.is_empty():return _way
    var far:=[]
    for i in 15:far.append(Vector3.ZERO)
    var v:PackedVector3Array=flat.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
    for i in v.size():
        if who[i]<0:continue
        var shell:=((who[i]>>8)+3)%15
        var from:=v[i]-_pin(shell)
        if from.length_squared()>(far[shell] as Vector3).length_squared():far[shell]=from
    for i in 15:_way.append((far[i] if i%3==2 else _pin(i+1)-_pin(i)).normalized())
    return _way

static func _shape(flat:Mesh,folds:Array[Transform3D],space:Transform3D)->ArrayMesh:
    var who:PackedInt32Array=Shapes._map(HAND,flat,1.)[0]
    var ways:=_ways(flat,who)
    var bones:Array[Transform3D]=[]
    for digit in 5:
        var seat:=_pin(digit*3)
        for k in 3:
            var i:=digit*3+k
            var turn:=folds[i].basis*Basis(Quaternion(ways[i],(OLD_WAY[i] as Vector3).normalized()))
            var bone:=Transform3D(turn,seat-turn*_pin(i))
            bones.append(bone)
            if k<2:seat=bone*_pin(i+1)
    var inverse:=space.affine_inverse()
    for i in 15:bones[i]=inverse*bones[i]*space
    var arr:=flat.surface_get_arrays(0)
    var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
    var n:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
    var g:PackedFloat32Array=arr[Mesh.ARRAY_TANGENT] if arr[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
    for i in v.size():
        if who[i]<0:continue
        var shell:=((who[i]>>8)+3)%15
        var mix:=float(who[i]&255)/255.
        var turn:=bones[shell]
        var at:=turn*v[i]
        if mix>0.:
            at=at.lerp(bones[shell+1]*v[i],mix)
            turn=turn.interpolate_with(bones[shell+1],mix)
        v[i]=at
        n[i]=(turn.basis*n[i]).normalized()
        if not g.is_empty():
            var q:=(turn.basis*Vector3(g[i*4],g[i*4+1],g[i*4+2])).normalized()
            g[i*4]=q.x;g[i*4+1]=q.y;g[i*4+2]=q.z
    arr[Mesh.ARRAY_VERTEX]=v
    arr[Mesh.ARRAY_NORMAL]=n
    if not g.is_empty():arr[Mesh.ARRAY_TANGENT]=g
    var out:=ArrayMesh.new()
    out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
    out.surface_set_material(0,flat.surface_get_material(0))
    out.set_meta(BASE,flat)
    return out

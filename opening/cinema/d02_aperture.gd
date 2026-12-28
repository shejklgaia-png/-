## A recess in the film D02's real local shin, not an added outside carrier.
## Interpolate UV and normals on each retained face. Never modify the source
## Mesh resource, the equipment deck, or the rig used by the game.
extends RefCounted
# 新しい破損外装のすねは、傷の所が前の形より約24mm前にある。傷、配線、当て板が一緒に前へ動く。
const WOUND:=Vector3(.008,-.319,-.1826)
# すねを巻く帯。前は傷と一緒に前へ、後ろはふくらはぎのすぐ外に残す。
const STRAPS:=Transform3D(Vector3(1.02,0.,0.),Vector3(0.,1.,0.),Vector3(0.,0.,1.045),Vector3(0.,0.,-.0155))
# Convex wound coordinates in millimetres, CCW viewed from +z.
const EDGE:=[[-60,-46],[-44,-67],[19,-69],[48,-58],[58,-41],[56,29],[36,67],[-24,71],[-54,51],[-60,23]]
const DEPTH:=.078
var old_frames:Array=[]
static func _vertex(data:Array,id:int,space:Transform3D)->Array:
    return [space*data[Mesh.ARRAY_VERTEX][id]-WOUND,data[Mesh.ARRAY_VERTEX][id],data[Mesh.ARRAY_NORMAL][id],data[Mesh.ARRAY_TEX_UV][id]]
static func _emit(st:SurfaceTool,poly:Array)->void:
    if poly.size()<3:return
    for n in range(1,poly.size()-1):
        var u:Vector3=poly[n][1]-poly[0][1]
        var v:Vector3=poly[n+1][1]-poly[0][1]
        if u.cross(v).length_squared()<.0000000000000004:continue
        for point:Array in [poly[0],poly[n],poly[n+1]]:
            st.set_normal(point[2].normalized())
            st.set_uv(point[3])
            st.add_vertex(point[1])
static func _partition(st:SurfaceTool,poly:Array,normal:Vector3,offset:float)->Array:
    var retained:Array=[]
    var rest:Array=[]
    var previous:Array=poly[-1]
    var before:float=normal.dot(previous[0])-offset
    for current:Array in poly:
        var after:float=normal.dot(current[0])-offset
        if (after>0.)!=(before>0.):
            var u:float=before/(before-after)
            var hit:Array=[]
            for j in 4:hit.append(previous[j].lerp(current[j],u))
            retained.append(hit)
            rest.append(hit)
        if after>0.:retained.append(current)
        else:rest.append(current)
        previous=current
        before=after
    _emit(st,retained)
    return rest

static func _outline(i:int)->Vector3:
    var xy:Array=EDGE[i%EDGE.size()]
    return Vector3(xy[0],xy[1],0.)*.001

func open_on(leg:Node3D)->void:
    for source:MeshInstance3D in leg.find_children("*LowerLeg_L*","MeshInstance3D",true,false):
        if source.get_parent()!=leg or not source.name.begins_with("D02_legs__LowerLeg_L__"):continue
        if not source.mesh or source.mesh.get_surface_count()!=1:continue
        var data:=source.mesh.surface_get_arrays(0)
        if data[Mesh.ARRAY_INDEX] == null or data[Mesh.ARRAY_TEX_UV] == null: continue
        var ids:PackedInt32Array=data[Mesh.ARRAY_INDEX]
        var space:=leg.global_transform.affine_inverse()*source.global_transform
        var st:=SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        var plane:Array=[]
        for j in EDGE.size():
            var a:=_outline(j)
            var b:=_outline(j+1)
            var outward:Vector3=Vector3(b.y-a.y,a.x-b.x,0.).normalized()
            plane.append([outward,outward.dot(a)])
        for k in range(0,ids.size(),3):
            var tri:Array=[_vertex(data,ids[k],space),_vertex(data,ids[k+1],space),_vertex(data,ids[k+2],space)]
            var remain:=_partition(st,tri,Vector3.BACK,DEPTH)
            for p:Array in plane:
                if remain.size()<3:break
                remain=_partition(st,remain,p[0],p[1])
        st.generate_tangents()
        st.index()
        var skin:=st.commit()
        if not skin:continue
        skin.surface_set_material(0,source.mesh.surface_get_material(0))
        old_frames.append([source,source.mesh])
        source.mesh=skin

func restore()->void:
    for pair:Array in old_frames:
        if is_instance_valid(pair[0]):pair[0].mesh=pair[1]
    old_frames.clear()

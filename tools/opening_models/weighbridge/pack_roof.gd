## Packs the raw arrays written by build.py into one scene: the standing roof on
## its bones, the crash that moves them, and the wreck that stays.
## godot --headless -s pack_roof.gd -- RAWDIR OUT.scn
extends SceneTree
var from:=""
func raw(n:String)->PackedByteArray:return FileAccess.get_file_as_bytes(from+"/"+n+".bin")
func snorm(n:String)->PackedByteArray:
    var v:=raw(n).to_vector3_array()
    var out:=PackedByteArray()
    out.resize(v.size()*4)
    for i in v.size():
        for k in 3:out.encode_s8(i*4+k,clampi(roundi(v[i][k]*127.),-127,127))
    return out
func _initialize()->void:
    var a:=OS.get_cmdline_user_args()
    from=a[0]
    var info:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(from+"/index.json"))
    var flags:=(Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)|(Mesh.ARRAY_CUSTOM_RGBA8_SNORM<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
    var top:=Node3D.new()
    top.name="WeighbridgeRoof"
    var frame:=Skeleton3D.new()
    frame.name="Frame"
    top.add_child(frame);frame.owner=top
    var at:=raw("bones").to_vector3_array()
    var skin:=Skin.new()
    for i in at.size():
        frame.add_bone("b%d"%i)
        frame.set_bone_rest(i,Transform3D(Basis.IDENTITY,at[i]))
        skin.add_bind(i,Transform3D(Basis.IDENTITY,-at[i]))
    var ar:=[];ar.resize(Mesh.ARRAY_MAX)
    ar[Mesh.ARRAY_VERTEX]=raw("v").to_vector3_array()
    ar[Mesh.ARRAY_NORMAL]=raw("n").to_vector3_array()
    ar[Mesh.ARRAY_COLOR]=raw("c").to_color_array()
    ar[Mesh.ARRAY_BONES]=raw("b").to_int32_array()
    ar[Mesh.ARRAY_WEIGHTS]=raw("w").to_float32_array()
    ar[Mesh.ARRAY_INDEX]=raw("i").to_int32_array()
    ar[Mesh.ARRAY_CUSTOM0]=raw("v").to_float32_array()
    ar[Mesh.ARRAY_CUSTOM1]=snorm("n")
    var mesh:=ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar,[],{},flags)
    var standing:=MeshInstance3D.new()
    standing.name="Standing"
    standing.mesh=mesh;standing.skin=skin
    standing.custom_aabb=AABB(Vector3(-9.6,-.2,-16.),Vector3(19.2,6.,14.))
    frame.add_child(standing);standing.owner=top
    standing.skeleton=NodePath("..")
    # What the machine left lying: chips and flat sheet, and the heavy timber of
    # it, which does not lie about where the two fight.
    for lot:Array in [["Fallen","e"],["Heavy","t"]]:_lies(top,lot[0],lot[1],flags)
    var pos:=raw("pos").to_vector3_array()
    var rot:=raw("rot").to_vector4_array()
    var n:int=info.frames
    var crash:=Animation.new()
    crash.length=float(n-1)/float(info.fps)
    for i in at.size():
        var p:=crash.add_track(Animation.TYPE_POSITION_3D)
        crash.track_set_path(p,"Frame:b%d"%i)
        var r:=crash.add_track(Animation.TYPE_ROTATION_3D)
        crash.track_set_path(r,"Frame:b%d"%i)
        for t in n:
            var q:Vector4=rot[i*n+t]
            crash.position_track_insert_key(p,t/float(info.fps),pos[i*n+t])
            crash.rotation_track_insert_key(r,t/float(info.fps),Quaternion(q.x,q.y,q.z,q.w).normalized())
        frame.set_bone_pose_position(i,pos[i*n])
        var q0:Vector4=rot[i*n]
        frame.set_bone_pose_rotation(i,Quaternion(q0.x,q0.y,q0.z,q0.w).normalized())
    crash.optimize(.003,.012,2)
    # All of it in one page. Read back across the end of a page, a bone stands still
    # until the next one begins and is a metre further on in one frame.
    crash.compress(4194304,60)
    var lib:=AnimationLibrary.new()
    lib.add_animation("crash",crash)
    var player:=AnimationPlayer.new()
    player.name="Crash"
    player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    player.add_animation_library("",lib)
    top.add_child(player);player.owner=top
    top.set_meta("crash",info)
    var s:=PackedScene.new()
    s.pack(top)
    print("SAVE ",ResourceSaver.save(s,a[1],ResourceSaver.FLAG_COMPRESS)," ",mesh.get_aabb()," ",crash.get_track_count())
    quit()

func _lies(top:Node3D,label:String,tag:String,flags:int)->void:
    var er:=[];er.resize(Mesh.ARRAY_MAX)
    er[Mesh.ARRAY_VERTEX]=raw(tag+"v").to_vector3_array()
    er[Mesh.ARRAY_NORMAL]=raw(tag+"n").to_vector3_array()
    er[Mesh.ARRAY_COLOR]=raw(tag+"c").to_color_array()
    er[Mesh.ARRAY_INDEX]=raw(tag+"i").to_int32_array()
    er[Mesh.ARRAY_CUSTOM0]=raw(tag+"r").to_float32_array()
    er[Mesh.ARRAY_CUSTOM1]=snorm(tag+"m")
    var flat:=ArrayMesh.new()
    flat.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,er,[],{},flags)
    var fallen:=MeshInstance3D.new()
    fallen.name=label
    fallen.mesh=flat;fallen.visible=false
    top.add_child(fallen);fallen.owner=top

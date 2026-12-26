## The weighbridge roof and its end. How it comes down was solved once, against
## the reclaimer's own shape and speed (tools/opening_models/weighbridge), and is
## kept as bone poses. The film only asks where the machine stands: every buckle
## belongs to a place of the machine, so nothing can fold before it is touched.
extends RefCounted
const SCENE:=preload("res://opening/environment/weighbridge_roof.scn")
const COAT:=preload("res://opening/environment/shelter_metal.gdshader")
const DUST:=preload("res://opening/cinema/shelter_dust.gdshader")
const Mill:=preload("res://opening/cinema/foundry/foundry.gd")
const B:=preload("res://opening/cinema/blocking.gd")
const S:=preload("res://opening/cinema/score.gd")
const RISES:=35.         # the roof belongs to the loading yard
const REST:=-10.         # where the machine stands behind what it left
const SWALLOWED:=58.8358032786885  # 08D: from here on only what stays on the ground
var root:Node3D
var standing:MeshInstance3D
var fallen:MeshInstance3D   # flat sheet and splinters: these stay for good
var heavy:MeshInstance3D    # beams, until the cut to where the two will fight
var paint:ShaderMaterial
var _player:AnimationPlayer
var _info:Dictionary
var _props:Array=[]      # [node, rest, key row]
var _shown:float=-1.
var _at:=0.
# Rear posts against the wings, the front beam on the lip.
const BLOWS:=[[.56,Vector3(1.5,1.35,-12.45)],[1.30,Vector3(-2.3,.7,-11.3)],[1.84,Vector3(1.5,1.2,-9.6)],[2.72,Vector3(-.3,1.5,-10.4)]]
# What throws dust: [second, middle, half width, puffs, size, rise].
const PUFFS:=[[.54,Vector3(1.45,2.4,-12.7),.5,4,.75,.25],[.62,Vector3(-3.3,2.6,-12.7),.5,3,.7,.2],[.80,Vector3(-.9,3.0,-12.3),2.4,7,.9,-.35],
    [1.32,Vector3(-.9,.25,-11.8),2.7,9,1.25,.42],[1.45,Vector3(-.7,.3,-10.6),2.6,7,1.1,.36],[1.86,Vector3(1.3,.5,-9.8),.7,4,.8,.35],
    [2.2,Vector3(-1.2,.35,-9.3),2.2,6,1.05,.4],[2.62,Vector3(-.1,1.3,-10.7),1.2,5,.85,.3],[2.95,Vector3(.2,1.35,-9.9),1.2,5,.85,.28],[3.3,Vector3(-.2,1.3,-9.0),1.2,5,.8,.28]]
var _dust:MultiMesh
var _dust_node:MultiMeshInstance3D

func mount(art)->void:
    root=SCENE.instantiate()
    art.pieces.add_child(root)
    standing=root.get_node("Frame/Standing")
    fallen=root.get_node("Fallen")
    heavy=root.get_node("Heavy")
    _player=root.get_node("Crash")
    _info=root.get_meta("crash")
    paint=ShaderMaterial.new()
    paint.shader=COAT
    paint.set_shader_parameter("mill_patina",Mill.mask())
    for part:MeshInstance3D in [standing,fallen,heavy]:
        part.material_override=paint
        part.set_meta("sera_outline_occluder_only",true)
        part.set_meta("FX_NO_OUTLINE",true)
    # The line pass follows the bones, or the machine's ink shows through iron.
    standing.set_meta("sera_outline_share_skin",true)
    _raise_dust()
    for row:Array in [["Seat",art.roof_seat],["Left",art.roof_left_stock],["Right",art.roof_right_stock],["Bin",art.scan_bin]]:
        _props.append([row[1],(row[1] as Node3D).global_transform,_info.props[row[0]]])

## Seconds since the machine passed the mark where the solution begins.
func age(machine_z:float)->float:
    return (machine_z-float(_info.start))/float(_info.speed)

func sample(display:float,machine_z:float)->void:
    var down:=display>=SWALLOWED
    standing.visible=display>=RISES and not down
    fallen.visible=down
    heavy.visible=down and display<80.47     # 11B, which looks the other way
    _at=0.
    if down:
        # For the long run the yard is laid out with the machine farther off;
        # what it left in front of it lies in front of it there too.
        root.position.z=machine_z-REST if display<S.END else 0.
        _rest()
        return
    root.position.z=0.
    for row:Array in _props:(row[0] as Node3D).visible=true
    if not standing.visible:
        _dust_node.visible=false
        return
    if display>=B.ROOF_RUN_IN:_at=age(machine_z)
    _at=clampf(_at,0.,_player.get_animation("crash").length)
    if is_equal_approx(_at,_shown):return
    _shown=_at
    _blow_dust()
    _player.current_animation="crash"
    _player.seek(_at,true)
    if display>=B.RUN_CUT:_clear_her_way()
    for row:Array in _props:_put(row,_at*float(_info.fps))

## The striped post that comes down before the lens would lie under her next
## steps. Across the cut to the run it is an arm's length farther out.
const POST:=[401,409]
func _clear_her_way()->void:
    var bones:=standing.get_parent() as Skeleton3D
    for i in range(POST[0],POST[1]+1):bones.set_bone_pose_position(i,bones.get_bone_pose_position(i)+Vector3.LEFT*1.15)

## Seconds into the crash; zero while the roof stands.
func seconds()->float:
    return _at

## Left to the two who fight here.
func lie()->void:
    root.position.z=0.
    heavy.visible=false
    _rest()

func _rest()->void:
    _at=0.
    _shown=-1.
    standing.visible=false
    fallen.visible=true
    _dust_node.visible=false
    # What stood under the roof has gone the way of the roof.
    for row:Array in _props:(row[0] as Node3D).visible=false

## Where steel is being struck now, and for how long: [world place, seconds].
func strike()->Array:
    if _at<=0.:return []
    for blow:Array in BLOWS:
        var since:=_at-float(blow[0])
        if since>=0. and since<.5:return [blow[1],since]
    return []

func _put(row:Array,frame:float)->void:
    var keys:Array=row[2].keys
    var i:=clampi(int(frame),0,keys.size()-2)
    var u:=clampf(frame-i,0.,1.)
    var a:Array=keys[i]
    var b:Array=keys[i+1]
    var from:Vector3=Vector3(a[0],a[1],a[2]).lerp(Vector3(b[0],b[1],b[2]),u)
    var turn:=Quaternion(a[3],a[4],a[5],a[6]).normalized().slerp(Quaternion(b[3],b[4],b[5],b[6]).normalized(),u)
    var pivot:=Vector3(row[2].at[0],row[2].at[1],row[2].at[2])
    var rest:Transform3D=row[1]
    (row[0] as Node3D).global_transform=Transform3D(Basis(turn)*rest.basis,pivot+from+turn*(rest.origin-pivot))

func _raise_dust()->void:
    var count:=0
    for row:Array in PUFFS:count+=int(row[3])
    var quad:=QuadMesh.new()
    quad.size=Vector2(2.,2.)
    _dust=MultiMesh.new()
    _dust.transform_format=MultiMesh.TRANSFORM_3D
    _dust.use_custom_data=true
    _dust.mesh=quad
    _dust.instance_count=count
    _dust_node=MultiMeshInstance3D.new()
    _dust_node.name="ShelterDustSmoke"
    _dust_node.multimesh=_dust
    _dust_node.custom_aabb=AABB(Vector3(-9.,-1.,-16.),Vector3(18.,8.,16.))
    _dust_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var smoke:=ShaderMaterial.new()
    smoke.shader=DUST
    _dust_node.material_override=smoke
    _dust_node.set_meta("FX_NO_OUTLINE",true)
    _dust_node.visible=false
    root.add_child(_dust_node)

func _blow_dust()->void:
    _dust_node.visible=_at>float(PUFFS[0][0])
    if not _dust_node.visible:return
    var n:=0
    for row:Array in PUFFS:
        for i in int(row[3]):
            var a:=2.39996*float(n)
            var since:=_at-float(row[0])-.05*float(i%3)
            var life:=1.15+.5*absf(sin(a*1.7))
            var age_:=since/life
            if since<=0. or age_>=1.:
                _dust.set_instance_transform(n,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.0001),Vector3(0.,-5.,0.)))
                _dust.set_instance_custom_data(n,Color(1.,0.,0.,0.))
            else:
                var out:=1.-exp(-2.6*since)
                var across:=(2.*fposmod(float(i)*.618+.13*float(n),1.)-1.)*float(row[2])
                var at:Vector3=row[1]+Vector3(across+.45*cos(a)*out,float(row[5])*out*1.3+.18*sin(a*2.3),.55*sin(a)*out+.5+1.3*out)
                var size:=float(row[4])*(.35+.85*out)*(.8+.35*absf(cos(a)))
                _dust.set_instance_transform(n,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),at))
                _dust.set_instance_custom_data(n,Color(age_,fposmod(a*.159,1.),.92*smoothstep(0.,.08,age_)*pow(1.-age_,.8),0.))
            n+=1

## Opening visual only. Instance the already-authored three roof spar pieces:
## original steel meshes and their long axis; narrow the cross-section.
extends RefCounted

const SCALE:=1.83055556
const ROLL:=42.
const SECTION:=Vector3(.63,.61,1.)
const CONTACT_CORNER:=Vector3(.120,-.098,0.)
const SEAT:=Vector3(-.02328246,.29915279,.139)
const PROP_NAME:=&"FilmSalvagedGirder"
const REST_HEIGHT:=&"opening_girder_grip_height"
const SCRAP_FINISH_META:=&"op_scrap_original"
const FACE:=56
var prop:Node3D
var _originals:Array[MeshInstance3D]=[]
var _visible:Array[bool]=[]
var _active:=false

func mount(shaft:Node3D,source:Array[MeshInstance3D],grip:Vector3)->void:
    if not is_instance_valid(shaft) or source.size()!=3:return
    # Keep Standard A's original actual grip at its exact 1.04 local seat.
    # Identify only the two original film-treated broad pieces, not FX or
    # another equipment set. Their gameplay materials are never replaced.
    for child in shaft.get_children():
        if child is MeshInstance3D and child.has_meta(SCRAP_FINISH_META):
            if absf(child.position.z-1.04)<.001:continue
            _originals.append(child)
    if _originals.size()!=2:
        _originals.clear()
        return
    for member in source:
        if not is_instance_valid(member) or not member.mesh:return

    prop=Node3D.new()
    prop.name=PROP_NAME
    prop.set_meta("sera_outline_role","part")
    shaft.add_child(prop)
    # Hold the lower flange's outside corner fixed for ground pickup and crane contact.
    var full:=Basis(Vector3.BACK,deg_to_rad(ROLL)).scaled_local(Vector3.ONE*SCALE)
    prop.transform=Transform3D(full.scaled_local(SECTION),SEAT+full*(CONTACT_CORNER-CONTACT_CORNER*SECTION))
    var sole_y:=INF
    for i in source.size():
        var member:=source[i]
        var part:=MeshInstance3D.new()
        part.name=[&"OriginalSteelWeb",&"OriginalLowerFlange",&"OriginalUpperFlange"][i]
        part.mesh=member.mesh
        part.transform=member.transform
        part.material_override=_finish(i)
        part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        prop.add_child(part)
        var bounds:=part.mesh.get_aabb()
        var placement:=prop.transform*part.transform
        for k in 8:
            sole_y=minf(sole_y,(placement*bounds.get_endpoint(k)).y)
    prop.set_meta(REST_HEIGHT,grip.y-sole_y)
    prop.hide()

static func rest_grip_height(shaft:Node3D)->float:
    var beam:=shaft.get_node_or_null(NodePath(String(PROP_NAME))) as Node3D
    return float(beam.get_meta(REST_HEIGHT,.065)) if is_instance_valid(beam) else .065

func present(in_film:bool)->void:
    if not is_instance_valid(prop):return
    if in_film and not _active:
        _visible.clear()
        for piece in _originals:
            _visible.append(is_instance_valid(piece) and piece.visible)
    if in_film:
        for piece in _originals:
            if is_instance_valid(piece):piece.hide()
    elif _active:
        for i in _originals.size():
            if is_instance_valid(_originals[i]):_originals[i].visible=_visible[i]
    prop.visible=in_film
    _active=in_film

func dispose()->void:
    present(false)
    if is_instance_valid(prop):prop.queue_free()

static func _finish(member:int)->StandardMaterial3D:
    # Cube UV is an existing 3x2 atlas. Paint the recess, exposed cut ends and
    # flange faces in their own UVs; one opaque material per original plate.
    var atlas:=Image.create(3*FACE,2*FACE,false,Image.FORMAT_RGB8)
    var steel:=Color("75858a") if member==0 else Color("9a9b92")
    var primer:=Color("5e7471")
    var grime:=Color("404642")
    var rust_base:=Color("624033")
    var rust_edge:=Color("ae633a")
    var rubbed:=Color("bbc4bd")
    for j in range(2*FACE):
        for i in range(3*FACE):
            var cell:=Vector2i(int(i/FACE),int(j/FACE))
            var u:=float(i%FACE)/float(FACE-1)
            var v:=float(j%FACE)/float(FACE-1)
            var end_face:=cell.y==0 and cell.x!=1
            var flank:=cell==Vector2i(1,0) or cell==Vector2i(0,1)
            var along:=u if flank else v
            var width:=v if flank else u
            var edge:=minf(width,1.-width)
            var rim:=minf(along,1.-along)
            var scab:=sin(31.*u+8.*v+float(member)*1.68)*cos(25.*v-3.*u)
            var pits:=float(posmod(i*103+j*71+i*j*17+member*69,311))/310.
            var depot:=sin(5.7*along+6.2*width+float(member)*1.7)*cos(8.1*width-2.3*along)
            var oxidized:=1.-smoothstep(.033,.16,rim+(scab+.45*depot)*.045)
            oxidized=maxf(oxidized,.85*(1.-smoothstep(.024,.115,edge+.050*scab))*smoothstep(-.49,.44,depot))
            var pocket:=1.-smoothstep(.15,.29,absf(along-(.72-.12*float(member)))+.75*absf(width-(.72-.17*float(member)))+.043*scab)
            oxidized=maxf(oxidized,pocket*.68)
            var deposit:=smoothstep(.12,.93,depot*.63+pits*.32)*(1.-.68*oxidized)
            var color:=steel.lerp(primer,.20+.24*float(member==0)).lerp(grime,deposit*.56)
            if not end_face and along>.42+.024*scab and along<.54+.016*scab:
                color=color.lerp(Color("a4885c"),.36 if member==0 else .18)
            color=color.lerp(rust_base.lerp(rust_edge,smoothstep(.14,.90,pits+scab*.22)),clampf(.86*oxidized,0.,1.))
            if end_face:
                color=color.lerp(rubbed,.30+.18*pits)
            elif edge<.030 and scab+depot>.12 and along>.18 and along<.84:
                color=color.lerp(rubbed,.60)
            atlas.set_pixel(i,j,color)
    atlas.generate_mipmaps()
    var finish:=StandardMaterial3D.new()
    finish.resource_name="Opening girder painted iron: oxide and grit"
    finish.albedo_texture=ImageTexture.create_from_image(atlas)
    finish.roughness=.81
    finish.metallic=.28
    return finish

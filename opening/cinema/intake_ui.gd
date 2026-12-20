## R313 | The scrap recycler's diagnostic. One continuous pan, damage
## windows first, then the red outer envelope. No subtitles or voice cue.
extends Control
const Beats=preload("res://opening/cinema/story_beats.gd")
const S=preload("res://opening/cinema/score.gd")
const M=preload("res://opening/cinema/chase_motion.gd")
const COLD:=Color(.179,.708,1.,.91)
const FAINT:=Color(.20,.633,.969,.39)
const WRONG:=Color(1.,.168,.106,1.)
const AMBER:=Color(1.,.71,.204,.97)
var boxes:Array[Rect2]=[]
var whole:=Rect2()
var result_id:=0
var run:=0.
var sweep:=0.
var locked:=false
var _rig_boxes:Dictionary={}
var _plates:Array=[]
var _records:Dictionary={}

func _ready()->void:
    name="AutomaticSorting"
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    z_index=81
    visible=false

func _bind(cam:Camera3D,p:Vector3,radius:Vector2)->void:
    if cam.is_position_behind(p):return
    var center:=cam.unproject_position(p)
    var half:=Vector2((cam.unproject_position(p+cam.global_basis.x*radius.x)-center).length(),(cam.unproject_position(p+cam.global_basis.y*radius.y)-center).length())
    boxes.append(Rect2(center-half,half*2.))

func _grow(cam:Camera3D,bounds:AABB,pose:Transform3D)->void:
    for k in 8:
        var p:=pose*bounds.get_endpoint(k)
        if cam.is_position_behind(p):continue
        var projected:=cam.unproject_position(p)
        if whole.position.x==INF:whole=Rect2(projected,Vector2.ZERO)
        else:whole=whole.expand(projected)

func _rig_bounds(cast,skel:Skeleton3D)->void:
    if not _rig_boxes.is_empty():return
    var panel:MeshInstance3D=cast.partner.find_child("CRATE_Shell",true,false)
    if not panel:return
    # This R2 skin is rigid per-vertex. Cache joint-local extents once,
    # never project the GLB bind-pose rectangle over an animated partner.
    var skin:=panel.skin
    var slots:Dictionary={}
    for j in skin.get_bind_count():
        var id:=skin.get_bind_bone(j)
        if id<0:id=skel.find_bone(skin.get_bind_name(j))
        slots[j]=[id,skin.get_bind_pose(j)]
    for surface in panel.mesh.get_surface_count():
        var a:=panel.mesh.surface_get_arrays(surface)
        var v:PackedVector3Array=a[0]
        var indices:PackedInt32Array=a[Mesh.ARRAY_BONES]
        var stride:=int(indices.size()/v.size())
        for i in v.size():
            var slot:Array=slots[indices[i*stride]]
            var bone:int=slot[0]
            var p:Vector3=slot[1]*v[i]
            if not _rig_boxes.has(bone):_rig_boxes[bone]=AABB(p,Vector3.ZERO)
            else:_rig_boxes[bone]=(_rig_boxes[bone] as AABB).expand(p)

func _confirm(cam:Camera3D,cast,art,r2:bool)->void:
    whole=Rect2(Vector2(INF,INF),Vector2.ZERO)
    if r2:
        var rig:Skeleton3D=cast.partner.get_meta("sera_crate_rig")
        _rig_bounds(cast,rig)
        for joint:int in _rig_boxes:
            _grow(cam,_rig_boxes[joint],rig.global_transform*rig.get_bone_global_pose(joint))
        for node:Node3D in [art.tread_clip,art.raw_slot]:
            _practicals(cam,node)
    else:
        if _plates.is_empty():
            for n:MeshInstance3D in cast.player.find_children("*","MeshInstance3D",true,false):
                if n.mesh==null or "ViewEdges" in str(n.get_path()) or n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:continue
                _plates.append(n)
        for n:MeshInstance3D in _plates:
            if not is_instance_valid(n) or not n.is_visible_in_tree() or not (n.layers&cam.cull_mask):continue
            _grow(cam,n.mesh.get_aabb(),n.global_transform)
        _practicals(cam,art.patch_amber)
    if whole.position.x==INF:
        whole=Rect2()
        return
    whole=whole.grow(9.*size.x/432.)
    locked=true

func _practicals(cam:Camera3D,node:Node3D)->void:
    if not _records.has(node):
        _records[node]=node.find_children("*","MeshInstance3D",true,false)
    for n:MeshInstance3D in _records[node]:
        if is_instance_valid(n) and n.mesh!=null and n.is_visible_in_tree():
            _grow(cam,n.mesh.get_aabb(),n.global_transform)

func project(d:float,cam:Camera3D,cast,art)->void:
    visible=d>=47.58 and d<50.63
    boxes.clear()
    whole=Rect2()
    locked=false
    if not visible:return
    var at:=M.scan_clock(d)
    var casing:Vector3=art.scan_bin.to_global(Vector3(.032,.352,.017))
    var stump:Vector3=(cast.bones.Chest as Node3D).to_global(Vector3(-.298,.145,.046))
    var shin:Vector3=art.patch_amber.global_position
    var small:Vector3=art.tread_clip.global_position
    var lens:Vector3=cast.joints.ScanOrigin.global_position
    var blue:Vector3=cast.partner.global_position+Vector3(-.064,.651,-.037)
    var white:Vector3=cast.player.global_position+Vector3(.032,.914,-.064)
    var first:=S.edge(at,1.164,1.831)
    var last:=S.edge(at,4.201,4.792)
    var aim:Vector3=(casing+Vector3(.0,.053,.135)).lerp(blue,first).lerp(white,last)
    var bearing:Vector3=(lens-aim).normalized().lerp(Vector3(.19,.671,-.731),.68).normalized().lerp(Vector3(.041,.279,-.959),first).lerp(Vector3(.061,.244,-.968),last).normalized()
    # A stable continuation of the same optic. The last pad and the first
    # full recognition box stay still long enough to read in portrait.
    var release:=S.hold(at,M.CRATE_RESULT_END,3.64,4.189,4.818)
    # Open the framing optically as the scan clears. Pulling back along
    # the new rear-quarter view would move the lens into the raised rake.
    var reach:=lerpf(5.226,5.209,first)+.102*release
    reach=lerpf(reach,5.51,last)
    cam.global_position=aim+bearing*reach
    cam.look_at(aim,Vector3.UP)
    cam.fov=lerpf(39.3,31.7,first)+4.9*release
    if at<1.47:
        result_id=1
        run=clampf(at/1.023,0.,1.)
        if at<1.261:
            if at>.191:_bind(cam,art.pursuit_stage.salvage[0].global_position,Vector2(.353,.354))
            if at>.363:_bind(cam,casing,Vector2(.45,.40))
            if at>.576:_bind(cam,art.pursuit_stage.salvage[1].global_position,Vector2(.278,.31))
            if at>.726:_bind(cam,art.pursuit_stage.salvage[2].global_position,Vector2(.386,.133))
            locked=at>.855
    elif at<4.481:
        result_id=2
        run=clampf((at-1.80)/1.024,0.,1.)
        if at>=2.133 and at<3.147:_bind(cam,small,Vector2(.139,.126))
        if at>=2.504 and at<M.CRATE_RESULT_END:_confirm(cam,cast,art,true)
    else:
        result_id=3
        run=clampf((at-4.711)/1.56,0.,1.)
        if at>5.056:_bind(cam,stump,Vector2(.161,.174))
        if at>5.550:_bind(cam,shin,Vector2(.151,.145))
        if at>6.248:_confirm(cam,cast,art,false)
    sweep=minf(run*1.69,1.)
    queue_redraw()

func _corners(rect:Rect2,col:Color,dist:float,w:float)->void:
    var span:=minf(dist,.38*minf(rect.size.x,rect.size.y))
    for i in [Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)]:
        var tip:Vector2=rect.get_center()+rect.size*.5*i
        draw_line(tip-Vector2(w*i.x*.45,0.),tip-Vector2(span*i.x,0.),col,w)
        draw_line(tip-Vector2(0.,w*i.y*.45),tip-Vector2(0.,span*i.y),col,w)

func _words(pos:Vector2,string:String,pixels:int,tone:Color)->void:
    draw_string(ThemeDB.fallback_font,pos,string,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,tone)

func _draw()->void:
    if not visible or size.x<1.:return
    var scale_px:=size.x/432.
    draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*scale_px)
    var dim:=size/scale_px
    var lower:=dim.y-24.
    draw_rect(Rect2(Vector2.ZERO,dim),Color(.042,.263,.576,.166))
    draw_line(Vector2(16.,63.),Vector2(416.,63.),FAINT,1.)
    draw_line(Vector2(16.,lower-45.),Vector2(416.,lower-45.),FAINT,1.)
    _corners(Rect2(16.,78.,400.,dim.y-162.),COLD,27.,2.5)
    _words(Vector2(19.,48.),"RCV   /   0%d"%result_id,20,COLD)
    _words(Vector2(302.,47.),"%03d     0%d"%[int(run*100.),boxes.size()],18,COLD)
    for i in 33:
        var y:=130.+(dim.y-260.)*i/32.
        var width:=12. if i%4==0 else 5.
        draw_line(Vector2(16.,y),Vector2(16.+width,y),FAINT,1.6)
        draw_line(Vector2(416.,y),Vector2(416.-width,y),FAINT,1.6)
    if sweep<1.:
        var row:=lerpf(102.,dim.y-108.,sweep)
        draw_rect(Rect2(39.,row-18.,354.,18.),Color(.092,.625,1.,.074))
        draw_line(Vector2(39.,row),Vector2(393.,row),Color(.092,.795,1.,.63),1.7)
    for raw in boxes:
        var item:=Rect2(raw.position/scale_px,raw.size/scale_px)
        var ink:=WRONG if locked and result_id==1 else AMBER
        draw_rect(item,Color(ink,.061))
        draw_rect(item,Color(ink,.87),false,1.6)
        _corners(item,ink,14.,3.3)
    if whole.has_area():
        var box:=Rect2(whole.position/scale_px,whole.size/scale_px)
        draw_rect(box,Color(WRONG,.045))
        draw_rect(box,Color(WRONG,.91),false,1.9)
        _corners(box,WRONG,27.,4.5)
    if not locked:
        _words(Vector2(17.,lower-11.),"CLASS   /   ---",20,COLD)
    else:
        draw_rect(Rect2(17.,lower-35.,8.,26.),WRONG)
        _words(Vector2(37.,lower-13.),"SCRAP",23,WRONG)
    for i in 13:
        draw_rect(Rect2(255.+12.*i,lower-30.,8.,15.),COLD if i<=run*13. else FAINT)

## R313. Keyed practicals, all under the private film props; there is
## no physical simulation to reset, no additional audio cue or gameplay.
extends RefCounted
const M=preload("res://opening/cinema/chase_motion.gd")
const S=preload("res://opening/cinema/score.gd")
const B=preload("res://opening/cinema/blocking.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
var pile:Node3D
var cap:Node3D
var salvage:Array[Node3D]=[]
var fasteners:Array[Node3D]=[]
var splinters:Array[Node3D]=[]
var chip:Node3D
var light:OmniLight3D
var saddles:Node3D
var right_seat:Node3D
var left_seat:Node3D
var spark_nodes:Array[MeshInstance3D]=[]
var shoulder_at:=Vector3.ZERO
var collar_at:=Vector3.ZERO

func mount(a)->void:
    _spent(a)
    _bank(a)
    _fragments(a)
    _capture(a)
    for j in 27:
        var n:MeshInstance3D=a._box(a.pieces,Vector3.ZERO,Vector3.ONE,[5,4,5,7,4][j%5])
        n.name="R313_Spark_%02d"%j
        spark_nodes.append(n)
    light=OmniLight3D.new()
    light.name="R313ArcBounce"
    light.light_color=Color("ffc574")
    light.omni_range=1.27
    a.pieces.add_child(light)

func _spent(a)->void:
    # A split drum, the existing copper drive, a bent grille and a
    # sheared pipe do not share a repeated box silhouette or size.
    var drum:Node3D=a._node("R313_OpenDrum",a.scan_bin)
    drum.position=Vector3(-.662,.331,.628)
    drum.rotation=Vector3(1.183,.23,-.18)
    for i in 4:
        var size:float=[.527,.635,.509,.228][i]
        var p:=Vector3(0.,[-.035,.121,.147,.163][i],0.)
        a._disc_at(drum,p,Vector3(size,[.328,.068,.026,.024][i],size),[2,8,0,10][i])
    for i in 7:
        var v:=Basis(Vector3.UP,TAU*i/8.)*Vector3(.189,.166,.00)
        a._disc_at(drum,v,Vector3(.052,.035,.052),3)
    var fin:Node3D=a._node("R313_FoldedFin",a.scan_bin)
    fin.position=Vector3(.683,.237,.032)
    fin.rotation=Vector3(-.235,-.513,.316)
    a._box(fin,Vector3.ZERO,Vector3(.36,.449,.106),1)
    for j in 5:
        var w:float=[.211,.283,.272,.304,.253][j]
        a._box(fin,Vector3(-.012,.15-.069*j,-.068),Vector3(w,.035,.052),10)
    a._box(fin,Vector3(.175,.03,.0),Vector3(.08,.545,.153),8,Vector3(.0,.058,.125))
    var pipe:Node3D=a._node("R313_Gutter",a.scan_bin)
    pipe.position=Vector3(.044,.081,-.622)
    a._pipe(pipe,Vector3(-.285,.011,-.044),Vector3(.144,.015,.136),.139,12)
    a._pipe(pipe,Vector3(.144,.015,.136),Vector3(.293,.126,.026),.123,2)
    a._pipe(pipe,Vector3(.248,.092,.055),Vector3(.281,.121,.03),.162,3)
    for item in [drum,fin,pipe]:
        a._batch_practicals(item)
        salvage.append(item)

func _bank(a)->void:
    var mark:=M.hit_marker()
    pile=a._node("R313_JunkBank")
    pile.global_position=mark
    for i in 4:
        var x:=.96+.38*i
        var z:=.85+.235*i
        var h:float=[.53,.896,1.273,1.43][i]
        a._box(pile,Vector3(x,h*.5-.146,z),Vector3(.41,h,.72),[1,12,8,0][i],Vector3(.13*i,.42+.31*i,.172*(i%2)))
        a._box(pile,Vector3(x+.04,h-.141,z),Vector3(.57,.092,.856),[3,14,10,8][i],Vector3(.176*i,.42+.31*i,.17*(i%2)))
        for j in 3:
            a._box(pile,Vector3(x-.224,h-.27-.068*j,z),Vector3(.038,.033,.361),2,Vector3(.13*i,.42+.31*i,.17*(i%2)))
    for i in 3:
        var p:=Vector3(.788+.121*i,.18+.075*i,.252+.225*i)
        a._disc_at(pile,p,Vector3(.529,.117,.529),[2,3,10][i]).rotation=Vector3(.88,-.44,.191)
        a._disc_at(pile,p+Vector3(-.026,.041,.039),Vector3(.33,.138,.33),0).rotation=Vector3(.88,-.44,.191)
    a._pipe(pile,Vector3(.65,.08,.45),Vector3(.96,.845,.842),.154,3)
    a._pipe(pile,Vector3(.96,.845,.842),Vector3(1.361,.946,.512),.124,1)
    # The open end of a bent section catches the outer cotter. Its lip
    # is at the same position as ShoeR00, not on an unrelated front hub.
    for side:float in [-1.,1.]:
        a._box(pile,Vector3(.665,.062,.309+.086*side),Vector3(.39,.131,.047),13,Vector3(-.06,-.63,.06))
    a._batch_practicals(pile)
    cap=a._node("R313_BuckledLip",pile)
    a._box(cap,Vector3(.146,.015,.066),Vector3(.222,.067,.052),8,Vector3(.0,-.394,.0))
    a._box(cap,Vector3(.073,-.006,.024),Vector3(.061,.067,.048),14,Vector3(0.,-.13,.0))
    # Match the seated keeper nose; offset the tip only, not the scrap bank.
    a._box(cap,Vector3(.04419,-.022,.002),Vector3(.032,.017,.014),10)
    a._batch_practicals(cap)
    chip=a._node("R313_BrokenRim")
    a._box(chip,Vector3.ZERO,Vector3(.041,.022,.052),0,Vector3(.0,.149,.19))
    a._box(chip,Vector3(.018,.006,-.006),Vector3(.014,.026,.043),2,Vector3(.15,.05,.0))
    a._batch_practicals(chip)
    for i in 14:
        var flake:MeshInstance3D=a._box(a.pieces,Vector3.ZERO,Vector3.ONE,[10,8,2,3,1][i%5])
        flake.name="R313_Fleck%02d"%i
        splinters.append(flake)

func bank(a,t:float)->void:
    pile.visible=t>=54. and t<69.65
    a.shard.visible=pile.visible
    var at:=maxf(t-M.HIT,0.)
    var jolt:=S.edge(at,0.,.151)
    var drift:=S.edge(at,.014,.536)
    if pile.visible:
        var q:=Basis(Vector3.UP,1.156)*Basis(Vector3.RIGHT,-.153)
        var p:=M.hit_marker()+Vector3(.436,.042,.181)
        # Reuse the very same spar as the R312 overhead piece, now
        # resting on the bank rather than flying into the front wheel.
        a.shard.global_transform=Transform3D(q*Basis(Vector3.RIGHT,.226*jolt)*Basis(Vector3.UP,-.23*drift),p+Vector3(.18*jolt,-.071*drift,.118*drift))
        cap.position=Vector3(.179*jolt,.056*sin(PI*jolt)-.055*drift,.151*drift)
        cap.rotation=Vector3(-.428*drift,-.815*jolt,-.138*jolt)
    chip.visible=t>=M.HIT+.012 and t<69.65
    if chip.visible:
        var q:=clampf((at-.012)/.432,0.,1.)
        var u:=q*(2.-q)
        chip.global_position=(M.hit_marker()+Vector3(.006,-.056,.081)).lerp(Vector3(2.679,-.018,-.018),u)+Vector3.UP*(.121*sin(PI*q))
        chip.rotation=Vector3(6.29*u,-3.89*u,.071*sin(PI*q))
    for i in splinters.size():
        var flake:=splinters[i]
        var age:=at-.008*(i%5)
        flake.visible=age>0. and t<69.65
        if not flake.visible:continue
        var duration:=.158+.039*(i%7)
        var q:=clampf(age/duration,0.,1.)
        var phi:=2.39996*i
        var p:=M.hit_marker()
        var end:=Vector3(2.292+.409*absf(cos(phi)),S.FLOOR+.012,.12+.248*sin(phi))
        flake.global_position=p.lerp(end,q)+Vector3.UP*sin(PI*q)*(.048+.244*absf(sin(phi*4.)))
        flake.rotation=Vector3(phi*(1.-q),2.512*q+phi,3.41*q*(1.-q))
        flake.scale=Vector3(.011+.023*absf(cos(phi)),.008+.008*(i%2),.014+.058*absf(sin(phi*3.)))

func _fragments(a)->void:
    # Two tiny release fans, followed by rib ends and torn seam strips.
    # All share the old roof materials, not a particle explosion.
    for i in 31:
        var group:Node3D=a._node("R313_CanopyChip_%02d"%i,a.canopy)
        if i%5==0:
            a._disc_at(group,Vector3.ZERO,Vector3(.063,.022,.063),10)
            a._disc_at(group,Vector3(.0,.02,.0),Vector3(.024,.053,.024),8)
        else:
            var n:float=[.058,.133,.091,.215,.243,.071,.097,.170][i%8]
            var w:float=[.068,.093,.049,.052,.105,.037,.055][i%7]
            a._box(group,Vector3.ZERO,Vector3(n,.014,w),[2,1,14,8,2][i%5])
            if i%3==1:
                a._box(group,Vector3(n*.08,.012,w*.39),Vector3(.77*n,.022,.51*w),13 if i%2==0 else 2,Vector3(.592,.07,-.046))
        a._batch_practicals(group)
        fasteners.append(group)

func _cast_off(a,t:float)->void:
    var age:=B.roof_age(t)
    for i in fasteners.size():
        var frag:=fasteners[i]
        var side:=1. if i%2==0 else -1.
        var high:=i>=8
        var release:float=(.047 if side>0. else .242)+.012*(i%4)+(.109+.012*(i%7) if high else .007)
        var sec:float=(age-release)/(B.ROOF_FORCE_SPEED*2.3058)
        frag.visible=sec>=0. and t<54.
        if not frag.visible:continue
        var phi:=i*2.39996
        var y:=3.242-.117*sin(phi) if high else .163+.066*cos(phi)
        var z:=-9.337-.223*absf(sin(phi)) if high else -10.008
        var x:float=-.602+side*(1.072+.658*absf(cos(phi))) if high else -.62+side*1.91
        var vy:=.48+1.021*sin(phi) if high else .61+.982*absf(sin(phi))
        var fall:=(vy+sqrt(vy*vy+19.6*(y-S.FLOOR-.035)))/9.8
        var u:=minf(fall,sec)
        var slide:=clampf(sec-fall,0.,.16)
        var k:=u+.61*slide*(1.-.5*slide/.16)
        var px:=x+side*(.466+.515*cos(phi*.35))*k+side*2.782*S.edge(sec,.298,1.25)
        var pz:=z+(2.341+.841*absf(cos(phi)))*k
        # The loose washers clear the casing before settling. Their
        # angle is bounded by the same ground marker as the two slabs.
        var push:=minf(sec,1.176)
        var ease:=clampf(sec-1.176,0.,.196)
        push+=ease*(1.-.5*ease/.196)
        var clearance:=B.roof_z(release)+4.328+2.3058*push
        pz=maxf(pz,clearance)
        var py:=maxf(S.FLOOR+.035,y+vy*u-4.9*u*u)
        frag.global_position=Vector3(px,py,pz)
        var spin:=1.-S.edge(sec,fall-.127,fall+.08)
        frag.rotation=Vector3((phi+u*(5.32+sin(phi*2.)*2.15))*spin,-phi+u*3.27,(.43*phi-u*6.3)*spin)

# Closed R05 joint frames, in the same metric coordinate system as GRAB.
# Their inverses keep both liners registered on their scoop even during
# the later swing. Neither carrier, shoulder nor grip surface is scaled.
const Rescue=preload("res://opening/cinema/rescue.gd")
var liner_rest:Array[Transform3D]=[]
var slider:Node3D
var tongue:Node3D

func _pad(a,n:Node3D,lo:Vector3,hi:Vector3,colour:int)->void:
    a._box(n,(lo+hi)*.5,hi-lo,colour)

func _capture(a)->void:
    saddles=a._node("R313Capture")
    right_seat=a._node("R313_RightSeat",saddles)
    left_seat=a._node("R313_LeftSeat",saddles)
    for i in 2:
        var axis:=Vector3.RIGHT if i==0 else Vector3.LEFT
        var orient:=Basis(Vector3.UP,-PI*.5)*Basis(axis,Rescue.BITE[i])
        var jaw:=Transform3D(orient,Rescue.GRAB+Vector3((-.196 if i==0 else .196),-.138,0.))
        liner_rest.append(jaw.affine_inverse())
    # One broad wear pad at the driven shoulder and a thinner nesting
    # shoe that reaches across the opposite shoulder to the neck recess.
    _pad(a,right_seat,Vector3(.594,.533,-.132),Vector3(.685,.647,.063),8)
    _pad(a,right_seat,Vector3(.574755,.552,-.095),Vector3(.606,.622,.032),0)
    _pad(a,right_seat,Vector3(.599,.542,.062),Vector3(.667,.617,.076),3)
    _pad(a,left_seat,Vector3(-.684,.694,-.235),Vector3(-.486,.765,-.141),8)
    _pad(a,left_seat,Vector3(-.671,.718,-.149),Vector3(-.501,.763,-.122),3)
    a._batch_practicals(right_seat)
    a._batch_practicals(left_seat)
    slider=a._node("R313_Slide",left_seat)
    _pad(a,slider,Vector3(-.519,.714,-.219),Vector3(-.287,.744,-.134),1)
    _pad(a,slider,Vector3(-.482,.722,-.139),Vector3(-.306,.738,-.129),3)
    a._batch_practicals(slider)
    tongue=a._node("R313_Collar",left_seat)
    _pad(a,tongue,Vector3(-.317,.715,-.195),Vector3(-.149,.737,-.139),10)
    _pad(a,tongue,Vector3(-.180,.700,-.156),Vector3(-.1111,.732,-.096),0)
    a._batch_practicals(tongue)
    saddles.hide()

func _load(a,d:float)->void:
    var crane:Dictionary=a.cast.rescue.crane
    saddles.visible=not crane.is_empty() and a.cast.salvage.is_visible_in_tree()
    if not saddles.visible:return
    left_seat.global_transform=(crane.GrabJaw0 as Node3D).global_transform*liner_rest[0]
    right_seat.global_transform=(crane.GrabJaw1 as Node3D).global_transform*liner_rest[1]
    # Taking load follows closure. Both rails retire before the jaw
    # opens, sliding rearward above the ring instead of through it.
    var clear:=1.-S.hold(Rescue.impact_clock(d),68.763,68.861,76.607,76.718)
    slider.position=Vector3(-.211,.0,-.006)*clear
    tongue.position=Vector3(-.404,.0,-.014)*clear+Vector3(.0,.006,-.044)*S.edge(clear,.005,.217)
    shoulder_at=right_seat.global_transform*Vector3(.574755,.569,-.006)
    collar_at=tongue.global_transform*Vector3(-.1111,.700,-.096)

func _arcs(a,t:float,d:float)->void:
    var now:=Beats.pace_time(d)
    var start:=Beats.pace_time(59.90)
    var origin:=M.hit_marker()+Vector3(.02038,-.01626,.00093)
    var moved:=false
    var duration:=.339
    if d>=67.985 and d<70.3:
        moved=true
        start=Beats.pace_time(68.820)
        origin=shoulder_at
        duration=.269
        if d>=69.074:
            origin=collar_at
            start=Beats.pace_time(69.074)
            duration=.242
        if d>=69.474:
            origin=shoulder_at
            start=Beats.pace_time(69.474)
            duration=.219
    var dt:=now-start
    light.visible=dt>=0. and dt<.135
    if light.visible:
        light.global_position=origin+Vector3(.086,.012,.074)
        light.light_energy=(1.-dt/.135)*(.78 if moved else 1.21)
    for i in spark_nodes.size():
        var n:=spark_nodes[i]
        var phi:=2.399967*i
        var age:=dt-.0087*(i%8)
        var ttl:=duration*(.68+.32*absf(sin(2.229*phi)))
        n.visible=age>=0. and age<ttl and (not moved or i<22)
        if not n.visible:continue
        var aim:=Vector3(.55+.948*absf(sin(phi)),.42+1.986*sin(phi*4.),-1.38+1.023*cos(phi))
        if moved:
            # From the actual seam, fan out beyond the near rim of the
            # scoop. A few hot tips should clear its visible silhouette.
            var side:=1. if origin==shoulder_at else -1.
            aim=Vector3(side*(.69+1.086*absf(cos(phi))),.131+1.873*sin(phi),1.784+1.543*cos(phi*.53))
        var velocity:=aim+Vector3.DOWN*9.8*age
        var head:=origin+age*aim+Vector3.DOWN*4.9*age*age
        var length:=(.053+.121*absf(cos(phi*1.27)))*(.83 if moved else 1.)
        a._bar(n,head-velocity.normalized()*minf(length,velocity.length()*(age+.001)),head,.005+.010*(1.-age/ttl))
        if head.y<S.FLOOR:n.hide()

func sample(a,t:float,d:float)->void:
    _cast_off(a,t)
    _load(a,d)
    _arcs(a,t,d)

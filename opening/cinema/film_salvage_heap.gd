extends RefCounted
## Film-only R335C. The real broken-tool mass is instanced late; the original
## geography, action and tools in 03–04 are untouched. These are practical
## supports, hoods and packing pieces, not screen-space masks.
const S=preload("res://opening/cinema/score.gd")
var root:Node3D
var mass:Node3D
var loose:Array[Node3D]=[]
# (wood/metal rests remain independent of the boards). Offset from Crate
# remains >3m in Z for the main bank. Sera approaches on the open x<.55 side.
const CHIPS := [
    # The heavy bent lid over the blue-gray plate drags only once its
    # uncovered handle loads. The far rail catches it at the end.
    [
        3.603,3.680,3.826,4.14,
        Vector3(.810,.342,.910),Vector3(1.028,.485,.936),Vector3(1.977,.599,.971),Vector3(2.098,.333,.866),
        Vector3(1.361,-.539,.13),Vector3(1.32,-.47,.19),Vector3(1.35,-.23,.31),Vector3(.17,.22,1.32),
        Vector3(1.06,.032,.945),1,
    ],
    [
        3.72,3.84,4.04,4.19,
        Vector3(1.265,.580,.651),Vector3(1.535,.645,.668),Vector3(1.957,.418,.715),Vector3(2.206,.292,.632),
        Vector3(-.129,.22,.32),Vector3(-.18,.31,.64),Vector3(.44,.5,.94),Vector3(.25,.41,1.10),
        Vector3(.142,.067,.190),13,
    ],
    [
        9.342,9.402,9.594,9.95,
        Vector3(.552,.279,-.643),Vector3(.650,.738,-.616),Vector3(1.918,.637,-.534),Vector3(2.021,.353,-.523),
        Vector3(1.781,.662,.037),Vector3(1.81,.61,-.12),Vector3(2.08,.42,-.65),Vector3(2.60,.52,-.98),
        Vector3(.944,.035,.995),13,
    ],
    [
        9.46,9.59,9.77,9.94,
        Vector3(.856,.624,-.483),Vector3(1.155,.708,-.483),Vector3(1.802,.508,-.560),Vector3(2.006,.379,-.585),
        Vector3(.05,-.23,.63),Vector3(.10,-.16,.61),Vector3(.41,.38,1.04),Vector3(.39,.50,.98),
        Vector3(.177,.081,.146),2,
    ],
]

func prepare(a,mark:Vector3)->Node3D:
    root=a._node("ScreeningSalvageMound")
    a.forging=true
    root.position=mark
    root.hide()
    # A backed retaining ridge, not cover sunk through a prop. The two stock
    # lanes are open on the actor side and their rims have broken edges.
    var apron:Node3D=a._node("LowerScreeAndArches",root)
    # Recess the fixed ridge behind the stock. The movable rims and
    # the board contact marks still occupy their original sockets.
    apron.position=Vector3(.645,0.,.16)
    for g:Array in [
        [Vector3(2.057,.158,.036), Vector3(.543,.352,.910),0,Vector3(.122,-.014,.08)],
        [Vector3(1.771,.124,1.420),Vector3(.432,.292,.381),13,Vector3(-.28,-.11,.09)],
        [Vector3(1.584,.187,1.174),Vector3(.485,.136,.298),1,Vector3(.25,-.05,.11)],
        [Vector3(1.713,.268,1.047),Vector3(.575,.059,.405),2,Vector3(-.17,.04,.091)],
        [Vector3(1.323,.079,-.013),Vector3(.358,.214,.273),13,Vector3(.126,.231,.09)],
        [Vector3(1.481,.151,-.251),Vector3(.472,.143,.361),1,Vector3(-.10,-.25,.18)],
        [Vector3(1.801,.192,.803), Vector3(.385,.452,.492),1,Vector3(.049,-.163,.131)],
        [Vector3(1.635,.432,.869), Vector3(.420,.109,.573),13,Vector3(.05,.405,-.241)],
        [Vector3(1.553,.480,.598), Vector3(.454,.083,.383),2,Vector3(-.165,.24,.114)],
        [Vector3(1.511,.332,-.219), Vector3(.354,.551,.368),1,Vector3(-.01,.21,.104)],
        [Vector3(1.426,.525,-.399), Vector3(.424,.067,.556),0,Vector3(.04,.253,-.179)],
        [Vector3(1.795,.457,.173), Vector3(.478,.641,.459),0,Vector3(.177,.15,-.084)],
        [Vector3(1.966,.663,-.126), Vector3(.497,.131,.765),13,Vector3(-.303,-.04,.103)],
        [Vector3(2.169,.245,.412), Vector3(.834,.346,.495),13,Vector3(.13,.08,.25)],
        [Vector3(2.276,.245,.546), Vector3(.706,.083,.649),2,Vector3(.11,.23,-.24)],
        [Vector3(2.190,.107,-.900), Vector3(.688,.278,.590),13,Vector3(-.15,-.22,.03)],
        [Vector3(2.194,.218,-1.029), Vector3(.882,.175,.445),2,Vector3(.01,-.16,-.05)],
        [Vector3(2.198,.274,-1.113), Vector3(.627,.072,.587),1,Vector3(.01,-.20,-.05)],
        [Vector3(2.270,.497,-.594), Vector3(.366,.971,.341),0,Vector3(-.30,.15,.132)],
        [Vector3(1.941,.675,-.674), Vector3(.165,.321,.980),1,Vector3(.24,-.08,.137)],
        [Vector3(1.478,.163,-1.908), Vector3(.715,.309,.541),2,Vector3(-.09,.10,-.06)],
        [Vector3(.956,.319,-1.941), Vector3(.532,.695,.698),13,Vector3(.01,-.06,-.05)],
        [Vector3(.617,.253,-1.974), Vector3(.405,.428,.498),0,Vector3(.13,-.30,-.03)],
        [Vector3(.441,.07,-1.698), Vector3(.481,.176,.511),1,Vector3(.02,-.176,.034)],
        [Vector3(2.381,.759,-1.028), Vector3(.448,.178,.856),13,Vector3(-.128,-.47,.32)],
    ]:
        a._box(apron,g[0],g[1],g[2],g[3])
    var crest:Node3D=a._node("BurstToolFrame",apron)
    # One recognizable buckled bridge spans the old stack behind the active
    # pockets. Both feet are sunk into deep settled scraps, not floating.
    a._pipe(crest,Vector3(.347,.085,-1.915),Vector3(1.287,.861,-1.858),.178,13)
    a._pipe(crest,Vector3(1.279,.846,-1.861),Vector3(2.154,1.464,-1.653),.161,1)
    a._pipe(crest,Vector3(2.146,1.490,-1.661),Vector3(2.711,.506,-1.893),.152,13)
    a._pipe(crest,Vector3(1.392,.935,-1.904),Vector3(1.690,.972,-2.657),.105,0)
    a._pipe(crest,Vector3(1.676,.964,-2.666),Vector3(2.787,.114,-2.742),.091,2)
    for i:int in 3:
        a._box(crest,Vector3(1.42+i*.292,.981+i*.13,-1.798),Vector3(.139,.162,.184),[0,2,13][i],Vector3(.29,.14,.42))
    a._batch_practicals(apron)
    for i:int in CHIPS.size():
        var k:Array=CHIPS[i]
        var object:Node3D=a._node("LooseSalvageRim_%d"%i,root)
        var dim:Vector3=k[12]
        if i%2==0:
            var shape:Array=[[-481,-332],[-380,-464],[-102,-487],[86,-404],[451,-492],[533,-284],[463,23],[491,395],[312,464],[-137,380],[-430,447],[-491,181]]
            if i==2:shape=[[-390,-335],[-272,-473],[-71,-393],[358,-466],[419,-260],[359,19],[440,279],[320,483],[25,443],[-96,369],[-399,458],[-479,143]]
            a._sheet(object,shape,-.028,.012,k[13])
            a._box(object,Vector3(-.262,-.02,-.023),Vector3(.057,.677,.067),0,Vector3(0.,0.,.17))
            a._box(object,Vector3(.158,.26,.029),Vector3(.379,.055,.038),2,Vector3(.40,.0,-.187))
            a._box(object,Vector3(.329,-.06,.022),Vector3(.260,.065,.012),13,Vector3(.005,0.,.37))
            a._box(object,Vector3(-.117,-.341,.039),Vector3(.388,.034,.048),0,Vector3(-.029,.02,-.11))
            a._box(object,Vector3(-.075,.137,.016),Vector3(.338,.175,.012),13,Vector3(.012,.0,-.24))
            a._box(object,Vector3(-.327,.248,.036),Vector3(.084,.166,.022),8,Vector3(-.071,0.,.17))
            a._box(object,Vector3(.268,-.207,.021),Vector3(.161,.135,.011),2,Vector3(.03,.093,-.292))
        else:
            a._box(object,Vector3.ZERO,dim,k[13],Vector3(.08,-.12,.03))
            a._box(object,Vector3(-dim.x*.27,dim.y*.53,0.),Vector3(dim.x*.25,.014,dim.z*.73),13)
            a._box(object,Vector3(dim.x*.32,dim.y*.22,0.),Vector3(dim.x*.38,dim.y*.37,dim.z*.72),8,Vector3(0.,.14,-.17))
        a._batch_practicals(object)
        loose.append(object)
    a.forging=false
    sample(0.)
    return root

func adopt_existing(src:Node3D)->void:
    if not is_instance_valid(root) or mass!=null:return
    mass=src.duplicate(0) as Node3D
    mass.name="FormerCollapsedJunkBank_Instanced"
    root.add_child(mass)
    mass.position=Vector3(1.75,-.015,-1.075)
    mass.scale=Vector3(.86,1.04,.91)
    mass.rotation.y=PI
    # Match the 03 heap's fixed weathered solids and occlusion, not its
    # moveable discarded tools, prior terrain or acting.
    for part:Node in root.find_children("*","MeshInstance3D",true,false):
        part.set_meta("sera_outline_occluder_only",true)
        part.set_meta("sera_cinema_rigid_id",true)

func sample(q:float)->void:
    for i:int in loose.size():
        var k:Array=CHIPS[i]
        var p:Vector3=k[4]
        var b:Vector3=k[8]
        if q>=float(k[3]):
            p=k[7]
            b=k[11]
        elif q>float(k[0]):
            var j:=0 if q<float(k[1]) else (1 if q<float(k[2]) else 2)
            var blend:=S.edge(q,float(k[j]),float(k[j+1]))
            p=(k[4+j] as Vector3).lerp(k[5+j],blend)
            b=(k[8+j] as Vector3).lerp(k[9+j],blend)
        loose[i].position=p
        loose[i].rotation=b

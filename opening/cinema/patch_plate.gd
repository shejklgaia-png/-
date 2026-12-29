## The two salvaged plates of the repair: the ochre one that closes D02's shin
## and the teal one that closes R2's vent. Real bevels, pressed panels, bolts and
## worn rims. An outline is the contact outline the claws and hands were staged
## on, in millimetres; never move it, nor the two faces (inner, outer), in metres.
extends RefCounted

const STEEL:=Color("8e979a")
const BARE:=Color("c3c8c4")
const RUST:=Color("6b3d28")
const DARK:=Color("1c252d")
const IVORY:=Color("c9c4b2")

# --- the ochre blank ---------------------------------------------------------
const OCHRE:=Color("b87a2c")
## Before any cut. Whatever edge of a later piece is not on this outline was cut
## a moment ago: it is bare, bright and has no bevel yet.
const BLANK:=[[-119,-133],[78,-133],[78,68],[54,97],[-119,97]]
const OUTER:=-.006
const INNER:=.00816

# --- the teal cover ----------------------------------------------------------
const TEAL:=Color("2f6f78")
const COVER:=[[-86,-54],[-72,-70],[36,-70],[36,-54],[80,-54],[80,24],[56,24],[56,56],[18,71.6],[-86,71.6]]

var st:=SurfaceTool.new()
var at:=Vector2.ZERO
var side:=1.
var clip:=PackedVector2Array()
var flake:=1.

static func ochre(art,root:Node3D,outline:Array,offset:=Vector3.ZERO)->void:
    var b:=new()
    b.at=Vector2(offset.x,offset.y)*1000.
    b.side=-1.
    var line:=b._line(outline,true)
    var bevel:=PackedFloat32Array()
    var fresh:Array=[]
    for i in line.size():
        var cut:=not _on_rim(line[i],line[(i+1)%line.size()],_points(BLANK))
        fresh.append(cut)
        bevel.append(1. if cut else 5.)
    b._begin()
    b.clip=b._slab(line,bevel,INNER,OUTER,OCHRE,fresh,11)
    # A pressed field, an ivory lot bar and three stencilled slashes.
    # The offcuts lie outside the pressed field.
    if offset==Vector3.ZERO:b._slab(b._line([[-26,-62],[44,-62],[53,-53],[53,48],[41,64],[-26,64],[-37,53],[-37,-50]]),b._even(8,3.4),OUTER,OUTER-.0016,OCHRE.lightened(.05),[],12,true)
    b._mark([[-29,-46],[-18,-46],[-18,46],[-29,46]],OUTER-.0021,IVORY)
    for j in 3:
        var x:=0.+15.*j
        b._mark([[x-5.,-44.],[x+3.,-44.],[x+13.,-24.],[x+5.,-24.]],OUTER-.0021,DARK)
    b._mark([[4,34],[42,34],[42,39],[4,39]],OUTER-.0021,OCHRE.darkened(.38))
    for x in [-44.,64.]:
        for y in [-68.,76.]:
            b._bolt(Vector2(x-(4. if x>0. and y>0. else 0.),y),7.5,OUTER)
    b._chips(29,30,OUTER-.0005,-119.,78.,-133.,97.)
    b._finish(art,root)

static func teal(art,root:Node3D)->void:
    var b:=new()
    b._begin()
    var line:=b._line(COVER)
    # The bead is laid on the edge at x=80: that one stays square.
    var bevel:=PackedFloat32Array([5.,5.,3.,3.,.6,4.,4.,5.,5.,5.])
    b.clip=b._slab(line,bevel,0.,.010,TEAL,[],31)
    b._slab(b._line([[-62,-42],[30,-42],[38,-34],[38,42],[4,55],[-62,55],[-70,47],[-70,-34]]),b._even(8,4.),.010,.0135,TEAL.lightened(.09),[],32,true)
    # Three pressed louvres: a dark mouth below, a sloped hood above it.
    for j in 3:
        var y:=-22.+22.*j
        b._mark([[-54,y-7.],[24,y-7.],[24,y+3.],[-54,y+3.]],.0139,DARK)
        b._hood(-57.,27.,y-2.,y+10.,.0135,.0195,TEAL.lightened(.14))
    b._slab(b._line([[46,-46],[72,-46],[72,-10],[46,-10]]),b._even(4,2.4),.010,.0125,Color("a9671f"),[],33,true)
    b._mark([[-83,-20],[-76,-20],[-76,38],[-83,38]],.0106,IVORY)
    for p in [Vector2(-74,-56),Vector2(24,-57),Vector2(66,12),Vector2(-74,60)]:b._bolt(p,6.,.010)
    b._chips(57,24,.0105,-86.,80.,-70.,71.)
    b._finish(art,root)

# --- building ----------------------------------------------------------------
static func _points(xy:Array)->PackedVector2Array:
    var out:=PackedVector2Array()
    for p in xy:out.append(Vector2(p[0],p[1]))
    return out

## In blank coordinates, counter-clockwise.
func _line(xy:Array,moved:=false)->PackedVector2Array:
    var out:=_points(xy)
    if moved:
        for i in out.size():out[i]+=at
    if Geometry2D.is_polygon_clockwise(out):out.reverse()
    return out

func _even(n:int,w:float)->PackedFloat32Array:
    var out:=PackedFloat32Array()
    out.resize(n)
    out.fill(w)
    return out

static func _on_rim(a:Vector2,b:Vector2,rim:PackedVector2Array)->bool:
    for i in rim.size():
        var p:=rim[i]
        var q:=rim[(i+1)%rim.size()]
        if Geometry2D.get_closest_point_to_segment(a,p,q).distance_to(a)<.6 and Geometry2D.get_closest_point_to_segment(b,p,q).distance_to(b)<.6:return true
    return false

func _begin()->void:
    st.begin(Mesh.PRIMITIVE_TRIANGLES)

func _v(p:Vector2,z:float)->Vector3:
    return Vector3((p.x-at.x)*.001,(p.y-at.y)*.001,z)

func _tri(a:Vector3,b:Vector3,c:Vector3,out:Vector3,color:Color)->void:
    var n:=(b-a).cross(c-a)
    if n.length_squared()<1e-16:return
    var rows:=[a,b,c] if n.dot(out)<0. else [a,c,b]
    n=n.normalized()*(1. if n.dot(out)>0. else -1.)
    for p:Vector3 in rows:
        st.set_color(color)
        st.set_normal(n)
        st.set_uv(Vector2(p.x+.5,p.y+.5))
        st.add_vertex(p)

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,out:Vector3,color:Color)->void:
    _tri(a,b,c,out,color)
    _tri(a,c,d,out,color)

func _fill(line:PackedVector2Array,z:float,out:float,color:Color)->void:
    var ids:=Geometry2D.triangulate_polygon(line)
    for i in range(0,ids.size(),3):
        _tri(_v(line[ids[i]],z),_v(line[ids[i+1]],z),_v(line[ids[i+2]],z),Vector3(0.,0.,out),color)

static func _inset(line:PackedVector2Array,w:PackedFloat32Array)->PackedVector2Array:
    var out:=PackedVector2Array()
    var n:=line.size()
    for i in n:
        var u:=(line[i]-line[(i+n-1)%n]).normalized()
        var v:=(line[(i+1)%n]-line[i]).normalized()
        var a:=line[i]+Vector2(-u.y,u.x)*w[(i+n-1)%n]
        var b:=line[i]+Vector2(-v.y,v.x)*w[i]
        var hit=Geometry2D.line_intersects_line(a,u,b,v)
        out.append(hit if hit!=null else b)
    return out

static func _grain(p:Vector2,salt:int)->float:
    return fposmod(sin(p.x*12.9898+p.y*78.233+float(salt)*37.719)*43758.5453,1.)

## A solid with a bevelled rim. Returns the outline of its face.
func _slab(line:PackedVector2Array,w:PackedFloat32Array,inner:float,outer:float,color:Color,fresh:Array,salt:int,pressed:=false)->PackedVector2Array:
    var face:=_inset(line,w)
    _fill(face,outer,side,color)
    if not pressed:_fill(line,inner,-side,color.darkened(.45))
    for i in line.size():
        var j:=(i+1)%line.size()
        var way:=(line[j]-line[i]).normalized()
        var out:=Vector3(way.y,-way.x,0.)
        var cut:bool=i<fresh.size() and fresh[i]
        var drop:=inner if pressed else outer-side*minf(w[i]*.001*.62,absf(outer-inner)*.6)
        # Short lengths of rim, each its own wear: paint, primer or bare metal.
        # The lengths are laid out on the blank, so a cut never repaints them.
        var from:=line[i].dot(way)
        var span:=line[i].distance_to(line[j])
        var marks:=PackedFloat32Array([0.])
        if not pressed and not cut:
            var next:=(floorf(from/9.)+1.)*9.-from
            while next<span-.01:
                if next>.01:marks.append(next/span)
                next+=9.
        marks.append(1.)
        for k in marks.size()-1:
            var a:=line[i].lerp(line[j],marks[k])
            var b:=line[i].lerp(line[j],marks[k+1])
            var c:=face[i].lerp(face[j],marks[k+1])
            var d:=face[i].lerp(face[j],marks[k])
            var tone:=color.lightened(.17)
            if cut:tone=BARE
            elif not pressed:
                var cell:=line[i]+way*((floorf((from+span*(marks[k]+marks[k+1])*.5)/9.)+.5)*9.-from)
                var g:=_grain(cell.round(),salt)
                if g<.13:tone=STEEL.lerp(color,.25)
                elif g<.30:tone=RUST.lerp(color,.30)
            _quad(_v(a,drop),_v(b,drop),_v(c,outer),_v(d,outer),out+Vector3(0.,0.,side),tone)
        if not pressed:
            _quad(_v(line[i],inner),_v(line[j],inner),_v(line[j],drop),_v(line[i],drop),out,(BARE.darkened(.14) if cut else color.darkened(.3)))
    return face

## Paint on the face, trimmed with the sheet itself.
func _mark(xy:Array,z:float,color:Color)->void:
    for piece in Geometry2D.intersect_polygons(_line(xy),clip):_fill(piece,z,side,color)

func _hood(x0:float,x1:float,y0:float,y1:float,low:float,high:float,color:Color)->void:
    var a:=_v(Vector2(x0,y1),low)
    var b:=_v(Vector2(x1,y1),low)
    var c:=_v(Vector2(x1-3.,y0),high)
    var d:=_v(Vector2(x0+3.,y0),high)
    var e:=_v(Vector2(x0+3.,y0),low)
    var f:=_v(Vector2(x1-3.,y0),low)
    _quad(a,b,c,d,Vector3(0.,.4,side),color)
    _quad(d,c,f,e,Vector3.DOWN,DARK)
    _tri(a,d,e,Vector3.LEFT,color.darkened(.25))
    _tri(b,c,f,Vector3.RIGHT,color.darkened(.25))

func _bolt(p:Vector2,r:float,z:float)->void:
    if not Geometry2D.is_point_in_polygon(p,clip):return
    var low:=PackedVector2Array()
    var head:=PackedVector2Array()
    for k in 10:low.append(p+Vector2.from_angle(TAU*k/10.)*r)
    for k in 6:head.append(p+Vector2.from_angle(TAU*k/6.+.3)*r*.62)
    for row in [[low,z,.0016,DARK.lightened(.16)],[head,z+side*.0016,.0036,STEEL]]:
        var line:PackedVector2Array=row[0]
        var top:float=row[1]+side*row[2]
        var rim:=_inset(line,_even(line.size(),r*.14))
        _fill(rim,top,side,row[3])
        for i in line.size():
            var j:=(i+1)%line.size()
            var out:=(line[i]+line[j])*.5-p
            _quad(_v(line[i],row[1]),_v(line[j],row[1]),_v(rim[j],top),_v(rim[i],top),Vector3(out.x,out.y,0.).normalized()+Vector3(0.,0.,side*.4),row[3].lightened(.12))

## Flaked paint: most of it hugs the rim, a little lies in the field.
func _chips(salt:int,count:int,z:float,x0:float,x1:float,y0:float,y1:float)->void:
    var dice:=RandomNumberGenerator.new()
    dice.seed=salt
    for k in count:
        var p:=Vector2(dice.randf_range(x0,x1),dice.randf_range(y0,y1))
        var size:=(1.6+7.*pow(dice.randf(),2.2))*flake
        var stretch:=Vector2.ONE
        if k%5!=0:
            # Drawn to the nearest side of the whole blank, and along it.
            var gap:=[p.x-x0,x1-p.x,p.y-y0,y1-p.y]
            var near:=gap.find(gap.min())
            var hug:=dice.randf_range(2.,7.)*flake
            stretch=Vector2(.75,1.9) if near<2 else Vector2(1.9,.75)
            if near==0:p.x=x0+hug
            elif near==1:p.x=x1-hug
            elif near==2:p.y=y0+hug
            else:p.y=y1-hug
        var turn:=dice.randf()*TAU
        var ring:Array=[]
        var core:Array=[]
        for j in 9:
            var way:=Vector2.from_angle(turn+TAU*j/9.)*size*dice.randf_range(.55,1.2)*stretch
            ring.append([p.x+way.x,p.y+way.y])
            core.append([p.x+way.x*.55,p.y+way.y*.55])
        _mark(ring,z,RUST)
        if size>4.2:_mark(core,z+side*.0003,STEEL)

func _finish(art,root:Node3D)->void:
    var paint:StandardMaterial3D=art._surface(Color.WHITE)
    paint.vertex_color_use_as_albedo=true
    paint.vertex_color_is_srgb=true
    art._mesh(root,st.commit(),Vector3.ZERO,Vector3.ONE,paint)

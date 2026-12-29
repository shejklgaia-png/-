## Solid scrap for the film's own hardware: bars with a bevel of constant width,
## chamfered drums and plates with a worn rim. The outer size is always the size
## asked for, so hands, treads and hooks meet the same faces as before.
extends "res://opening/cinema/patch_plate.gd"

static func _worn(color:Color,p:Vector3,salt:int)->Color:
    var g:=_grain(Vector2(roundf(p.x*900.)+roundf(p.z*370.),roundf(p.y*900.)-roundf(p.z*510.)),salt)
    if g<.13:return STEEL.lerp(color,.30)
    if g<.28:return RUST.lerp(color,.40)
    return color.lightened(.15)

## A bar or block of the given size, bevelled along all twelve edges.
static func bar(size:Vector3,color:Color)->ArrayMesh:
    var b:=new()
    b._begin()
    var h:=size.abs()*.5
    var least:=minf(h.x,minf(h.y,h.z))
    var w:=clampf(least*.30,.0004,.007)
    var salt:=int(size.x*7000.+size.y*3000.+size.z*1000.)%97
    for axis in 3:
        var u:=(axis+1)%3
        var v:=(axis+2)%3
        for s:float in [-1.,1.]:
            var out:=Vector3.ZERO
            out[axis]=s
            var ring:Array[Vector3]=[]
            for c:Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
                var p:=Vector3.ZERO
                p[axis]=s*h[axis]
                p[u]=c.x*(h[u]-w)
                p[v]=c.y*(h[v]-w)
                ring.append(p)
            b._quad(ring[0],ring[1],ring[2],ring[3],out,color)
        # The four edges that run along this axis.
        for a:float in [-1.,1.]:
            for c:float in [-1.,1.]:
                var out:=Vector3.ZERO
                out[u]=a
                out[v]=c
                var steps:=clampi(int(size.abs()[axis]/.045),1,24)
                for k in steps:
                    var row:Array[Vector3]=[]
                    for e:float in [float(k)/steps,float(k+1)/steps]:
                        for side_u:bool in [true,false]:
                            var p:=Vector3.ZERO
                            p[axis]=lerpf(-(h[axis]-w),h[axis]-w,e)
                            p[u]=a*(h[u]-(0. if side_u else w))
                            p[v]=c*(h[v]-(w if side_u else 0.))
                            row.append(p)
                    b._quad(row[0],row[1],row[3],row[2],out,_worn(color,(row[0]+row[3])*.5,salt))
    for x:float in [-1.,1.]:
        for y:float in [-1.,1.]:
            for z:float in [-1.,1.]:
                var c:=Vector3(x,y,z)
                b._tri(c*(h-Vector3(0.,w,w)),c*(h-Vector3(w,0.,w)),c*(h-Vector3(w,w,0.)),c,color.lightened(.2))
    return b.st.commit()

## An upright round: a pipe when it is long, a drum with rolled hoops when wide.
static func drum(size:Vector3,color:Color)->ArrayMesh:
    var b:=new()
    b._begin()
    var r:=.5
    var h:=size.y*.5
    var wide:=minf(size.x,size.z)
    var w:=clampf(minf(wide,size.y)*.14,.0003,.008)
    var n:=20 if wide>.2 else (14 if wide>.03 else 10)
    # Height and how far in from the full radius.
    var line:Array=[[-h,w],[-h+w,0.],[h-w,0.],[h,w]]
    if wide>.3 and size.y>.09 and size.y<wide:
        line=[[-h,w],[-h+w,0.],[-h+w*2.4,0.],[-h+w*3.2,w*1.1],[-w*1.6,w*1.1],[-w*.8,w*.2],[w*.8,w*.2],[w*1.6,w*1.1],[h-w*3.2,w*1.1],[h-w*2.4,0.],[h-w,0.],[h,w]]
    var at_ring:=func(j:int,k:int)->Vector3:
        var a:=TAU*float(k)/n
        return Vector3(cos(a)*(size.x*r-line[j][1]),line[j][0],sin(a)*(size.z*r-line[j][1]))
    for k in n:
        var way:=Vector3(cos(TAU*(k+.5)/n),0.,sin(TAU*(k+.5)/n))
        for j in line.size()-1:
            var p:Vector3=at_ring.call(j,k)
            var q:Vector3=at_ring.call(j+1,k+1)
            var lean:=Vector3.UP*(float(line[j+1][1])-float(line[j][1]))/maxf(.0001,float(line[j+1][0])-float(line[j][0]))
            var rim:=j==0 or j==line.size()-2
            b._quad(p,at_ring.call(j,k+1),q,at_ring.call(j+1,k),way+lean,_worn(color,p,7) if rim else color)
        b._tri(Vector3(0.,h,0.),at_ring.call(line.size()-1,k),at_ring.call(line.size()-1,k+1),Vector3.UP,color)
        b._tri(Vector3(0.,-h,0.),at_ring.call(0,k),at_ring.call(0,k+1),Vector3.DOWN,color)
    return b.st.commit()

## A cut plate, outline in millimetres, faces at rear and face.
static func plate(outline:Array,rear:float,face:float,color:Color,salt:int)->ArrayMesh:
    var b:=new()
    b._begin()
    var line:=b._line(outline)
    var box:=Rect2(line[0],Vector2.ZERO)
    for p in line:box=box.expand(p)
    var deep:=(face-rear)*1000.
    var big:=minf(box.size.x,box.size.y)>400.
    var film:=deep<2.
    b.clip=b._slab(line,b._even(line.size(),1.2 if film else (9. if big else 2.4)),rear,face,color,[],salt)
    if big:
        b.flake=4.2
        b._chips(salt,34,face+.0005,box.position.x,box.end.x,box.position.y,box.end.y)
    return b.st.commit()

## A shallow field pressed out of a plate.
static func field(outline:Array,face:float,rise:float,color:Color)->ArrayMesh:
    var b:=new()
    b._begin()
    var line:=b._line(outline)
    b._slab(line,b._even(line.size(),7.),face,face+rise,color.lightened(.05),[],5,true)
    return b.st.commit()

## Hexagon bolts along a face, positions in millimetres.
static func bolts(spots:Array,radius:float,face:float)->ArrayMesh:
    var b:=new()
    b._begin()
    b.clip=PackedVector2Array([Vector2(-9999,-9999),Vector2(9999,-9999),Vector2(9999,9999),Vector2(-9999,9999)])
    for p in spots:b._bolt(Vector2(p[0],p[1]),radius,face)
    return b.st.commit()

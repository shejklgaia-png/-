extends RefCounted
## NEON forward locomotion phrase. These keys do not own gameplay velocity.
## 4.0625 m/s times this two-step phrase travels exactly 4.0 m.
const REFERENCE_SPEED := 4.0625
const CYCLE := 4.0/REFERENCE_SPEED
const STANCE_SECONDS := 0.230
const SUPPORT := STANCE_SECONDS/CYCLE
const LANE := 0.064
const SWING_LANE := 0.030
const HOP := 0.282
const WAIST := [Vector2(0.,.848),Vector2(.061,.832),Vector2(.158,.846),
    Vector2(.234,.866),Vector2(.328,.905),Vector2(.401,.902),
    Vector2(.461,.876),Vector2(.500,.848)]

# Side table is fixed and authored. Centered from the hip; not a toe angle.
const SWING_X := [Vector2(0.,0.),Vector2(.170,.32),Vector2(.35,1.0),
    Vector2(.56,.80),Vector2(.79,.27),Vector2(1.,0.)]
const SWING_Y := [Vector2(0.,0.),Vector2(.125,.21),Vector2(.260,.73),
    Vector2(.421,1.),Vector2(.544,.92),Vector2(.681,.60),Vector2(.821,.24),
    Vector2(.913,.060),Vector2(1.,0.)]
# +1 is behind. Catches the forward swing before the contact lane starts.
const SWING_Z := [Vector2(0.,1.),Vector2(.100,1.09),Vector2(.217,.994),
    Vector2(.352,.640),Vector2(.513,.050),Vector2(.633,-.565),
    Vector2(.773,-1.085),Vector2(.897,-1.13),Vector2(1.,-1.)]

static func sample(track: Array, at: float) -> float:
    # Baked monotone spline interpolation between the sparse hand-placed
    # poses. The stage geometry uses native constrained joint solve.
    var i := 0
    while i+1 < track.size()-1 and at > track[i+1].x:
        i+=1
    var a: Vector2 = track[i]
    var b: Vector2 = track[i+1]
    var lo: Vector2 = track[maxi(i-1,0)]
    var hi: Vector2 = track[mini(i+2,track.size()-1)]
    var n:=maxf(0.001,b.x-a.x)
    var t:=clampf((at-a.x)/n,0.,1.)
    var m0 := (b.y-lo.y)/maxf(0.001,b.x-lo.x)
    var m1 := (hi.y-a.y)/maxf(0.001,hi.x-a.x)
    var r:=t*t
    var q:=r*t
    return clampf((2.*q-3.*r+1.)*a.y+(q-2.*r+t)*m0*n+
        (-2.*q+3.*r)*b.y+(q-r)*m1*n,minf(a.y,b.y),maxf(a.y,b.y))

static func hip_height(phase: float) -> float:
    return sample(WAIST,fposmod(phase,0.5))

static func flight(phase: float, side: int, stride: float) -> Vector3:
    var t := fposmod(phase+0.5*side,1.0)
    var h := 0.5*STANCE_SECONDS*REFERENCE_SPEED*stride
    var sign_x := -1.0 if side==0 else 1.0
    if t <= SUPPORT:
        # The boot breaks contact before the trailing return accelerates.
        # Its planted horizontal rail remains unchanged.
        var release := 0.027*smoothstep(SUPPORT-0.028/CYCLE,SUPPORT,t)
        return Vector3(sign_x*LANE,release,lerpf(-h,h,t/SUPPORT))
    var u := (t-SUPPORT)/(1.0-SUPPORT)
    var clearance := maxf(HOP*sample(SWING_Y,u),0.027*(1.0-smoothstep(0.0,0.085,u)))
    return Vector3(sign_x*(LANE+SWING_LANE*sample(SWING_X,u)),clearance,h*sample(SWING_Z,u))

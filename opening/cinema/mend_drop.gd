## 03DR and 03D. He has seen the torn shin. He gathers himself, jerks the chassis
## out from under his box and lets it drop, then looks round at it over his right
## shoulder and is already turning when we leave. Seconds run from the 03DR cut.
extends RefCounted
const S=preload("res://opening/cinema/score.gd")
const Beats=preload("res://opening/cinema/story_beats.gd")
const Keys=preload("res://opening/cinema/acting_keys.gd")
const C=preload("res://opening/cinema/crate_stage.gd")
const CUT:=S.BACK_CASE_CUT
const LAST:=S.BOX_CUT
const LOOSE:=.597            # CASE_LOOSE: the bars clear the hooks
const LANDS:=.900
const LOOK:=1.245            # 03D

static func owns(t:float)->bool:
    return t>=CUT and t<LAST

static func clock(t:float)->float:
    return Beats.pace_time(t)-Beats.pace_time(CUT)

const FROM:=Vector3(-1.138,0.,-12.838)
static func _at(ahead:float)->Vector3:
    return FROM+Vector3(0.,0.,-ahead)

static var _root:=[]
static func sheet(s:float)->Dictionary:
    if _root.is_empty():_root=[[0.,_at(0.)],[.22,_at(0.)],[.36,_at(-.012),-1.],[LOOSE,_at(.062)],[.76,_at(.172)],[.98,_at(.236)],[1.16,_at(.247)],[2.60,_at(.247)]]
    var turn:=[[0.,.2],[1.90,.2],[2.10,-3.],[2.52,-34.],[2.60,-41.]]
    var see:Vector3=Keys.at(_root,s)+C.facing(float(Keys.at(turn,s))+float(Keys.at([[0.,-4.],[.20,-15.],[.34,-12.],[.62,-1.],[LANDS,-3.],[1.04,-22.],[1.26,-52.],[1.44,-66.],[2.10,-66.],[2.52,-50.]],s)))*Vector3(0.,0.,-1.1)
    see.y=Keys.at([[0.,.92],[.24,.80],[.60,.90],[LANDS,.88],[1.26,.82],[1.60,.78],[2.10,.80],[2.52,.70]],s)
    return {
        "root":_root,"turn":turn,"look":[[0.,see]],
        "lean":[[0.,Vector3(0.,-3.,0.)],[.22,Vector3(4.6,-6.,0.)],[.38,Vector3(3.2,-4.,0.)],[LOOSE,Vector3(-6.4,-1.,0.)],[.78,Vector3(-1.,0.,0.)],[.98,Vector3(4.4,-1.,0.)],[1.16,Vector3(-1.4,-4.,0.)],[1.40,Vector3(.2,-9.,1.)],[1.90,Vector3(.2,-10.,1.)],[2.12,Vector3(1.6,-11.,2.4)],[2.52,Vector3(2.2,-9.,2.)]],
        "body":[[0.,Vector3.ZERO],[.24,Vector3(.014,0.,0.)],[.46,Vector3(-.004,0.,0.)],[LOOSE,Vector3(.004,0.,0.)],[.80,Vector3(-.012,0.,0.)],[LANDS+.02,Vector3(.008,0.,0.)],[1.06,Vector3(-.004,0.,0.)],[1.3,Vector3.ZERO]],
        "face":[[0.,Vector3.ZERO],[1.2,Vector3.ZERO],[1.5,Vector3(0.,0.,-6.)],[1.80,Vector3(0.,0.,-6.)],[2.1,Vector3(0.,0.,-2.)],[2.5,Vector3.ZERO]],
        "ears":[[0.,Vector3(0.,2.,0.)],[.22,Vector3(9.,10.,0.)],[LOOSE,Vector3(22.,22.,0.)],[LANDS-.02,Vector3(8.,8.,0.)],[LANDS+.06,Vector3(-14.,-13.,0.)],[1.14,Vector3(4.,3.,0.)],[1.5,Vector3(16.,2.,0.)],[1.95,Vector3(8.,-2.,0.)],[2.5,Vector3(10.,8.,0.)]],
    }

static func pose(cast,t:float)->void:
    var s:=clock(t)
    C.play(cast,sheet(s),s)
    var up:float=Keys.at([[0.,0.],[.24,-.03],[LOOSE,.03],[.96,-.02],[1.30,0.],[1.90,0.],[2.40,.09]],s)
    C.at_rest(cast,s,up,Keys.at([[0.,0.],[1.90,0.],[2.45,.5]],s))

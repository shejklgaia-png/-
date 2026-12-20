## Regional lights for the old arrival, first meeting and repair cuts.
## Sources stay in world space. A cut chooses which existing local bounce
## to bring forward; no camera-attached lamp, full-screen mask or new material.
extends RefCounted

# Amplitudes belong to the cinematic world light, not to shared rendering.
# Last entry is mild exposure/white-balance for the canonical unshaded D02.
const LOOKS := {
    # Cold open sky on the yard, with a small reflection on the near slabs.
    "rain": [.90,.92,Color("e6edf6"),1.10,Vector3(.975,.993,1.023)],
    "steel": [.86,.92,Color("e6edf6"),1.10,Vector3(.971,.991,1.027)],
    "cover": [.78,.89,Color("dfebfb"),1.13,Vector3(.941,.969,1.020)],
    "meeting": [.87,.92,Color("e8edf6"),1.07,Vector3(.973,.994,1.018)],
    "heap": [.81,.91,Color("e4ecf7"),1.10,Vector3.ONE],
    # Re-use the same side of the existing work light across each insert.
    "bench": [.91,.96,Color("f7e6d4"),1.02,Vector3(1.015,.990,.966)],
    "turn": [.86,.93,Color("efeced"),.79,Vector3(.980,.992,1.015)],
    "rear": [.85,.92,Color("eeebef"),.76,Vector3(.980,.993,1.017)],
    "leave": [.88,.93,Color("e3eafa"),.61,Vector3(.983,.996,1.017)],
    "canopy": [.76,.90,Color("dbe7fc"),.73,Vector3(.948,.973,1.025)],
}

const REGIONS := {
    "01A":"rain","01B":"steel","01C":"steel",
    "02A":"cover","02B":"cover","02C":"cover",
    "03Reach":"meeting","03A":"meeting","03B":"meeting","03C":"meeting",
    "03DR":"bench","03D":"bench","03Box":"bench","03E":"heap","03EA":"heap","03EB":"heap",
    "03EC":"bench","03F":"bench","03FS":"bench",
    "04A":"bench","04AC":"bench","04B":"bench","04BR":"bench",
    "04BX":"turn","04BD":"turn","04BT":"turn",
    "04BB":"rear","04C":"rear","04CP":"rear","04CL":"rear","04CT":"rear","04CW":"rear",
    "04D":"leave","04Pack":"leave","04E":"leave","05A":"canopy","05B":"canopy",
}

# position, range, energy, tint; optional stationary directional bounce:
# spot position, focal patch, cone, range, energy, tint.
const BOUNCES := {
    "rain":[Vector3(.10,1.30,3.85),4.30,.48,Color("a3bfd9")],
    "steel":[Vector3(.10,1.30,3.85),4.30,.48,Color("a3bfd9"),
        Vector3(1.15,1.66,1.75),Vector3(.71,.21,2.48),34.,2.55,.62,Color("d4dee8")],
    "cover":[Vector3(-2.80,1.57,3.96),3.02,.56,Color("a8c5e2")],
    "meeting":[Vector3(1.99,1.45,1.45),3.24,.50,Color("a9c5e3"),
        Vector3(1.68,1.35,2.09),Vector3(1.40,.07,2.22),36.,1.68,.51,Color("c0d0e0")],
    "heap":[Vector3(6.83,1.59,-13.10),2.23,.42,Color("aabed7"),
        Vector3(5.37,2.33,-13.44),Vector3(6.18,.97,-13.83),28.,2.58,1.02,Color("cbd4df")],
    "bench":[Vector3(-1.73,1.15,-11.32),1.80,.47,Color("c1cfe0")],
    "turn":[Vector3(.22,1.18,-11.37),2.06,.61,Color("b4cbe6")],
    "rear":[Vector3(-.23,1.21,-9.65),2.05,.57,Color("b7cce3")],
    "leave":[Vector3(-1.87,1.66,-11.64),2.45,.51,Color("aec9e3")],
    "canopy":[Vector3(-2.33,1.66,-10.68),2.75,.72,Color("a6c9ee")],
}

var _bounce:OmniLight3D
var _patch:SpotLight3D
var _region:String=""

func mount(parent:Node3D)->void:
    _bounce=OmniLight3D.new()
    _bounce.name="ArrivalSkylightBounce"
    _bounce.omni_attenuation=1.55
    _bounce.light_specular=.06
    _bounce.visible=false
    parent.add_child(_bounce)
    _patch=SpotLight3D.new()
    _patch.name="ArrivalSteelReflection"
    _patch.spot_attenuation=1.47
    _patch.spot_angle_attenuation=1.16
    _patch.light_specular=.08
    _patch.visible=false
    parent.add_child(_patch)

# Call only after the existing continuous weather and base key energies
# are recomputed. Do not give this a shared game Environment or sun.
# Returning no correction outside its shot list keeps seeks/handoff exact.
func sample(cut:String,key:DirectionalLight3D,env:Environment,work:OmniLight3D)->Vector3:
    var next:String=REGIONS.get(cut,"")
    if next!=_region:
        _region=next
        _bounce.visible=not _region.is_empty()
        _patch.visible=false
        if _bounce.visible:
            var rig:Array=BOUNCES[_region]
            _bounce.global_position=rig[0]
            _bounce.omni_range=rig[1]
            _bounce.light_energy=rig[2]
            _bounce.light_color=rig[3]
            if rig.size()>4:
                _patch.global_position=rig[4]
                _patch.look_at(rig[5],Vector3.UP)
                _patch.spot_angle=rig[6]
                _patch.spot_range=rig[7]
                _patch.light_energy=rig[8]
                _patch.light_color=rig[9]
                _patch.visible=true
    if key:
        key.light_color=Color("ffe6c5") if _region.is_empty() else LOOKS[_region][2]
    if _region.is_empty():return Vector3.ONE
    var look:Array=LOOKS[_region]
    if key:key.light_energy*=float(look[0])
    if env:
        env.ambient_light_energy*=float(look[1])
        env.fog_density*=1.04 if _region in ["rain","steel","cover"] else 1.
    if work:work.light_energy*=float(look[3])
    return look[4]

"""S06 rebuild from new 1536x1024 exploded reference. No S05 mesh reuse.
Coordinates manually traced in 2x crop (330,95)-(728,425); proxy height 676mm.
All source meshes are planar quads. Static geometry, not certified articulation.
"""
import argparse,json,math
from pathlib import Path
from copy import deepcopy
from quad_authoring import require,quad_loft
from mesh_edit_session import initialize,fingerprint
from continuous_feature_edit import planar
from aperture_edit import volume
from compound_shape_router import profile_mesh
from orthographic_v5 import write
from production_gate import base
SOURCE_SHA="007a560423cb7bb4aec506114cf777358e2cc0547da35dde298760b5b18971bd"
S=676/622
# x front origin 148, depth side origin 428, floor 642 in doubled crop coordinates.
# Use uniform scale; reference is not a dimensional drawing.
def mm(v):return [float(x)/1000 for x in v]
def octagon(l,r,f,b,c):
    require(r-l>2*c and b-f>2*c and c>0,"invalid bevel")
    return [(l+c,f),(r-c,f),(r,f+c),(r,b-c),(r-c,b),(l+c,b),(l,b-c),(l,f+c)]
def box(v):return [[min(p[i] for p in v),max(p[i] for p in v)] for i in range(3)]
def prepare(dest):
    spec={"format":"SERA_MODELING_STUDIO_V1","name":"S-L02 S06 exploded orthographic reconstruction",
          "quad_authoring":{"format":"SERA_QUAD_AUTHORING_V1","asset_id":"sl02-s06-exploded","stage":"silhouette","shape_hierarchy":"SERA_SHAPE_HIERARCHY_V1"},
          "materials":{"armor":{"rgb":[.75,.79,.84],"metallic":0,"roughness":.65},"mechanism":{"rgb":[.105,.12,.14],"metallic":0,"roughness":.65},"dark":{"rgb":[.16,.18,.22],"metallic":0,"roughness":.65},"metal":{"rgb":[.33,.36,.40],"metallic":0,"roughness":.55},"cyan":{"rgb":[.035,.65,.85],"emission":[.02,.55,.8],"emission_strength":.7,"metallic":0,"roughness":.55}},
          "parts":[],"edit_session":{"format":"SERA_MESH_EDIT_V2","parts":{}},"clay_review":True,"review_resolution":512,
          "review_cameras":{n:{"direction":d,"target":[0,0,.338],"ortho_scale":.8} for n,d in {"front":[0,-1,0],"back":[0,1,0],"right":[1,0,0],"left":[-1,0,0],"top":[0,0,1],"bottom":[0,0,-1],"front_3q":[1,-1,.65],"back_3q":[-1,1,.65]}.items()}}
    rows={}
    def add(name,mat,v,f,unit,feature,paired=True):
        v=[list(p) for p in v];f=[list(q) for q in f]
        if volume(initialize({"vertices":v,"faces":f}))<0:f=[list(reversed(q)) for q in f]
        for side in (("R","L") if paired else ("",)):
            n=name+("_"+side if side else "")
            vv=deepcopy(v) if side!="L" else [[-x,y,z] for x,y,z in v]
            ff=deepcopy(f) if side!="L" else [list(reversed(q)) for q in f]
            st=initialize({"vertices":vv,"faces":ff});res=planar(st)
            require(volume(st)>0 and n not in rows,"invalid part "+n)
            require(all(-.165<=x<=.165 and -.15<=y<=.095 and -1e-8<=z<=.68 for x,y,z in vv),"envelope "+n)
            spec["parts"].append({"name":n,"shape":"mesh","material":mat,"vertices":vv,"faces":ff})
            spec["edit_session"]["parts"][n]={"state":st,"base_sha256":fingerprint(st),"operations":[]}
            rows[n]={"unit":unit,"feature":feature,"state_sha256":fingerprint(st),"quads":len(ff),"bounds_m":box(vv),"plane_residual_m":res}
    def loft(name,mat,rs,unit,feature,paired=True,shear=0,cx=65):
        # z, x left/right, y front/back, chamfer; mm. All octagon edge directions
        # constant across rows, so longitudinal quads remain planar under affine shear.
        rings=[[mm([x,y,z+shear*(x-cx)]) for x,y in octagon(l,r,f,b,c)] for z,l,r,f,b,c in rs]
        add(name,mat,*quad_loft(rings),unit,feature,paired)
    def bar(name,mat,rs,unit,feature,paired=True):
        loft(name,mat,rs,unit,feature,paired)
    def rot(name,mat,center,profile,unit,feature,paired=True,axis="X",closed=False,sides=12):
        v,f=profile_mesh({"axis":axis,"center_m":mm(center),"sides":sides,"phase_deg":15,"profile_m":[mm(p) for p in profile]},closed)
        add(name,mat,v,f,unit,feature,paired)
    def joint(label,center,r,h,unit,light):
        # shaft and annular end housings, not a single exposed cylinder.
        rot(label+"Axle","dark",center,[[-h,11],[-h+2,12],[-h+6,12],[-h+6,r-6],[h-6,r-6],[h-6,12],[h-2,12],[h,11]],unit,"stepped central axle")
        for end in (1,-1):
            p=[[h-5,r-4],[h-3,r],[h,r-2],[h,13],[h-5,13]]
            if end==-1:p=[[-a,b] for a,b in reversed(p)]
            rot(label+("Outer" if end==1 else "Inner")+"Bearing","metal",center,p,unit,"profiled annular side housing",closed=True)
        if light:
            rot(label+"Indicator","cyan",center,[[h,20],[h+1,20],[h+1,17],[h,17]],unit,"visible concentric cyan ring",closed=True)
    # Waist: ring coupling, compact mechanical pelvis, independent front plates
    # and rear central cover. Sloped brow edges correspond to unit 01.
    loft("PelvisCore","mechanism",[[515,-33,33,-25,29,8],[549,-83,83,-40,48,13],[588,-110,110,-38,50,15],[629,-72,72,-32,35,12]],"waist","pelvis core",False)
    rot("WaistCoupling","metal",[0,0,648],[[-17,30],[-9,30],[-9,49],[19,49],[28,44]],"waist","upper connector flange",False,"Z")
    # upper opening is an annular collar seated around the stepped coupling.
    rot("WaistSocketRim","dark",[0,0,632],[[0,34],[5,34],[5,43],[0,43]],"waist","socket rim below flange",False,"Z",True)
    loft("WaistCenterFront","armor",[[535,-13,13,-65,-48,3],[565,-20,20,-65,-44,5],[615,-30,30,-58,-37,6]],"waist","central tapered front shield",False)
    loft("WaistBrow","armor",[[579,35,104,-67,-45,5],[606,30,105,-64,-42,7],[615,39,95,-51,-37,4]],"waist","slanted wide white brow",True,.42,65)
    loft("WaistSideGuard","armor",[[552,112,132,-29,14,4],[588,108,137,-39,26,8],[620,91,121,-28,30,6]],"waist","lateral angled white guard",True,-.65,120)
    loft("WaistRearCenter","armor",[[541,-12,12,46,58,3],[579,-22,22,43,64,5],[615,-28,28,36,60,6]],"waist","rear center shield",False)
    loft("WaistRearBrow","armor",[[572,32,100,44,57,5],[604,29,101,43,62,7],[614,38,92,40,54,5]],"waist","rear diagonal cap",True,.35,65)
    loft("WaistLowerGuard","dark",[[520,97,120,-16,23,5],[555,105,134,-25,32,8],[585,101,127,-22,29,7]],"waist","dark side housing below guard")
    loft("WaistIndicator","cyan",[[573,48,81,-69,-67,0.3],[578,48,81,-68,-66,0.3]],"waist","front brow indicator",True,.42,65)
    joint("Hip",[66,1,546],30,34,"waist",True)
    # Thigh: large broad angled white front volume; narrower dark rear chassis.
    # The diagonal top and lower edge follow unit 02 rather than a rounded tube.
    loft("ThighCore","mechanism",[[354,47,81,-9,18,5],[376,32,95,-14,29,9],[431,23,112,-16,43,11],[482,21,115,-14,45,12],[528,30,103,-9,30,9],[546,44,88,-7,21,5]],"thigh","structural rear leg chassis")
    loft("ThighFrontArmor","armor",[[373,43,88,-60,-13,6],[393,29,99,-73,-15,9],[447,15,113,-83,-16,12],[490,18,115,-70,-14,12],[530,37,107,-46,-10,8]],"thigh","broad front main armor and side bevel",True,.64,65)
    loft("ThighRearArmorTop","armor",[[440,28,103,34,48,5],[489,21,112,40,55,6],[525,34,105,28,43,5],[540,49,91,22,34,4]],"thigh","rear white upper shield with lower dark opening",True,.42,65)
    for n,x0,x1 in [("Medial",30,44),("Lateral",89,106)]:
        loft("ThighRear"+n,"armor",[[378,x0+3,x1-2,19,28,2],[415,x0,x1,29,43,3],[449,x0,x1,38,50,3]],"thigh","rear white flank around exposed dark lower link")
    # Surface-mounted cyan strip: observed color feature, recess not claimed.
    loft("ThighLampSeat","dark",[[415,68,83,-85,-78,2],[452,63,79,-87,-80,2],[470,61,76,-80,-73,2]],"thigh","dark lamp bezel",True,.25,65)
    loft("ThighLamp","cyan",[[420,72,80,-86,-84,0.4],[451,67,76,-88,-86,0.4],[465,65,73,-81,-79,0.4]],"thigh","cyan longitudinal inset appearance",True,.25,65)
    # Knee: independent square-ish frontal patella, axial side ring, dark links.
    joint("Knee",[65,0,322],29,39,"knee",True)
    loft("KneeUpperLink","dark",[[330,47,83,-17,19,5],[351,43,87,-16,23,6],[372,44,86,-10,19,5]],"knee","upper hinge connector")
    loft("KneeLowerLink","dark",[[276,44,86,-15,22,5],[300,42,88,-17,23,6],[315,48,82,-15,17,5]],"knee","lower hinge connector")
    loft("KneeFrontPlate","armor",[[289,50,80,-65,-24,5],[305,39,91,-77,-25,8],[340,39,91,-74,-22,8],[362,48,82,-58,-18,5]],"knee","faceted independent knee cap")
    loft("KneeRearHousing","dark",[[292,45,85,12,29,5],[311,40,90,18,38,7],[340,40,90,18,37,7],[354,47,83,10,28,4]],"knee","rear hinge housing")
    # Shin: front angular ridge and upper calf mass; rear white side walls
    # preserve the central exposed rear mechanism specified in unit 04.
    loft("ShinCore","mechanism",[[94,48,84,-8,19,5],[126,43,89,-10,24,6],[180,32,99,-13,34,9],[230,24,111,-14,49,12],[265,29,105,-15,49,9],[282,45,85,-12,29,6]],"shin","calf frame")
    loft("ShinFrontArmor","armor",[[112,44,86,-38,-8,5],[135,42,88,-49,-9,6],[191,27,102,-59,-11,10],[238,16,114,-70,-13,12],[266,28,108,-62,-12,9],[288,49,88,-30,-9,5]],"shin","broad tapered shin front facets",True,.30,65)
    loft("ShinRearTop","armor",[[174,42,88,28,44,5],[224,27,108,42,59,8],[263,31,104,44,61,7],[283,45,85,26,40,5]],"shin","white rear calf upper cover")
    for n,l,r in [("Medial",43,55),("Lateral",77,91)]:
        loft("ShinRear"+n,"armor",[[112,l+1,r-1,17,26,2],[156,l,r,23,34,3],[192,l-2,r+2,34,45,3]],"shin","rear ankle clearance flanks")
    loft("ShinLampSeat","dark",[[155,81,93,-54,-50,1],[208,87,100,-66,-62,1],[229,88,101,-71,-67,1]],"shin","dark elongated bezel",True,.2,65)
    loft("ShinLamp","cyan",[[160,84,90,-55,-53,.4],[208,90,97,-67,-65,.4],[224,91,98,-72,-70,.4]],"shin","cyan shin stripe",True,.2,65)
    # Ankle unit 05: two axis proposal represented by transverse profiled pin
    # and vertical mounting sleeve; do not claim dynamic clearance.
    joint("Ankle",[66,10,86],24,29,"ankle",False)
    loft("AnkleUpperYoke","dark",[[86,47,85,-8,24,5],[108,45,87,-10,23,5],[123,48,84,-6,21,4]],"ankle","upper ankle connector")
    loft("AnkleLowerYoke","dark",[[22,44,88,-18,27,6],[52,45,87,-15,27,6],[79,49,83,-7,23,5]],"ankle","lower ankle yoke")
    rot("AnkleYawSleeve","metal",[66,10,49],[[0,15],[4,15],[4,21],[8,21],[8,15]],"ankle","vertical mounting sleeve",True,"Z",True)
    # Foot unit 06: distinct flat sole, white toe/instep and rear wedge.
    # Longitudinal section rings in x-z; constant slope chamfers.
    def foot(name,mat,rs,feature):
        rings=[[mm([x,y,z]) for x,z in octagon(l,r,b,t,c)] for y,l,r,b,t,c in rs]
        add(name,mat,*quad_loft(rings),"foot",feature)
    foot("FootSole","mechanism",[[-121,36,97,3,15,3],[-112,28,105,3,21,4],[-77,28,105,3,23,4],[-36,31,102,3,23,4],[18,36,97,3,22,4],[57,36,97,3,20,4],[62,40,93,3,17,3]],"sole and toe bumper")
    foot("FootInstepArmor","armor",[[-112,36,97,19,29,3],[-80,32,101,22,47,4],[-42,38,94,22,66,5],[-15,45,87,22,72,4]],"sloping white instep")
    foot("FootHeelWedge","dark",[[5,42,91,22,31,3],[31,37,96,21,48,4],[55,37,96,20,65,4],[59,41,92,20,63,3]],"independent rear heel wedge")
    # Raised sole grip blocks create visible channels in bottom projection.
    for i,y in enumerate((-99,-72,-45,-18,9,36)):
        for j,(l,r) in enumerate(((36,60),(72,96))):
            loft("SoleGrip"+str(i+1)+("A" if j==0 else "B"),"dark",[[0,l,r,y-7,y+7,2],[3,l,r,y-7,y+7,2]],"foot","underside traction block")
    require(set(p["unit"] for p in rows.values())=={"waist","thigh","knee","shin","ankle","foot"},"unit coverage")
    attach={"waist_upper":[0,0,676],"hip_R":[66,1,546],"hip_L":[-66,1,546],"knee_R":[65,0,322],"knee_L":[-65,0,322],"ankle_R":[66,10,86],"ankle_L":[-66,10,86],"sole_R":[66,0,0],"sole_L":[-66,0,0]}
    write(dest,spec)
    write(dest.with_suffix(".receipt.json"),{"format":"SERA_SL02_S06_EXPLODED_V1","reference_sha256":SOURCE_SHA,"source_size":[1536,1024],"crop":[330,95,728,425],"crop_enlargement":2,"nominal_unit_ratios_pct":{"waist":18,"thigh":32,"knee":8,"shin":28,"ankle":6,"foot":8},"scale_assumption":"676mm proxy; diagram ratios nominal and assembled contours take precedence at overlaps","parts":rows,"attachment_centers_mm":attach,"source_motion_reference_deg":{"hip_flexion":[0,120],"knee_flexion":[0,140],"ankle_pitch":[-45,45],"ankle_yaw":[-30,30]},"limits":"Manual interpretation. Hidden surfaces, thickness, attachment depths inferred; static model only. Lamp overlays not cut recesses. No game fit or dynamic clearance approval."})
# Independent manual silhouette polygons from full assembly, not generated from model.
FRONT=[[(100,20),(194,20),(194,39),(178,42),(178,48),(230,52),(272,121),(268,179),(251,191),(237,272),(225,305),(238,330),(237,365),(227,377),(256,416),(236,494),(228,548),(240,566),(253,630),(253,642),(172,642),(171,622),(183,570),(177,550),(172,497),(158,416),(178,376),(165,362),(166,332),(180,306),(159,200),(167,171),(154,171),(148,168),(140,170),(130,173),(137,200),(115,305),(128,332),(128,362),(116,377),(136,416),(116,497),(113,550),(119,570),(130,630),(130,642),(48,642),(48,626),(61,570),(57,551),(65,497),(40,416),(57,377),(54,362),(54,332),(67,305),(44,191),(20,179),(19,121),(62,52),(112,48),(112,42),(100,39)]]
RIGHT=[[(361,20),(462,20),(462,39),(442,45),(470,49),(496,89),(478,132),(464,173),(465,211),(449,267),(435,300),(458,316),(464,341),(453,363),(479,389),(466,451),(451,490),(449,535),(469,553),(469,574),(487,577),(488,642),(419,642),(413,630),(397,642),(314,642),(321,621),(356,590),(386,566),(393,550),(384,539),(363,425),(381,381),(355,386),(334,349),(337,305),(369,316),(340,287),(344,201),(371,161),(361,143),(328,163),(315,153),(320,111),(345,50),(361,48),(372,39),(361,39)]]
REAR=[[(615,20),(704,20),(704,39),(688,48),(744,54),(782,121),(779,178),(766,190),(750,279),(731,305),(750,330),(750,366),(735,379),(766,416),(745,491),(741,549),(751,570),(761,642),(681,642),(681,626),(695,570),(691,547),(682,492),(668,417),(683,380),(674,365),(674,329),(687,304),(671,255),(654,171),(646,171),(632,254),(615,304),(630,329),(630,365),(617,380),(635,416),(621,492),(614,549),(625,570),(635,642),(555,642),(555,626),(565,570),(562,549),(554,492),(539,416),(559,380),(552,366),(552,330),(566,305),(550,279),(536,190),(532,178),(531,121),(568,54),(626,48),(626,39),(615,39)]]
def review(root,receipt):
    from PIL import Image,ImageDraw,ImageChops
    e,rows=base(root);r=json.loads(receipt.read_text());actual=json.loads((root/"edit_actual_mesh.json").read_text())["parts"]
    require(set(actual)==set(r["parts"]) and all(actual[n]["state_sha256"]==p["state_sha256"] for n,p in r["parts"].items()),"actual mismatch")
    proj=json.loads((root/"projections.json").read_text());out=root/"concept_review";out.mkdir();result={}
    for view,origin,polys in [("front",148,FRONT),("right",428,RIGHT),("back",656,REAR)]:
        p=proj[view];require(p["resolution"]==512 and abs(p["ortho_scale"]-.8)<1e-7 and math.dist(p["target"],[0,0,.338])<1e-7,"camera mismatch")
        mask=Image.new("L",(512,512));d=ImageDraw.Draw(mask)
        for poly in polys:d.polygon([(round(256+(x-origin)*S*.64),round(256+(y-642)*S*.64+338*.64)) for x,y in poly],fill=255)
        im=Image.open(root/(view+".png")).convert("RGBA").getchannel("A").point(lambda v:255 if v>=128 else 0)
        both=ImageChops.darker(mask,im);miss=ImageChops.subtract(mask,im);extra=ImageChops.subtract(im,mask);cnt=lambda i:i.histogram()[255]
        Image.merge("RGB",(ImageChops.lighter(both,miss),both,ImageChops.lighter(both,extra))).save(out/(view+"_overlay.png"));mask.save(out/(view+"_trace.png"))
        result[view]={"iou":cnt(both)/cnt(ImageChops.lighter(mask,im)),"missing_px":cnt(miss),"extra_px":cnt(extra)}
    write(out/"report.json",{"source_sha256":SOURCE_SHA,"model_sha256":e["files"]["model.glb"],"part_count":len(rows),"quads":sum(p["faces"] for p in rows),"views":result,"units":{u:[n for n,p in r["parts"].items() if p["unit"]==u] for u in ("waist","thigh","knee","shin","ankle","foot")},"limits":"Manual approximate trace of new assembled reference; no independent validation of aesthetics, hidden geometry or articulation. Old image IoU not comparable."})
def main():
    p=argparse.ArgumentParser();p.add_argument("command",choices=("prepare","review"));p.add_argument("paths",nargs="+",type=Path);a=p.parse_args()
    (prepare if a.command=="prepare" else review)(*a.paths)
if __name__=="__main__":main()

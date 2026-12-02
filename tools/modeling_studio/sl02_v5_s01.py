"""S-L02 S01. Manual interpretation of user concept sheet, not automatic image recognition.
Coordinates in the reference sheet: front x=421, side x=760, rear x=1027,
ground y=751; arbitrary proxy scale 1000 px/m. No top view was supplied.
Generate an independent first-stage silhouette; keep the existing S-L02 intact.
"""
import argparse,json,math
from pathlib import Path
from quad_authoring import require,quad_loft,digest
from orthographic_v5 import solve,write
from mesh_edit_session import fingerprint

SOURCE_SHA="9095855e33fe13e3f5271084b8b6382ac666f08a47be4f67e37d8ca68081a9b6"
VIEWS={"front":{"origin_px":[421,751],"px_per_m":1000,"max_error_px":.01},
       "right":{"origin_px":[760,751],"px_per_m":1000,"max_error_px":.01}}
# Each section = [image height, front left/right, side front/rear].
# Extrema are manually read or estimated where covered. Internal section corners are inferred.
# Constant corner truncation creates planar longitudinal quads without triangles.
# Parts defined on the right half of front view are mirrored about 421.
TRACES=[
 ("WaistCollar","mechanism",8,False,[(75,383,463,714,799),(92,382,465,714,799),(101,394,451,724,787)]),
 ("PelvisCore","mechanism",10,False,[(101,363,486,691,809),(126,340,506,678,826),(178,338,507,684,819),(206,379,464,708,798),(232,399,443,724,773)]),
 ("CrotchShield","armor",4,False,[(126,397,448,660,702),(150,402,443,655,698),(198,414,434,651,688),(205,415,434,655,685)]),
 ("HipBrow","armor",5,True,[(110,458,491,695,752),(125,450,513,676,739),(156,454,515,656,720),(168,461,501,656,716)]),
 ("HipOuterGuard","armor",5,True,[(103,500,516,727,787),(133,509,535,701,795),(174,519,550,674,797),(185,527,539,677,788)]),
 ("HipSideMechanism","mechanism",5,True,[(159,492,534,739,809),(181,502,551,721,812),(225,504,546,714,799),(250,511,533,719,785)]),
 ("ThighCore","mechanism",7,True,[(174,457,509,717,795),(210,445,527,698,794),(275,447,519,708,795),(333,455,510,707,782),(376,462,500,706,759),(390,468,494,709,749)]),
 ("ThighFrontArmor","armor",7,True,[(195,503,514,725,756),(224,472,527,689,771),(253,437,538,676,779),(288,444,529,672,774),(348,452,513,672,745),(373,458,507,687,725),(378,466,491,699,723)]),
 ("ThighRearArmor","armor",6,True,[(204,501,515,749,778),(233,473,528,742,790),(266,443,536,743,788),(303,451,528,744,783),(322,458,516,747,771),(366,462,501,731,757)]),
 ("KneeNeck","mechanism",4,True,[(360,465,503,699,751),(397,465,501,703,750),(407,463,504,699,751)]),
 ("KneeHub","mechanism",8,True,[(398,463,505,720,766),(411,447,526,710,783),(445,447,526,710,783),(458,463,505,719,768)]),
 ("KneeFrontPlate","armor",5,True,[(383,467,501,665,691),(405,456,511,663,715),(431,455,513,666,716),(468,470,500,685,711)]),
 ("ShinCore","mechanism",6,True,[(450,466,506,723,773),(490,451,516,717,809),(546,454,517,729,796),(596,466,507,731,782),(635,471,502,723,773),(651,470,501,720,767)]),
 ("ShinFrontArmor","armor",7,True,[(457,506,517,727,764),(481,470,528,702,784),(509,445,540,688,782),(546,454,528,695,764),(597,463,509,702,747),(632,469,501,707,732),(650,474,494,725,737)]),
 ("ShinRearArmor","armor",6,True,[(455,505,516,752,775),(483,471,531,751,806),(518,450,540,750,800),(555,458,528,752,791),(586,468,510,751,780),(593,477,499,753,777)]),
 ("AnkleCore","mechanism",4,True,[(628,468,504,713,772),(645,457,521,709,780),(673,457,521,711,784),(685,466,511,724,773)]),
 ("FootBase","mechanism",6,True,[(717,458,522,642,800),(731,451,531,629,809),(750,452,529,623,805)]),
 ("FootInstep","armor",5,True,[(679,476,502,718,761),(698,464,512,691,763),(716,459,520,656,751),(731,455,525,633,737)]),
 ("HeelGuard","mechanism",3,True,[(686,504,523,795,806),(704,489,523,772,810),(728,484,529,762,810),(749,485,529,759,805)])
]
# Small end sections in the reference may be narrower than the requested chamfer.
# A SINGLE chamfer for the whole part is limited by the narrowest station.
def ring_pixels(row,c,mirror=False):
    v,x0,x1,y0,y1=row
    if mirror:x0,x1=842-x1,842-x0
    return [[x0+c,y0,v],[x1-c,y0,v],[x1,y0+c,v],[x1,y1-c,v],
            [x1-c,y1,v],[x0+c,y1,v],[x0,y1-c,v],[x0,y0+c,v]]

def mesh_from_trace(name,rows,chamfer,mirrored):
    # Ground is Z=0, +Y is the rear. Rings go bottom to top, CCW in XY.
    c=min(chamfer,min(min(r[2]-r[1],r[4]-r[3]) for r in rows)*.23)
    pix=[ring_pixels(r,c,mirrored) for r in reversed(rows)]
    rings=[[[ (x-421)/1000,(y-760)/1000,(751-v)/1000] for x,y,v in ring] for ring in pix]
    _,face_indices=quad_loft(rings)
    ids=["P"+str(i) for i in range(sum(len(r) for r in pix))]
    coords=[q for r in pix for q in r]
    obs={k:{"front":{"xy_px":[x,v]},"right":{"xy_px":[y,v]}} for k,(x,y,v) in zip(ids,coords)}
    p={"points":obs,"faces":[[ids[i] for i in f] for f in face_indices],
       "feature_lines":[[ids[i],ids[j]] for i,j in sorted({tuple(sorted((a,b))) for f in face_indices for a,b in zip(f,f[1:]+f[:1])})]}
    state,receipt=solve(p,VIEWS)
    # Vertex observation is an inferred section corner, NOT an independent observed image feature.
    receipt["observation_basis"]="manually traced or estimated extrema; interpolated section corners; hidden coordinates inferred"
    receipt["section_rows_px"]=rows
    receipt["corner_chamfer_px"]=c
    return state,receipt

# Independent hand-traced outer silhouettes, including gap between legs. Not derived from output mesh.
FRONT=[
 [[382,75],[464,75],[466,94],[486,101],[513,100],[546,148],[551,185],[550,230],[537,251],[538,275],[522,333],[511,375],[505,398],[527,414],[526,449],[514,457],[541,509],[529,557],[514,616],[510,646],[525,657],[526,683],[525,704],[532,732],[530,751],[451,751],[451,729],[458,700],[455,684],[455,655],[466,639],[456,582],[444,523],[447,495],[460,456],[447,446],[446,415],[459,402],[456,377],[446,344],[437,285],[437,253],[450,228],[436,233],[406,233],[394,225],[406,254],[413,285],[401,347],[391,378],[388,403],[403,416],[403,446],[390,455],[405,503],[403,531],[391,585],[378,640],[393,655],[393,685],[389,701],[400,729],[400,751],[321,751],[321,731],[330,704],[329,684],[326,656],[339,639],[328,584],[312,531],[310,511],[327,460],[324,451],[323,414],[341,402],[342,376],[326,333],[310,277],[310,252],[297,249],[289,222],[291,174],[303,150],[331,101],[354,101],[362,101],[383,94]]]
RIGHT=[
 [[714,75],[800,75],[801,96],[809,102],[830,136],[818,181],[799,203],[801,231],[790,264],[795,284],[782,324],[775,353],[751,381],[746,399],[772,400],[787,414],[788,435],[777,452],[791,462],[810,483],[798,546],[783,598],[775,645],[787,663],[786,684],[806,683],[811,704],[805,749],[623,751],[623,733],[660,711],[695,686],[704,668],[711,645],[704,619],[693,570],[687,511],[691,493],[706,472],[683,473],[663,446],[664,383],[684,386],[696,379],[671,365],[672,315],[675,264],[700,237],[687,205],[665,224],[651,211],[654,186],[681,138],[686,103],[714,100]]]
REAR=[
 [[987,75],[1069,75],[1070,95],[1091,101],[1118,101],[1147,147],[1156,185],[1151,230],[1139,251],[1141,278],[1126,339],[1115,376],[1111,401],[1126,412],[1126,447],[1112,457],[1133,512],[1124,555],[1113,614],[1115,644],[1124,655],[1125,685],[1127,705],[1134,732],[1132,751],[1054,751],[1053,730],[1060,706],[1057,682],[1059,653],[1069,639],[1055,577],[1049,524],[1050,495],[1060,456],[1049,448],[1048,413],[1061,401],[1057,376],[1047,338],[1041,275],[1040,252],[1052,230],[1038,232],[1016,232],[1001,229],[1012,252],[1016,275],[1004,339],[995,378],[994,402],[1006,413],[1007,448],[994,456],[1008,501],[1006,530],[995,582],[981,639],[994,653],[996,684],[993,705],[1002,732],[1002,751],[926,751],[926,732],[934,705],[932,683],[930,657],[941,641],[927,581],[923,528],[923,510],[939,459],[931,449],[930,414],[942,401],[941,375],[926,336],[914,278],[914,251],[902,252],[896,226],[895,185],[906,157],[937,102],[956,101],[971,101],[987,95]]]
def prepare(dest):
    spec={"format":"SERA_MODELING_STUDIO_V1","name":"S-L02 V5 S01 independent concept silhouette",
          "quad_authoring":{"format":"SERA_QUAD_AUTHORING_V1","asset_id":"sl02-v5-s01","stage":"silhouette","shape_hierarchy":"SERA_SHAPE_HIERARCHY_V1"},
          "materials":{"armor":{"rgb":[.72,.75,.79],"metallic":0,"roughness":.65},"mechanism":{"rgb":[.105,.12,.14],"metallic":0,"roughness":.68}},
          "parts":[],"edit_session":{"format":"SERA_MESH_EDIT_V2","parts":{}},"clay_review":True,"review_resolution":512,
          "review_cameras":{n:{"direction":d,"target":[0,0,.338],"ortho_scale":.8} for n,d in {"front":[0,-1,0],"back":[0,1,0],"right":[1,0,0],"left":[-1,0,0],"top":[0,0,1],"bottom":[0,0,-1],"front_3q":[1,-1,.65],"back_3q":[-1,1,.65]}.items()}}
    report={}
    for base,mat,c,pair,rows in TRACES:
        for side in (("R","L") if pair else ("",)):
            n=base+("_"+side if side else "")
            state,r=mesh_from_trace(n,rows,c,side=="L")
            vs=list(state["vertices"]);spec["parts"].append({"name":n,"shape":"mesh","material":mat,"vertices":list(state["vertices"].values()),"faces":[[vs.index(v) for v in f] for f in state["faces"].values()]})
            spec["edit_session"]["parts"][n]={"state":state,"base_sha256":fingerprint(state),"operations":[]}
            report[n]=r
    write(dest,spec)
    write(dest.with_suffix(".receipt.json"),{"reference_sha256":SOURCE_SHA,"source_size":[1536,1024],"reference_kind":"manual_concept_trace","reference_views":VIEWS,"rear_held_out":True,"parts":report,"scale_assumption":"1000 px/m, height 0.676 m proxy; not game fit","limits":"No top image. Estimated hidden shape, corner points derived from extents; no mechanical approval or independent feature-point residual claim."})
def review(root,receipt):
    from PIL import Image,ImageDraw,ImageChops
    from production_gate import base
    e,rows=base(root);r=json.loads(receipt.read_text());actual=json.loads((root/"edit_actual_mesh.json").read_text())["parts"]
    require(set(actual)==set(r["parts"]) and all(actual[n]["state_sha256"]==p["state_sha256"] for n,p in r["parts"].items()),"actual ID mismatch")
    proj=json.loads((root/"projections.json").read_text())
    out=root/"concept_review";out.mkdir(exist_ok=False);result={}
    for view,origin,polys in [("front",421,FRONT),("right",760,RIGHT),("back",1027,REAR)]:
        p=proj[view];require(p["resolution"]==512 and abs(p["ortho_scale"]-.8)<1e-7 and math.dist(p["target"],[0,0,.338])<1e-7,"camera mismatch")
        mask=Image.new("L",(512,512));d=ImageDraw.Draw(mask)
        for poly in polys:d.polygon([(round(256+(x-origin)*.64),round(256+(y-751+338)*.64)) for x,y in poly],fill=255)
        im=Image.open(root/(view+".png")).convert("RGBA").getchannel("A").point(lambda v:255 if v>=128 else 0)
        both=ImageChops.darker(mask,im);miss=ImageChops.subtract(mask,im);extra=ImageChops.subtract(im,mask);cnt=lambda i:i.histogram()[255]
        Image.merge("RGB",(ImageChops.lighter(both,miss),both,ImageChops.lighter(both,extra))).save(out/(view+"_overlay.png"));mask.save(out/(view+"_trace.png"))
        result[view]={"iou":cnt(both)/cnt(ImageChops.lighter(mask,im)),"missing_px":cnt(miss),"extra_px":cnt(extra),"held_out":view=="back"}
    write(out/"report.json",{"source_sha256":SOURCE_SHA,"model_sha256":e["files"]["model.glb"],"part_count":len(rows),"quads":sum(p["faces"] for p in rows),"views":result,"limits":"Approximate manual silhouette trace; rear is held out from mesh construction. No aesthetic, hidden surface, rig, interference or precise art fidelity approval."})
def main():
    p=argparse.ArgumentParser();p.add_argument("command",choices=("prepare","review"));p.add_argument("paths",nargs="+",type=Path);a=p.parse_args()
    {"prepare":prepare,"review":review}[a.command](*a.paths)
if __name__=="__main__":main()

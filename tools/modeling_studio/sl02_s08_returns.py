"""S08: return-wall reconstruction on sealed S07, preserving front primary-plane shapes.
All geometry is authored in explicit quad surface networks. No AI image generation.
"""
import argparse,json,math
from pathlib import Path
from copy import deepcopy
from quad_authoring import require
from mesh_edit_session import initialize,fingerprint
from continuous_feature_edit import planar
from aperture_edit import volume
from shape_router import surface
from production_gate import base
from sl02_s06_exploded import review as concept_review,SOURCE_SHA
from orthographic_v5 import write
OLD="8f108f10dbd9f38c16d8e5109e11d69d7f78a296f52a62307f384c426625622a"
# Translate each primary panel as a rigid shape in depth only; do not alter its front projection or normal.
SHIFTS={"ThighFrontArmor":-22,"ShinFrontArmor":-7,"KneeFrontPlate":-20,"WaistBrow":-18,"WaistCenterFront":-12}
LAMPS={"ThighLampSeat":"ThighFrontArmor","ThighLamp":"ThighFrontArmor","ShinLampSeat":"ShinFrontArmor","ShinLamp":"ShinFrontArmor","WaistIndicator":"WaistBrow"}
MOUNTS={"ThighPrimaryMount1","ThighPrimaryMount2","ShinPrimaryMount1","ShinPrimaryMount2","KneePlateMount","WaistCenterFrontMount","WaistBrowMount"}
UNITS={"ThighFrontArmor":"thigh","ShinFrontArmor":"shin","KneeFrontPlate":"knee","WaistBrow":"waist","WaistCenterFront":"waist"}
def fam(n):return n.removesuffix("_R").removesuffix("_L")
def bounds(v):return [[min(p[i] for p in v),max(p[i] for p in v)] for i in range(3)]
def shift(g,dy):return [[[p[0],p[1]+dy,p[2]] for p in row] for row in g]
def lerp(a,b,t):return [(1-t)*x+t*y for x,y in zip(a,b)]
def rail_at(rows,col,z):
    rr=[row[col] for row in rows]
    if z<=rr[0][2]:return rr[0][1]
    if z>=rr[-1][2]:return rr[-1][1]
    for a,b in zip(rr,rr[1:]):
        if a[2]<=z<=b[2]:return lerp(a,b,(z-a[2])/(b[2]-a[2]))[1]
    raise ValueError("rear rail not monotone")
def prepare(root,dest):
    e,_=base(root);require(e["files"]["model.glb"]==OLD,"sealed S07 identity")
    src=json.loads((root/"edit_resume_design.json").read_text())
    actual=json.loads((root/"edit_actual_mesh.json").read_text())["parts"]
    rec=json.loads((root/"primary_receipt.json").read_text());require(rec["reference_sha256"]==SOURCE_SHA,"source reference")
    old={p["name"]:p for p in src["parts"]};require(set(old)==set(actual)==set(rec["parts"]),"source sets")
    spec=deepcopy(src);spec["name"]="S-L02 S08 continuous return-wall armor";spec["quad_authoring"]["asset_id"]="sl02-s08-returns"
    spec["parts"]=[];spec["edit_session"]["parts"]={};rows={};preserved=[];removed=[];records={}
    for n,p in old.items():
        st=src["edit_session"]["parts"][n];require(fingerprint(st["state"])==actual[n]["state_sha256"],"source state "+n)
        if fam(n) in SHIFTS or fam(n) in LAMPS or fam(n) in MOUNTS:removed.append(n);continue
        spec["parts"].append(deepcopy(p));spec["edit_session"]["parts"][n]=deepcopy(st);preserved.append(n)
        rows[n]={"state_sha256":actual[n]["state_sha256"],"quads":len(p["faces"]),"unit":rec["parts"][n]["unit"],"method":"preserved_S07","bounds_m":bounds(p["vertices"])}
    def add(name,mat,v,f,unit,reason,paired=True):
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
            rows[n]={"state_sha256":fingerprint(st),"quads":len(ff),"unit":unit,"method":"S08_surface","reason":reason,"bounds_m":bounds(vv),"plane_residual_m":res}
    def shell(name,mat,g,ig,unit,reason,paired=True):
        nr,nc=len(g),len(g[0]);require(nr>=2 and nc>=2,"grid")
        outer={f"P{i}_{j}":[x/1000 for x in p] for i,row in enumerate(g) for j,p in enumerate(row)}
        inner={f"P{i}_{j}":[x/1000 for x in p] for i,row in enumerate(ig) for j,p in enumerate(row)}
        fs=[[f"P{i}_{j}",f"P{i}_{j+1}",f"P{i+1}_{j+1}",f"P{i+1}_{j}"] for i in range(nr-1) for j in range(nc-1)]
        # outer surface winds from medial return to front main to lateral return
        edges=[[f"P{i}_{j}",f"P{i+1}_{j}"] for i in range(nr-1) for j in range(1,nc-1)]
        v,f,info=surface(name,{"observed":[{"view":"front"},{"view":"right"},{"view":"back"}]},
            {"outer_vertices_m":outer,"inner_vertices_m":inner,"faces":fs,"feature_edges":edges},mat,{"materials":spec["materials"],"source_sha256":SOURCE_SHA})
        add(name,mat,v,f,unit,reason,paired)
        return info
    diag=rec["diagnostics"]
    for n,dy in SHIFTS.items():
        unit=UNITS[n];paired=n!="WaistCenterFront";g=shift(diag[n]["outer_mm"],dy);ig=shift(diag[n]["inner_mm"],dy)
        require(all(len(row)==4 for row in g),"front primary grid")
        gg=[];ii=[];depths=[]
        # The return rails are parallel to global Y at every station, so their
        # quads are planar even when the front contour has diagonal shear.
        for row,ir in zip(g,ig):
            returns=[];inner_returns=[];inner_corners=[]
            for j,k in ((0,1),(3,2)):
                p,q=row[j],row[k]
                if n=="ThighFrontArmor":end=rail_at(diag["ThighRearArmor"]["outer_mm"],j,p[2])-4
                elif n=="ShinFrontArmor":end=rail_at(diag["ShinRearArmor"]["outer_mm"],j,p[2])-4
                elif n=="KneeFrontPlate":end=-15
                elif n=="WaistBrow":end=-28
                else:end=-29
                require(end-p[1]>7,"insufficient return depth "+n)
                ret=[p[0],end,p[2]]
                # Move the inner corner 2mm along the existing row edge.
                # Inner front facets remain coplanar with their old Y+4 plane;
                # the return's inner rail has the same X/Z displacement.
                t=2/abs(q[0]-p[0]);require(0<t<.6,"corner wall width "+n)
                ic=lerp(ir[j],ir[k],t)
                require(end-ic[1]>2,"inner return depth")
                returns.append(ret);inner_corners.append(ic);inner_returns.append([ic[0],end,ic[2]])
            gg.append([returns[0],*row,returns[1]])
            ii.append([inner_returns[0],inner_corners[0],ir[1],ir[2],inner_corners[1],inner_returns[1]])
            depths.append([returns[0][1]-row[0][1],returns[1][1]-row[3][1]])
        require(all(row[1:5]==p for row,p in zip(gg,g)),"primary surface altered")
        info=shell(n,"armor",gg,ii,unit,"Original primary surface translated in Y; integral medial/lateral return walls and explicit inner corner miters",paired)
        records[n]={"depth_translation_mm":dy,"return_depths_mm":depths,"primary_outer_mm":g,"combined_outer_mm":gg,"combined_inner_mm":ii,"feature_edges":info["feature_edges"],"primary_xz_preserved":True}
        # Broad contoured dark carrier behind the existing central main face,
        # replacing two isolated blocks. End planes terminate inside the core;
        # the load path is a static design proposal, not a certified mating.
        indices=range(1,len(ig)-1) if len(ig)>=5 else range(len(ig))
        carrier=[[lerp(ig[i][1],ig[i][2],u) for u in (.22,.78)] for i in indices]
        back_y={"thigh":-5,"shin":-4,"knee":-12,"waist":-25}[unit]
        require(all(p[1]<back_y-1 for row in carrier for p in row),"carrier depth "+n)
        ci=[[[p[0],back_y,p[2]] for p in row] for row in carrier]
        shell(n+"Carrier","dark",carrier,ci,unit,"Broad connected chassis support behind primary panel, intended overlap at core",paired)
    # Preserve the source lamp shape and exact relation to its main face.
    for n,parent in LAMPS.items():
        p=old[n+"_R"];dy=SHIFTS[parent]
        v=[[x,y+dy/1000,z] for x,y,z in p["vertices"]]
        add(n,p["material"],v,p["faces"],UNITS[parent],"Rigid depth translation with primary panel")
    require(all(rows[n]["state_sha256"]==actual[n]["state_sha256"] for n in preserved),"protected part changed")
    require(all(n in preserved for n in old if any(n.startswith(p) for p in ("HipAxle","KneeAxle","AnkleAxle","Foot","SoleGrip","ThighCore","ShinCore"))),"protected axis/core/foot")
    write(dest,spec)
    write(dest.with_suffix(".receipt.json"),{"format":"SERA_SL02_S08_RETURNS_V1","reference_sha256":SOURCE_SHA,"source_glb_sha256":OLD,"parts":rows,"preserved_count":len(preserved),"preserved":preserved,"removed":removed,"attachment_centers_mm":rec["attachment_centers_mm"],"returns":records,"limits":"Manual Y translations and 2mm corner wall X projection, 4mm main Y projection. No uniform normal thickness assertion. Rear seams and core/carrier contact not dynamically verified."})
def review(old,new,receipt):
    from PIL import Image,ImageChops
    be,_=base(old);ne,_=base(new);r=json.loads(receipt.read_text())
    require(be["files"]["model.glb"]==OLD and ne["asset_id"]=="sl02-s08-returns","comparison identity")
    actual=json.loads((new/"edit_actual_mesh.json").read_text())["parts"]
    require(set(actual)==set(r["parts"]) and all(actual[n]["state_sha256"]==p["state_sha256"] for n,p in r["parts"].items()),"actual ID mismatch")
    concept_review(new,receipt);out=new/"return_review";out.mkdir()
    b=json.loads((old/"concept_review/report.json").read_text());a=json.loads((new/"concept_review/report.json").read_text())
    require(b["source_sha256"]==a["source_sha256"]==SOURCE_SHA,"reference mismatch")
    ps=[json.loads((p/"projections.json").read_text()) for p in (old,new)]
    local={};gap={}
    for view in ("front","right","back"):
        x,y=[p[view] for p in ps]
        require(x["resolution"]==y["resolution"]==512 and abs(x["ortho_scale"]-y["ortho_scale"])<1e-7 and math.dist(x["target"],y["target"])<1e-7 and math.dist(x["camera_rotation"],y["camera_rotation"])<2e-6,"camera mismatch")
        mask=Image.open(old/"concept_review"/(view+"_trace.png")).convert("L")
        require(ImageChops.difference(mask,Image.open(new/"concept_review"/(view+"_trace.png")).convert("L")).getbbox() is None,"trace mismatch")
        images=[Image.open(p/(view+".png")).convert("RGBA").getchannel("A").point(lambda x:255 if x>=128 else 0) for p in (old,new)]
        bands={}
        for name,lo,hi in (("waist",535,676),("thigh",373,535),("knee",288,373),("shin",112,288),("ankle_foot",0,112)):
            crop=(0,max(0,round(256-(hi-338)*.64)),512,min(512,round(256-(lo-338)*.64)))
            m=mask.crop(crop);stats={}
            for label,im in zip(("S07","S08"),images):
                p=im.crop(crop);cnt=lambda v:v.histogram()[255]
                both=cnt(ImageChops.darker(m,p));union=cnt(ImageChops.lighter(m,p))
                stats[label]={"iou":both/union if union else None,"missing_px":cnt(ImageChops.subtract(m,p)),"extra_px":cnt(ImageChops.subtract(p,m))}
            bands[name]=stats
        local[view]=bands
        # Internal empty pixels between first/last occupied pixels per scanline
        # in side view only. This is projected void, not physical clearance.
        if view=="right":
            for label,im in zip(("S07","S08"),images):
                count=0
                for y in range(round(256-(535-338)*.64),round(256-(112-338)*.64)):
                    xs=[x for x in range(512) if im.getpixel((x,y))>=128]
                    if xs:count+=max(xs)-min(xs)+1-len(xs)
                gap[label]=count
    write(out/"report.json",{"source":OLD,"candidate":ne["files"]["model.glb"],"preserved_count":r["preserved_count"],"global_views":{"S07":b["views"],"S08":a["views"]},"local_views":local,"side_internal_void_pixels":gap,"limits":"Fixed-view manual trace and projected internal gaps, not physical clearance or dynamic/art approval."})
def main():
    p=argparse.ArgumentParser();p.add_argument("command",choices=("prepare","review"));p.add_argument("paths",nargs="+",type=Path);a=p.parse_args()
    (prepare if a.command=="prepare" else review)(*a.paths)
if __name__=="__main__":main()

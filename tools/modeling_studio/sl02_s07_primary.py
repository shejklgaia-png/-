"""S07: explicit primary planes from sealed S06. No generative imagery.
Existing axes, foot and chassis protected. Static shells and provisional mounts.
"""
import argparse,json,math
from pathlib import Path
from copy import deepcopy
from quad_authoring import require
from mesh_edit_session import initialize,fingerprint
from continuous_feature_edit import planar
from aperture_edit import volume
from shape_router import surface
from compound_shape_router import profile_mesh
from production_gate import base
from sl02_s06_exploded import review as concept_review,SOURCE_SHA
from sl02_s04_rear import posterior,interp
from orthographic_v5 import write
OLD="a40e7d203f24caea997685ebfc05c1590d3f5e20ff435ee84b5d8e6353451390"
REPLACE={"WaistCenterFront","WaistBrow","WaistRearCenter","WaistRearBrow","WaistSideGuard","WaistIndicator","WaistCoupling",
"ThighFrontArmor","ThighLampSeat","ThighLamp","ThighRearArmorTop","ThighRearMedial","ThighRearLateral",
"ShinFrontArmor","ShinLampSeat","ShinLamp","ShinRearTop","ShinRearMedial","ShinRearLateral","KneeFrontPlate"}
def fam(n):return n.removesuffix("_R").removesuffix("_L")
def bounds(v):return [[min(p[i] for p in v),max(p[i] for p in v)] for i in range(3)]
def prepare(root,dest):
    e,_=base(root);require(e["files"]["model.glb"]==OLD,"wrong sealed S06")
    src=json.loads((root/"edit_resume_design.json").read_text());actual=json.loads((root/"edit_actual_mesh.json").read_text())["parts"]
    old={p["name"]:p for p in src["parts"]};require(set(old)==set(actual),"source part set")
    receipt=json.loads((root/"exploded_receipt.json").read_text());require(receipt["reference_sha256"]==SOURCE_SHA,"reference identity")
    spec=deepcopy(src);spec["name"]="S-L02 S07 explicit primary planes";spec["quad_authoring"]["asset_id"]="sl02-s07-primary"
    spec["parts"]=[];spec["edit_session"]["parts"]={};rows={};preserved=[];removed=[];diagnostics={}
    for n,p in old.items():
        st=src["edit_session"]["parts"][n];require(fingerprint(st["state"])==actual[n]["state_sha256"],"source state mismatch "+n)
        if fam(n) in REPLACE:removed.append(n);continue
        spec["parts"].append(deepcopy(p));spec["edit_session"]["parts"][n]=deepcopy(st);preserved.append(n)
        rows[n]={"state_sha256":actual[n]["state_sha256"],"quads":len(p["faces"]),"method":"preserved_S06","unit":receipt["parts"][n]["unit"],"bounds_m":bounds(p["vertices"])}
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
            rows[n]={"state_sha256":fingerprint(st),"quads":len(ff),"method":"primary_surface","unit":unit,"reason":reason,"bounds_m":bounds(vv),"plane_residual_m":res}
    def shell(name,mat,g,ig,unit,reason,paired=True,back=False,notch=0,sidewall=False):
        nr=len(g);nc=len(g[0])
        outer={f"P{i}_{j}":[x/1000 for x in p] for i,row in enumerate(g) for j,p in enumerate(row)}
        inner={f"P{i}_{j}":[x/1000 for x in p] for i,row in enumerate(ig) for j,p in enumerate(row)}
        fs=[]
        for i in range(nr-1):
            for j in range(nc-1):
                if nc==4 and j==1 and i<notch:continue
                f=[f"P{i}_{j}",f"P{i}_{j+1}",f"P{i+1}_{j+1}",f"P{i+1}_{j}"]
                fs.append(list(reversed(f)) if back else f)
        used={p for f in fs for p in f}
        outer={k:v for k,v in outer.items() if k in used};inner={k:v for k,v in inner.items() if k in used}
        known={frozenset((a,b)) for f in fs for a,b in zip(f,f[1:]+f[:1])}
        edges=[[f"P{i}_{j}",f"P{i+1}_{j}"] for i in range(nr-1) for j in range(1,nc-1) if frozenset((f"P{i}_{j}",f"P{i+1}_{j}")) in known]
        v,f,info=surface(name,{"observed":[{"view":"front"},{"view":"right"},{"view":"back"}]},
          {"outer_vertices_m":outer,"inner_vertices_m":inner,"faces":fs,"feature_edges":edges},mat,{"materials":spec["materials"],"source_sha256":SOURCE_SHA})
        add(name,mat,v,f,unit,reason,paired)
        diagnostics[name]={"primary_planes":info["primary_planes"],"feature_edges":edges,"outer_mm":g,"inner_mm":ig}
    def grid(rs,shear,cx,slope_l,slope_r,cross=0,back=False):
        # Open face network: large central plane and independently angled side planes.
        # Each station has four X landmarks; fixed transverse slopes and affine Z shear.
        out=[]
        for z,l,ml,mr,r,y in rs:
            require(l<ml<mr<r,"primary landmark ordering")
            d=[(ml-l)*slope_l,0,0,(r-mr)*slope_r]
            out.append([[x,y+cross*(x-cx)+(-dd if back else dd),z+shear*(x-cx)] for x,dd in zip((l,ml,mr,r),d)])
        return out
    def offset(g,dy):return [[[p[0],p[1]+dy,p[2]] for p in row] for row in g]
    def sample(g,i,t,u):
        a,b=g[i][1:3];c,d=g[i+1][1:3]
        return [(1-t)*((1-u)*a[k]+u*b[k])+t*((1-u)*c[k]+u*d[k]) for k in range(3)]
    def patch(g,intervals,u0,u1):
        return [[sample(g,i,t,u) for u in (u0,u1)] for i,t in intervals]
    def front(name,rs,shear,cx,sl,sr,cross,unit,thick=4,paired=True):
        g=grid(rs,shear,cx,sl,sr,cross);ig=offset(g,thick)
        shell(name,"armor",g,ig,unit,"Large connected primary face, narrow edge facets, explicit inner wall",paired)
        return g,ig
    def mount(name,ig,i,u0,u1,inner_y,unit,paired=True,back=False):
        g=patch(ig,[(i,.27),(i,.73)],u0,u1)
        inner=[[[p[0],inner_y,p[2]] for p in row] for row in g]
        require(all((p[1]>inner_y if back else p[1]<inner_y) for row in g for p in row),"invalid support depth "+name)
        shell(name,"dark",g,inner,unit,"Narrow internal mounting block; designed overlap with chassis, contact unclassified",paired,back)
    def lamp(name,g,i,u0,u1,unit):
        for suffix,mat,lo,hi,t0,t1,dy,depth in (("Seat","dark",u0,u1,.18,.85,-1.1,1.0),("","cyan",u0+.045,u1-.045,.25,.78,-2.1,.8)):
            q=offset(patch(g,[(i,t0),(i,t1)],lo,hi),dy)
            shell(name+suffix,mat,q,offset(q,depth),unit,"Color feature follows authored main plane; separate overlay")
    # Long nearly planar thigh with rising lateral upper edge and narrow lower end.
    thigh=[(377,43,51,78,89,-60),(399,33,44,82,98,-57),(449,20,35,88,112,-49.5),(489,22,36,92,113,-43.5),(529,43,52,90,105,-37.5)]
    tg,ti=front("ThighFrontArmor",thigh,.60,65,1.6,1.15,-.08,"thigh")
    mount("ThighPrimaryMount1",ti,1,.30,.70,-4,"thigh")
    mount("ThighPrimaryMount2",ti,3,.30,.70,-4,"thigh")
    lamp("ThighLamp",tg,1,.62,.88,"thigh")
    # Calf main panel has one long straight plane, with a small upper shoulder.
    shin=[(112,46,52,79,86,-31),(143,43,52,81,89,-37.2),(203,31,44,88,103,-49.2),(245,20,35,90,112,-57.6),(270,31,43,90,104,-46),(289,49,55,81,89,-29)]
    sg,si=front("ShinFrontArmor",shin,.22,65,1.35,1.15,-.06,"shin")
    mount("ShinPrimaryMount1",si,1,.30,.65,-3,"shin")
    mount("ShinPrimaryMount2",si,2,.30,.65,-3,"shin")
    lamp("ShinLamp",sg,1,.68,.94,"shin")
    # Compact patella: frontmost point moves rearward; pivot/races unchanged.
    knee=[(294,50,55,75,80,-40),(307,39,48,82,91,-51),(340,40,48,82,90,-51),(356,49,55,76,82,-39)]
    kg,ki=front("KneeFrontPlate",knee,0,65,.95,.95,0,"knee",4)
    mount("KneePlateMount",ki,1,.26,.74,-12,"knee")
    # Waist: long diagonal brow and center shield with narrow bevels instead of volumes.
    wg,wi=front("WaistCenterFront",[(539,-13,-9,9,13,-63),(567,-18,-13,13,18,-63),(614,-29,-22,22,29,-59)],0,0,.9,.9,0,"waist",4,False)
    mount("WaistCenterFrontMount",wi,1,.25,.75,-25,"waist",False)
    bg,bi=front("WaistBrow",[(580,34,40,93,104,-66),(600,32,39,93,104,-62),(613,39,45,86,96,-59.4)],.42,65,.9,.9,-.09,"waist")
    mount("WaistBrowMount",bi,0,.28,.68,-28,"waist")
    q=offset(patch(bg,[(0,.06),(0,.24)],.18,.72),-1.2)
    shell("WaistIndicator","cyan",q,offset(q,.9),"waist","Short cyan accent aligned with brow plane")
    # Side guard is a Y-Z primary surface, not a closed octagonal armor block.
    # Rotate a local front-facing grid by +90 degrees about Z.
    side=grid([(552,-24,-17,13,19,-119),(588,-39,-30,15,28,-131),(621,-27,-19,16,23,-109)],-.32,0,.85,.9,0)
    def turn(g):return [[[-p[1],p[0],p[2]] for p in row] for row in g]
    shell("WaistSideGuard","armor",turn(side),turn(offset(side,4)),"waist","Faceted lateral shell with independent side plane")
    # Rear surfaces follow measured core section, retaining dark central cutouts.
    def rear(name,core,controls,notch,unit,paired=True,sl=.30):
        lo,hi=controls[0][0],controls[-1][0]
        zs=sorted({*[r[0] for r in controls],*[round(p[2]*1000,8) for p in core["vertices"] if lo+1e-6<p[2]*1000<hi-1e-6]})
        zs=[z for i,z in enumerate(zs) if i==0 or z-zs[i-1]>1e-6]
        rs=[]
        for z in zs:
            x=interp(controls,z);cy,_,_=posterior(core,z)
            y=cy+4.7+max(x[1]-x[0],x[3]-x[2])*sl
            rs.append([z,*x,y])
        g=grid(rs,0,0,sl,sl,0,True);ig=offset(g,-4)
        cut=sum(1 for z in zs[1:] if notch is not None and z<=notch+1e-7)
        shell(name,"armor",g,ig,unit,"Connected rear panel with central mechanism opening, measured section clearance",paired,True,cut)
        # Support is placed only in connected upper primary face.
        choices=[i for i in range(cut,len(zs)-1) if zs[i+1]-zs[i]>8]
        require(choices,"rear support interval")
        i=max(choices,key=lambda i:zs[i+1]-zs[i])
        mount(name+"Mount",ig,i,.34,.66,12 if unit!="waist" else 25,unit,paired,True)
    rear("ThighRearArmor",old["ThighCore_R"],[[376,37,48,77,88],[411,30,45,82,99],[449,23,38,91,112],[482,23,36,96,114],[528,35,46,91,103],[540,46,53,82,91]],449,"thigh")
    rear("ShinRearArmor",old["ShinCore_R"],[[112,46,54,79,87],[156,41,52,82,92],[195,33,45,88,102],[230,25,39,94,111],[265,30,42,92,105],[281,45,53,80,86]],195,"shin")
    rear("WaistRearCenter",old["PelvisCore"],[[541,-12,-8,8,12],[580,-22,-15,15,22],[615,-28,-21,21,28]],None,"waist",False,.26)
    rear("WaistRearBrow",old["PelvisCore"],[[574,32,41,90,101],[600,30,40,90,102],[615,38,47,85,94]],None,"waist",True,.26)
    # Low-profile top flange; connection height and rotation center preserved.
    v,f=profile_mesh({"axis":"Z","center_m":[0,0,.648],"sides":12,"phase_deg":15,
        "profile_m":[[-.017,.030],[.010,.030],[.016,.049],[.023,.049],[.028,.044]]},False)
    add("WaistCoupling","metal",v,f,"waist","Low-profile stepped flange, upper plane Z676mm unchanged",False)
    require(all(rows[n]["state_sha256"]==actual[n]["state_sha256"] for n in preserved),"protected part changed")
    require(all(n in preserved for n in old if any(n.startswith(p) for p in ("HipAxle","KneeAxle","AnkleAxle","Foot","SoleGrip"))),"axis or foot changed")
    write(dest,spec)
    write(dest.with_suffix(".receipt.json"),{"format":"SERA_SL02_S07_PRIMARY_V1","reference_sha256":SOURCE_SHA,"source_glb_sha256":OLD,"parts":rows,"preserved_count":len(preserved),"preserved":preserved,"removed":removed,"attachment_centers_mm":receipt["attachment_centers_mm"],"diagnostics":diagnostics,"limits":"Local manual proxy dimensions. Supports overlap intended chassis but physical contacts and dynamic clearance unverified. Lamp overlays not cut pockets. No automatic aesthetic approval."})
def review(old,new,receipt):
    from PIL import Image,ImageChops
    be,_=base(old);ne,_=base(new);r=json.loads(receipt.read_text())
    require(be["files"]["model.glb"]==OLD and ne["asset_id"]=="sl02-s07-primary","identity")
    actual=json.loads((new/"edit_actual_mesh.json").read_text())["parts"]
    require(set(actual)==set(r["parts"]) and all(actual[n]["state_sha256"]==p["state_sha256"] for n,p in r["parts"].items()),"actual mismatch")
    concept_review(new,receipt)
    out=new/"primary_review";out.mkdir()
    before=json.loads((old/"concept_review/report.json").read_text());after=json.loads((new/"concept_review/report.json").read_text())
    require(before["source_sha256"]==after["source_sha256"]==SOURCE_SHA,"same reference")
    oa=json.loads((old/"edit_resume_design.json").read_text());na=json.loads((new/"edit_resume_design.json").read_text())
    parts=[]
    for d in (oa,na):parts.append({p["name"]:p for p in d["parts"]})
    dims={}
    for n in ("ThighFrontArmor_R","ShinFrontArmor_R","KneeFrontPlate_R","WaistCoupling"):
        dims[n]=[[round((hi-lo)*1000,4) for lo,hi in bounds(p[n]["vertices"])] for p in parts]
    groups={}
    for view in ("front","right","back"):
        a=Image.open(old/"concept_review"/(view+"_trace.png")).convert("L")
        b=Image.open(new/"concept_review"/(view+"_trace.png")).convert("L")
        require(ImageChops.difference(a,b).getbbox() is None,"trace mismatch")
        stats={}
        for name,lo,hi in (("waist",535,676),("thigh",373,535),("knee",288,373),("shin",112,288),("ankle_foot",0,112)):
            crop=(0,max(0,round(256-(hi-338)*.64)),512,min(512,round(256-(lo-338)*.64)))
            mask=a.crop(crop);res={}
            for ver,root in (("S06",old),("S07",new)):
                im=Image.open(root/(view+".png")).convert("RGBA").getchannel("A").point(lambda x:255 if x>=128 else 0).crop(crop)
                count=lambda p:p.histogram()[255]
                both=count(ImageChops.darker(mask,im));union=count(ImageChops.lighter(mask,im))
                res[ver]={"iou":both/union if union else None,"missing":count(ImageChops.subtract(mask,im)),"extra":count(ImageChops.subtract(im,mask))}
            stats[name]=res
        groups[view]=stats
    write(out/"report.json",{"source":OLD,"candidate":ne["files"]["model.glb"],"preserved_count":r["preserved_count"],"part_dimensions_mm_S06_S07":dims,"global_views":{"S06":before["views"],"S07":after["views"]},"local_views":groups,"limits":"Same manually traced source, fixed height bands, approximate dimensions; visual and mechanical approval pending."})
def main():
    p=argparse.ArgumentParser();p.add_argument("command",choices=("prepare","review"));p.add_argument("paths",nargs="+",type=Path);a=p.parse_args()
    (prepare if a.command=="prepare" else review)(*a.paths)
if __name__=="__main__":main()

"""S03 local foot repair on sealed S02. All non-foot meshes and both ankle axes preserved.
Reference scale provisional; fixed-camera lower-foot comparison, not a motion certification.
"""
import argparse,json,math
from copy import deepcopy
from pathlib import Path
from quad_authoring import quad_loft,require,digest
from mesh_edit_session import initialize,fingerprint
from continuous_feature_edit import planar
from aperture_edit import volume
from shape_router import surface
from production_gate import base
from orthographic_v5 import write
from sl02_v5_s01 import review as whole_review,SOURCE_SHA

OLD="6bf4eb6dba3b9e1ccd4d88cc156ed34beec6abf985efd61566d60b8d691d7c27"
REPLACE={"FootBase","FootInstepShell","HeelGuard"}
def family(n):return n.removesuffix("_R").removesuffix("_L")
def ring_y(y,l,r,b,t,c=0):
    p=[(l,b),(l,t),(r,t),(r,b)] if not c else [(l+c,b),(l,b+c),(l,t-c),(l+c,t),(r-c,t),(r,t-c),(r,b+c),(r-c,b)]
    return [[x,y,z] for x,z in p]
def ring_z(z,l,r,f,b):return [[l,f,z],[r,f,z],[r,b,z],[l,b,z]]
def bounds(v):return [[min(p[i] for p in v),max(p[i] for p in v)] for i in range(3)]

def prepare(root,dest):
    e,_=base(root)
    require(e["files"]["model.glb"]==OLD and "edit_resume_design.json" in e["files"],"wrong S02 source")
    src=json.loads((root/"edit_resume_design.json").read_text());spec=deepcopy(src)
    old={p["name"]:p for p in src["parts"]}
    actual=json.loads((root/"edit_actual_mesh.json").read_text())["parts"]
    require(set(actual)==set(old),"source part mismatch")
    spec["name"]="S-L02 S03 - foot architecture repair"
    spec["quad_authoring"]["asset_id"]="sl02-v53r2-s03-foot"
    spec["parts"]=[];spec["edit_session"]["parts"]={}
    rows={};removed=[]
    for p in src["parts"]:
        n=p["name"]
        if family(n) in REPLACE:
            removed.append(n);continue
        state=src["edit_session"]["parts"][n]
        require(fingerprint(state["state"])==actual[n]["state_sha256"],"source state mismatch "+n)
        spec["parts"].append(deepcopy(p));spec["edit_session"]["parts"][n]=deepcopy(state)
        rows[n]={"state_sha256":actual[n]["state_sha256"],"quads":len(p["faces"]),"method":"preserved_S02","bounds_m":bounds(p["vertices"])}
    require(len(removed)==6,"unexpected replacement set")
    def add(name,mat,v,f,reason):
        for side in ("R","L"):
            n=name+"_"+side
            vv=deepcopy(v) if side=="R" else [[-x,y,z] for x,y,z in v]
            ff=deepcopy(f) if side=="R" else [list(reversed(q)) for q in f]
            s=initialize({"vertices":vv,"faces":ff});res=planar(s)
            require(volume(s)>0 and min(p[2] for p in vv)>=-1e-8,"invalid foot volume/ground "+n)
            require(all(-.148<=p[0]<=.148 and -.15<=p[1]<=.08 and p[2]<=.11 for p in vv),"foot envelope "+n)
            spec["parts"].append({"name":n,"shape":"mesh","material":mat,"vertices":vv,"faces":ff})
            spec["edit_session"]["parts"][n]={"state":s,"base_sha256":fingerprint(s),"operations":[]}
            rows[n]={"state_sha256":fingerprint(s),"quads":len(ff),"method":"foot_replacement","reason":reason,"bounds_m":bounds(vv),"plane_residual_m":res}
    def loft(n,mat,rings,reason):add(n,mat,*quad_loft(rings),reason)
    # Match image ground and full fore/aft span; raised toe tip, broad flat contact, chamfered flanks.
    loft("FootBase","mechanism",[ring_y(*r,c=.002) for r in [
        (-.137,.039,.101,.003,.015),(-.127,.032,.108,0,.019),(-.090,.031,.109,0,.022),
        (-.050,.036,.104,0,.022),(-.029,.039,.102,0,.022),(.026,.041,.105,0,.022),(.048,.043,.106,0,.022),(.050,.046,.103,.002,.020)]],
        "Low toe bumper and faceted sole; common Z=0 contact surface.")
    # The upper armor follows a shallow toe, rising instep and shorter ankleward edge.
    stations=[(-.127,.036,.044,.095,.104,.028),(-.090,.033,.044,.094,.106,.044),
              (-.050,.039,.047,.089,.100,.067),(-.029,.043,.050,.087,.096,.073)]
    grid=[]
    for y,x0,x1,x2,x3,z in stations:
        grid.append([[x0,y,z-(x1-x0)*.7],[x1,y,z],[x2,y,z],[x3,y,z-(x3-x2)*.7]])
    outer={f"P{i}_{j}":p for i,row in enumerate(grid) for j,p in enumerate(row)}
    inner={k:[p[0],p[1],p[2]-.004] for k,p in outer.items()}
    faces=[[f"P{i}_{j}",f"P{i}_{j+1}",f"P{i+1}_{j+1}",f"P{i+1}_{j}"] for i in range(3) for j in range(3)]
    edges=[[f"P{i}_{j}",f"P{i+1}_{j}"] for i in range(3) for j in (1,2)]
    v,f,_=surface("FootInstepShell",{"observed":[{"view":"front"},{"view":"right"}]},
        {"outer_vertices_m":outer,"inner_vertices_m":inner,"faces":faces,"feature_edges":edges},"armor",
        {"materials":spec["materials"],"source_sha256":SOURCE_SHA})
    add("FootInstepShell","armor",v,f,"Continuous primary plane and side facets; 4mm vertical thickness.")
    # Central load carrier spans the underside of the armor to the sole top.
    # At each station its bottom coincides with the sole's top and its top with the inner primary plane.
    loft("FootInstepCarrier","dark",[ring_y(y,.053,.083,basez,z-.004) for (y,*_,z),basez in zip(stations,[.019,.022,.022,.022])],
        "Supports the instep shell on the sole; no central air gap.")
    # The preserved ankle shaft has flat upper/lower faces at these exact Z values.
    shaft=old["AnkleShaft_R"]["vertices"];zlo=min(p[2] for p in shaft);zhi=max(p[2] for p in shaft)
    require(abs(zlo-.06507697952341553)<1e-9 and abs(zhi-.09892302047658448)<1e-9,"ankle interface changed")
    loft("FootAnkleYoke","dark",[ring_z(.022,.046,.091,-.029,.025),ring_z(.042,.047,.090,-.023,.021),
         ring_z(zlo,.050,.088,-.002,.006)],
         "Foot chassis to shaft lower facet; center support stays between preserved bearings.")
    # The old shaft-to-shin vertical gap was 1.077mm; fill only the shared facet footprint.
    shin=old["ShinCore_R"]["vertices"];sz=min(p[2] for p in shin)
    require(abs(sz-.1)<1e-9 and sz>zhi,"shin interface changed")
    loft("AnkleUpperAdapter","dark",[ring_z(zhi,.056,.073,-.002,.003),ring_z(sz,.056,.073,-.002,.003)],
         "Close measured shaft-shin gap at the shared planar footprint; not a motion joint.")
    # Distinct rear wedge: no longer a thin vertical tail, broad contact atop the rear sole.
    loft("HeelGuard","mechanism",[ring_y(*r,c=.002) for r in [
         (.026,.047,.100,.022,.031),(.034,.045,.103,.022,.045),(.046,.045,.103,.022,.065),(.048,.047,.101,.022,.064)]],
         "Separate rising heel housing with 2mm chamfer and broad support at the sole.")
    require(all(rows[n]["state_sha256"]==actual[n]["state_sha256"] for n in old if n not in removed),"unintended preserved state change")
    write(dest,spec)
    write(dest.with_suffix(".receipt.json"),{"format":"SERA_SL02_S03_FOOT_V1","source_glb_sha256":OLD,"reference_sha256":SOURCE_SHA,
      "parts":rows,"removed":removed,"preserved_count":len(old)-len(removed),"measured_old_shaft_shin_gap_m":sz-zhi,
      "limits":"1px/mm assumption. Static common-frame facets; support contacts not physically validated, no dynamic clearance or load analysis."})
def review(old,new,receipt):
    from PIL import Image,ImageChops
    be,_=base(old);ne,_=base(new);r=json.loads(receipt.read_text())
    require(be["files"]["model.glb"]==OLD and ne["asset_id"]=="sl02-v53r2-s03-foot","comparison identity")
    actual=json.loads((new/"edit_actual_mesh.json").read_text())["parts"]
    require(set(actual)==set(r["parts"]) and all(actual[n]["state_sha256"]==p["state_sha256"] for n,p in r["parts"].items()),"actual part mismatch")
    whole_review(new,receipt)
    pro=[json.loads((p/"projections.json").read_text()) for p in (old,new)]
    out=new/"foot_review";out.mkdir();result={}
    # The same full-body cameras and source trace, cropped at source y=640px (ankle/foot).
    for view in ("front","right","back"):
        a,b=[p[view] for p in pro]
        require(a["resolution"]==b["resolution"]==512 and abs(a["ortho_scale"]-b["ortho_scale"])<1e-7 and math.dist(a["target"],b["target"])<1e-7 and math.dist(a["camera_rotation"],b["camera_rotation"])<2e-6,"camera mismatch")
        crop=(0,401,512,512)
        mask=Image.open(old/"concept_review"/(view+"_trace.png")).convert("L").crop(crop)
        scores={}
        for key,root in (("S02",old),("S03",new)):
            im=Image.open(root/(view+".png")).convert("RGBA").getchannel("A").point(lambda x:255 if x>=128 else 0).crop(crop)
            both=ImageChops.darker(mask,im);missing=ImageChops.subtract(mask,im);extra=ImageChops.subtract(im,mask);cnt=lambda x:x.histogram()[255]
            scores[key]={"iou":cnt(both)/cnt(ImageChops.lighter(mask,im)),"missing_px":cnt(missing),"extra_px":cnt(extra)}
            Image.merge("RGB",(ImageChops.lighter(both,missing),both,ImageChops.lighter(both,extra))).save(out/(view+"_"+key+"_overlay.png"))
        result[view]={**scores,"delta_iou":scores["S03"]["iou"]-scores["S02"]["iou"]}
    def foot_pairs(root):
        a=json.loads((root/"interference.json").read_text())
        return [p for p in a["candidates"] if any(n.startswith(("Foot","Heel","Ankle")) for n in p["parts"])]
    write(out/"report.json",{"source_glb_sha256":OLD,"candidate_glb_sha256":ne["files"]["model.glb"],"views":result,
      "preserved_count":r["preserved_count"],"foot_interference_candidates_before":foot_pairs(old),"foot_interference_candidates_after":foot_pairs(new),
      "ground_z_m":{n:p["bounds_m"][2][0] for n,p in r["parts"].items() if n.startswith("FootBase_")},
      "limits":"Local trace and authored bounds; interference candidates not automatically classified. Dynamic and aesthetic approval pending."})
def main():
    p=argparse.ArgumentParser();p.add_argument("command",choices=("prepare","review"));p.add_argument("paths",nargs="+",type=Path);a=p.parse_args()
    (prepare if a.command=="prepare" else review)(*a.paths)
if __name__=="__main__":main()

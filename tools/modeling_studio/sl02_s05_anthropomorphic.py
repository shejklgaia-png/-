"""S05 anthropomorphic armored lower body, original quad mesh only.
Outer envelope first; new compact internal joints. No motion/strength approval.
"""
import argparse,json,math
from copy import deepcopy
from pathlib import Path
from quad_authoring import require,quad_loft
from mesh_edit_session import initialize,fingerprint
from continuous_feature_edit import planar
from aperture_edit import volume
from production_gate import base
from compound_shape_router import profile_mesh
from shape_router import surface
from orthographic_v5 import write
from sl02_v5_s01 import review as whole_review,SOURCE_SHA
from sl02_s04_rear import visibility
OLD="190c56f0817d0ebfa60b2803dd26dc26593f2d7f464ef6ea24be45dd49e852d5"
KEEP={"FootBase","FootInstepShell","FootInstepCarrier","HeelGuard"}
N=12
# Fixed side-plane directions guarantee planar longitudinal quads even when
# neighboring sections vary independently in width, depth and center.
NORMALS=[(math.cos(2*math.pi*i/N),math.sin(2*math.pi*i/N)) for i in range(N)]
def ring(row,inset=0):
    z,x,y,rx,ry=row
    hs=[math.hypot(rx*a,ry*b)-inset for a,b in NORMALS]
    require(min(hs)>0,"inset exceeds section")
    p=[]
    for i,(a,b) in enumerate(NORMALS):
        j=(i+1)%N;c,d=NORMALS[j];det=a*d-b*c
        p.append([(x+(hs[i]*d-b*hs[j])/det)/1000,(y+(a*hs[j]-hs[i]*c)/det)/1000,z/1000])
    return p
def bounds(v):return [[min(p[i] for p in v),max(p[i] for p in v)] for i in range(3)]
def prepare(root,dest):
    e,_=base(root)
    require(e["files"]["model.glb"]==OLD and "edit_resume_design.json" in e["files"],"wrong S04")
    src=json.loads((root/"edit_resume_design.json").read_text());actual=json.loads((root/"edit_actual_mesh.json").read_text())["parts"]
    spec=deepcopy(src);spec["name"]="S-L02 S05 anthropomorphic shell and internal joints";spec["quad_authoring"]["asset_id"]="sl02-v53r2-s05-human"
    spec["parts"]=[];spec["edit_session"]["parts"]={}
    rows={};preserved=[]
    for p in src["parts"]:
        n=p["name"]
        if n.removesuffix("_L").removesuffix("_R") not in KEEP:continue
        st=src["edit_session"]["parts"][n];require(fingerprint(st["state"])==actual[n]["state_sha256"],"source ID mismatch")
        spec["parts"].append(deepcopy(p));spec["edit_session"]["parts"][n]=deepcopy(st);preserved.append(n)
        rows[n]={"state_sha256":actual[n]["state_sha256"],"quads":len(p["faces"]),"method":"preserved_S04","bounds_m":bounds(p["vertices"])}
    require(len(preserved)==8,"foot source set")
    def add(name,mat,v,f,reason,paired=True,group=""):
        v=[list(p) for p in v];f=[list(q) for q in f]
        s=initialize({"vertices":v,"faces":f})
        if volume(s)<0:f=[list(reversed(q)) for q in f]
        for side in (("R","L") if paired else ("",)):
            n=name+("_"+side if side else "")
            vv=deepcopy(v) if side!="L" else [[-x,y,z] for x,y,z in v]
            ff=deepcopy(f) if side!="L" else [list(reversed(q)) for q in f]
            require(n not in rows,"duplicate "+n)
            st=initialize({"vertices":vv,"faces":ff});res=planar(st);require(volume(st)>0,"nonpositive volume "+n)
            require(all(-.160<=p[0]<=.160 and -.15<=p[1]<=.09 and -.00001<=p[2]<=.679 for p in vv),"envelope "+n)
            spec["parts"].append({"name":n,"shape":"mesh","material":mat,"vertices":vv,"faces":ff})
            spec["edit_session"]["parts"][n]={"state":st,"base_sha256":fingerprint(st),"operations":[]}
            rows[n]={"state_sha256":fingerprint(st),"quads":len(ff),"method":"S05_rebuild","reason":reason,"group":group,"bounds_m":bounds(vv),"plane_residual_m":res}
    def solid(name,mat,sections,reason,paired=True,group="",inset=0):
        add(name,mat,*quad_loft([ring(s,inset) for s in sections]),reason,paired,group)
    def skin(name,sections,group,paired=True,thick=4,mat="armor"):
        # Two wraparound plates: medial/lateral seam, physically separate
        # front/rear halves. Offset 0.6mm toward each half to leave a narrow seam.
        # Face 0 faces +X, etc. Rear covers positive Y, front negative Y.
        for label,start,end,dy in (("Rear",-1,5,.0006),("Front",5,11,-.0006)):
            outer={};inner={};fs=[]
            for i,s in enumerate(sections):
                a=ring(s);b=ring(s,thick)
                for j,k in enumerate(range(start,end+1)):
                    p=list(a[k%N]);q=list(b[k%N]);p[1]+=dy;q[1]+=dy
                    key=f"P{i}_{j}";outer[key]=p;inner[key]=q
            for i in range(len(sections)-1):
                for j in range(end-start):
                    fs.append([f"P{i}_{j}",f"P{i}_{j+1}",f"P{i+1}_{j+1}",f"P{i+1}_{j}"])
            # Edge rim quads at each section are planar, but longitudinal
            # rim planes need constant inset direction (fixed normals).
            v,f,_=surface(name+label,{"observed":[{"view":"front"},{"view":"right"},{"view":"back"}]},
                {"outer_vertices_m":outer,"inner_vertices_m":inner,"faces":fs,"feature_edges":[]},mat,{"materials":spec["materials"],"source_sha256":SOURCE_SHA})
            add(name+label,mat,v,f,"Contoured wraparound main armor with narrow side seam",paired,group)
    def rot(name,mat,center,profile,closed,group,paired=True,axis="X"):
        v,f=profile_mesh({"axis":axis,"center_m":[q/1000 for q in center],"sides":12,"phase_deg":15,"profile_m":[[a/1000,b/1000] for a,b in profile]},closed)
        add(name,mat,v,f,"Compact profiled internal rotation element",paired,group)
    # Anatomy-inspired envelope. Human-like volume, but hard faceted armor.
    # Hip: broad upper thigh, a slightly lateral proximal mass, taper to knee.
    thigh=[[351,65,-5,40,39],[368,65,-8,46,46],[405,65,-9,54,54],[452,67,-7,58,60],[490,69,-3,59,61],[528,70,1,55,52],[548,70,3,47,42]]
    # Shin: flat-ish anterior crest, calf volume concentrated at upper rear.
    shin=[[98,69,1,27,27],[116,69,3,30,32],[150,68,7,35,39],[190,67,11,42,47],[234,66,14,49,52],[269,65,10,50,48],[293,65,3,44,39],[300,65,-2,39,34]]
    # Centerline is deliberately straight with only 5mm lateral change.
    skin("ThighArmor",thigh,"thigh")
    skin("ShinArmor",shin,"shin")
    solid("ThighInnerFrame","dark",thigh,"Continuous tapered inner frame inside armor",True,"thigh",inset=8)
    solid("ShinInnerFrame","dark",shin,"Continuous tapered inner frame inside armor",True,"shin",inset=8)
    # Rounded-faceted pelvis with strong iliac side volume and rear seat.
    pelvis=[[535,0,6,96,38],[560,0,3,130,51],[595,0,0,139,59],[627,0,0,132,57],[648,0,1,112,46]]
    skin("PelvisArmor",pelvis,"waist",False,5)
    solid("PelvisFrame","dark",pelvis,"Pelvis supporting inner frame",False,"waist",inset=10)
    rot("WaistCoupling","metal",[0,1,649],[[-8,34],[-2,43],[12,43],[25,37]],False,"waist",False,"Z")
    # The joint centers are close to the old proxy axes, but no old joint meshes survive.
    centers={"hip":[70,2,550],"knee":[65,-5,325],"ankle":[69,2,82]}
    # Compact axial pin, body, two annular cheek rings. No wide exposed cylinder.
    def pivot(label,center,r,half,group):
        rot(label+"Pin","dark",center,[[-half,10],[-half+2,12],[-half+7,12],[-half+7,r-6],[half-7,r-6],[half-7,12],[half-2,12],[half,10]],False,group)
        p=[[half-6,r-2],[half-3,r],[half,r-3],[half,12.8],[half-6,12.8]]
        rot(label+"OuterRace","metal",center,p,True,group)
        rot(label+"InnerRace","metal",center,[[-a,b] for a,b in reversed(p)],True,group)
        # Indicator is small and flush on the outward cheek.
        rot(label+"Signal","cyan",center,[[half,17],[half+.7,17],[half+.7,15],[half,15]],True,group)
    pivot("Hip",centers["hip"],33,35,"waist")
    pivot("Knee",centers["knee"],29,31,"knee")
    pivot("Ankle",centers["ankle"],23,24,"foot")
    # Separate support necks and knee/ankle armor. These are rigid, not flexing skin.
    solid("HipSocketNeck","dark",[[531,70,2,28,27],[548,70,2,30,28],[569,70,2,30,29]],"Nested hip socket/neck; proposed axial mechanism",True,"waist")
    solid("KneeUpperYoke","dark",[[336,65,-5,27,23],[350,65,-5,32,31],[366,65,-8,34,34]],"Upper load path into buried pivot",True,"knee")
    solid("KneeLowerYoke","dark",[[284,65,2,32,29],[302,65,-2,33,29],[314,65,-5,27,23]],"Lower load path into buried pivot",True,"knee")
    # Patella-like frontal volume, side cheeks and rounded rear joint cover.
    # Full shell divided into anterior and posterior components; posterior is dark
    # to retain joint reading and does not turn the leg into a single rigid cylinder.
    knee=[[302,65,-5,37,32],[313,65,-8,41,37],[325,65,-10,43,41],[339,65,-8,43,39],[348,65,-5,40,35]]
    skin("KneeCap",knee,"knee",True,4)
    solid("AnkleUpperFork","dark",[[91,69,2,19,19],[102,69,1,23,24],[119,69,3,24,26]],"Shin-to-ankle support",True,"foot")
    solid("AnkleFootFork","dark",[[22,69,0,23,25],[45,69,2,23,22],[70,69,2,18,18]],"Foot chassis to ankle pivot",True,"foot")
    ankle=[[57,69,2,29,29],[67,69,2,31,29],[82,69,2,32,29],[96,69,2,29,28]]
    skin("AnkleCuff",ankle,"foot",True,4,"metal")
    # Human-like instep retained from S03, now a heel-to-ankle rear guard
    # follows the existing heel block, without extending below ground.
    solid("HeelUpperGuard","dark",[[34,72,35,25,11],[47,72,35,25,11],[63,70,28,20,12],[68,69,21,16,10]],"Rear foot-to-ankle visual transition",True,"foot")
    require(all(rows[n]["state_sha256"]==actual[n]["state_sha256"] for n in preserved),"unintended foot change")
    write(dest,spec)
    write(dest.with_suffix(".receipt.json"),{"format":"SERA_SL02_S05_HUMAN_V1","source_glb_sha256":OLD,"reference_sha256":SOURCE_SHA,"parts":rows,"preserved_count":len(preserved),"preserved":preserved,"joint_centers_mm":centers,"envelopes_mm":{"pelvis":pelvis,"thigh":thigh,"shin":shin,"knee":knee,"ankle":ankle},"limits":"Anatomy-inspired static hard-surface redesign. Joint rotational degrees, load, collisions and full motion clearance not certified. Old silhouette reference is comparison only, not acceptance target."})
def review(old,new,receipt):
    be,_=base(old);ne,_=base(new);r=json.loads(receipt.read_text())
    require(be["files"]["model.glb"]==OLD and ne["asset_id"]=="sl02-v53r2-s05-human","comparison identity")
    actual=json.loads((new/"edit_actual_mesh.json").read_text())["parts"]
    require(set(actual)==set(r["parts"]) and all(actual[n]["state_sha256"]==p["state_sha256"] for n,p in r["parts"].items()),"actual mismatch")
    whole_review(new,receipt)
    from PIL import Image
    out=new/"human_review";out.mkdir()
    # Compare identical camera projections, per-leg apparent width and gap.
    # Front/back silhouette, not a claim of mechanical clearance.
    result={}
    for view in ("front","back","right"):
        a,b=[Image.open(root/(view+".png")).convert("RGBA").getchannel("A") for root in (old,new)]
        stats={}
        for z in (550,490,405,351,325,300,234,150,98,82):
            y=round(256-(z-338)*.64)
            vals=[]
            for im in (a,b):
                row=[im.getpixel((x,y))>=128 for x in range(512)]
                inds=[x for x,v in enumerate(row) if v]
                right=[x for x in inds if x>=256];left=[x for x in inds if x<256]
                vals.append({"occupied_px":len(inds),"span_px":max(inds)-min(inds)+1 if inds else 0,"central_gap_px":min(right)-max(left)-1 if left and right else None})
            stats[str(z)]={"S04":vals[0],"S05":vals[1]}
        result[view]=stats
    write(out/"report.json",{"source_glb_sha256":OLD,"candidate_glb_sha256":ne["files"]["model.glb"],"preserved_count":r["preserved_count"],"section_projection":result,"limits":"Fixed-view image silhouette and source state IDs, not joint motion or visual approval."})
def main():
    p=argparse.ArgumentParser();p.add_argument("command",choices=("prepare","review"));p.add_argument("paths",nargs="+",type=Path);a=p.parse_args()
    (prepare if a.command=="prepare" else review)(*a.paths)
if __name__=="__main__":main()

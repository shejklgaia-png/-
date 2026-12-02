"""S04: posterior armor reconstructed outside measured core sections.
Preserve S03 anterior geometry, joint axes and ground contact. Static design only.
"""
import argparse,json,math
from copy import deepcopy
from pathlib import Path
from quad_authoring import require,quad_loft
from production_gate import base
from mesh_edit_session import initialize,fingerprint
from continuous_feature_edit import planar
from aperture_edit import volume
from shape_router import surface
from orthographic_v5 import write
from sl02_v5_s01 import review as whole_review,SOURCE_SHA

OLD="a2a10e1e6a070101ae4df7535237db9c4e1092a1f43aa659cbd6f448101f720d"
REPLACE={"ThighRearShell","ShinRearShell","CrotchRearShield"}
def fam(n):return n.removesuffix("_L").removesuffix("_R")
def mm(v):return [float(x)/1000 for x in v]
def box(v):return [[min(p[i] for p in v),max(p[i] for p in v)] for i in range(3)]
def edges(part):
    return {tuple(sorted((a,b))) for f in part["faces"] for a,b in zip(f,f[1:]+f[:1])}
def section(part,z):
    """Exact polygon/plane edge intersections, in mm."""
    v=[[1000*x for x in p] for p in part["vertices"]];out=[]
    for a,b in edges(part):
        p,q=v[a],v[b]
        if abs(p[2]-z)<1e-7:out.append(p)
        if abs(q[2]-z)<1e-7:out.append(q)
        if min(p[2],q[2])+1e-7<z<max(p[2],q[2])-1e-7:
            t=(z-p[2])/(q[2]-p[2]);out.append([p[i]+t*(q[i]-p[i]) for i in range(3)])
    require(out,"no core section at "+str(z))
    return out
def posterior(part,z):
    s=section(part,z);y=max(p[1] for p in s)
    xs=[p[0] for p in s if abs(p[1]-y)<1e-6]
    return y,min(xs),max(xs)
def interp(controls,z):
    for a,b in zip(controls,controls[1:]):
        if a[0]-1e-7<=z<=b[0]+1e-7:
            t=(z-a[0])/(b[0]-a[0]);return [x+(y-x)*t for x,y in zip(a[1:],b[1:])]
    raise ValueError("outside control range")
def ring(z,x0,x1,y0,y1):
    return [mm(p) for p in [[x0,y0,z],[x1,y0,z],[x1,y1,z],[x0,y1,z]]]
def prepare(root,dest):
    e,_=base(root)
    require(e["files"]["model.glb"]==OLD and "edit_resume_design.json" in e["files"],"wrong S03")
    src=json.loads((root/"edit_resume_design.json").read_text());spec=deepcopy(src)
    old={p["name"]:p for p in src["parts"]};actual=json.loads((root/"edit_actual_mesh.json").read_text())["parts"]
    require(set(actual)==set(old),"source part mismatch")
    spec["name"]="S-L02 S04 rear armor architecture"
    spec["quad_authoring"]["asset_id"]="sl02-v53r2-s04-rear"
    spec["parts"]=[];spec["edit_session"]["parts"]={}
    rows={};removed=[];fits={}
    for p in src["parts"]:
        n=p["name"]
        if fam(n) in REPLACE:removed.append(n);continue
        state=src["edit_session"]["parts"][n]
        require(fingerprint(state["state"])==actual[n]["state_sha256"],"source mismatch "+n)
        spec["parts"].append(deepcopy(p));spec["edit_session"]["parts"][n]=deepcopy(state)
        rows[n]={"state_sha256":actual[n]["state_sha256"],"quads":len(p["faces"]),"method":"preserved_S03","bounds_m":box(p["vertices"])}
    require(len(removed)==5,"unexpected replacement set")
    def add(name,mat,v,f,reason,paired=True):
        for side in (("R","L") if paired else ("",)):
            n=name+("_"+side if side else "")
            vv=deepcopy(v) if side!="L" else [[-x,y,z] for x,y,z in v]
            ff=deepcopy(f) if side!="L" else [list(reversed(q)) for q in f]
            require(n not in rows,"duplicate part "+n)
            s=initialize({"vertices":vv,"faces":ff});res=planar(s)
            require(volume(s)>0 and min(p[2] for p in vv)>=-1e-8,"invalid volume "+n)
            require(all(-.148<=p[0]<=.148 and -.15<=p[1]<=.08 and p[2]<=.678 for p in vv),"envelope "+n)
            spec["parts"].append({"name":n,"shape":"mesh","material":mat,"vertices":vv,"faces":ff})
            spec["edit_session"]["parts"][n]={"state":s,"base_sha256":fingerprint(s),"operations":[]}
            rows[n]={"state_sha256":fingerprint(s),"quads":len(ff),"method":"rear_reconstruction","reason":reason,"bounds_m":box(vv),"plane_residual_m":res}
    def cover(name,core,controls,thick,slope,mat,reason,notch=None,paired=True,mounts=()):
        # control: z, side-left, central-left, central-right, side-right (mm)
        lo,hi=controls[0][0],controls[-1][0]
        zs=sorted({*[r[0] for r in controls],*[round(p[2]*1000,8) for p in core["vertices"] if lo+1e-6<p[2]*1000<hi-1e-6]})
        zs=[z for i,z in enumerate(zs) if i==0 or z-zs[i-1]>1e-6]
        grid=[];section_records=[]
        for z in zs:
            x=interp(controls,z);require(x[0]<x[1]<x[2]<x[3],"invalid panel width")
            cy,_,_=posterior(core,z)
            dl=(x[1]-x[0])*slope;dr=(x[3]-x[2])*slope
            y=cy+thick+0.6+max(dl,dr)
            grid.append([mm([xx,y-dd,z]) for xx,dd in zip(x,[dl,0,0,dr])])
            section_records.append({"z_mm":z,"core_rear_mm":cy,"armor_inner_min_mm":y-max(dl,dr)-thick})
        outer={f"P{i}_{j}":p for i,row in enumerate(grid) for j,p in enumerate(row)}
        faces=[]
        for i in range(len(zs)-1):
            for j in range(3):
                if notch is not None and j==1 and zs[i+1]<=notch+1e-7:continue
                faces.append([f"P{i}_{j}",f"P{i+1}_{j}",f"P{i+1}_{j+1}",f"P{i}_{j+1}"])
        used={x for f in faces for x in f};outer={k:v for k,v in outer.items() if k in used}
        inner={k:[p[0],p[1]-thick/1000,p[2]] for k,p in outer.items()}
        known={frozenset((a,b)) for f in faces for a,b in zip(f,f[1:]+f[:1])}
        features=[[f"P{i}_{j}",f"P{i+1}_{j}"] for i in range(len(zs)-1) for j in (1,2) if frozenset((f"P{i}_{j}",f"P{i+1}_{j}")) in known]
        v,f,_=surface(name,{"observed":[{"view":"back"},{"view":"right"}]},
            {"outer_vertices_m":outer,"inner_vertices_m":inner,"faces":faces,"feature_edges":features},mat,{"materials":spec["materials"],"source_sha256":SOURCE_SHA})
        add(name,mat,v,f,reason,paired)
        # Sample across every station interval. The posterior cross section of
        # the original quad mesh is piecewise linear between vertex heights.
        min_gap=1e9
        for i,(a,b) in enumerate(zip(zs,zs[1:])):
            for t in (0,.25,.5,.75,1):
                z=a+(b-a)*t;cy,_,_=posterior(core,z)
                yy=[(1-t)*grid[i][j][1]*1000+t*grid[i+1][j][1]*1000-thick for j in range(4)]
                min_gap=min(min_gap,min(yy)-cy)
        require(min_gap>=.5999,"rear shell buried "+name)
        fits[name]={"core":core["name"],"minimum_sampled_gap_mm":min_gap,"sections":section_records,"notch_z_mm":notch,"mounts":[]}
        # Each small dark support bridges the measured rear flat facet to the
        # corresponding central inner panel. Choose one original panel strip,
        # so the contact does not run across a change in plane.
        for idx,(want,xmid,width,height) in enumerate(mounts):
            choices=[(min(abs((a+b)/2-want),1e6),a,b,i) for i,(a,b) in enumerate(zip(zs,zs[1:])) if b-a>=height+0.2 and (notch is None or a>=notch)]
            require(choices,"no support interval")
            _,a,b,i=min(choices);mid=(a+b)/2;z0=mid-height/2;z1=mid+height/2
            rings=[]
            for z in (z0,z1):
                cy,l,r=posterior(core,z);t=(z-a)/(b-a)
                xl=(1-t)*grid[i][1][0]*1000+t*grid[i+1][1][0]*1000
                xr=(1-t)*grid[i][2][0]*1000+t*grid[i+1][2][0]*1000
                left=max(l,xl)+.25;right=min(r,xr)-.25
                require(right-left>=width,"support footprint "+name)
                xm=min(max(xmid,left+width/2),right-width/2)
                # Keep identical x coordinates throughout this short support.
                rings.append((z,cy,((1-t)*grid[i][1][1]+t*grid[i+1][1][1])*1000-thick,left,right,xm))
            l=max(q[3] for q in rings);r=min(q[4] for q in rings)
            require(r-l>=width,"shared support footprint "+name)
            xm=min(max(xmid,l+width/2),r-width/2)
            rv,rf=quad_loft([ring(z,xm-width/2,xm+width/2,cy,ay) for z,cy,ay,*_ in rings])
            mount=name+"Mount"+str(idx+1)
            add(mount,"dark",rv,rf,"Measured flat posterior core to inner armor support; static mating hypothesis",paired)
            fits[name]["mounts"].append({"name":mount,"z_mm":[z0,z1],"x_mm":[xm-width/2,xm+width/2]})
    # Rear view uses the reference silhouette and visible forked lower edges.
    cover("ThighRearShell",old["ThighCore_R"],[[380,27,40,77,91],[405,23,37,83,99],[426,19,34,86,108],[477,16,32,91,115],[520,23,36,93,114],[550,47,55,87,99]],4,.28,"armor","Broad tapered rear main plate; lower central knee clearance",426,mounts=((450,62,14,12),(512,65,14,12)))
    cover("ShinRearShell",old["ShinCore_R"],[[119,48,56,75,83],[157,43,53,79,91],[178,38,49,83,99],[205,30,43,87,106],[245,21,35,93,109],[276,35,48,88,101],[297,42,52,83,91]],4,.28,"armor","Broad calf rear shell tapering to twin lower flanks; ankle clearance",178,mounts=((210,64,13,12),(250,64,13,10)))
    cover("CrotchRearShield",old["PelvisCore"],[[548,-12,-8,8,14],[575,-20,-14,14,22],[625,-28,-19,19,28],[639,-23,-15,15,23]],4,.32,"armor","Central rear waist shield outside pelvis core",paired=False,mounts=((590,0,15,12),))
    cover("HipRearShell",old["PelvisCore"],[[579,27,35,64,75],[604,30,40,71,85],[629,28,39,69,82],[641,26,33,57,70]],4,.25,"armor","Paired broad waist rear covers separated from central shield",mounts=((613,54,11,10),))
    cover("KneeRearCover",old["Knee_PivotShaft_R"],[[307,48,53,77,82],[316,44,50,80,86],[336,44,50,80,86],[345,48,53,77,82]],3,.40,"dark","Compact posterior hub cover confined to central axis region; preserve side bearing clearance")
    cover("HeelRearCover",old["HeelGuard_R"],[[25,48,54,95,101],[40,47,54,95,102],[56,49,55,93,99],[61,51,58,91,97]],3,.32,"metal","Faceted rear heel housing cover; preserve ankle/sole",mounts=((45,75,10,4),))
    require(all(rows[n]["state_sha256"]==actual[n]["state_sha256"] for n in old if n not in removed),"unintended modification")
    write(dest,spec)
    write(dest.with_suffix(".receipt.json"),{"format":"SERA_SL02_S04_REAR_V1","source_glb_sha256":OLD,"reference_sha256":SOURCE_SHA,"parts":rows,"removed":removed,"preserved_count":len(old)-len(removed),"rear_fit":fits,"limits":"Measured static posterior section envelope, sampled clearance and provisional mounts; other-part overlap/dynamic clearance and visual approval remain pending."})

def visibility(root):
    # Software depth projection of the sealed actual-ID-matched original mesh.
    # Independent of materials/shading; measures rear visible armor area.
    e,_=base(root);d=json.loads((root/"edit_resume_design.json").read_text());actual=json.loads((root/"edit_actual_mesh.json").read_text())["parts"]
    require(set(actual)=={p["name"] for p in d["parts"]},"visibility source mismatch")
    for p in d["parts"]:require(fingerprint(d["edit_session"]["parts"][p["name"]]["state"])==actual[p["name"]]["state_sha256"],"visibility mesh mismatch")
    N=512;depth=[-1e9]*(N*N);owner=[-1]*(N*N)
    for idx,p in enumerate(d["parts"]):
        pts=[(256-x*640,256-(z-.338)*640,y) for x,y,z in p["vertices"]]
        for f in p["faces"]:
            for j in range(1,len(f)-1):
                a,b,c=[pts[k] for k in (f[0],f[j],f[j+1])]
                den=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
                if abs(den)<1e-10:continue
                for iy in range(max(0,math.floor(min(a[1],b[1],c[1]))),min(N,math.ceil(max(a[1],b[1],c[1])))):
                    for ix in range(max(0,math.floor(min(a[0],b[0],c[0]))),min(N,math.ceil(max(a[0],b[0],c[0])))):
                        x=ix+.5;y=iy+.5;u=((b[1]-c[1])*(x-c[0])+(c[0]-b[0])*(y-c[1]))/den
                        v=((c[1]-a[1])*(x-c[0])+(a[0]-c[0])*(y-c[1]))/den;w=1-u-v
                        if min(u,v,w)<-1e-9:continue
                        dep=u*a[2]+v*b[2]+w*c[2];k=iy*N+ix
                        if dep>depth[k]:depth[k]=dep;owner[k]=idx
    groups={"waist":("HipRearShell","CrotchRearShield"),"thigh":("ThighRearShell",),"shin":("ShinRearShell",)}
    result={}
    for g,names in groups.items():
        ids={i for i,p in enumerate(d["parts"]) if fam(p["name"]) in names}
        result[g]=sum(i in ids for i in owner)
    from PIL import Image
    im=Image.new("RGB",(N,N));im.putdata([(18,24,29) if i<0 else (224,229,236) if d["parts"][i]["material"]=="armor" else (49,65,77) for i in owner])
    return result,im
def review(old,new,receipt):
    be,_=base(old);ne,_=base(new);r=json.loads(receipt.read_text())
    require(be["files"]["model.glb"]==OLD and ne["asset_id"]=="sl02-v53r2-s04-rear","comparison identity")
    actual=json.loads((new/"edit_actual_mesh.json").read_text())["parts"]
    require(set(actual)==set(r["parts"]) and all(actual[n]["state_sha256"]==p["state_sha256"] for n,p in r["parts"].items()),"actual mismatch")
    whole_review(new,receipt)
    out=new/"rear_review";out.mkdir()
    a,ia=visibility(old);b,ib=visibility(new);ia.save(out/"s03_visibility.png");ib.save(out/"s04_visibility.png")
    write(out/"report.json",{"source_glb_sha256":OLD,"candidate_glb_sha256":ne["files"]["model.glb"],
        "rear_visible_armor_pixels":{"S03":a,"S04":b,"delta":{g:b[g]-a[g] for g in a}},
        "preserved_count":r["preserved_count"],"rear_fit":r["rear_fit"],"limits":"512px software depth visibility from sealed ID-matched mesh; not a Blender render or proof of physical clearance. Visual and dynamic approval pending."})
def main():
    p=argparse.ArgumentParser();p.add_argument("command",choices=("prepare","review"));p.add_argument("paths",nargs="+",type=Path);a=p.parse_args()
    (prepare if a.command=="prepare" else review)(*a.paths)
if __name__=="__main__":main()

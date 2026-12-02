"""S-L02 S02: whole lower body study, composed from sealed S01 and R2 originals.
New primary-plane shells, profiled joints and surface-mounted emission elements.
Reference dimensions are provisional; no automatic interpretation or rig approval.
"""
import argparse,json,math
from copy import deepcopy
from pathlib import Path
from quad_authoring import require
from production_gate import base
from compound_shape_router import profile_mesh
from shape_router import surface
from mesh_edit_session import initialize,fingerprint
from continuous_feature_edit import planar
from aperture_edit import volume
from orthographic_v5 import write
from sl02_v5_s01 import review as concept_review,SOURCE_SHA

def sealed(root,sha):
    e,rows=base(root)
    require(e["files"]["model.glb"]==sha and "edit_resume_design.json" in e["files"],"sealed source identity mismatch")
    return json.loads((root/"edit_resume_design.json").read_text()),e

def prepare(s01,knee,dest):
    old,oe=sealed(s01,"9d74e9b45f9a249c2c57555a4c803993454f443e488b54ae98eb80634fa9297a")
    joint,je=sealed(knee,"1fc9e7f5a794f8448dd1011cf73df2e25eae21fa56e5bb8af2fe8715a4b0e8c6")
    spec=deepcopy(old);spec["name"]="S-L02 V5.3R2 S02 whole lower body"
    spec["quad_authoring"]["asset_id"]="sl02-v53r2-s02"
    spec["materials"].update(joint["materials"])
    spec["parts"]=[];spec["edit_session"]["parts"]={}
    receipt={"format":"SERA_SL02_S02_V1","reference_sha256":SOURCE_SHA,"sources":{"S01":oe["files"]["model.glb"],"R2":je["files"]["model.glb"]},"parts":{},"limits":"Reference scale 1000px/m assumed. Static assembly only; overlap candidates are not approved contacts. Emission strips are separate surface overlays, not boolean pockets. No game adoption."}
    def add(name,mat,v,f,method,reason,mirror=False):
        v=deepcopy(v);f=deepcopy(f)
        if mirror:
            v=[[-x,y,z] for x,y,z in v];f=[list(reversed(q)) for q in f]
        require(name not in receipt["parts"],"duplicate part "+name)
        s=initialize({"vertices":v,"faces":f})
        res=planar(s)
        require(volume(s)>0,"nonpositive volume "+name)
        require(all(-.148<=p[0]<=.148 and -.15<=p[1]<=.08 and -.002<=p[2]<=.678 for p in v),"envelope exceeded "+name)
        spec["parts"].append({"name":name,"shape":"mesh","material":mat,"vertices":v,"faces":f})
        spec["edit_session"]["parts"][name]={"state":s,"base_sha256":fingerprint(s),"operations":[]}
        receipt["parts"][name]={"state_sha256":fingerprint(s),"quads":len(f),"method":method,"reason":reason,"plane_residual_m":res}
    keep={"PelvisCore","HipOuterGuard","ThighCore","ShinCore","FootBase","HeelGuard"}
    for p in old["parts"]:
        name=p["name"]
        if name.removesuffix("_R").removesuffix("_L") in keep:
            add(name,p["material"],p["vertices"],p["faces"],"sealed_source","S01 load-bearing envelope retained")
    for p in joint["parts"]:
        for side in ("R","L"):
            add("Knee_"+p["name"]+"_"+side,p["material"],p["vertices"],p["faces"],"sealed_compound_R2","Exact R2 component; left mirrored with winding reversed",side=="L")
    def rotational(name,mat,axis,center,profile,closed,paired=True,sides=12):
        v,f=profile_mesh({"axis":axis,"center_m":center,"sides":sides,"phase_deg":15,"profile_m":profile},closed)
        if paired:
            for side in ("R","L"):add(name+"_"+side,mat,v,f,"profile_ring" if closed else "stepped_solid","Provisional sectional geometry derived from visible circular articulation",side=="L")
        else:add(name,mat,v,f,"stepped_solid","Low-profile waist coupling")
    rotational("WaistCollar","dark","Z",[0,.002,.657],[[ -.010,.029],[-.005,.029],[-.005,.040],[.007,.040],[.018,.036]],False,False,12)
    def jointset(label,center,r,half,signal):
        # Independent shaft and two profiled annular end covers. Same axis and facets.
        shaft=[[-half+.002,r*.40],[-half+.006,r*.43],[-half*.65,r*.43],[-half*.65,r*.73],[half*.65,r*.73],[half*.65,r*.43],[half-.006,r*.43],[half-.002,r*.40]]
        rotational(label+"Shaft","dark","X",center,shaft,False)
        ring=[[half*.70,r*.79],[half*.82,r],[half-.004,r],[half,r*.86],[half,r*.48],[half*.70,r*.48]]
        for end,prof in (("Outer",ring),("Inner",[[-a,b] for a,b in reversed(ring)])):
            rotational(label+end+"Bearing","metal","X",center,prof,True)
        if signal:
            accent=[[half,r*.70],[half+.0012,r*.70],[half+.0012,r*.62],[half,r*.62]]
            rotational(label+"Indicator","cyan","X",center,accent,True)
    jointset("Hip",[.073,.002,.55],.037,.043,True)
    jointset("Ankle",[.069,.002,.082],.024,.034,False)

    def shell(name,mat,grid,offset,reverse=False,paired=True,reason="authored shared primary planes"):
        n=len(grid[0]);require(n>=2 and len(grid)>=2 and all(len(row)==n for row in grid),"grid")
        outer={f"P{i}_{j}":p for i,row in enumerate(grid) for j,p in enumerate(row)}
        inner={k:[a+b for a,b in zip(v,offset)] for k,v in outer.items()}
        faces=[]
        for i in range(len(grid)-1):
            for j in range(n-1):
                f=[f"P{i}_{j}",f"P{i}_{j+1}",f"P{i+1}_{j+1}",f"P{i+1}_{j}"]
                faces.append(list(reversed(f)) if reverse else f)
        edges=[[f"P{i}_{j}",f"P{i+1}_{j}"] for i in range(len(grid)-1) for j in range(1,n-1)]
        v,f,_=surface(name,{"observed":[{"view":"front"},{"view":"right"}]},{"outer_vertices_m":outer,"inner_vertices_m":inner,"faces":faces,"feature_edges":edges},mat,{"materials":spec["materials"],"source_sha256":SOURCE_SHA})
        if paired:
            for side in ("R","L"):add(name+"_"+side,mat,v,f,"surface_shell",reason,side=="L")
        else:add(name,mat,v,f,"surface_shell",reason)

    def panel_grid(rows,tilt,center=486,back=False,facet=1.05):
        # row: v at center, outer-left x, inner-left x, inner-right x,
        # outer-right x, central plane side-depth (image x coordinate).
        # Constant transverse slopes and affine Z shear guarantee planar side facets.
        grid=[]
        for v,x0,x1,x2,x3,d in rows:
            delta=[(x1-x0)*facet,0,0,(x3-x2)*facet]
            grid.append([[(x-421)/1000,(d-760+(-q if back else q))/1000,(751-v+tilt*(x-center))/1000] for x,q in zip([x0,x1,x2,x3],delta)])
        return grid
    def armor(name,rows,tilt=0,back=False,facet=1.05,paired=True,center=486,thickness=.004):
        g=panel_grid(rows,tilt,center,back,facet)
        shell(name,"armor",g,[0,-thickness if back else thickness,0],reverse=back,paired=paired)
        return g
    def stripe(name,g,sections,u0,u1,mat,offset,thickness):
        # Narrow panel strip follows the SAME authored central plane in each row interval.
        grid=[]
        for i,t in sections:
            row=[]
            for u in (u0,u1):
                a,b=g[i][1:3];c,d=g[i+1][1:3]
                p=[(1-t)*((1-u)*a[k]+u*b[k])+t*((1-u)*c[k]+u*d[k]) for k in range(3)]
                p[1]+=offset
                row.append(p)
            grid.append(row)
        shell(name,mat,grid,[0,thickness,0],reason="Visible color indicator over primary face; not a physical recess")

    # All rows progress from groundward to waistward. Front panel outlines and
    # side depths are manually interpreted from the reference.
    thigh=armor("ThighFrontShell",[(365,451,459,486,501,707),(340,449,459,498,516,679),(292,437,449,506,534,674),(248,442,454,509,537,686),(215,476,483,511,520,722)],.49,facet=1.25)
    armor("ThighRearShell",[(365,461,467,493,504,753),(332,453,462,499,515,775),(280,440,453,503,530,794),(245,445,456,508,536,791),(218,477,484,509,519,778)],.35,back=True,facet=1.05)
    stripe("ThighLampSeat",thigh,[(1,.27),(1,1),(2,.37)],.66,.90,"dark",-.001,.001)
    stripe("ThighLamp",thigh,[(1,.37),(1,1),(2,.27)],.70,.85,"cyan",-.0022,.0008)
    shin=armor("ShinFrontShell",[(647,471,477,493,502,727),(610,464,474,498,510,703),(555,452,463,504,524,696),(511,445,458,509,539,690),(469,487,493,514,522,726)],.23,facet=1.25)
    armor("ShinRearShell",[(590,474,481,496,505,781),(548,459,468,505,524,795),(510,448,460,505,535,805),(472,483,490,512,521,782)],.18,back=True)
    stripe("ShinLampSeat",shin,[(1,.35),(1,1),(2,.6)],.73,.96,"dark",-.001,.001)
    stripe("ShinLamp",shin,[(1,.45),(1,1),(2,.48)],.77,.91,"cyan",-.0022,.0008)
    brow=armor("HipBrowShell",[(158,454,461,495,512,663),(125,453,460,492,506,687)],.45,facet=.65)
    stripe("HipBrowIndicator",brow,[(0,.10),(0,.23)],.15,.80,"cyan",-.0018,.001)
    armor("CrotchFrontShield",[(205,412,416,432,437,654),(165,403,409,439,445,665),(128,396,403,443,451,695)],0,facet=.8,paired=False,center=421)
    armor("CrotchRearShield",[(205,409,415,432,439,790),(166,401,409,438,447,809),(125,395,403,444,452,807)],0,back=True,facet=.8,paired=False,center=421)
    # Foot upper surface: longitudinal planar panels, not an extruded solid block.
    foot=[]
    for y,x0,x1,x2,x3,z in [(-.130,.034,.043,.090,.101,.022),(-.088,.033,.042,.091,.104,.037),(-.043,.034,.043,.090,.101,.063),(-.004,.041,.048,.084,.094,.070)]:
        foot.append([[x,y,z-drop] for x,drop in zip([x0,x1,x2,x3],[(x1-x0)*.9,0,0,(x3-x2)*.9])])
    shell("FootInstepShell","armor",foot,[0,0,-.005],reason="Toe-to-ankle inclined planes and separate sole")
    require(sum(p["quads"] for p in receipt["parts"].values())<=2600,"model quad budget")
    require(len(receipt["parts"])>=45,"whole lower body component count")
    write(dest,spec);write(dest.with_suffix(".receipt.json"),receipt)

def main():
    p=argparse.ArgumentParser();p.add_argument("command",choices=("prepare","review"));p.add_argument("paths",nargs="+",type=Path);a=p.parse_args()
    (prepare if a.command=="prepare" else concept_review)(*a.paths)
if __name__=="__main__":main()

"""LB01R front Y only: trace -> logical face domains -> shared plane solve -> open mesh.
Never produces a production spec, thickness, frame, or approval. All source raster
images below are coordinate drawings of independent manually read observations,
not renders of the candidate. The original concept art stays local.
"""
import sys,json,math,hashlib,argparse
from pathlib import Path
from collections import defaultdict
import numpy as np
from PIL import Image,ImageDraw
from shapely.geometry import Polygon,box,LineString,Point
from shapely.ops import unary_union
from shapely import set_precision
sys.path.insert(0,str(Path(__file__).resolve().parent.parent/"semantic_wireframe"))
from semantic_wireframe import read,write,sha,project,require
from plane_solver import solve
from face_projection import raster,scores
S=.0035
# Front visible white plate, read directly from the enlarged original reference.
# The outer silhouette is NOT the entire shin.
OUT=[(44,148),(48.5,148.5),(54.8,183.4),(63.8,185.2),(75.4,184.5),(84.5,149.5),(90.3,151),(94,161),(96.2,173.7),(94,184.5),(89,191),(79.5,198.8),(76.6,216),(76.5,238.5),(69,238.5),(68.5,235.0),(59.3,235.0),(58.5,238.5),(49.0,238.5),(49.1,215),(48.0,198.5),(39.7,188.8),(35.0,181.5),(32.3,174.3),(34.5,164),(39.0,154)]
# Right view forward white contour, independently traced. This is not the entire
# visible Y armor region: lateral shield occludes unknown portions.
SIDE_EDGE=[(408,149),(402,156),(397,164),(392,173),(386,181),(384,184),(385.5,190),(389,200),(393,211),(395,216),(397,225),(398,235),(398,238.5)]
# Hypotheses of same physical point at the visible front edge, with uncertain depth.
# Top horn / V-notch / base: side view cannot distinguish left/right coincident points.
MATCH=[((44,148),(408.8,148),1),((84.5,149.5),(407.6,149.5),1),((54.8,183.4),(384,183.4),1),((75.4,184.5),(384.3,184.5),1),((59.3,235),(398,235),1),((68.5,235),(398,235),1)]
COLORS=[(207,226,239),(146,189,217),(191,222,190),(104,170,143),(244,215,169),(223,170,102),(222,199,234),(165,129,197)]
VIEWS={"front":{"size":[89,104],"origin_px":[44,101],"px_per_m":1/S,"role":"protected"},"right":{"size":[91,104],"origin_px":[45,101],"px_per_m":1/S,"role":"diagnostic"}}
def local(p,view):
    x,y=p;return (x-(20 if view=="front" else 375),y-141)
def uvworld(x,r):return ((x-64)*S,(242-r)*S)
def polygons(g):
    if g.is_empty:return []
    if g.geom_type=="Polygon":return [g]
    return [p for q in g.geoms for p in polygons(q)]
def model(out):
    out.mkdir(parents=True,exist_ok=False)
    shape=Polygon(OUT);require(shape.is_valid,"front trace invalid")
    # Fit side-dependent upper/lower plane slopes to multi-view corresponding
    # landmarks. Main transverse slope .20 is an explicit unobserved shape prior.
    # No individual vertex depth is fixed.
    # R02: visible fold runs diagonally from each wing toward the central V.
    # Keep the bevel seam continuous across that fold and include the return
    # in the correspondence model, not just the main plane.
    TRANS=.28; DIAGONAL=.22; BEVEL=.86; K=.095
    def foldrow(x):return 185.2-DIAGONAL*abs(x-64)
    def seam(r):return 49+K*(r-183)
    def feature(x,r):
        t=r-foldrow(x)
        return [1,min(0,t),max(0,t)]
    def across(x,r):return TRANS*abs(x-64)+BEVEL*max(0,abs(x-64)-(64-seam(r)))
    # R03: include a subset of the independently traced side leading edge.
    # For these convex depth slopes the leading ray intersects the available
    # front domain nearest its centerline. Treat this as an envelope hypothesis,
    # NOT a confirmed same-vertex observation. Odd trace knots are held out.
    envelope=[]
    for j,(y,r) in enumerate(SIDE_EDGE):
        if j%2:continue
        g=shape.intersection(LineString([(0,r),(120,r)]))
        parts=list(g.geoms) if hasattr(g,"geoms") else [g]
        candidates=[]
        for seg in parts:
            if seg.is_empty:continue
            p=seg if seg.geom_type=="Point" else seg.interpolate(seg.project(Point(64,r)))
            candidates.append((p.x,p.y))
        if not candidates:continue
        q=min(candidates,key=lambda q:abs(q[0]-64))
        envelope.append((q,(y,r),1.0))
    fit=[(q,v,.2*w) for q,v,w in MATCH]+envelope
    a=np.array([feature(x,r) for (x,r),_,_ in fit]);b=np.array([y-across(x,r) for (x,r),(y,_),_ in fit])
    weights=np.sqrt(np.array([w for _,_,w in fit]))
    coeff,*_=np.linalg.lstsq(a*weights[:,None],b*weights,rcond=None)
    # Regions split along center ridge and upper/lower transition; bevel boundary
    # independently read from the front image and represented as straight seams.
    # Exact shared seams: x_left(183)=49.0, upper slope .14706, lower .065.
    regions=[];pg=set_precision(shape,1e-6)
    for side in (-1,1):
        for upper in (True,False):
            r0,r1=141,245
            xmin,xmax=(0,64) if side==-1 else (64,120)
            cut=Polygon([(xmin,r0),(xmax,r0),(xmax,foldrow(xmax)),(xmin,foldrow(xmin))]) if upper else Polygon([(xmin,foldrow(xmin)),(xmax,foldrow(xmax)),(xmax,r1),(xmin,r1)])
            area=pg.intersection(cut)
            xx=[seam(r0),seam(r1)]
            if side==1:xx=[128-v for v in xx]
            outer=Polygon([(0,r0),(xx[0],r0),(xx[1],r1),(0,r1)]) if side==-1 else Polygon([(xx[0],r0),(120,r0),(120,r1),(xx[1],r1)])
            for bevel in (False,True):
                clipped=area.intersection(outer) if bevel else area.difference(outer)
                for j,p in enumerate(polygons(clipped)):
                    if p.area<.02:continue
                    # Pixel-space plane Y=aX+bR+c. The outer return is a
                    # deliberately inferred slope, joined continuously at the seam.
                    br=float(coeff[1 if upper else 2]);ax=(TRANS+DIAGONAL*br)*side
                    if bevel:
                        ax+=BEVEL*side
                        br+=BEVEL*K
                    normal=np.array([ax,-1,-br]);normal/=np.linalg.norm(normal)
                    fid=("L" if side==-1 else "R")+("_upper" if upper else "_lower")+("_return" if bevel else "_main")+"_"+str(j)
                    regions.append((fid,p,normal.tolist()))
    require(abs(unary_union([p for _,p,_ in regions]).area-shape.area)<.001,"region coverage")
    # One global vertex index and explicit split of all collinear T-junctions.
    keys=sorted({tuple(round(float(x),6) for x in q) for _,p,_ in regions for q in list(p.exterior.coords)[:-1]}|{tuple(p) for p,_,_ in MATCH})
    keys=np.array(keys,float);verts={};members={};face_rows={};allpts={}
    def pid(q):
        key=tuple(round(float(x),6) for x in q)
        if key not in verts:verts[key]="P%03d"%len(verts)
        return verts[key]
    for fid,p,n in regions:
        raw=np.array(p.exterior.coords[:-1]);loop=[]
        # In front pixel coords clockwise (positive image-space polygon area)
        # corresponds to inward +Y; reverse for front-facing -Y.
        if sum(q[0]*r[1]-r[0]*q[1] for q,r in zip(raw,np.roll(raw,-1,axis=0)))>0:raw=raw[::-1]
        for q,r in zip(raw,np.roll(raw,-1,axis=0)):
            d=r-q;t=(keys-q)@d/(d@d)
            dist=np.linalg.norm(keys-q-t[:,None]*d,axis=1)
            hits=np.where((t>=-1e-7)&(t<1-1e-7)&(dist<3e-6))[0]
            for i in hits[np.argsort(t[hits])]:
                k=pid(keys[i])
                if not loop or loop[-1]!=k:loop.append(k)
        require(len(loop)>=3 and len(set(loop))==len(loop),"invalid region loop "+fid)
        members[fid]=loop
        face_rows[fid]={"normal":n,"offset_m":None,"role":"return" if "return" in fid else "primary","origin":"inferred normals, measured front region"}
    for q,k in verts.items():allpts[k]=list(q)
    mesh_ids=set(allpts)
    # Add temporary observation-only points to the appropriate logical plane(s).
    # They never enter the preview mesh topology.
    solve_members={f:list(ps) for f,ps in members.items()}
    helper=[]
    for i,(q,v,w) in enumerate(envelope):
        pid_=next((p for p,z in allpts.items() if math.dist(z,q)<1e-6),None)
        if pid_ is None:
            pid_="C%03d"%i;allpts[pid_]=list(q)
            fs=[f for f,p,_ in regions if p.distance(Point(q))<3e-6]
            require(bool(fs),"envelope helper outside authored regions")
            for f in fs:solve_members[f].append(pid_)
        helper.append((pid_,q,v,w))
    lines={};points={}
    # Each trace polygon vertex is a protected front observation. The side
    # matches are diagnostic and soft, never falsely promoted to hard evidence.
    for pid_,q in allpts.items():
        lines["F."+pid_]={"pixels":[list(local(q,"front")),list(local(q,"front"))],"view":"front","locked":False,"kind":"unknown","state":"candidate"}
        points[pid_]={"observations":[{"line":"F."+pid_,"index":0,"hard":True}]}
    matched=[]
    for i,(q,s,w) in enumerate(MATCH):
        require(q in verts,"observed landmark missing: "+str(q))
        pid_=verts[q];key="S."+str(i)
        lines[key]={"pixels":[list(local(s,"right")),list(local(s,"right"))],"view":"right","locked":False,"kind":"unknown","state":"candidate"}
        points[pid_]["observations"].append({"line":key,"index":0,"weight":.2*w})
        matched.append({"id":pid_,"front":q,"right":s,"confidence":"hypothesis; occluded depth cannot be directly verified"})
    for i,(pid_,q,v,w) in enumerate(helper):
        key="ENV."+str(i)
        lines[key]={"pixels":[list(local(v,"right")),list(local(v,"right"))],"view":"right","locked":False,"kind":"unknown","state":"candidate"}
        points[pid_]["observations"].append({"line":key,"index":0,"weight":w})
        matched.append({"id":pid_,"front":q,"right":v,"confidence":"leading-envelope hypothesis, observation-only if not a mesh vertex"})
    swm={"points":points,"lines":lines,"views":VIEWS,"edges":{},"max_error_px":2.0}
    doc={"faces":face_rows}
    solved,report=solve(doc,swm,solve_members)
    coords={p:v for p,v in solved.items() if p in mesh_ids}
    report["observation_only_points"]={p:v for p,v in solved.items() if p not in mesh_ids}
    # Check coherent oriented topology. Shared interior edges twice opposite,
    # boundary edges once (intentionally open). Reject duplicate/internal cracks.
    use=defaultdict(list)
    for f,vs in members.items():
        for p,q in zip(vs,vs[1:]+vs[:1]):use[tuple(sorted((p,q)))].append((p,q))
    require(all(len(v)<=2 and (len(v)==1 or v[0]==v[1][::-1]) for v in use.values()),"bad open surface topology")
    adj=defaultdict(set)
    for a,b in use:adj[a].add(b);adj[b].add(a)
    visited=set();todo=[next(iter(coords))]
    while todo:
        p=todo.pop()
        if p in visited:continue
        visited.add(p);todo.extend(adj[p]-visited)
    require(visited==set(coords),"disconnected surface")
    # Stable face and vertex IDs: stage preview, not final closed quad mesh.
    design={"format":"SERA_SFM_OPEN_SURFACE_PREVIEW_V1","asset_id":"LB01R-FrontY","revision":"SURFACE03","vertices":coords,"faces":members,"planes":report["planes"],"source_observations":swm,"matches":matched,"side_fit_knots":[list(v) for _,v,_ in envelope],"side_holdout_knots":[list(q) for j,q in enumerate(SIDE_EDGE) if j%2],"fit_coeff":coeff.tolist(),"normal_prior":{"main_transverse_slope":TRANS,"return_additional_slope":BEVEL,"fold_diagonal":DIAGONAL},"reference":{"front_outline":OUT,"right_leading_edge":SIDE_EDGE},"thickness_m":0,"approved":False}
    write(out/"open_surface.json",design);write(out/"solve_report.json",report)
    # Reference/face/vertex diagrams from manually defined observations, not
    # from the model. Original raster is intentionally not transferred.
    im=Image.new("RGB",(89*6,104*6),(20,26,33));d=ImageDraw.Draw(im)
    for i,(fid,p,n) in enumerate(regions):
        d.polygon([(int((x-20)*6),int((y-141)*6)) for x,y in p.exterior.coords],fill=COLORS[i%len(COLORS)],outline=(32,39,45),width=2)
    for q,pid_ in verts.items():
        x,y=local(q,"front");x*=6;y*=6;d.ellipse((x-2,y-2,x+2,y+2),fill=(20,20,20))
    im.save(out/"front_face_plan.png")
    write(out/"face_plan.json",{"regions":{fid:[list(local(q,"front")) for q in p.exterior.coords[:-1]] for fid,p,n in regions},"vertex_front":allpts,"correspondences":matched,"side_edge":SIDE_EDGE})
    for view in ("front","right"):
        im=Image.new("L",tuple(VIEWS[view]["size"]),0)
        if view=="front":ImageDraw.Draw(im).polygon([local(p,view) for p in OUT],fill=255)
        else:ImageDraw.Draw(im).line([local(p,view) for p in SIDE_EDGE],fill=255,width=1)
        im.save(out/(view+"_reference.png"))
def review(out):
    design=read(out/"open_surface.json");actual=read(out/"actual_surface.json")
    require(actual["blend_sha256"]==sha(out/"open_surface.blend"),"BLEND hash mismatch")
    pts=design["vertices"];ids=list(pts);faces=design["faces"]
    require(actual["vertex_ids"]==ids and actual["face_ids"]==list(faces),"actual IDs mismatch")
    v=np.array(actual["vertices"]);ref=np.array([pts[k] for k in ids])
    require(v.shape==ref.shape and np.max(np.linalg.norm(v-ref,axis=1))<1e-6,"actual vertex drift")
    require(actual["faces"]==[[ids.index(p) for p in vs] for vs in faces.values()],"actual face topology mismatch")
    part={"name":"FrontY","vertices":v.tolist(),"faces":actual["faces"]}
    fid={k:i+1 for i,k in enumerate(faces)}
    # Raster triangulation uses Blender's actual loop triangles (concave n-gon safe).
    tr=actual["triangles"];part["faces"]=[r["vertices"] for r in tr]
    labels={"FrontY":[actual["face_ids"][r["polygon_index"]] for r in tr]}
    maps={}
    for view,cal in VIEWS.items():
        f,z,n=raster([part],labels,view,cal,fid)
        maps[view]=f
        palette=np.array([(20,26,33)]+[COLORS[i%len(COLORS)] for i in range(len(faces))],np.uint8)
        Image.fromarray(palette[f]).resize((f.shape[1]*6,f.shape[0]*6),Image.Resampling.NEAREST).save(out/(view+"_actual_ids.png"))
    # Rasterize manual face polygons independently, using the same pixel-center
    # inclusion rule (Shapely covers); no self-derived targets.
    from shapely import intersects_xy
    yy,xx=np.mgrid[0:104,0:89];target=intersects_xy(Polygon(OUT),xx+20,yy+141)
    front=scores(target,maps["front"]>0)
    rows={}
    plan=read(out/"face_plan.json")
    for k,p in plan["regions"].items():
        a=intersects_xy(Polygon(p),xx,yy);rows[k]=scores(a,maps["front"]==fid[k])
    # Leading edge error only; the whole side armor is not visible independently.
    # Use real projected boundary from actual triangles, not fitted point residual.
    vals=[]
    for y in range(149,239):
        expected=float(np.interp(y,[q[1] for q in SIDE_EDGE],[q[0] for q in SIDE_EDGE]))
        row=maps["right"][y-141];hit=np.flatnonzero(row)
        if len(hit):vals.append({"row":y,"observed_x":expected,"actual_x":float(hit.min()+375),"abs_error_px":abs(float(hit.min()+375)-expected)})
    side={"rows":len(vals),"expected_rows":90,"mean_abs_error_px":float(np.mean([v["abs_error_px"] for v in vals])) if vals else None,"p95_abs_error_px":float(np.percentile([v["abs_error_px"] for v in vals],95)) if vals else None,"samples":vals}
    held=[v["abs_error_px"] for v in vals if any(abs(v["row"]-q[1])<1e-6 for q in design.get("side_holdout_knots",[]))]
    side["holdout_knots_mae_px"]=float(np.mean(held)) if held else None
    side["holdout_knots_count"]=len(held)
    report={"stage":"open_surface_only","geometry":"actual Blender, no thickness","front_outline":front,"front_face_regions":rows,"right_leading_edge":side,"planarity_max_m":max(abs(float(np.dot(v[ids.index(p)],design["planes"][f]["normal"])-design["planes"][f]["offset_m"])) for f,ps in faces.items() for p in ps),"blend_sha256":actual["blend_sha256"],"technical_candidate_only":True,"approved":False,"limits":"Front face regions are manually interpreted; same front trace used for construction. Side edge is only a partial independent observation; correspondence and depth remain uncertain. No closed-mesh test or final model approval."}
    write(out/"actual_review.json",report)
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("out",type=Path);p.add_argument("--review",action="store_true");a=p.parse_args()
    review(a.out) if a.review else model(a.out)

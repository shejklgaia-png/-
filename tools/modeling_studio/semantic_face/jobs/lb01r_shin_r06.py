"""LB01R shin R06: independently traced regions, principal-plane panels, real shell.
Coordinates transcribed from the approved shin crop, original raster retained outside repo.
Diagnostic candidate, not acceptance. No generated imagery or previous mesh reuse."""
import sys, math
from pathlib import Path
from collections import defaultdict
import numpy as np
from PIL import Image, ImageDraw
from shapely import constrained_delaunay_triangles, set_precision
from shapely.geometry import Polygon
from shapely.ops import unary_union
from scipy.spatial import cKDTree
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"semantic_wireframe"))
from semantic_wireframe import intake,read,write,sha
S=.0035
# Independent manual outline from the original setting drawing (same R07/R05 mask coordinates).
OUTLINES={
"front":[(44,149),(51,147),(83,147),(91,150),(95,159),(97,174),(94,185),(89,198),(86,207),(80,215),(77,239),(49,239),(47,215),(40,204),(35,191),(32,175),(34,164),(39,154)],
"right":[(408,148),(427,145),(438,149),(449,158),(457,174),(454,185),(444,205),(434,213),(425,217),(423,239),(397,239),(395,216),(386,191),(384,183),(391,169),(398,155)],
"back":[(670,148),(711,148),(717,158),(724,175),(721,185),(715,202),(710,213),(707,218),(706,239),(670,239),(671,217),(666,211),(658,194),(653,174),(657,164)]}
BOXES={"front":(20,141,109,245),"right":(375,141,466,245),"back":(644,141,734,245)}
ORIG={"front":64,"right":420,"back":687}
WHITE={
"front":[(44,149),(47,148),(52,163),(56,182),(70,183),(77,167),(85,153),(91,150),(97,174),(94,185),(80,200),(76,215),(77,239),(71,239),(70,235),(60,235),(59,239),(49,239),(49,215),(48,199),(35,184),(32,175),(34,164),(39,154)],
"right":[(408,148),(430,164),(435,168),(435,194),(426,202),(419,216),(416,239),(397,239),(395,216),(386,191),(384,183),(390,181),(398,160)],
"back":[(670,148),(679,148),(679,166),(699,167),(704,148),(711,148),(717,158),(724,175),(721,185),(715,202),(710,213),(707,218),(700,218),(701,190),(697,187),(678,187),(675,191),(674,217),(668,216),(658,194),(653,174),(657,164)]}
REAR=[(427,145),(438,149),(449,158),(457,174),(453,183),(435,168),(427,162)]
YELLOW=[(410,192),(434,170),(434,176),(410,200)]
MATS={"ivory":{"rgb":[.83,.83,.81],"metallic":.12,"roughness":.48},"graphite":{"rgb":[.08,.09,.11],"metallic":.22,"roughness":.52},"amber":{"rgb":[.96,.58,.035],"metallic":.12,"roughness":.45}}
def world(p):return np.array([(p[0]-64)*S,(p[1]-420)*S,(242-p[2])*S])
def unit(n):return n/np.linalg.norm(n)
def polylist(g):
    if g.is_empty:return []
    if g.geom_type=="Polygon":return [g] if g.area>1e-6 else []
    return [p for h in getattr(g,"geoms",[]) for p in polylist(h)]
def main(out):
    out.mkdir(parents=True,exist_ok=False)
    views={}
    # These rasters are hand-traced observations, not model projections. No original image is uploaded.
    for name,poly in OUTLINES.items():
        x0,y0,x1,y1=BOXES[name];size=(x1-x0,y1-y0)
        def local(points):return [(x-x0,y-y0) for x,y in points]
        mask=Image.new("L",size,0);ImageDraw.Draw(mask).polygon(local(poly),fill=255);mask.save(out/(name+"_mask.png"))
        im=Image.new("RGB",size,(15,20,25));d=ImageDraw.Draw(im);d.polygon(local(poly),fill=(41,44,49));d.polygon(local(WHITE[name]),fill=(215,215,208))
        if name=="right":d.polygon(local(REAR),fill=(215,215,208));d.polygon(local(YELLOW),fill=(244,164,12))
        im.save(out/(name+".png"))
        views[name]={"image":name+".png","mask":name+"_mask.png","origin_px":[ORIG[name]-x0,242-y0],"px_per_m":1/S,"role":"diagnostic" if name=="back" else "protected","min_iou":.99}
    write(out/"intake.json",{"asset_id":"LB01R-shin","revision":"SFM-R06","views":views,"materials":MATS})
    intake(out/"intake.json",out/"swm_intake.json");swm=read(out/"swm_intake.json")
    # Principal silhouette design: seven deliberate height stations (not dense voxel slice stack).
    # Width/depth profiles are authored independently of material boundaries. Each strip face is one exact plane.
    levels=[147,154,175,185,205,215,239]
    # (left, right, front, back, front chamfer, back chamfer)
    profiles=[(51,83,408,436,5,4),(39,93,400,445,8,6),(32,97,386,457,13,10),(34,94,385,454,12,10),(40.5,87,392,444,8,7),(47,80,395,428,5,4),(49,77,397,423,4,3)]
    def ring(z,p):
        l,r,f,b,c,d=p
        return np.array([(l+c,f,z),(r-c,f,z),(r,f+c,z),(r,b-d,z),(r-d,b,z),(l+d,b,z),(l,b-d,z),(l,f+c,z)])
    rings=[ring(z,p) for z,p in zip(levels,profiles)]
    planes=[]
    for j,(a,b) in enumerate(zip(rings,rings[1:])):
        center=world(np.mean(np.vstack((a,b)),axis=0))
        for k in range(8):
            p=np.array([a[k],a[(k+1)%8],b[(k+1)%8],b[k]])
            v=np.array([world(q) for q in p]);n=np.cross(v[1]-v[0],v[2]-v[0])
            if np.dot(n,v.mean(0)-center)<0:p=p[::-1]
            planes.append((f"F{j}_{k}",k,p))
    # Clip authored planar panels by independent region traces; no shading sampling.
    V=[];index={};tri=[];plane_def={}
    def vid(v):
        key=tuple(np.round(v,9))
        if key not in index:index[key]=len(V);V.append(np.array(key))
        return index[key]
    for fid,k,p in planes:
        v=np.array([world(q) for q in p]);n=unit(np.cross(v[1]-v[0],v[2]-v[0]));plane_def[fid]=(n,float(n@v[0]))
        if k in (0,1,7):
            uv=p[:,[0,2]];white=Polygon(WHITE["front"]);yellow=None
        elif k in (3,4,5):
            uv=np.c_[687-(p[:,0]-64),p[:,2]];white=Polygon(WHITE["back"]);yellow=None
        else:
            uv=p[:,[1,2]];white=Polygon(WHITE["right"]).union(Polygon(REAR));yellow=Polygon(YELLOW)
        pg=set_precision(Polygon(uv),1e-7)
        # Wrap upper armor through the chamfers only where the lateral trace supports it.
        if k in (1,7,3,5):
            sideuv=p[:,[1,2]];mapping=np.linalg.lstsq(np.c_[sideuv,np.ones(4)],uv,rcond=None)[0]
            alt=WHITE["right"] if k in (1,7) else REAR
            alt=Polygon(np.c_[np.array(alt),np.ones(len(alt))]@mapping)
            from shapely.geometry import box
            white=white.union(alt.intersection(box(-10000,140,10000,185)))
        white=pg.intersection(set_precision(white.buffer(0),1e-7))
        pieces=[]
        if yellow is not None:
            a=white.intersection(set_precision(yellow,1e-7));pieces.extend((q,"amber") for q in polylist(a));white=white.difference(a)
        pieces.extend((q,"ivory") for q in polylist(white))
        used=unary_union([q for q,_ in pieces]);pieces.extend((q,"graphite") for q in polylist(pg.difference(used)))
        coef=np.linalg.lstsq(np.c_[uv,np.ones(4)],v,rcond=None)[0]
        assert np.max(np.abs(np.c_[uv,np.ones(4)]@coef-v))<1e-8,("nonplanar principal face",fid)
        for poly,mat in pieces:
            for t in constrained_delaunay_triangles(poly).geoms:
                q=np.array(t.exterior.coords[:-1]);vs=np.c_[q,np.ones(3)]@coef
                if np.dot(np.cross(vs[1]-vs[0],vs[2]-vs[0]),n)<0:vs=vs[::-1]
                tri.append((fid,mat,[vid(x) for x in vs],n))
    # Exact seam correspondence before constructing closed armor shell. Only white/amber faces used.
    # Coalesce roundoff, explicitly split T junctions in each logical plane.
    parent=list(range(len(V)))
    def root(i):
        while parent[i]!=i:i=parent[i]
        return i
    for a,b in cKDTree(V).query_pairs(2e-7):
        a,b=root(a),root(b);parent[max(a,b)]=min(a,b)
    roots=sorted({root(i) for i in range(len(V))});ix={i:j for j,i in enumerate(roots)}
    tri=[(f,m,[ix[root(i)] for i in a],n) for f,m,a,n in tri];V=[V[i] for i in roots];index={tuple(v):i for i,v in enumerate(V)}
    arr=np.array(V);rows=[]
    for fid,mat,f,n in tri:
        if len(set(f))<3:continue
        boundary=[]
        for a,b in zip(f,f[1:]+f[:1]):
            delta=arr[b]-arr[a];t=(arr-arr[a])@delta/(delta@delta)
            dist=np.linalg.norm(arr-arr[a]-t[:,None]*delta,axis=1)
            hits=np.where((t>=-1e-8)&(t<1-1e-8)&(dist<3e-7))[0];boundary.extend(hits[np.argsort(t[hits])].tolist())
        if len(boundary)==3:rows.append((fid,mat,boundary,n));continue
        c=vid(arr[f].mean(0))
        for a,b in zip(boundary,boundary[1:]+boundary[:1]):
            if a!=b and np.linalg.norm(np.cross(V[b]-V[a],V[c]-V[a]))>1e-12:rows.append((fid,mat,[a,b,c],n))
    # Every shared corner is projected onto the intersection of its authored principal planes.
    # Small sliver normals must never redefine a logical plane.
    incident_planes=defaultdict(set)
    for fid,mat,f,n in rows:
        for v in f:incident_planes[v].add(fid)
    for v,fs in incident_planes.items():
        a=np.array([plane_def[k][0] for k in sorted(fs)]);d=np.array([plane_def[k][1] for k in sorted(fs)])
        correction=np.linalg.lstsq(a,d-a@V[v],rcond=1e-10)[0]
        if np.linalg.norm(correction)>3e-6 or np.max(np.abs(a@(V[v]+correction)-d))>1e-8:raise ValueError("inconsistent authored planes at "+str(v))
        V[v]=V[v]+correction
    # Build adjacency, repair point-only contacts between independently traced armor regions.
    incidence=defaultdict(set);edgeuses=defaultdict(list);adj=defaultdict(set);vertex_adj=defaultdict(lambda:defaultdict(set))
    for i,(_,_,f,_) in enumerate(rows):
        for v in f:incidence[v].add(i)
        for a,b in zip(f,f[1:]+f[:1]):edgeuses[tuple(sorted((a,b)))].append(i)
    for e,uses in edgeuses.items():
        if len(uses)==2:
            a,b=uses;adj[a].add(b);adj[b].add(a)
            for v in e:vertex_adj[v][a].add(b);vertex_adj[v][b].add(a)
    sel={i for i,r in enumerate(rows) if r[1]!="graphite"}
    areas=np.array([np.linalg.norm(np.cross(V[f[1]]-V[f[0]],V[f[2]]-V[f[0]]))/2 for _,_,f,_ in rows])
    def fans(v,subset):
        pending=set(incidence[v])&subset;result=[]
        while pending:
            i=pending.pop();group={i};todo=[i]
            while todo:
                for j in vertex_adj[v][todo.pop()]&pending:pending.remove(j);group.add(j);todo.append(j)
            result.append(group)
        return result
    repairs=[]
    for _ in range(100):
        bad=[v for v in incidence if len(fans(v,sel))>1]
        if not bad:break
        v=bad[0];choices=[(float(areas[list(g)].sum()),mode,g) for mode,groups in (("remove",fans(v,sel)),("fill",fans(v,set(range(len(rows)))-sel))) for g in groups]
        _,mode,g=min(choices,key=lambda t:t[0])
        if mode=="remove":sel-=g
        else:sel|=g
        repairs.append({"point":v,"mode":mode,"faces":sorted(g)})
    components=[];pending=set(sel)
    while pending:
        i=pending.pop();comp={i};todo=[i]
        while todo:
            for j in adj[todo.pop()]&pending:pending.remove(j);comp.add(j);todo.append(j)
        components.append(sorted(comp))
    # Each armor component is a closed shell with independently authored inside.
    # Affine centerline -> radial inward transform preserves planar topology, actual recess.
    def inset(v,scale):
        z=v[2];center=np.array([0.,(-.018+.08*z),z])
        return center+(v-center)*scale
    swm["points"]={};swm["edges"]={};swm["patches"]=[];faces={};regions={}
    def add_patch(name,mode,verts,loops,meta,inners=None):
        ids=[name+".p"+str(i) for i in range(len(verts))]
        for pid,v in zip(ids,verts):
            swm["points"][pid]={"fixed":dict(zip("xyz",map(float,v))),"fixed_reason":"Manually authored principal plane intersection or explicit hidden construction; not an independently observed depth."}
        patch={"id":name,"part":name,"state":"confirmed","reason":"Authored diagnostic structural candidate","material":"graphite" if mode=="closed" else "ivory","evidence":["front","right","back"],"mode":mode,"faces":[],"authored_support_edges":[]}
        edge=set()
        for i,(loop,(tag,mat)) in enumerate(zip(loops,meta)):
            r="r"+str(i);ps=[ids[j] for j in loop];v=np.array([verts[j] for j in loop])
            n,d=plane_def[tag] if mode=="shell" else (unit(np.cross(v[1]-v[0],v[2]-v[0])),None)
            if d is None:d=float(n@v[0])
            if np.max(np.abs(v@n-d))>1e-7:raise ValueError("nonplanar patch "+name+"/"+r)
            patch["faces"].append({"id":r,"vertices":ps,"state":"confirmed","reason":"Explicit principal plane region; subdivision is planar"})
            # Group exact plane AND material. Plane labels are deliberately stable and remain in BLEND.
            fid=name+"."+tag+"."+mat
            if fid not in faces:
                faces[fid]={"state":"confirmed","reason":"Manual plane/region interpretation, unapproved model","part":name,"role":"frame" if mode=="closed" else "primary","surface":"plane","material":mat,"origin":"mixed","patch_faces":[],"normal":n.tolist(),"offset_m":d,"plane_reason":"Principal face equation; depth inferred from orthographic contour","regions":[]}
            f=faces[fid]
            if np.dot(f["normal"],n)<.999999 or abs(f["offset_m"]-d)>1e-7:raise ValueError("face grouping mismatch "+fid)
            f["patch_faces"].append(name+"/"+r)
            for a,b in zip(ps,ps[1:]+ps[:1]):edge.add(tuple(sorted((a,b))))
        patch["authored_support_edges"]=[list(e) for e in sorted(edge)]
        if mode=="shell":
            patch.update({"inner_xyz":{pid:list(map(float,v)) for pid,v in zip(ids,inners)},"thickness_reason":"Explicit inward affine offset, genuine shell walls","min_thickness_m":.0002})
        swm["patches"].append(patch)
    for i,comp in enumerate(components):
        if len(comp)<3:continue
        used=sorted({v for j in comp for v in rows[j][2]});ix={v:j for j,v in enumerate(used)}
        verts=[V[v] for v in used];loops=[[ix[v] for v in rows[j][2]] for j in comp];meta=[(rows[j][0],rows[j][1] if rows[j][1]!="graphite" else "ivory") for j in comp]
        add_patch("Armor"+str(i),"shell",verts,loops,meta,[inset(v,.92) for v in verts])
    # Dark inner frame built from the same limited set of authored planar constraints,
    # not a high-density copy of the exterior. Closed top/bottom.
    cv=[inset(world(v),.87) for r in rings for v in r];cl=[];cm=[]
    for j in range(len(rings)-1):
        for k in range(8):
            a=j*8+k;b=j*8+(k+1)%8;loop=[a,b,b+8,a+8]
            v=np.array([cv[x] for x in loop]);n=np.cross(v[1]-v[0],v[2]-v[0]);c=np.mean(cv[j*8:(j+2)*8],axis=0)
            if n@(v.mean(0)-c)<0:loop=loop[::-1]
            cl.append(loop);cm.append((f"Core{j}_{k}","graphite"))
    for j in [0,len(rings)-1]:
        inds=list(range(j*8,j*8+8));loop=inds
        v=np.array([cv[x] for x in loop]);n=np.cross(v[1]-v[0],v[2]-v[0])
        if (n[2]>0)!=(j==0):loop=loop[::-1]
        cl.append(loop);cm.append(("Cap"+str(j),"graphite"))
    add_patch("InternalFrame","closed",cv,cl,cm)
    # Independent observed face subregions: the central yellow strip is one physical area,
    # but spans several principal planes. Preserve trace for visual comparison instead of
    # falsely assigning it to a single plane. All actual planes carry authored IDs.
    swm["review_resolution"]=768
    write(out/"swm.json",swm)
    write(out/"regions.json",{"format":"SERA_SFM_REGIONS_V1","swm_sha256":sha(out/"swm.json"),"regions":regions})
    write(out/"sfm.json",{"format":"SERA_SFM_V1","swm":{"path":"swm.json","sha256":sha(out/"swm.json")},"regions":{"path":"regions.json","sha256":sha(out/"regions.json")},"faces":faces})
    write(out/"manual_trace.json",{"outlines":OUTLINES,"white":WHITE,"side_rear":REAR,"yellow":YELLOW,"stations":levels,"profiles":profiles,"repairs":repairs,"note":"Trace polygons independently transcribed; no model-generated target. Back diagnostic due conflicting width. Full logical face correspondence not confirmed."})
if __name__=="__main__":main(Path(sys.argv[1]))

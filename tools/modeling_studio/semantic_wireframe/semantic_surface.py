"""Planar edge networks -> explicitly accepted face loops -> closed all-quad parts.
No guessed face approval. Unsupported topology is rejected, not silently approximated."""
import math
from collections import defaultdict
from pathlib import Path
from semantic_wireframe import require,number,point,ident,project,source_file,write,sha,NON_GEOMETRIC,segment_dist
from surface_authoring import compile_surfaces

def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def norm(v):
    n=math.sqrt(dot(v,v));require(n>1e-12,"zero normal")
    return tuple(x/n for x in v)
def mean(pts):return [sum(p[i] for p in pts)/len(pts) for i in range(3)]
def key(a,b):return tuple(sorted((a,b)))
def signed_area(pts):return sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(pts,pts[1:]+pts[:1]))/2
def plane_basis(origin,normal):
    n=norm(normal);ref=min(((1,0,0),(0,1,0),(0,0,1)),key=lambda x:abs(dot(x,n)))
    u=norm(cross(ref,n));v=cross(n,u)
    return lambda p:(dot(sub(p,origin),u),dot(sub(p,origin),v))
def plane_for_loop(ids,coords,tol):
    pts=[coords[i] for i in ids];a=pts[0]
    n=norm(max((cross(sub(b,a),sub(c,a)) for b,c in zip(pts[1:-1],pts[2:])),key=lambda n:dot(n,n)))
    require(max(abs(dot(sub(p,a),n)) for p in pts)<=tol,"nonplanar face; split into authored planar regions")
    f=plane_basis(a,n);xy=[f(p) for p in pts]
    from shapely.geometry import Polygon
    poly=Polygon(xy)
    require(poly.is_valid and poly.area>1e-12,"invalid planar face loop")
    require(poly.convex_hull.area-poly.area<=max(1e-12,poly.area*1e-8),"concave face requires explicit subdivision")
    return n,xy
def structural_segments(doc,part):
    out={}
    for eid,e in doc["edges"].items():
        if e["state"]!="confirmed" or e["kind"] in NON_GEOMETRIC or e["part"]!=part:continue
        for a,b in zip(e["points"],e["points"][1:]):
            require(key(a,b) not in out,"duplicate physical edge in "+part)
            out[key(a,b)]=eid
    return out
def propose_loops(doc,coords):
    from shapely.geometry import LineString
    from shapely.ops import polygonize_full
    proposals=[]
    for group in doc.get("planes",[]):
        name=ident(group["id"]);part=ident(group["part"])
        origin=point(group["origin"],3);normal=norm(point(group["normal"],3));tol=number(group.get("tolerance_m",.0002))
        require(0<tol<=.005,"plane tolerance")
        f=plane_basis(origin,normal);ids=set();segs=[]
        for eid in group["edges"]:
            e=doc["edges"][eid]
            require(e["state"]=="confirmed" and e["kind"] not in NON_GEOMETRIC and e["part"]==part,"nonphysical/unconfirmed plane edge")
            for a,b in zip(e["points"],e["points"][1:]):
                ids.update((a,b));segs.append((a,b))
        require(len(segs)==len({key(a,b) for a,b in segs}) and 3<=len(segs)<=4000,"plane graph duplicate/size")
        require(all(abs(dot(sub(coords[i],origin),normal))<=tol for i in ids),"plane graph nonplanar")
        uv={i:f(coords[i]) for i in ids}
        require(len(set(uv.values()))==len(uv),"coincident projected IDs; explicitly weld observations")
        shapes=[LineString([uv[a],uv[b]]) for a,b in segs]
        # Reject un-authored crossings, overlapping edges, and T-junctions.
        for i,line in enumerate(shapes):
            for j in range(i):
                other=shapes[j]
                if not line.intersects(other):continue
                common=set(segs[i])&set(segs[j]);hit=line.intersection(other)
                require(len(common)==1 and hit.geom_type=="Point" and math.dist((hit.x,hit.y),uv[next(iter(common))])<1e-9,"unresolved plane junction")
        polys,cuts,dangles,invalid=polygonize_full(shapes)
        loops=[]
        for poly in polys.geoms:
            if poly.interiors:continue  # openings need explicit annular strips
            loop=[]
            for p in list(poly.exterior.coords)[:-1]:
                q=min(uv,key=lambda i:math.dist(uv[i],p))
                require(math.dist(uv[q],p)<1e-9,"loop introduced unobserved vertex")
                loop.append(q)
            if signed_area([uv[i] for i in loop])<0:loop.reverse()
            loops.append({"vertices":loop,"state":"candidate"})
        proposals.append({"plane":name,"part":part,"loops":loops,"cuts":len(cuts.geoms),"dangles":len(dangles.geoms),"invalid":len(invalid.geoms)})
    return {"format":"SERA_SWM_LOOP_CANDIDATES_V1","groups":proposals,"automatic_confirmation":False}
def volume(vertices,faces):
    return sum(dot(vertices[f[0]],cross(vertices[f[i]],vertices[f[i+1]]))/6 for f in faces for i in range(1,len(f)-1))
def compile_parts(doc,coords):
    require(bool(doc["patches"]),"no accepted patches")
    spec={"format":"SERA_MODELING_STUDIO_V1","name":doc["asset_id"]+" "+doc["revision"],
          "review_resolution":int(doc.get("review_resolution",768)),"materials":doc["materials"],"parts":[],
          "quad_authoring":{"format":"SERA_QUAD_AUTHORING_V1","asset_id":doc["asset_id"],"stage":"silhouette"},
          "surface_authoring":{"format":"SERA_SURFACE_AUTHORING_V1","stage":"primary","reference":doc["asset_id"]+" "+doc["revision"],"views":list(doc["views"]),"vertices":{},"patches":[]}}
    # Do not auto-route an unapproved patch into a game part or connector.
    lineage={};covered=set();all_coords=spec["surface_authoring"]["vertices"]
    for patch in doc["patches"]:
        name=ident(patch["id"]);part=ident(patch["part"])
        require(name not in lineage and patch["state"]=="confirmed" and patch.get("reason"),"accepted face patch with reason required")
        require(patch["material"] in doc["materials"],"unknown material")
        require(patch["mode"] in ("closed","shell"),"patch mode")
        require(len(set(patch["evidence"]))>=2 and set(patch["evidence"])<=doc["views"].keys(),"patch evidence")
        segs=structural_segments(doc,part);loops=patch["faces"]
        require(1<=len(loops)<=10000,"face count")
        tol=number(patch.get("planarity_m",.0002));require(0<tol<=.005,"planarity limit")
        face_ids=set();uses=defaultdict(list);face_loops=[];normals={};face_by_edge=defaultdict(list)
        for row in loops:
            fid=ident(row["id"]);ids=row["vertices"]
            require(fid not in face_ids and row["state"]=="confirmed" and row.get("reason"),"face confirmation required")
            require(3<=len(ids)<=64 and len(set(ids))==len(ids) and set(ids)<=coords.keys(),"face vertex IDs")
            plane_for_loop(ids,coords,tol)
            a0=coords[ids[0]];area=[0.,0.,0.]
            for b0,c0 in zip(ids[1:-1],ids[2:]):
                cr=cross(sub(coords[b0],a0),sub(coords[c0],a0));area=[x+y for x,y in zip(area,cr)]
            normals[fid]=norm(area)
            for a,b in zip(ids,ids[1:]+ids[:1]):
                require(key(a,b) in segs or key(a,b) in {key(*x) for x in patch.get("authored_support_edges",[])},"face boundary not confirmed or explicit support edge")
                uses[key(a,b)].append((a,b));face_by_edge[key(a,b)].append(fid)
                if key(a,b) in segs:covered.add((part,key(a,b)))
            face_ids.add(fid);face_loops.append((fid,ids))
        require(all(len(u)<=2 for u in uses.values()),"nonmanifold input surface")
        require(all(len(u)!=2 or u[0]==u[1][::-1] for u in uses.values()),"inconsistent face winding")
        semantic_checks=[]
        for k,u in uses.items():
            if k not in segs:continue
            eid=segs[k];kind=doc["edges"][eid]["kind"]
            if kind in ("convex","concave"):
                require(len(u)==2,"convex/concave edge needs two adjacent authored faces: "+eid)
                n1,n2=(normals[fid] for fid in face_by_edge[k]);a,b=u[0]
                tangent=norm(sub(coords[b],coords[a]))
                angle=math.degrees(math.atan2(dot(cross(n1,n2),tangent),dot(n1,n2)))
                require(angle>0.1 if kind=="convex" else angle<-.1,"dihedral sign contradicts edge attribute: "+eid)
                semantic_checks.append({"edge":eid,"kind":kind,"signed_dihedral_deg":angle})
            elif kind=="opening" and patch["mode"]=="shell":
                require(len(u)==1,"opening must be outer shell boundary: "+eid)
                semantic_checks.append({"edge":eid,"kind":kind,"boundary":True})
        outer=list(dict.fromkeys(v for _,ids in face_loops for v in ids))
        local={v:list(coords[v]) for v in outer}
        # Keep a native quad network unchanged; if one nonquad occurs, subdivide every
        # face in this connected patch with shared edge midpoints to avoid T-junctions.
        subdivide=any(len(ids)!=4 for _,ids in face_loops);new_faces=[];edge_paths={}
        mids={};centers={}
        for fid,ids in face_loops:
            if not subdivide:new_faces.append(ids);continue
            center="@center:"+fid;require(center not in local,"center ID collision")
            local[center]=mean([local[v] for v in ids]);centers[fid]=center
            for a,b in zip(ids,ids[1:]+ids[:1]):
                k=key(a,b)
                if k not in mids:
                    mid="@mid:"+str(len(mids));mids[k]=mid;local[mid]=mean([local[a],local[b]])
            for i,v in enumerate(ids):
                new_faces.append([v,mids[key(v,ids[(i+1)%len(ids)])],center,mids[key(ids[i-1],v)]])
        for k in uses:edge_paths[k]=[k[0],mids[k],k[1]] if subdivide else list(k)
        # Inner vertices are explicit observations/author choices. Interpolate only
        # newly created midpoints/centres, never change original exterior positions.
        inner={}
        if patch["mode"]=="shell":
            require(set(patch["inner_xyz"])==set(outer) and patch.get("thickness_reason"),"explicit inner surface/reason required")
            inner_values={v:list(point(x,3)) for v,x in patch["inner_xyz"].items()}
            minimum=number(patch.get("min_thickness_m",.001));require(minimum>0,"minimum thickness")
            for fid,ids in face_loops:
                n,_=plane_for_loop(ids,coords,tol)
                # plane_for_loop normal may follow any corner; orient by face area vector.
                a=coords[ids[0]];area=[0.,0.,0.]
                for b,c in zip(ids[1:-1],ids[2:]):
                    x=cross(sub(coords[b],a),sub(coords[c],a));area=[p+q for p,q in zip(area,x)]
                n=norm(area)
                require(all(dot(sub(coords[v],inner_values[v]),n)>=minimum for v in ids),"inner surface outside or insufficient normal thickness")
            for (a,b),m in mids.items():inner_values[m]=mean([inner_values[a],inner_values[b]])
            for fid,ids in face_loops:
                if fid in centers:inner_values[centers[fid]]=mean([inner_values[v] for v in ids])
            for v,xyz in inner_values.items():inner[v]="@inner:"+v;local[inner[v]]=xyz
        prefix=name+":"
        all_coords.update({prefix+k:v for k,v in local.items()})
        entry={"name":name,"mode":patch["mode"],"material":patch["material"],"reason":patch["reason"],"evidence":patch["evidence"],
               "faces":[[prefix+v for v in f] for f in new_faces],"finish":{"mode":"flat"}}
        if inner:entry["inner"]={prefix+k:prefix+v for k,v in inner.items()}
        spec["surface_authoring"]["patches"].append(entry)
        lineage[name]={"part":part,"points":{v:local[v] for v in outer},"feature_paths":[{"edge":segs[k],"vertices":[local[v] for v in path]} for k,path in edge_paths.items() if k in segs],"face_ids":sorted(face_ids),"subdivided":subdivide,"semantic_checks":semantic_checks}
    needed={(part,k) for part in {p["part"] for p in doc["patches"]} for k in structural_segments(doc,part)}
    require(needed<=covered,"confirmed physical line not represented in a patch")
    compiled,report=compile_surfaces(spec)
    # Existing compiler makes a closed shell. Further reject wrong orientation and non-quads.
    for p in compiled["parts"]:
        require(all(len(f)==4 for f in p["faces"]),"nonquad output")
        require(volume(p["vertices"],p["faces"])>1e-12,"negative/zero volume; reverse authored surface orientation")
    compiled.pop("surface_authoring")
    return compiled,lineage,report
def project_masks(doc,parts,root,out):
    import numpy as np
    from PIL import Image,ImageDraw
    results={}
    for name,v in doc["views"].items():
        with Image.open(source_file(root,v["mask"])) as im:ref=np.asarray(im.convert("L"))>0
        with Image.open(source_file(root,v["image"])) as im:original=im.convert("RGB")
        canvas=Image.new("1",tuple(v["size"]));d=ImageDraw.Draw(canvas)
        for p in parts:
            xy=[project(x,name,v) for x in p["vertices"]]
            for face in p["faces"]:d.polygon([xy[i] for i in face],fill=1)
        mask=np.asarray(canvas,dtype=bool);union=int(np.count_nonzero(mask|ref));require(union>0,"empty projection")
        iou=float(np.count_nonzero(mask&ref)/union)
        missing=ref&~mask;excess=mask&~ref
        canvas.convert("L").save(out/(name+"_mask.png"))
        rgb=np.asarray(original).copy();rgb[missing]=[50,160,255];rgb[excess]=[255,100,30]
        Image.fromarray(rgb).save(out/(name+"_difference.png"))
        results[name]={"iou":iou,"missing_px":int(missing.sum()),"excess_px":int(excess.sum()),"role":v["role"],"min_iou":v["min_iou"],"within_limit":iou>=v["min_iou"]}
    return results
def compile_project(doc,coords,points,edges,source,out):
    spec,lineage,report=compile_parts(doc,coords)
    out.mkdir(parents=True,exist_ok=False)
    result=project_masks(doc,spec["parts"],source.parent,out)
    passed=all(x["within_limit"] for x in result.values() if x["role"]=="protected")
    write(out/"swm_report.json",{"source_sha256":sha(source),"points":points,"edges":edges,"lineage":lineage,"surface_report":report,"projection":result,
          "protected_projection_passed":passed,"aesthetic_review":"pending","actual_blender_review":"pending"})
    require(passed,"protected silhouette mismatch; see difference images")
    write(out/"modeling_spec.json",spec)
def review_mesh(doc,coords,actual,root,out):
    require(actual.get("format")=="SERA_SWM_ACTUAL_MESH_V1","actual mesh format")
    spec,lineage,_=compile_parts(doc,coords)
    expect={p["name"]:p for p in spec["parts"]};parts=actual["parts"]
    require(len(parts)==len(expect) and {p["name"] for p in parts}==set(expect),"actual part set mismatch")
    from collections import Counter
    import numpy as np
    from scipy.spatial import cKDTree
    rows={}
    for p in parts:
        q=expect[p["name"]];a=np.asarray(p["vertices"],float);b=np.asarray(q["vertices"],float)
        require(a.shape==b.shape and np.isfinite(a).all(),"actual vertex count or coordinates")
        distances,idx=cKDTree(b).query(a)
        require(float(distances.max())<=1e-6 and len(set(idx.tolist()))==len(b),"actual vertex correspondence mismatch")
        def canonical(f):
            return min(tuple(f[i:]+f[:i]) for i in range(len(f)))
        actual_faces=Counter(canonical([int(idx[i]) for i in f]) for f in p["faces"])
        expected_faces=Counter(canonical(f) for f in q["faces"])
        require(actual_faces==expected_faces,"actual face topology/winding mismatch")
        rows[p["name"]]={"max_vertex_error_m":float(distances.max()),"quad_count":len(q["faces"])}
    out.mkdir(parents=True,exist_ok=False)
    result=project_masks(doc,parts,root,out);passed=all(x["within_limit"] for x in result.values() if x["role"]=="protected")
    write(out/"actual_review.json",{"model_sha256":actual["blend_sha256"],"parts":rows,"projection":result,"protected_projection_passed":passed,"aesthetic_review":"pending","limits":"Mesh parity and raster masks only; collision/visual approval separate."})
    require(passed,"actual silhouette mismatch")

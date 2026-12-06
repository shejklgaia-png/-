"""Bounded non-destructive UV candidate improvement; no manual/release approval."""
import json
import shutil
from pathlib import Path
from importlib.metadata import version
from xatlas_proposal import propose

def metrics(g,layout):
    import numpy as np
    from shapely.geometry import Polygon
    from shapely.strtree import STRtree
    from shapely.ops import unary_union
    faces=g["faces"]; rows=layout["faces"]
    if layout["geometry_sha256"]!=g["geometry_sha256"] or set(rows)!={str(f["id"]) for f in faces}:
        raise ValueError("Geometry identity or coverage mismatch")
    polys=[]; charts={}; densities=[]; distortions=[]; signs={}; edge_map={}
    for f in faces:
        r=rows[str(f["id"])]
        uv=np.asarray(r["uv"],dtype=np.float32)
        if uv.shape!=(len(f["loops"]),2) or not np.isfinite(uv).all() or uv.min()<0 or uv.max()>1:
            raise ValueError("Invalid UV")
        uv[:,1]=1-np.float32(1-uv[:,1])
        for k,a in enumerate(f["vertices"]):
            j=(k+1)%len(uv);b=f["vertices"][j]
            edge_map.setdefault((f["part"],min(a,b),max(a,b)),[]).append(
                (r["chart"],uv[[k,j]] if a<b else uv[[j,k]]))
        for ti in f["triangles"]:
            t=g["triangles"][ti]
            if t["face"]!=f["id"]:raise ValueError("Invalid face mapping")
            p=np.asarray(f["positions"],float)[t["corners"]]
            u=uv[t["corners"]].astype(float)
            e1,e2=p[1]-p[0],p[2]-p[0]
            length=np.linalg.norm(e1);area2=np.linalg.norm(np.cross(e1,e2))
            det=float(np.linalg.det((u[1:]-u[0]).T))
            if length<=1e-12 or area2<=1e-12 or abs(det)<=1e-12:
                raise ValueError("Degenerate triangle")
            sign=det>0
            if signs.setdefault(r["chart"],sign)!=sign:raise ValueError("Folded chart")
            tangent=np.array([[length,np.dot(e1,e2)/length],[0,area2/length]])
            jac=(u[1:]-u[0]).T@np.linalg.inv(tangent)
            sv=np.linalg.svd(jac,compute_uv=False)
            if sv[-1]<=0:raise ValueError("Singular UV map")
            densities.append(float(np.sqrt(abs(det)/area2)*1024))
            distortions.append(float(sv[0]/sv[-1]))
            poly=Polygon(u*1024)
            polys.append(poly);charts.setdefault(r["chart"],[]).append(poly)
    for e in edge_map.values():
        if len(e)==2 and e[0][0]==e[1][0] and np.max(abs(e[0][1]-e[1][1]))>2e-6:
            raise ValueError("Same-chart edge discontinuity")
    tree=STRtree(polys);overlaps=0
    for i,p in enumerate(polys):
        for j in tree.query(p):
            if j>i and p.intersection(polys[int(j)]).area>1e-4:overlaps+=1
    shapes=[unary_union(v) for v in charts.values()]
    ct=STRtree(shapes);gap=32.0
    for i,p in enumerate(shapes):
        for j in ct.query(p.buffer(32)):
            if j>i:gap=min(gap,float(p.distance(shapes[int(j)])))
    lo,hi=np.percentile(densities,[5,95]);stretch=float(np.percentile(distortions,95))
    return {"original_faces":len(faces),"triangles":len(polys),"charts":len(shapes),
        "overlap_pairs":overlaps,"chart_gap_px_capped32":gap,
        "occupancy":float(sum(p.area for p in polys)/1024**2),
        "density_p05_px_per_unit":float(lo),"density_p95_px_per_unit":float(hi),
        "density_ratio_p95_p05":float(hi/lo),"stretch_p95":stretch}

def score(m):
    # Numerical ranking only. Prefer less stretching, consistent density, then fill.
    return (m["stretch_p95"],m["density_ratio_p95_p05"],-m["occupancy"],-m["chart_gap_px_capped32"])

def improve(handoff,out):
    from oss_production import sha,write
    gpath=handoff/"face_geometry.json"; hpath=handoff/"handoff.json"
    before={p.name:sha(p) for p in (gpath,hpath)}
    g=json.loads(gpath.read_text(encoding="utf-8"))
    # Bounded attempts; original UV layout, if any, is not replaced.
    settings=[(8,1.0),(4,1.0),(8,0.5),(12,0.35)]
    rows=[]; eligible=[]
    for i,(padding,scale) in enumerate(settings):
        path=out/f"uv_candidate_{i+1}.json"
        row={"id":i+1,"padding_requested":padding,"density_scale":scale,"status":"rejected"}
        try:
            p=propose(handoff,path,padding=padding,density_scale=scale)
            m=metrics(g,p);row["metrics"]=m;row["sha256"]=sha(path)
            if m["overlap_pairs"]!=0 or m["chart_gap_px_capped32"]<3.99:
                row["reason"]="Overlap or measured inter-chart gap below 4px"
            else:
                row["status"]="eligible_for_numeric_comparison";eligible.append((row,path))
        except Exception as e:
            row["reason"]=type(e).__name__+": "+str(e)
        rows.append(row)
    selected=None
    if eligible:
        baseline=eligible[0][0]
        b=baseline["metrics"]
        # Keep the first valid candidate unless another is no worse on all
        # protected distortion/density/occupancy measures, with a real gain.
        def dominates(m):
            return (m["stretch_p95"]<=b["stretch_p95"]+1e-8
                and m["density_ratio_p95_p05"]<=b["density_ratio_p95_p05"]+1e-8
                and m["occupancy"]>=b["occupancy"]-1e-8
                and m["chart_gap_px_capped32"]>=b["chart_gap_px_capped32"]-1e-8
                and (m["stretch_p95"]<b["stretch_p95"]-1e-8
                    or m["density_ratio_p95_p05"]<b["density_ratio_p95_p05"]-1e-8
                    or m["occupancy"]>b["occupancy"]+1e-8
                    or m["chart_gap_px_capped32"]>b["chart_gap_px_capped32"]+1e-8))
        improvements=[x for x in eligible[1:] if dominates(x[0]["metrics"])]
        selected,path=min(improvements,key=lambda x:score(x[0]["metrics"])) if improvements else eligible[0]
        shutil.copyfile(path,out/"uv_proposal.json")
    if before!={p.name:sha(p) for p in (gpath,hpath)}:
        raise RuntimeError("Source changed; quarantine all candidates")
    report={"format":"SERA_OSS_UV_COMPARISON_V1","inputs_sha256":before,
        "versions":{"xatlas":version("xatlas"),"shapely":version("shapely"),"numpy":version("numpy")},
        "attempts":rows,"first_eligible_id":eligible[0][0]["id"] if eligible else None,
        "selected_id":selected["id"] if selected else None,
        "selected_sha256":sha(out/"uv_proposal.json") if selected else None,
        "improvement_over_first_eligible":bool(selected and selected["id"]!=eligible[0][0]["id"]),
        "quality_approved":False,"status":"numeric_candidate_pending_visual" if selected else "no_valid_candidate",
        "limits":["4px measured inter-chart gap is provisional; border and mip padding not certified",
                  "No comparison to an approved manual UV; no visual approval",
                  "Percentiles are triangle-weighted, not area-weighted"]}
    write(out/"uv_comparison.json",report)
    if selected is None:raise ValueError("No valid UV candidate; see uv_comparison.json")
    return report

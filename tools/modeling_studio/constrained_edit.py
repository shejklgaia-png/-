"""Opt-in, atomic coordinate-only quad editing with shared-vertex constraints.

Projection is an original local heuristic inspired by alternating projections;
not a reproduction of Shape-Up's global least-squares solver.
"""
from copy import deepcopy
import math
from quad_authoring import require, sub, cross, dot

def add(a,b):
    return [x+y for x,y in zip(a,b)]

def mul(a,s):
    return [x*s for x in a]

def mean(points):
    return [sum(p[i] for p in points)/len(points) for i in range(3)]

def plane(points):
    # Quad Newell normal (cross of diagonals), through centroid.
    c=mean(points)
    n=cross(sub(points[2],points[0]),sub(points[3],points[1]))
    length=math.hypot(*n)
    require(length>1e-12,"degenerate quad plane")
    return c,mul(n,1/length)

def measure(state):
    v=state["vertices"]
    result={}
    for fid,ids in state["faces"].items():
        p=[v[i] for i in ids]
        c,n=plane(p)
        lengths=[math.dist(p[i],p[(i+1)%4]) for i in range(4)]
        # Signed corner orientation detects local folding / face inversion.
        corners=[dot(cross(sub(p[(i+1)%4],p[i]),sub(p[(i+2)%4],p[(i+1)%4])),n) for i in range(4)]
        result[fid]={"residual_m":max(abs(dot(sub(q,c),n)) for q in p),
                     "normal":n,"min_edge_m":min(lengths),
                     "edge_ratio":max(lengths)/max(min(lengths),1e-15),
                     "min_signed_corner_m2":min(corners)}
    return result

def scalar(cfg,key,default,low,high):
    x=cfg.get(key,default)
    require(type(x) in (int,float) and math.isfinite(x) and low<=x<=high,"invalid constraint "+key)
    return float(x)

def transaction(state,ops,cfg,apply,validate,fingerprint):
    """Return untouched checkpoint + rejection receipt on a failed edit.
    Configuration errors fail closed; all intended edits and solver steps are one transaction.
    """
    require(cfg.get("format")=="SERA_CONSTRAINED_EDIT_V1","invalid constraint format")
    require(isinstance(ops,list) and all(op.get("op") in ("move","planarize","mirror_pairs") for op in ops),"constraints support coordinate-only edits")
    vertices=state["vertices"]; faces=state["faces"]
    movable=cfg["movable_vertices"]
    require(isinstance(movable,list) and bool(movable) and len(set(movable))==len(movable) and set(movable)<=vertices.keys(),"invalid movable vertex IDs")
    movable=set(movable)
    fixed=cfg.get("fixed_vertices",[])
    require(isinstance(fixed,list) and set(fixed)<=vertices.keys(),"invalid fixed vertex IDs")
    locked=set(fixed)
    edge_ids={":".join(sorted((a,b))) for f in faces.values() for a,b in zip(f,f[1:]+f[:1])}
    fixed_edges=cfg.get("fixed_edges",[])
    require(isinstance(fixed_edges,list) and set(fixed_edges)<=edge_ids,"unknown fixed edge")
    locked.update(v for e in fixed_edges for v in e.split(":"))
    require(not movable&locked,"movable and fixed vertices overlap")
    locked.update(vertices.keys()-movable)
    tolerance=scalar(cfg,"tolerance_m",.0001,1e-6,.01)
    slack=scalar(cfg,"regression_slack_m",1e-7,0,1e-5)
    max_adjust=scalar(cfg,"max_solver_adjustment_m",.004,0,.1)
    max_total=scalar(cfg,"max_total_displacement_m",.02,0,1)
    min_edge=scalar(cfg,"min_edge_m",.00005,1e-7,1)
    max_ratio_growth=scalar(cfg,"max_edge_ratio_growth",1.25,1,10)
    max_normal_angle=scalar(cfg,"max_normal_change_deg",35,0,89)
    steps=cfg.get("iterations",200)
    require(type(steps) is int and 1<=steps<=1000,"invalid iteration limit")
    relax=scalar(cfg,"relaxation",.8,.05,1)
    affected=sorted(fid for fid,f in faces.items() if movable.intersection(f))
    require(affected,"no affected faces")
    requested=cfg.get("repair_faces",affected)
    require(isinstance(requested,list) and bool(requested) and set(requested)<=set(affected),"invalid repair faces")
    repair=set(requested)
    before=measure(state)
    # Repair selected faces to an absolute limit; all remaining faces may
    # retain pre-existing imperfections but may not worsen beyond slack.
    bounds={f:(tolerance if f in repair else max(tolerance,before[f]["residual_m"]+slack)) for f in faces}
    # Faces initially already below tolerance are protected individually, too.
    for f in affected:
        bounds[f]=min(bounds[f],max(tolerance,before[f]["residual_m"]+slack))
    receipt={"format":"SERA_CONSTRAINT_TRANSACTION_V1","before_sha256":fingerprint(state),
             "affected_faces":affected,"repair_faces":sorted(repair),"fixed_vertices":sorted(locked),
             "fixed_edges":fixed_edges,"tolerance_m":tolerance,"bounds_m":bounds,
             "before":before,"requested_operations":deepcopy(ops),"visual_review":"pending"}
    candidate=deepcopy(state)
    def reject(reason):
        receipt.update(decision="rolled_back",reason=str(reason),after_sha256=fingerprint(state))
        return deepcopy(state),receipt
    try:
        for op in ops:
            apply(candidate,op)
        require(candidate["faces"]==faces and candidate["vertices"].keys()==vertices.keys(),"topology changed")
        require(all(candidate["vertices"][v]==vertices[v] for v in locked),"attempt to modify fixed vertex/edge")
        proposed=deepcopy(candidate["vertices"])
        receipt["proposed"]=measure(candidate)
        receipt["proposed_sha256"]=fingerprint(candidate)
        # Every shared vertex receives one averaged correction. No face is
        # permanently fixed in isolation; all impacted adjacent faces are included.
        def excess(rows):
            return max(max(0,rows[f]["residual_m"]-bounds[f]) for f in affected)
        used=0
        for i in range(steps):
            rows=measure(candidate)
            if excess(rows)<=slack: break
            corr={v:[] for v in movable}
            for f in affected:
                ids=faces[f]; points=[candidate["vertices"][v] for v in ids]
                c,n=plane(points)
                for v,p in zip(ids,points):
                    if v in movable:
                        corr[v].append(mul(n,-dot(sub(p,c),n)))
            for v in sorted(movable):
                if corr[v]:
                    p=add(candidate["vertices"][v],mul(mean(corr[v]),relax))
                    d=sub(p,proposed[v]); length=math.hypot(*d)
                    if length>max_adjust: p=add(proposed[v],mul(d,max_adjust/length))
                    candidate["vertices"][v]=p
            used=i+1
        after=measure(candidate)
        receipt.update(iterations=used,attempted=after,attempted_sha256=fingerprint(candidate),
                       max_solver_adjustment_m=max(math.dist(candidate["vertices"][v],proposed[v]) for v in movable),
                       max_total_displacement_m=max(math.dist(candidate["vertices"][v],vertices[v]) for v in movable))
        validate(candidate)
        reasons=[]
        for f,q in after.items():
            b=before[f]
            if q["residual_m"]>bounds[f]+slack: reasons.append(f+":planarity")
            if f in affected:
                if q["min_edge_m"]<min(min_edge,b["min_edge_m"]): reasons.append(f+":edge_length")
                if q["edge_ratio"]>b["edge_ratio"]*max_ratio_growth: reasons.append(f+":edge_ratio")
                if dot(q["normal"],b["normal"])<math.cos(math.radians(max_normal_angle)): reasons.append(f+":normal_change")
                if q["min_signed_corner_m2"]<=0: reasons.append(f+":nonconvex_or_fold")
        if receipt["max_total_displacement_m"]>max_total: reasons.append("displacement_budget")
        if not all(candidate["vertices"][v]==vertices[v] for v in locked): reasons.append("fixed_vertex_changed")
        if reasons: return reject("; ".join(reasons))
        receipt.update(decision="committed",after=after,after_sha256=fingerprint(candidate))
        return candidate,receipt
    except (ValueError,KeyError,TypeError,ArithmeticError) as exc:
        return reject(str(exc))

def verify_actual(state,receipt):
    """Recompute same metric on mapped Blender float coordinates."""
    require(receipt["decision"]=="committed","constraint transaction not committed")
    rows=measure(state)
    require(set(rows)==set(receipt["bounds_m"]),"actual face set differs")
    failures=[f for f in rows if rows[f]["residual_m"]>receipt["bounds_m"][f]+1.1e-5]
    # float32 tolerance is separate from the authoring solver; never changes original geometry.
    return {"passed":not failures,"violations":failures,"float_margin_m":1.1e-5,"faces":rows}

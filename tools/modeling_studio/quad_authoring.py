"""Strict quad authoring extension for Modeling Studio; no aesthetic auto-approval."""
import hashlib
import json
import math
from pathlib import Path
from copy import deepcopy

STAGES = ("silhouette", "volume", "planes", "frame", "armor", "detail")
VIEWS = ("front", "back", "left", "right", "top", "bottom", "front_3q", "back_3q")

def require(ok, message):
    if not ok:
        raise ValueError("quad_authoring: " + message)

def digest(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def xyz(v):
    require(isinstance(v, (list, tuple)) and len(v) == 3 and
            all(type(x) in (float, int) and math.isfinite(x) for x in v), "invalid XYZ")
    return list(v)

def sub(a, b):
    return [x-y for x,y in zip(a,b)]

def cross(a,b):
    return [a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]

def dot(a,b):
    return sum(x*y for x,y in zip(a,b))

def cap(ring):
    # A planar strictly convex even loop can be partitioned without new vertices.
    n=len(ring)
    normal=cross(sub(ring[1],ring[0]),sub(ring[2],ring[1]))
    length=math.hypot(*normal)
    require(length>1e-12, "degenerate cap")
    normal=[x/length for x in normal]
    scale=max(math.dist(a,b) for a in ring for b in ring)
    require(all(abs(dot(sub(p,ring[0]),normal))<=max(1e-9,scale*1e-6) for p in ring), "cap must be planar")
    for i in range(n):
        # Every other vertex must lie on the interior side of every edge.
        a,b=ring[i],ring[(i+1)%n]
        require(all(dot(cross(sub(b,a),sub(p,a)),normal)>1e-12
                    for j,p in enumerate(ring) if j not in (i,(i+1)%n)), "cap must be strictly convex and ordered")
    return [[0,i,i+1,i+2] for i in range(1,n-2,2)]

def quad_loft(rings):
    require(isinstance(rings,list) and len(rings)>=2, "at least two rings")
    rings=[[xyz(v) for v in r] for r in rings]
    n=len(rings[0])
    require(4<=n<=256 and n%2==0 and all(len(r)==n for r in rings), "equal even ring counts required")
    faces=[list(reversed(f)) for f in cap(rings[0])]
    for j in range(len(rings)-1):
        for i in range(n):
            a=j*n+i
            b=j*n+(i+1)%n
            faces.append([a,b,b+n,a+n])
    faces.extend([[i+(len(rings)-1)*n for i in f] for f in cap(rings[-1])])
    return [p for r in rings for p in r], faces

def edit_mesh(part, edits):
    vertices=[xyz(v) for v in part["vertices"]]
    faces=part["faces"]
    for edit in edits:
        mode=edit["select"]
        ids=edit["indices"]
        require(isinstance(ids,list) and ids and all(type(i) is int for i in ids), "invalid selection")
        if mode=="face":
            require(all(0<=i<len(faces) for i in ids), "face index out of range")
            ids=sorted({v for i in ids for v in faces[i]})
        elif mode=="edge":
            require(len(ids)==2 and any(set(ids)=={a,b} for f in faces for a,b in zip(f,f[1:]+f[:1])), "edge not found")
        else:
            require(mode=="vertex","unknown selection")
        require(all(0<=i<len(vertices) for i in ids), "vertex index out of range")
        delta=xyz(edit["delta"])
        for i in set(ids):
            vertices[i]=xyz([a+b for a,b in zip(vertices[i],delta)])
    part["vertices"]=vertices

def check_prior(cfg, source):
    stage=cfg["stage"]
    require(stage in STAGES,"unknown stage")
    from shape_hierarchy_review import POLICY, require_approval
    policy=cfg.get("shape_hierarchy")
    require(policy is None or policy==POLICY,"unknown shape hierarchy policy")
    if stage==STAGES[0]:
        return
    prior=Path(source).parent / cfg["prior_review"]
    review=json.loads(prior.read_text(encoding="utf-8"))
    require(review.get("decision")=="accepted_for_next_stage" and
            all(isinstance(review.get(k),str) and review[k].strip()
                for k in ("reviewer","observation","correction_history")), "explicit prior review required")
    evidence_path=prior.parent / review["evidence"]
    require(digest(evidence_path)==review["evidence_sha256"],"prior evidence hash mismatch")
    evidence=json.loads(evidence_path.read_text(encoding="utf-8"))
    require(evidence["stage"]==STAGES[STAGES.index(stage)-1] and evidence["asset_id"]==cfg["asset_id"],"prior stage or asset mismatch")
    require(not evidence.get("blueprint_candidate"),"private candidate cannot authorize next stage")
    require(evidence.get("geometry_gate")=="passed","prior geometry failed")
    expected={"model.blend","model.glb","mesh_report.json","projections.json","quad_geometry.json",*(v+".png" for v in VIEWS)}
    require(expected<=set(evidence["files"]),"missing evidence")
    for name,value in evidence["files"].items():
        path=Path(name)
        require(not path.is_absolute() and ".." not in path.parts,"invalid evidence path")
        require(digest(evidence_path.parent/path)==value,"prior artifact changed: "+name)
    # A hierarchy-enabled chain cannot silently opt out after its first stage.
    if policy==POLICY or evidence.get("shape_hierarchy")==POLICY:
        require(policy==POLICY,"shape hierarchy must continue through later stages")
        require_approval(review,evidence_path)

def compile_quad(spec, source):
    cfg=spec.get("quad_authoring")
    if cfg is None:
        return spec
    require(cfg.get("format")=="SERA_QUAD_AUTHORING_V1","unsupported format")
    require(isinstance(cfg.get("asset_id"),str) and cfg["asset_id"].strip(),"asset ID required")
    check_prior(cfg,source)
    result=deepcopy(spec)
    if cfg.get("shape_hierarchy") is not None:
        # Neutral render is additional review evidence; exported material is unchanged.
        result["clay_review"]=True
    for part in result["parts"]:
        if part["shape"]=="quad_loft":
            part["vertices"],part["faces"]=quad_loft(part.pop("rings"))
            part["shape"]="mesh"
        if "vertex_edits" in part:
            require(part["shape"]=="mesh","edits require explicit mesh or quad loft")
            edit_mesh(part,part.pop("vertex_edits"))
    return result

def geometry_gate(objects, out):
    import bmesh
    rows=[]
    for obj in objects:
        if obj.type!="MESH":
            continue
        data=obj.data
        bm=bmesh.new()
        try:
            bm.from_mesh(data)
            row={"part":obj.name,"faces":len(data.polygons),
                 "non_quads":sum(len(p.vertices)!=4 for p in data.polygons),
                 "smooth_faces":sum(p.use_smooth for p in data.polygons),
                 "non_manifold_edges":sum(not e.is_manifold for e in bm.edges),
                 "degenerate_faces":sum(f.calc_area()<=1e-12 for f in bm.faces),
                 "loose_vertices":sum(not v.link_faces for v in bm.verts),
                 "signed_volume_m3":bm.calc_volume(signed=True),
                 "bounds_local_m":[max(v.co[i] for v in data.vertices)-min(v.co[i] for v in data.vertices) for i in range(3)]}
            row["passed"]=bool(row["faces"]) and row["signed_volume_m3"]>0 and not any(row[k] for k in ("non_quads","smooth_faces","non_manifold_edges","degenerate_faces","loose_vertices"))
            rows.append(row)
        finally:
            bm.free()
    passed=bool(rows) and all(r["passed"] for r in rows)
    (out/"quad_geometry.json").write_text(json.dumps({"passed":passed,"parts":rows,"limits":"No self-intersection, silhouette or aesthetic approval."},indent=2),encoding="utf-8")
    require(passed,"geometry gate failed; see quad_geometry.json")

def seal(spec, out):
    cfg=spec.get("quad_authoring")
    if cfg is None:
        return
    files=["model.blend","model.glb","mesh_report.json","projections.json","quad_geometry.json"]+[v+".png" for v in VIEWS]
    if (out/"design_shell_source.json").is_file():
        require((out/"design_shell_actual.json").is_file(),"missing shell verification")
        require(json.loads((out/"design_shell_actual.json").read_text(encoding="utf-8"))["passed"],"shell verification failed")
        files.extend(["design_shell_source.json","design_shell_report.json","design_shell_actual.json"])
    if spec.get("edit_session") is not None:
        files.extend(["edit_checkpoint.json","edit_resume_design.json","edit_actual_mesh.json"])
        if (out/"edit_constraints.json").is_file():
            require((out/"edit_constraints_actual.json").is_file(),"missing actual constraint receipt")
            require(json.loads((out/"edit_constraints_actual.json").read_text(encoding="utf-8"))["passed"],"actual constraints failed")
            files.extend(["edit_constraints.json","edit_constraints_actual.json"])
        files.extend(str(p.relative_to(out)) for p in sorted((out/"edit_views").glob("*")) if p.is_file())
    if spec.get("blueprint_lock") is not None:
        for n in ("blueprint_lock_design.json","blueprint_lock_actual.json"):
            require(json.loads((out/n).read_text(encoding="utf-8"))["passed"],"blueprint lock failed: "+n)
        files.extend(["blueprint_lock_source.json","blueprint_lock_design.json","blueprint_lock_actual.json"])
        if spec["blueprint_lock"]["geometry"].get("hierarchy") is not None:
            require(json.loads((out/"blueprint_hierarchy_actual.json").read_text(encoding="utf-8"))["passed"],"hierarchy failed")
            files.append("blueprint_hierarchy_actual.json")
        files.extend(str(p.relative_to(out)) for p in sorted((out/"blueprint_inputs").rglob("*")) if p.is_file())
    from shape_hierarchy_review import POLICY, TECH_REPORTS, OPTIONAL_REPORTS, template
    hierarchy=cfg.get("shape_hierarchy")==POLICY
    if hierarchy:
        files.extend(n for n in (*TECH_REPORTS, *OPTIONAL_REPORTS) if n not in files and (out/n).is_file())
        files.extend("clay/"+v+".png" for v in VIEWS)
    evidence={"format":"SERA_QUAD_EVIDENCE_V1","asset_id":cfg["asset_id"],"stage":cfg["stage"],
              "geometry_gate":"passed","visual_review":"pending","files":{n:digest(out/n) for n in files}}
    if (spec.get("blueprint_lock") or {}).get("mode")=="private_candidate":
        evidence["blueprint_candidate"]=True
        evidence["shape_approval"]="pending"
    if hierarchy:
        evidence["shape_hierarchy"]=POLICY
    path=out/"quad_evidence.json"
    path.write_text(json.dumps(evidence,indent=2),encoding="utf-8")
    if hierarchy:
        (out/"shape_hierarchy_review.json").write_text(json.dumps(template(path),ensure_ascii=False,indent=2),encoding="utf-8")

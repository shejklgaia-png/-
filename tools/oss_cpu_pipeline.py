"""CPU-only production candidate orchestration. Existing approved assets remain authoritative."""
import hashlib,json,math,os,shutil,subprocess,sys,time
from pathlib import Path

TOOLS=Path(__file__).resolve().parent
UV_PACKER_BLOB="625649526f603db6523b3ad99544e8c35cb14dcc"
LOD_SCRIPT_BLOB="851e23fc85862b8a17a0244158c6004377f49534"
def sha(p):
    with Path(p).open("rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()
def read(p):return json.loads(Path(p).read_text(encoding="utf-8"))
def write(p,d):
    with Path(p).open("x",encoding="utf-8") as f:json.dump(d,f,ensure_ascii=False,indent=2,allow_nan=False)
def pinned(p,expected):
    p=Path(p)
    if not p.is_absolute():raise ValueError("Reviewed script requires absolute path")
    p=p.resolve(strict=True)
    b=p.read_bytes()
    if hashlib.sha1(b"blob "+str(len(b)).encode()+b"\0"+b).hexdigest()!=expected:raise ValueError("Reviewed adapter blob mismatch")
    return p
def config():
    p=os.environ.get("SERA_OSS_CPU_CONFIG")
    if not p:return {},None
    p=Path(p)
    if not p.is_absolute():raise ValueError("Absolute CPU config path required")
    p=p.resolve(strict=True);d=read(p)
    if d.get("format")!="SERA_OSS_CPU_CONFIG_V8" or d.get("device")!="cpu":raise ValueError("Explicit CPU configuration required")
    if set(d)-{"format","device","uv_packer","lod_script","material_plans"}:raise ValueError("Unknown CPU configuration key")
    return d,p
def row(engine,status,**kw):return {"engine":engine,"status":status,**kw}
def uv(source,out,base,cfg):
    sys.path.insert(0,str(TOOLS/"texture_studio"))
    from uv_improvement import metrics
    from uv_toolkit_proposal import repack
    g=read(source/"face_geometry.json")
    basepath=out/"uv_proposal.json"
    b=metrics(g,read(basepath))
    results=[row("xatlas","baseline_candidate",metrics=b,artifact=basepath.name,sha256=sha(basepath))]
    choice=basepath;winner="xatlas"
    if not cfg.get("uv_packer"):
        results.append(row("UV Toolkit","unavailable",reason="No reviewed fixed packer configured"))
    else:
        try:
            packer=pinned(cfg["uv_packer"],UV_PACKER_BLOB);digest=sha(packer)
            dest=out/"uv_toolkit"
            r=repack(source,basepath,packer,dest)
            candidate=dest/("candidate_%d.json"%r["selected_id"])
            m=metrics(g,read(candidate))
            if sha(packer)!=digest:raise RuntimeError("Packer source changed")
            # Absolute density, occupancy and actual gap are protected, not just relative density.
            guards={"overlap":m["overlap_pairs"]==0,
                    "stretch":m["stretch_p95"]<=b["stretch_p95"]+1e-4,
                    "density_ratio":m["density_ratio_p95_p05"]<=b["density_ratio_p95_p05"]+1e-4,
                    "absolute_density":m["density_p05_px_per_unit"]>=b["density_p05_px_per_unit"]*(1-1e-5),
                    "occupancy":m["occupancy"]>=b["occupancy"]-1e-6,
                    "gap":m["chart_gap_px_capped32"]>=max(3.99,b["chart_gap_px_capped32"]-1e-3),
                    "chart_count":m["charts"]<=b["charts"]}
            improved=(m["stretch_p95"]<b["stretch_p95"]-1e-4 or
                      m["density_ratio_p95_p05"]<b["density_ratio_p95_p05"]-1e-4 or
                      m["density_p05_px_per_unit"]>b["density_p05_px_per_unit"]*(1+1e-5) or
                      m["occupancy"]>b["occupancy"]+1e-6 or
                      m["chart_gap_px_capped32"]>b["chart_gap_px_capped32"]+1e-3 or m["charts"]<b["charts"])
            wins=all(guards.values()) and improved
            results.append(row("UV Toolkit","selected_numeric_candidate" if wins else "retained_baseline",metrics=m,guards=guards,
                               strict_gain=improved,artifact=str(candidate.relative_to(out)),sha256=sha(candidate),attempts=len(r["attempts"])))
            if wins:choice=candidate;winner="UV Toolkit"
        except Exception as e:
            results.append(row("UV Toolkit","blocked",reason=type(e).__name__+": "+str(e)))
    dest=out/"cpu_uv_selected.json";shutil.copyfile(choice,dest)
    return {"status":"candidate_pending_visual","selected_engine":winner,"selected_artifact":dest.name,
            "selected_sha256":sha(dest),"attempts":results,"xatlas_attempts":base["attempts"],
            "limits":["No automatic AI_MANUAL_FACE conversion; original uv_proposal remains intact",
                      "Protected numerical measures are not seam/mip/visual approval"]}
def model(source,out,base,cfg):
    from oss_production import glb,accessor,model as diagnose
    results=[];winner=None
    if not cfg.get("lod_script"):
        return {"status":"diagnostic_only","selected_engine":None,"attempts":[row("meshoptimizer","unavailable",reason="No reviewed Node adapter configured")]}
    try:
        import numpy as np,trimesh,rtree
        script=pinned(cfg["lod_script"],LOD_SCRIPT_BLOB);script_digest=sha(script)
        node=shutil.which("node")
        if not node:raise RuntimeError("Reviewed Node runtime required")
        doc,blob=glb(source)
        if doc.get("skins") or doc.get("animations") or any("targets" in p for m in doc.get("meshes",[]) for p in m["primitives"]):
            raise ValueError("Static non-morph triangle export only")
        if base["triangles"]>100000:raise ValueError("Bounded reference comparison: <=100000 triangles")
        if any(r["degenerate_triangles"] or not r["finite_normals"] for r in base["primitives"]):raise ValueError("Repair original geometry before LOD")
        # Local geometry and scene identity guard; conservative rejection on reordered nodes/materials.
        def scene_key(d):
            return (d.get("scene",0),[(s.get("nodes",[])) for s in d.get("scenes",[])],
                    [{k:n.get(k,v) for k,v in {"name":"","mesh":None,"children":[],"matrix":None,
                     "translation":[0,0,0],"rotation":[0,0,0,1],"scale":[1,1,1],"camera":None}.items()} for n in d.get("nodes",[])])
        def mesh_arrays(d,b,p):
            v=accessor(d,b,p["attributes"]["POSITION"]).astype(float)
            i=accessor(d,b,p["indices"]).reshape(-1) if "indices" in p else np.arange(len(v))
            return v,i.reshape(-1,3).astype(np.int64)
        def points(m):
            q=np.concatenate((m.vertices,m.triangles_center),axis=0)
            if len(q)>2048:q=q[np.linspace(0,len(q)-1,2048,dtype=int)]
            return q
        def distances(a,b):
            return float(max(trimesh.proximity.closest_point(b,points(a))[1].max(),trimesh.proximity.closest_point(a,points(b))[1].max()))
        for ratio in (.75,.5):
            folder=out/("lod_%02d"%int(ratio*100));t=time.monotonic()
            try:
                env=os.environ.copy();env.update(CUDA_VISIBLE_DEVICES="",HIP_VISIBLE_DEVICES="",ROCR_VISIBLE_DEVICES="")
                proc=subprocess.run([node,str(script),str(source),str(folder),str(ratio)],env=env,capture_output=True,text=True,timeout=75)
                if proc.returncode:raise RuntimeError(proc.stderr[-1200:] or "Node adapter failed")
                ev=read(folder/"lod_evidence.json");p=folder/"candidate.glb"
                if ev["source_sha256"]!=sha(source) or ev["candidate_sha256"]!=sha(p):raise ValueError("LOD receipt hash mismatch")
                m=diagnose(p,folder)
                guards={"adapter":ev["status"]=="numeric_candidate_pending_visual",
                        "triangles":m["triangles"]<base["triangles"],
                        "bytes":p.stat().st_size<source.stat().st_size,
                        "normals":all(r["finite_normals"] and not r["degenerate_triangles"] for r in m["primitives"])}
                errors=[]
                if all(guards.values()):
                    d,b=glb(p)
                    guards["scene_identity"]=scene_key(doc)==scene_key(d)
                    guards["mesh_count"]=len(doc["meshes"])==len(d["meshes"])
                    if guards["scene_identity"] and guards["mesh_count"]:
                        for x,y in zip(doc["meshes"],d["meshes"]):
                            if len(x["primitives"])!=len(y["primitives"]):raise ValueError("Primitive identity changed")
                            for u,v in zip(x["primitives"],y["primitives"]):
                                if u.get("material")!=v.get("material") or set(u["attributes"])!=set(v["attributes"]):raise ValueError("Material/attribute identity changed")
                                av,af=mesh_arrays(doc,blob,u);bv,bf=mesh_arrays(d,b,v)
                                aa=trimesh.Trimesh(vertices=av,faces=af,process=False);bb=trimesh.Trimesh(vertices=bv,faces=bf,process=False)
                                scale=float(np.linalg.norm(np.ptp(av,axis=0)))
                                if scale<=0:raise ValueError("Zero primitive extent")
                                errors.append(distances(aa,bb)/scale)
                        guards["sampled_surface_error"]=bool(errors) and max(errors)<=.01
                    else:guards["sampled_surface_error"]=False
                ok=all(guards.values())
                r=row("meshoptimizer","numeric_candidate_pending_visual" if ok else "rejected_numeric",
                      ratio=ratio,guards=guards,triangles=m["triangles"],bytes=p.stat().st_size,
                      max_sampled_local_error=max(errors) if errors else None,artifact=str(p.relative_to(out)),sha256=sha(p),seconds=time.monotonic()-t)
                results.append(r)
                if ok and (winner is None or (r["triangles"],r["bytes"])<(winner["triangles"],winner["bytes"])):winner=r
            except Exception as e:results.append(row("meshoptimizer","blocked",ratio=ratio,reason=type(e).__name__+": "+str(e)))
        if sha(script)!=script_digest:raise RuntimeError("LOD adapter changed")
    except Exception as e:
        winner=None
        results.append(row("meshoptimizer","blocked",reason=type(e).__name__+": "+str(e)))
    return {"status":"candidate_pending_visual" if winner else "retained_original",
            "selected_engine":"meshoptimizer" if winner else None,"selected_artifact":winner["artifact"] if winner else None,
            "selected_sha256":winner["sha256"] if winner else None,"attempts":results,
            "limits":["Export LOD only; no quad source edit","1% local sampled surface bound is provisional; not exact Hausdorff",
                      "No complete topology, UV appearance, material semantics or attachment certification"]}
def motion(source,out,base,cfg):
    import numpy as np
    from scipy.spatial.transform import Rotation,Slerp
    from oss_production import glb,accessor
    doc,blob=glb(source);tracks=[]
    for ai,a in enumerate(doc.get("animations",[])):
        for c in a["channels"]:
            if c["target"]["path"]!="rotation":continue
            s=a["samplers"][c["sampler"]]
            if s.get("interpolation","LINEAR")!="LINEAR":
                return {"status":"diagnostic_only","attempts":[row("SciPy","unsupported",reason="Non-LINEAR rotation; preserve original")]}
            t=accessor(doc,blob,s["input"]).reshape(-1).astype(float);q=accessor(doc,blob,s["output"]).astype(float)
            if len(t)<2:continue
            tracks.append((ai,c["target"]["node"],t,Rotation.from_quat(q)))
    if not tracks:return {"status":"diagnostic_only","attempts":[row("SciPy","unmeasured",reason="No multi-key rotation tracks")]}
    if sum(len(x[2]) for x in tracks)>100000:return {"status":"diagnostic_only","attempts":[row("SciPy","blocked",reason="Rotation key budget")]}
    attempts=[];selected=None
    for fps in (60,120):
        maxerr=0.;payload=[];total=0
        for ai,node,t,r in tracks:
            n=max(1,int(math.ceil((t[-1]-t[0])*fps-1e-5)));total+=n+1
            if total>100000:break
            original=Slerp(t,r);ts=np.linspace(t[0],t[-1],n+1)
            sampled=original(ts);reconstructed=Slerp(ts,sampled)
            review=np.unique(np.concatenate((t,(t[1:]+t[:-1])/2,ts,(ts[1:]+ts[:-1])/2)))
            err=float(np.max((original(review).inv()*reconstructed(review)).magnitude())*180/np.pi)
            maxerr=max(maxerr,err)
            q=sampled.as_quat()
            for i in range(1,len(q)):
                if np.dot(q[i-1],q[i])<0:q[i]*=-1
            payload.append({"animation":ai,"node":node,"times":ts.tolist(),"quaternions_xyzw":q.tolist(),"sampled_error_deg":err})
        if total>100000:attempts.append(row("SciPy","blocked",fps=fps,reason="Sample budget"));continue
        path=out/("rotation_%dfps.json"%fps)
        write(path,{"format":"SERA_ROTATION_REFERENCE_V8","tracks":payload,"source_sha256":sha(source),"quality_approved":False})
        ok=maxerr<=.25
        r=row("SciPy","numeric_candidate_pending_visual" if ok else "rejected_numeric",fps=fps,max_sampled_error_deg=maxerr,
              samples=total,artifact=path.name,sha256=sha(path))
        attempts.append(r)
        if ok and selected is None:selected=r
    return {"status":"candidate_pending_visual" if selected else "retained_original",
            "selected_engine":"SciPy" if selected else None,"selected_artifact":selected["artifact"] if selected else None,
            "selected_sha256":selected["sha256"] if selected else None,"attempts":attempts,
            "limits":["Sampled representation error <=0.25 degrees is provisional, not a continuous bound",
                      "Rotation reference only; no automatic smoothing, rig rewrite, contact/hinge/twist approval"]}
def texture(source,out,base,cfg):
    plans=cfg.get("material_plans",{})
    if not isinstance(plans,dict):raise ValueError("material_plans must map source SHA to plan path")
    plan=plans.get(sha(source))
    if not plan:return {"status":"diagnostic_only","attempts":[row("Texsta CPU masks","unavailable",reason="No authored plan for exact albedo SHA; no inferred paint")]}
    p=Path(plan)
    if not p.is_absolute():raise ValueError("Absolute reviewed material plan required")
    sys.path.insert(0,str(TOOLS/"texture_studio"))
    from material_maps import bake
    result=bake(p,source,out/"material_maps")
    return {"status":"candidate_pending_visual","selected_engine":"Texsta CPU masks",
            "selected_artifact":"material_maps/orm.png","selected_sha256":result["outputs"]["orm.png"],
            "attempts":[row("Texsta CPU masks","candidate_pending_visual",regions=result["regions"],outputs=result["outputs"])],
            "limits":["Authored scalar material masks only; OpenCV edge map is diagnostic, not an optimization score",
                      "No automatic albedo repaint or UV/native render approval"]}
def integrate(kind,source,out,base):
    from oss_production import inputs
    paths=inputs(kind,source);before={str(p):sha(p) for p in paths}
    cfg={};cp=None
    try:
        cfg,cp=config()
        if cp:before[str(cp)]=sha(cp)
        report=globals()[kind](source,out,base,cfg)
    except Exception as e:report={"status":"blocked","attempts":[row(kind,"blocked",reason=type(e).__name__+": "+str(e))]}
    if any(sha(p)!=h for p,h in before.items()):raise RuntimeError("CPU pipeline input changed; quarantine")
    report.update(format="SERA_OSS_CPU_PIPELINE_V8",kind=kind,device="cpu",inputs_sha256=before,
                  quality_approved=False,automatic_source_edit=False)
    write(out/"cpu_pipeline.json",report)
    return report

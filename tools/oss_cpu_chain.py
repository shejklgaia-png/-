"""SERA CPU reference intake V9. Explicit author inputs, fixed adapters, new outputs only.
These are production reference branches, not approval or automatic edits to a SERA asset.
"""
import argparse,hashlib,json,os,subprocess,sys
from pathlib import Path
TOOLS=Path(__file__).resolve().parent
ADAPTERS={
 "model":("tools/oss_v8/triposr_cpu.py","10a4d9beba67cd19779fd4d1002a6e68ef86d875"),
 "paint":("tools/oss_v7/open_painter_layers.py","4659b61f4a6dc9a88c4daecab54dd5f19baf1ed8"),
 "motion":("tools/oss_v7/freemocap_reference.py","140627bfce0d32a4ab2c5977c08f643ba4a87122")}
def sha(p):
    with p.open("rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()
def read(p):return json.loads(p.read_text(encoding="utf-8"))
def write(p,d):
    with p.open("x",encoding="utf-8") as f:json.dump(d,f,ensure_ascii=False,indent=2,allow_nan=False)
def absolute(v):
    p=Path(v)
    if not p.is_absolute():raise ValueError("Explicit absolute reviewed path required")
    return p.resolve(strict=True)
def blob(p):
    b=p.read_bytes();return hashlib.sha1(b"blob "+str(len(b)).encode()+b"\0"+b).hexdigest()
def check_receipt(p,expected):
    r=read(p)
    if r.get("quality_approved") is not False or r.get("status") not in expected:raise ValueError("Unexpected adapter receipt")
    for key,h in r.get("inputs_sha256",{}).items():
        if sha(absolute(key))!=h:raise ValueError("Adapter source changed")
    return r
def invoke(args,log,timeout=600):
    env=os.environ.copy();env.update(CUDA_VISIBLE_DEVICES="",HIP_VISIBLE_DEVICES="",ROCR_VISIBLE_DEVICES="",HF_HUB_OFFLINE="1",TRANSFORMERS_OFFLINE="1",PYTHONDONTWRITEBYTECODE="1")
    with log.open("x",encoding="utf-8") as f:
        subprocess.run([str(x) for x in args],env=env,stdout=f,stderr=subprocess.STDOUT,check=True,timeout=timeout)
def check_outputs(folder,receipt):
    result={}
    for name,h in receipt["outputs"].items():
        p=(folder/name).resolve(strict=True)
        if not p.is_relative_to(folder) or not p.is_file() or sha(p)!=h:raise ValueError("Output hash/path mismatch")
        result[name]=h
    return result
def diagnose(kind,p,out):
    from oss_production import run
    r=run(kind,p,out)
    if r["status"]!="candidate_ready":raise RuntimeError("Required CPU diagnostic not available: "+str(r.get("error",r["status"])))
    return r
def execute(plan,out):
    plan=plan.resolve(strict=True);out=out.resolve()
    d=read(plan)
    if d.get("format")!="SERA_CPU_REFERENCE_JOB_V9" or d.get("device")!="cpu":raise ValueError("Explicit CPU reference job required")
    kind=d["kind"]
    if kind not in {"model","paint","motion","pbr","parts_uv"}:raise ValueError("Unknown route")
    paths={str(plan):sha(plan)}
    def inp(k):
        p=absolute(d[k])
        if p.is_file():paths[str(p)]=sha(p)
        return p
    def executable(k):
        # Preserve a venv interpreter symlink path so pyvenv.cfg remains effective.
        p=Path(d[k])
        if not p.is_absolute() or not p.is_file() or not os.access(p,os.X_OK):raise ValueError("Reviewed executable path required")
        paths[str(p)]=sha(p)
        return p
    if out.exists():raise ValueError("New output required")
    out.mkdir(parents=True,exist_ok=False)
    report={"format":"SERA_CPU_REFERENCE_RECEIPT_V9","kind":kind,"device":"cpu","quality_approved":False,"automatic_source_edit":False,"status":"blocked"}
    try:
        if kind in ADAPTERS:
            base=inp("create_tool");rel,digest=ADAPTERS[kind];script=(base/rel).resolve(strict=True)
            if not script.is_relative_to(base) or blob(script)!=digest:raise ValueError("Unreviewed adapter blob")
            paths[str(script)]=sha(script);python=executable("python");checkout=inp("upstream")
        if kind=="model":
            source=inp("image");weights=inp("weights");dino=inp("dino_config")
            resolution=int(d.get("resolution",64))
            if resolution not in (64,96,128):raise ValueError("Unsupported grid")
            for name in ("config.yaml","model.ckpt"):
                p=weights/name;paths[str(p)]=sha(p)
            folder=out/"reference"
            invoke([python,script,checkout,weights,dino,source,folder,"--config-sha256",paths[str(weights/"config.yaml")],"--dino-sha256",paths[str(dino)],"--resolution",resolution],out/"adapter.log")
            r=check_receipt(folder/"receipt.json",{"triangle_reference_pending_visual"})
            p=folder/"reference.glb"
            if sha(p)!=r["candidate_sha256"] or not r["positive_volume_verified"]:raise ValueError("Invalid reference mesh")
            diag=diagnose("model",p,out/"oss_model")
            if any(x["degenerate_triangles"] or not x["finite_normals"] for x in diag["metrics"]["primitives"]):raise ValueError("Reference geometry invalid")
            blender=executable("blender")
            invoke([blender,"--background","--factory-startup","--disable-autoexec","--python-exit-code","1","--python",TOOLS/"modeling_studio"/"reference_intake.py","--",p,out/"modesta_reference"],out/"blender.log",180)
            br=check_receipt(out/"modesta_reference"/"receipt.json",{"reference_pending_visual"})
            if br["source_sha256"]!=sha(p) or br["blend_sha256"]!=sha(out/"modesta_reference"/"reference.blend"):raise ValueError("Modesta reference hash mismatch")
            report.update(status="reference_pending_visual",artifact="modesta_reference/reference.blend",reference_sha256=sha(p),triangles=r["triangles"],model_diagnostic_sha256=sha(out/"oss_model"/"receipt.json"),limits=["Imported triangle reference, not authoring quad source","Unseen geometry inferred; part boundaries, joint design, authoring and approval separate"])
        elif kind=="paint":
            source=inp("albedo");paintplan=inp("paint_plan");p=read(paintplan)
            if sha((paintplan.parent/p["albedo"]).resolve())!=sha(source):raise ValueError("Paint plan not tied to exact albedo")
            folder=out/"paint"
            invoke([python,script,checkout,paintplan,folder],out/"adapter.log",180)
            r=check_receipt(folder/"receipt.json",{"candidate_pending_visual"})
            maps=check_outputs(folder,r)
            if set(maps)!={"albedo.png","orm.png","occlusion.png","roughness.png","metallic.png"}:raise ValueError("Missing paint output")
            diag=diagnose("texture",folder/"albedo.png",out/"oss_texture")
            report.update(status="candidate_pending_visual",artifact="paint/albedo.png",outputs=maps,protected_pixels=r["protected_pixels"],layers=r["layers"],limits=["Author masks only; no automatic UV/paint approval","Texture diagnostics do not certify visual quality"])
        elif kind=="motion":
            source=inp("points");manifest=inp("manifest");mapping=inp("hinge_mapping")
            folder=out/"mocap"
            invoke([python,script,checkout,source,manifest,folder],out/"adapter.log",180)
            r=check_receipt(folder/"receipt.json",{"reference_pending_review"});check_outputs(folder,r)
            from motion_lab.reference_hinge import convert
            target=convert(folder,mapping,out/"motion_reference.json")
            report.update(status="reference_pending_visual",artifact="motion_reference.json",frames=r["frames"],held_samples=r["held_samples"],hinges=target["hinges"],limits=["Explicit planar hinge reference only","No rig write, contact solve, or motion acceptance"])
        elif kind=="pbr":
            source=inp("blend");blender=executable("blender")
            args=[blender,"--background","--disable-autoexec",source,"--python-exit-code","1","--python",TOOLS/"texture_studio"/"cpu_pbr_bake.py","--","--object",d["object"],"--output",out/"maps","--size",1024]
            for name in d.get("occluders",[]):args+=["--occluder",name]
            invoke(args,out/"adapter.log",300)
            r=check_receipt(out/"maps"/"receipt.json",{"candidate_pending_visual"});maps=check_outputs(out/"maps",r)
            if r["source_sha256"]!=paths[str(source)]:raise ValueError("Bake source mismatch")
            report.update(status="candidate_pending_visual",artifact="maps/orm.png",outputs=maps,limits=["Existing authored UV only; no albedo rewrite or automatic approval"])
        else:
            hand=inp("handoff")
            for n in ("face_geometry.json","handoff.json"):paths[str(hand/n)]=sha(hand/n)
            r=diagnose("uv",hand,out/"oss_uv");u=read(out/"oss_uv"/"cpu_pipeline.json")
            if u["status"]!="candidate_pending_visual":raise ValueError("No valid UV candidate")
            p=out/"oss_uv"/u["selected_artifact"]
            if sha(p)!=u["selected_sha256"]:raise ValueError("UV selection hash mismatch")
            report.update(status="candidate_pending_visual",artifact=str(p.relative_to(out)),selected_engine=u["selected_engine"],limits=["Parts Factory reference candidate only; manual V4 gate mandatory"])
        report["artifact_sha256"]=sha(out/report["artifact"])
    except Exception as e:report.update(status="blocked",error=type(e).__name__+": "+str(e));report.pop("artifact",None)
    if any(sha(Path(k))!=v for k,v in paths.items()):report.update(status="quarantined",error="Input changed");report.pop("artifact",None);report.pop("artifact_sha256",None)
    report["inputs_sha256"]=paths
    write(out/"chain_receipt.json",report)
    if report["status"] in {"blocked","quarantined"}:raise RuntimeError(report["error"])
    return report
if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("plan",type=Path);p.add_argument("output",type=Path)
    a=p.parse_args();print(json.dumps(execute(a.plan,a.output),ensure_ascii=False))

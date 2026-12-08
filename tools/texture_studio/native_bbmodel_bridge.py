"""Run the real Texsta Godot UV/bake kernel on rigid BBMODEL meshes.
Flat face-color production only; never overwrite the source or silently triangulate it.
"""
import argparse
import base64
import copy
import hashlib
import io
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import uuid

from PIL import Image
import numpy as np
from shapely.geometry import Polygon
from shapely.strtree import STRtree

ROOT = Path(__file__).resolve().parents[2]
MAX_TRIANGLES = 5000
SIZE = 1024

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def write_json(path, obj):
    path.write_text(json.dumps(obj, ensure_ascii=False, separators=(",", ":"), allow_nan=False), encoding="utf-8")

def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))

def open_texture(t):
    src = t.get("source", "")
    if not src.startswith("data:image/png;base64,"):
        raise ValueError("Only embedded PNG input textures are supported")
    return Image.open(io.BytesIO(base64.b64decode(src.split(",", 1)[1], validate=True))).convert("RGBA")

def uv_size(model, t):
    return (t.get("uv_width") or model["resolution"]["width"],
            t.get("uv_height") or model["resolution"]["height"])

def sample_face(model, face, images):
    idx = face.get("texture")
    if type(idx) is not int:
        return None
    if not 0 <= idx < len(images):
        raise ValueError("Invalid texture index")
    im = images[idx]
    w,h = uv_size(model,model["textures"][idx])
    coords = np.asarray([face["uv"][k] for k in face["vertices"]],float)
    samples = []
    # Inset centroid samples of each authored fan triangle.
    for k in range(1,len(coords)-1):
        tri = coords[[0,k,k+1]]
        for weights in ([1/3,1/3,1/3],[.6,.2,.2],[.2,.6,.2],[.2,.2,.6]):
            u,v = np.asarray(weights) @ tri
            rgba = im.getpixel((min(im.width-1,max(0,int(u/w*im.width))),
                                min(im.height-1,max(0,int(v/h*im.height)))))
            samples.append(rgba)
    if not samples or any(s[3] != 255 for s in samples):
        return None
    # This CLI must not flatten a detailed or translucent source by accident.
    if any(s != samples[0] for s in samples):
        return None
    return list(samples[0][:3])

def triangles(element, face, fid, rgb):
    keys = face["vertices"]
    if len(keys)<3 or len(set(keys))!=len(keys):
        return None
    pts = np.array([element["vertices"][k] for k in keys],float)
    pts += np.asarray(element.get("origin",[0,0,0]),float)
    if not np.isfinite(pts).all():
        raise ValueError("Nonfinite geometry")
    cross = np.cross(pts[1:-1]-pts[0],pts[2:]-pts[0])
    if np.any(np.linalg.norm(cross,axis=1) <= 2e-6):
        return None
    # Fan is used only for convex ordered original faces.
    normal = cross.sum(axis=0)
    if np.linalg.norm(normal)<1e-8 or np.any(cross @ normal <= 0):
        return None
    if len(keys)>3:
        edges=np.roll(pts,-1,axis=0)-pts
        if np.any(np.cross(edges,np.roll(edges,-1,axis=0))@normal < -1e-9):
            return None
    return [{"face":fid,"keys":[keys[0],keys[k],keys[k+1]],
             "p":pts[[0,k,k+1]].tolist(),"rgb":rgb}
            for k in range(1,len(keys)-1)]

def prepare(source, work, density):
    m=read_json(source)
    if m.get("meta",{}).get("model_format")!="free" or not m.get("textures"):
        raise ValueError("Expected textured generic BBMODEL")
    images=[open_texture(t) for t in m["textures"]]
    sha=digest(source)
    refs=[]; batches=[]; surfaces=[]; count=0; skipped=[]
    def flush():
        nonlocal surfaces,count
        if surfaces:
            n=len(batches)
            job={"format":"SERA_TEXSTA_BBMODEL_JOB_V1","source_sha256":sha,
                 "batch":n,"density":density,"surfaces":surfaces}
            path=work/f"job_{n:03d}.json"
            write_json(path,job)
            batches.append({"batch":n,"triangles":count,"job_sha256":digest(path)})
        surfaces=[];count=0
    for e in m["elements"]:
        if e.get("type")!="mesh":
            raise ValueError("Only rigid mesh elements supported")
        rows=[]
        for key,face in e["faces"].items():
            fid=len(refs);refs.append([e["uuid"],key])
            rgb=sample_face(m,face,images)
            tri=triangles(e,face,fid,rgb) if rgb is not None else None
            if tri is None:
                skipped.append([fid,"non-flat/transparent/untextured or degenerate/nonconvex"])
                continue
            if count+len(rows)+len(tri)>MAX_TRIANGLES:
                if rows:
                    surfaces.append({"element":e["uuid"],"triangles":rows})
                    count+=len(rows);rows=[]
                flush()
            rows.extend(tri)
        if rows:
            surfaces.append({"element":e["uuid"],"triangles":rows});count+=len(rows)
    flush()
    if not batches:
        raise ValueError("No supported flat-color faces")
    manifest={"source_sha256":sha,"refs":refs,"skipped":skipped,"batches":batches}
    write_json(work/"manifest.json",manifest)
    return manifest

def apply(source, work, out, manifest, allow_partial=False):
    if digest(source)!=manifest["source_sha256"]:
        raise ValueError("Source changed")
    m=read_json(source)
    original=copy.deepcopy(m)
    emap={e["uuid"]:e for e in m["elements"]}
    # Keep old textures and adjust old UV coordinate convention, including skipped faces.
    for e in m["elements"]:
        for f in e["faces"].values():
            idx=f.get("texture")
            if type(idx) is int:
                w,h=uv_size(original,original["textures"][idx])
                f["uv"]={k:[p[0]*SIZE/w,p[1]*SIZE/h] for k,p in f["uv"].items()}
    m["resolution"]={"width":SIZE,"height":SIZE}
    for t in m["textures"]:
        t["uv_width"]=t["uv_height"]=SIZE
    skipped={int(row[0]):row[1] for row in manifest["skipped"]}
    painted=set();reports=[]
    for b in manifest["batches"]:
        n=b["batch"];jobpath=work/f"job_{n:03d}.json";rp=work/f"result_{n:03d}.json"
        if digest(jobpath)!=b["job_sha256"]:
            raise ValueError("Job changed")
        job=read_json(jobpath);r=read_json(rp)
        if r.get("format")!="SERA_TEXSTA_NATIVE_RESULT_V1" or r["source_sha256"]!=manifest["source_sha256"] or r["batch"]!=n or r["mode"]!="face-paint-v24":
            raise ValueError("Native receipt mismatch")
        expect=[row for s in job["surfaces"] for row in s["triangles"]]
        if len(expect)!=len(r["rows"]) or len(expect)!=b["triangles"]:
            raise ValueError("Triangle coverage mismatch")
        mapping={};conflicts=set();polys=[]
        for a,z in zip(expect,r["rows"]):
            if a["face"]!=z["face"] or a["keys"]!=z["keys"]:
                raise ValueError("Native corner identity mismatch")
            uv=np.asarray(z["uv"],float)
            if uv.shape!=(3,2) or not np.isfinite(uv).all() or uv.min()<0 or uv.max()>1:
                raise ValueError("Invalid native UV")
            poly=Polygon(uv)
            if not poly.is_valid or poly.area<=1e-14:
                raise ValueError("Collapsed native UV")
            polys.append(poly)
            corners=mapping.setdefault(a["face"],{})
            for k,v in zip(z["keys"],uv):
                if k in corners and np.linalg.norm(corners[k]-v)>1e-6:
                    conflicts.add(a["face"])
                corners[k]=v
        tree=STRtree(polys)
        for i,p in enumerate(polys):
            for j in tree.query(p):
                j=int(j)
                if j>i and p.intersection(polys[j]).area>1e-10:
                    raise ValueError(f"Native UV positive overlap batch {n}, triangles {i}/{j}")
        image_path=rp.with_suffix(".png")
        im=Image.open(image_path).convert("RGBA")
        if im.size!=(r["side"],r["side"]) or not 64<=r["side"]<=SIZE:
            raise ValueError("Native atlas dimensions invalid")
        # Preserve native image at source size; normalize display UV to common 1024.
        # Upscaling does not create more texture information.
        if im.size!=(SIZE,SIZE):
            im=im.resize((SIZE,SIZE),Image.Resampling.NEAREST)
        png=io.BytesIO();im.save(png,format="PNG")
        tex=copy.deepcopy(original["textures"][0])
        name=f"texsta_native_{n:03d}.png"
        tex.update(name=name,path="",folder="",id=str(len(m["textures"])),uuid=str(uuid.uuid4()),
                   width=SIZE,height=SIZE,uv_width=SIZE,uv_height=SIZE,internal=True,saved=True,
                   source="data:image/png;base64,"+base64.b64encode(png.getvalue()).decode("ascii"))
        tex_idx=len(m["textures"]);m["textures"].append(tex)
        for fid,corners in mapping.items():
            uid,key=manifest["refs"][fid]
            f=emap[uid]["faces"][key]
            if fid in conflicts or set(corners)!=set(f["vertices"]):
                skipped[fid]="native UV seam inside original polygon; preserved original face/UV"
                continue
            f["uv"]={k:(v*SIZE).tolist() for k,v in corners.items()}
            f["texture"]=tex_idx;painted.add(fid)
        reports.append({"batch":n,"triangles":len(expect),"charts":r["charts"],"density":r["density"],
                        "native_size":r["side"],"engine":r["engine"],"mode":r["mode"],
                        "native_png_sha256":digest(image_path),"overlap_threshold":1e-10,"overlap_pairs":0,
                        "original_polygon_conflicts":len(conflicts)})
    if len(painted)+len(skipped)!=len(manifest["refs"]) or painted.intersection(skipped):
        raise ValueError("Face coverage inconsistent")
    if skipped and not allow_partial:
        raise ValueError(f"{len(skipped)} faces need manual review; use --allow-partial explicitly")
    # Drop unused textures only, then remap indices. Preserve all non-UV data exactly.
    used=sorted({f["texture"] for e in m["elements"] for f in e["faces"].values() if type(f.get("texture")) is int})
    remap={v:i for i,v in enumerate(used)}
    m["textures"]=[m["textures"][i] for i in used]
    for i,t in enumerate(m["textures"]):
        t["id"]=str(i)
    for e in m["elements"]:
        for f in e["faces"].values():
            if type(f.get("texture")) is int:f["texture"]=remap[f["texture"]]
    def protected(x):
        x=copy.deepcopy(x)
        for k in ("textures","resolution"):x.pop(k,None)
        for e in x["elements"]:
            for f in e["faces"].values():
                f.pop("uv",None);f.pop("texture",None)
        return x
    if protected(m)!=protected(original):
        raise ValueError("Protected geometry/hierarchy/animation changed")
    if out.exists():raise FileExistsError(out)
    write_json(out,m)
    report={"source_sha256":manifest["source_sha256"],"output_sha256":digest(out),
            "native_kernel_sha256":digest(ROOT/"scripts/sera_texture_uv.gd"),
            "protected_data_unchanged":True,"native_faces":len(painted),
            "original_faces":len(manifest["refs"]),"preserved_faces":[[manifest["refs"][i],why] for i,why in sorted(skipped.items())],
            "batches":reports,"visual_review":"pending","partial":bool(skipped)}
    write_json(work/"production_receipt.json",report)
    return report

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("source",type=Path);p.add_argument("output",type=Path)
    p.add_argument("--work",type=Path,required=True)
    p.add_argument("--godot",type=Path,required=True)
    p.add_argument("--density",type=int,default=12)
    p.add_argument("--allow-partial",action="store_true")
    p.add_argument("--display",action="store_true",help="Use GL Compatibility with a display instead of headless")
    a=p.parse_args()
    source=a.source.resolve();out=a.output.resolve();work=a.work.resolve()
    if source==out or out.exists():raise ValueError("New output only")
    if not 1<=a.density<=128:raise ValueError("Density out of range")
    godot=a.godot.resolve()
    if not godot.is_file() or not os.access(godot,os.X_OK):raise ValueError("Godot executable unavailable")
    work.mkdir(parents=True,exist_ok=False)
    manifest=prepare(source,work,a.density)
    project=work/"isolated_godot";project.mkdir()
    (project/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Texsta isolated production"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n',encoding="utf-8")
    shutil.copy2(ROOT/"scripts/sera_texture_uv.gd",project/"sera_texture_uv.gd")
    shutil.copy2(Path(__file__).with_name("native_bbmodel_uv.gd"),project/"native_bbmodel_uv.gd")
    for b in manifest["batches"]:
        n=b["batch"];rp=work/f"result_{n:03d}.json"
        cmd=[str(godot)]
        if not a.display:cmd.append("--headless")
        cmd+=["--path",str(project),"--script","res://native_bbmodel_uv.gd","--",str(work/f"job_{n:03d}.json"),str(rp)]
        with (work/f"native_{n:03d}.log").open("w") as log:
            subprocess.run(cmd,stdout=log,stderr=subprocess.STDOUT,check=True,timeout=600)
        if not rp.is_file() or not rp.with_suffix(".png").is_file():raise RuntimeError("Missing native output")
    report=apply(source,work,out,manifest,a.allow_partial)
    print(json.dumps(report,ensure_ascii=False,indent=2))

if __name__=="__main__":
    main()

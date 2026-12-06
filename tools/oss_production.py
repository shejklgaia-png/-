"""Production-only OSS sidecars. Existing authoring/export/approval remain authoritative."""
import argparse
import hashlib
import importlib.util
from importlib.metadata import version
import json
import os
from pathlib import Path
import struct
import subprocess
import sys

TOOLS=Path(__file__).resolve().parent
ROUTES={"model":("igl","numpy"),"motion":("scipy","numpy"),
        "texture":("cv2","PIL","numpy"),"uv":("xatlas","numpy","shapely")}
DISTS={"igl":"libigl","cv2":"opencv-python-headless","PIL":"Pillow"}
def sha(path):
    with Path(path).open("rb") as f:
        return hashlib.file_digest(f,"sha256").hexdigest() if hasattr(hashlib,"file_digest") else hashlib.sha256(f.read()).hexdigest()

def write(path,data):
    with Path(path).open("x",encoding="utf-8") as f:
        json.dump(data,f,ensure_ascii=False,indent=2,allow_nan=False)

def inputs(kind,source):
    return [source/"face_geometry.json",source/"handoff.json"] if kind=="uv" else [source]

def glb(path):
    raw=path.read_bytes()
    magic,ver,total=struct.unpack_from("<4sII",raw)
    if magic!=b"glTF" or ver!=2 or total!=len(raw):
        raise ValueError("Invalid GLB header")
    off=12; chunks={}
    while off<len(raw):
        n,k=struct.unpack_from("<I4s",raw,off);off+=8
        if off+n>len(raw) or k in chunks:
            raise ValueError("Invalid GLB chunk")
        chunks[k]=raw[off:off+n];off+=n
    return json.loads(chunks[b"JSON"]),chunks.get(b"BIN\x00",b"")

def accessor(doc,blob,i):
    import numpy as np
    a=doc["accessors"][i]
    if "sparse" in a or "bufferView" not in a or a.get("normalized"):
        raise ValueError("Unsupported sparse/normalized accessor")
    bv=doc["bufferViews"][a["bufferView"]]
    if bv.get("buffer",0)!=0 or "EXT_meshopt_compression" in bv.get("extensions",{}):
        raise ValueError("Unsupported external/compressed buffer")
    dtype=np.dtype({5121:"u1",5123:"<u2",5125:"<u4",5126:"<f4"}[a["componentType"]])
    width={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}[a["type"]]
    count=a["count"];size=width*dtype.itemsize
    stride=bv.get("byteStride",size);offset=bv.get("byteOffset",0)+a.get("byteOffset",0)
    end=offset+(count-1)*stride+size
    if count<=0 or stride<size or offset<0 or end>len(blob) or end>bv.get("byteOffset",0)+bv["byteLength"]:
        raise ValueError("Invalid accessor bounds")
    return np.ndarray((count,width),dtype=dtype,buffer=blob,offset=offset,strides=(stride,dtype.itemsize)).copy()

def model(source,out):
    import numpy as np
    import igl
    doc,blob=glb(source);rows=[]
    for mi,m in enumerate(doc.get("meshes",[])):
        for pi,p in enumerate(m["primitives"]):
            if p.get("mode",4)!=4 or "KHR_draco_mesh_compression" in p.get("extensions",{}):
                raise ValueError("Non-triangle or compressed primitive")
            v=accessor(doc,blob,p["attributes"]["POSITION"]).astype(float)
            i=accessor(doc,blob,p["indices"]).reshape(-1) if "indices" in p else np.arange(len(v))
            if len(i)%3 or not len(i) or i.max()>=len(v) or not np.isfinite(v).all():
                raise ValueError("Invalid triangle mesh")
            f=i.reshape(-1,3).astype(np.int64)
            n=igl.per_face_normals(v,f,np.zeros(3))
            area2=np.linalg.norm(np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]),axis=1)
            rows.append({"mesh":mi,"primitive":pi,"draw_vertices":len(v),"triangles":len(f),
                "degenerate_triangles":int((area2<=1e-12).sum()),"finite_normals":bool(np.isfinite(n).all())})
    if not rows: raise ValueError("No triangle primitives")
    return {"primitives":rows,"triangles":sum(r["triangles"] for r in rows),
            "draw_vertices":sum(r["draw_vertices"] for r in rows),
            "limits":"Local primitive geometry; no interference or silhouette approval"}

def motion(source,out):
    import numpy as np
    from scipy.spatial.transform import Rotation,Slerp
    doc,blob=glb(source);rows=[]
    for ai,a in enumerate(doc.get("animations",[])):
        for c in a["channels"]:
            if c["target"]["path"]!="rotation":continue
            s=a["samplers"][c["sampler"]]
            if s.get("interpolation","LINEAR")!="LINEAR":
                rows.append({"animation":ai,"node":c["target"].get("node"),"status":"unsupported_interpolation"});continue
            t=accessor(doc,blob,s["input"]).reshape(-1).astype(float)
            q=accessor(doc,blob,s["output"]).astype(float)
            if q.shape!=(len(t),4) or not np.isfinite(q).all() or not np.isfinite(t).all() or np.any(np.diff(t)<=0):
                raise ValueError("Invalid rotation track")
            norms=np.linalg.norm(q,axis=1)
            if np.any(norms<1e-10):raise ValueError("Zero quaternion")
            r=Rotation.from_quat(q);peak=None
            if len(t)>1:
                samples=min(10000,max(2,int(np.ceil((t[-1]-t[0])*60))+1))
                ts=np.linspace(t[0],t[-1],samples)
                rs=Slerp(t,r)(ts)
                peak=float(np.max((rs[:-1].inv()*rs[1:]).magnitude()/np.diff(ts))*180/np.pi)
            rows.append({"animation":ai,"node":c["target"].get("node"),"keys":len(t),
                         "norm_error_max":float(np.max(abs(norms-1))),"sampled_angular_speed_deg_s_max":peak})
    return {"rotation_tracks":rows,"limits":"Local quaternion diagnostic only; hinge, twist, contact, retarget and transitions require existing motion review"}

def texture(source,out):
    import cv2
    import numpy as np
    from PIL import Image
    with Image.open(source) as im:
        a=np.asarray(im.convert("RGB"))
    e=cv2.Canny(cv2.cvtColor(a,cv2.COLOR_RGB2GRAY),50,150)
    edge=out/"edges.png"
    if not cv2.imwrite(str(edge),e):raise ValueError("Cannot write edge map")
    return {"size":[int(a.shape[1]),int(a.shape[0])],"edge_pixels":int(np.count_nonzero(e)),
            "edge_sha256":sha(edge),"limits":"Diagnostic only; no automatic repaint or seam approval"}

def uv(source,out):
    sys.path.insert(0,str(TOOLS/"texture_studio"))
    from uv_improvement import improve
    r=improve(source,out)
    return {"selected_id":r["selected_id"],"attempts":len(r["attempts"]),
            "improvement_over_first_eligible":r["improvement_over_first_eligible"],
            "comparison_sha256":sha(out/"uv_comparison.json"),
            "limits":"Manual face review and original validate gate required"}

def worker(kind,source,out):
    data={"kind":kind,"quality_approved":False,"status":"blocked","engine_versions":{}}
    paths=inputs(kind,source);before={str(p):sha(p) for p in paths}
    data["inputs_sha256"]=before
    try:
        for module in ROUTES[kind]:
            if module=="cv2":
                from importlib.metadata import PackageNotFoundError
                for dist in ("opencv-python-headless","opencv-contrib-python-headless","opencv-python","opencv-contrib-python"):
                    try:data["engine_versions"][module]=version(dist);break
                    except PackageNotFoundError:continue
                else:raise ValueError("OpenCV distribution not found")
            else:data["engine_versions"][module]=version(DISTS.get(module,module))
        data["metrics"]=globals()[kind](source,out)
        from oss_quality_review import assess
        write(out/"quality_review.json",assess(kind,data["metrics"]))
        data["quality_review_sha256"]=sha(out/"quality_review.json")
        from oss_cpu_pipeline import integrate
        report=integrate(kind,source,out,data["metrics"])
        data["cpu_pipeline_status"]=report["status"]
        data["cpu_pipeline_sha256"]=sha(out/"cpu_pipeline.json")
        data["status"]="candidate_ready"
    except Exception as e:
        data["error"]=type(e).__name__+": "+str(e)
    if before!={str(p):sha(p) for p in paths}:
        raise RuntimeError("Production source changed; quarantine output")
    write(out/"receipt.json",data)
    return data

def run(kind,source,output):
    """Called at production boundaries; never replaces approved files."""
    source=Path(source).resolve();out=Path(output).resolve()
    out.mkdir(parents=True,exist_ok=False)
    python=os.environ.get("SERA_OSS_PYTHON")
    strict=os.environ.get("SERA_OSS_REQUIRED")=="1"
    if not python:
        # Blender's executable is not the Python interpreter.
        if "bpy" not in sys.modules and all(importlib.util.find_spec(m) is not None for m in ROUTES[kind]):
            python=sys.executable
        else:
            data={"kind":kind,"status":"unavailable","quality_approved":False,
                  "reason":"Set SERA_OSS_PYTHON to a reviewed isolated environment"}
            write(out/"receipt.json",data)
            if strict:raise RuntimeError(data["reason"])
            return data
    try:
        env=os.environ.copy();env.update(CUDA_VISIBLE_DEVICES="",HIP_VISIBLE_DEVICES="",ROCR_VISIBLE_DEVICES="")
        proc=subprocess.run([python,str(Path(__file__).resolve()),"worker",kind,str(source),str(out)],
                            capture_output=True,text=True,timeout=420,env=env)
        if proc.returncode or not (out/"receipt.json").is_file():
            raise RuntimeError("OSS worker failed: "+proc.stderr[-2000:])
        data=json.loads((out/"receipt.json").read_text())
    except Exception as e:
        if (out/"receipt.json").exists():raise
        data={"kind":kind,"status":"blocked","error":str(e),"quality_approved":False}
        write(out/"receipt.json",data)
    if strict and data["status"]!="candidate_ready":
        raise RuntimeError("OSS candidate unavailable: "+str(data.get("error",data["status"])))
    return data

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("command",choices=("run","worker"));p.add_argument("kind",choices=ROUTES)
    p.add_argument("source",type=Path);p.add_argument("output",type=Path)
    a=p.parse_args()
    result=worker(a.kind,a.source.resolve(),a.output.resolve()) if a.command=="worker" else run(a.kind,a.source,a.output)
    print(json.dumps(result,ensure_ascii=False))

#!/usr/bin/env python3
"""Resolve the immutable authoring run to its actual GLB; never substitute geometry."""
import hashlib
import json
import os
from pathlib import Path
import struct
import subprocess
import time
import zipfile

def api(path):
    return json.loads(subprocess.check_output(["gh","api",path]))

def main():
    req=json.loads(Path("tools/modeling_studio/native_preview/request.json").read_text())
    assert req["format"]=="SERA_NATIVE_PREVIEW_REQUEST_V1"
    repo=os.environ["GITHUB_REPOSITORY"]
    root=Path(os.environ["RUNNER_TEMP"])
    # Explicitly unapproved local candidate; isolated viewing only.
    if req.get("source_kind") == "local_candidate_glb":
        if req.get("approval_state") != "pending" or req.get("project") != "gf01" or req.get("model_version") != "A14":
            raise SystemExit("Invalid candidate request")
        if req.get("source_model_sha256") != "3cd614d98fb7f9a4282944d1a2b609c01f008014ce8b87b6d5a80fcb5da00243" or req.get("source_file") != "tools/modeling_studio/native_preview/intake/GF01_BP01_A14.glb":
            raise SystemExit("Candidate identity mismatch")
        if any(k.startswith("require_") and v for k,v in req.items()):
            raise SystemExit("Articulation claims not permitted")
        src=Path(req["source_file"])
        if src.is_symlink():
            raise SystemExit("Symlink is not an accepted source")
        if src.is_file():
            data=src.read_bytes()
        else:
            import base64, gzip
            hashes=["1f0e59303f22d155f3cdd313f749feb52540f85f","e02236e57cf93f560ef47d924fb243e458b95699","4e713db42fc08fa678bc2d6c585ef6948f150bf8","e76690429065e3b0689f7834b97fdd7bc37b4c16","b5cb91e4a168bc3a7ae5f8f2d06906688446c559","27c1529fddafb9eee7b156d00a8da52fa6b54945","e296d8221ee0d2aa3a0cdd83e06626c248d1234e","4a16bba1e073557fd3f2710ab673c67f66ae64df","dd20c31058736c51f5db57d40ee43df8ce040025","b2b0ba80bf42ce58b582e0baad70d2e49397e6b7","4aaffebba2bbcbaa85d6cc93c0e8605e23f6d03f","b148de33d9032c9e9364968ea6f985a22fc6590d","13fc302b9efa58b6fb06e2093c6f607d7d513182"]
            chunks=[]
            folder=src.parent/"chunks"
            expected={f"{i:02d}.b64" for i in range(1,len(hashes)+1)}
            if {p.name for p in folder.iterdir()} != expected:
                raise SystemExit("Incomplete transfer chunk set")
            for i,digest in enumerate(hashes,1):
                p=folder/f"{i:02d}.b64"
                if not p.is_file() or p.is_symlink():
                    raise SystemExit("Invalid transfer chunk")
                b=p.read_bytes()
                if len(b)!=(262400 if i<13 else 248431) or hashlib.sha1(f"blob {len(b)}\0".encode()+b).hexdigest()!=digest:
                    raise SystemExit(f"Transfer chunk {i} mismatch")
                chunks.append(b)
            encoded=b"".join(chunks).replace(b"\n",b"")
            compressed=base64.b64decode(encoded,validate=True)
            import io
            with gzip.GzipFile(fileobj=io.BytesIO(compressed)) as stream:
                data=stream.read(9447893)
            req["transfer_method"]="verified-gzip-base64-13-chunks"
            req["transfer_blob_sha1"]=hashes
        if len(data)!=9447892 or hashlib.sha256(data).hexdigest()!=req["source_model_sha256"]:
            raise SystemExit("Candidate length or SHA256 mismatch")
        magic,version,length=struct.unpack_from("<4sII",data)
        if magic!=b"glTF" or version!=2 or length!=len(data):
            raise SystemExit("Invalid GLB header")
        n,kind=struct.unpack_from("<II",data,12)
        if kind!=0x4e4f534a:
            raise SystemExit("Invalid GLB JSON")
        gltf=json.loads(data[20:20+n])
        if len(gltf.get("meshes",[]))!=230 or len(gltf.get("nodes",[]))!=252:
            raise SystemExit("Candidate structure mismatch")
        if any("uri" in b for b in gltf.get("buffers",[])) or any("uri" in i for i in gltf.get("images",[])):
            raise SystemExit("External dependencies not accepted")
        req["source_commit"]=subprocess.check_output(["git","rev-parse","HEAD"],text=True).strip()
        req["candidate_status"]="UNAPPROVED-REVIEW-ONLY"
        (root/"source.glb").write_bytes(data)
        (root/"resolved-request.json").write_text(json.dumps(req,indent=2)+"\n")
        print("Resolved exact unapproved candidate GLB",req["source_model_sha256"])
        return
    run_id=int(req["source_run_id"])
    if req.get("artifact_id") is None:
        for attempt in range(120):
            run=api(f"repos/{repo}/actions/runs/{run_id}")
            assert run["head_sha"]==req["source_commit"]
            if run["status"]=="completed":
                if run["conclusion"]!="success":
                    raise SystemExit("Blender source production failed")
                break
            time.sleep(5)
        else:
            raise SystemExit("Source production did not complete in acquisition window")
        artifacts=api(f"repos/{repo}/actions/runs/{run_id}/artifacts")["artifacts"]
        matches=[x for x in artifacts if x["name"]=="sera-modeling-review" and not x["expired"]]
        assert len(matches)==1
        req["artifact_id"]=matches[0]["id"]
    path=f"repos/{repo}/actions/artifacts/{int(req['artifact_id'])}"
    meta=api(path)
    assert not meta["expired"] and meta["workflow_run"]["id"]==run_id and meta["name"]=="sera-modeling-review"
    if req.get("source_commit"):
        assert meta["workflow_run"]["head_sha"]==req["source_commit"]
    with (root/"source.zip").open("wb") as f:
        subprocess.run(["gh","api",path+"/zip"],stdout=f,check=True)
    with zipfile.ZipFile(root/"source.zip") as z:
        matches=[n for n in z.namelist() if Path(n).name=="model.glb"]
        assert len(matches)==1
        data=z.read(matches[0])
        reviews=[n for n in z.namelist() if Path(n).name=="review.json"]
        assert len(reviews)==1
        review=json.loads(z.read(reviews[0]))
    assert data[:4]==b"glTF"
    digest=hashlib.sha256(data).hexdigest()
    assert digest==review["files"]["model.glb"]["sha256"]
    if req.get("source_model_sha256"):
        assert digest==req["source_model_sha256"]
    if req.get("source_commit"):
        assert review["source_sha"]==req["source_commit"]
    req["source_model_sha256"]=digest
    if req.get("require_articulation"):
        n,kind=struct.unpack_from("<II",data,12)
        assert kind==0x4e4f534a
        gltf=json.loads(data[20:20+n])
        names={x.get("name") for x in gltf["nodes"]}
        needed={"Frame_Pelvis","Frame_Lower","Frame_Middle","Frame_Thorax"}
        for i in range(3):
            needed.update(p+str(i) for p in ("Spine_Anchor_Lower_","Spine_Anchor_Upper_","Spine_Guide_","Spine_Slide_"))
        assert needed <= names, sorted(needed-names)
        req["articulation_nodes"]=sorted(needed)
        if req.get("require_inner_closure"):
            collars={f"Core_Collar_{kind}_{i}" for kind in ("Outer","Inner") for i in range(3)}
            assert collars <= names, sorted(collars-names)
            req["inner_closure_nodes"]=sorted(collars)
        if req.get("require_floating_collars"):
            floating={f"Collar_Float_{i}" for i in range(3)} | {f"Core_Collar_Middle_{i}" for i in range(3)}
            assert floating <= names, sorted(floating-names)
            req["floating_collar_nodes"]=sorted(floating)
        if req.get("require_shoulders"):
            shoulders={f"Shoulder_{kind}_{side}" for kind in ("Girdle","Chest") for side in ("R","L")}
            assert shoulders <= names, sorted(shoulders-names)
            req["shoulder_nodes"]=sorted(shoulders)
        if req.get("require_linked_core"):
            core={"Core_Pelvis","Core_Lower","Core_Middle","Core_Thorax"} | {f"Core_Shoulder_{kind}_{side}" for kind in ("Arm","Rib") for side in ("R","L")}
            assert core <= names, sorted(core-names)
            req["linked_core_nodes"]=sorted(core)
        if req.get("require_oblique_armor"):
            oblique={f"Oblique_{i}_{kind}_{side}" for i in range(3) for kind in ("Upper","Main","Lower") for side in ("R","L")} | {f"Abdominal_{i}_Keel" for i in range(3)} | {f"Abdominal_{i}_Side_{side}" for i in range(3) for side in ("R","L")}
            assert oblique <= names, sorted(oblique-names)
            req["oblique_armor_nodes"]=sorted(oblique)
        if req.get("require_underlap"):
            lap={f"Core_Liner_Oblique_Underlap_{i}_{side}" for i in range(3) for side in ("R","L")} | {f"Rear_Lateral_Lap_{i}_{side}" for i in (range(1,4) if req.get("require_rear_return_removed") else range(4)) for side in ("R","L")}
            assert lap <= names, sorted(lap-names)
            req["underlap_nodes"]=sorted(lap)
        if req.get("require_rear_return_removed"):
            removed={f"Rear_Lateral_Lap_0_{side}" for side in ("R","L")}
            assert req.get("require_underlap") and not (removed & names), "Rear return still present"
            req["removed_rear_return_nodes"]=sorted(removed)
        if req.get("require_upper_split"):
            split={f"Oblique_Upper_{kind}_{side}" for kind in ("Front","Middle","Rear") for side in ("R","L")} | {f"{prefix}_{kind}_{side}" for prefix in ("Flank_Upper","Oblique_0_Upper","Core_Liner_Oblique_Underlap_0") for kind in ("Middle","Rear") for side in ("R","L")}
            assert split <= names, sorted(split-names)
            req["upper_split_nodes"]=sorted(split)
        if req.get("require_sternum_split"):
            sternum={f"{prefix}_{side}" for prefix in ("Sternum_Slide","Sternum","Core_Liner_Sternum") for side in ("R","L")} | {"Core_Liner_Sternum_Receiver"}
            assert sternum <= names, sorted(sternum-names)
            req["sternum_split_nodes"]=sorted(sternum)
        if req.get("require_pectoral_split"):
            chest={f"{prefix}_{side}" for prefix in ("Chest_Inner_Pivot","Chest_Outer_Slide","Chest_Main_Inner","Chest_Main_Outer","Core_Liner_Chest_Lap","Core_Liner_Chest_Inner","Core_Liner_Chest_Outer") for side in ("R","L")} | {"Sternum","Core_Liner_Sternum"}
            assert chest <= names, sorted(chest-names)
            req["pectoral_split_nodes"]=sorted(chest)
        if req.get("require_pectoral_differential"):
            assert req.get("require_pectoral_split") and "Chest_Differential_Follow" in names, "Missing R16 differential chest marker"
            req["pectoral_differential_nodes"]=["Chest_Differential_Follow"]
    (root/"source.glb").write_bytes(data)
    (root/"resolved-request.json").write_text(json.dumps(req,indent=2)+"\n")
    print("Resolved production artifact",req["artifact_id"],digest)
if __name__=="__main__":
    main()

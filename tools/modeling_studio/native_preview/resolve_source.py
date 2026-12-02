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
        if req.get("approval_state") != "pending" or req.get("project") != "gf01" or req.get("model_version") != "A10":
            raise SystemExit("Invalid candidate request")
        if req.get("source_model_sha256") != "c500b78d13551ca46be026a9c08448667fd0c81dd1ef910f36cc1d8263f5ebe6" or req.get("source_file") != "tools/modeling_studio/native_preview/intake/GF01_BP01_A10.glb":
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
            hashes=["37033b6d0d8c9c08810e56c064795686950dbe1a","fec340e5471df0c30ad8ac52cca7d7d56d1fde41","d662fea99756e3705376b2bbc4aa0e3cc6a99f97","aa8cb1c8417092b9d86e69e7eb306568e156599f","1b17deb029558b03e3ab4da4b1d9e440bbdbb3ea","7615d69d9adb4678157eafe9cdfa8641250b8deb","a3fc930fb05ce8ca6c5849681ac577cf2ae8bec5","a5562b9f67a8456af2e810dce46ad70ee53b2409","b740d098761497d6cd8a90a46ddee3dbb44d64d0","79691e48b5a74471d652466191728594d0b90df4","75298ee029740037c07fddc02117c1dc04f71abd","997ef61bc09282479a1b9659e6002823c5be43dd"]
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
                if len(b)!=(262400 if i<12 else 166903) or hashlib.sha1(f"blob {len(b)}\0".encode()+b).hexdigest()!=digest:
                    raise SystemExit(f"Transfer chunk {i} mismatch")
                chunks.append(b)
            encoded=b"".join(chunks).replace(b"\n",b"")
            compressed=base64.b64decode(encoded,validate=True)
            import io
            with gzip.GzipFile(fileobj=io.BytesIO(compressed)) as stream:
                data=stream.read(8524529)
            req["transfer_method"]="verified-gzip-base64-12-chunks"
            req["transfer_blob_sha1"]=hashes
        if len(data)!=8524528 or hashlib.sha256(data).hexdigest()!=req["source_model_sha256"]:
            raise SystemExit("Candidate length or SHA256 mismatch")
        magic,version,length=struct.unpack_from("<4sII",data)
        if magic!=b"glTF" or version!=2 or length!=len(data):
            raise SystemExit("Invalid GLB header")
        n,kind=struct.unpack_from("<II",data,12)
        if kind!=0x4e4f534a:
            raise SystemExit("Invalid GLB JSON")
        gltf=json.loads(data[20:20+n])
        if len(gltf.get("meshes",[]))!=227 or len(gltf.get("nodes",[]))!=249:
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

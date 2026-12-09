"""Launch a locally prepared, pinned QuadWild checkout in an isolated candidate directory."""
import argparse
import hashlib
import json
import shutil
import subprocess
from pathlib import Path

def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def main():
    p=argparse.ArgumentParser()
    p.add_argument("source",type=Path)
    p.add_argument("checkout",type=Path)
    p.add_argument("revision")
    p.add_argument("output",type=Path)
    p.add_argument("--timeout",type=int,default=900)
    a=p.parse_args()
    src=a.source.resolve(strict=True)
    root=a.checkout.resolve(strict=True)
    if src.suffix.lower()!=".obj" or not src.is_file():
        raise ValueError("Triangulated OBJ required")
    if len(a.revision)!=40 or any(c not in "0123456789abcdef" for c in a.revision):
        raise ValueError("Pin exact checkout commit")
    actual=subprocess.check_output(["git","-C",str(root),"rev-parse","HEAD"],text=True).strip()
    if actual!=a.revision:
        raise ValueError("Checkout revision mismatch")
    if subprocess.check_output(["git","-C",str(root),"status","--porcelain","--untracked-files=no"],text=True).strip():
        raise ValueError("Modified tracked upstream files")
    if not 1<=a.timeout<=3600:
        raise ValueError("Timeout outside range")
    out=a.output.resolve()
    out.mkdir(parents=True,exist_ok=False)
    original=sha(src)
    inp=out/"mesh.obj"
    shutil.copyfile(src,inp)
    receipt=dict(format="SERA_QUADWILD_CANDIDATE_V1",revision=actual,source_sha256=original,
                 approved=False,status="blocked",steps=[])
    try:
        binary=root/"build/Build/bin"
        commands=[
            [binary/"quadwild",inp,"2",root/"config/prep_config/basic_setup.txt"],
            [binary/"quad_from_patches",out/"mesh_rem_p0.obj","123",root/"config/main_config/flow_noalign_lemon.txt"]
        ]
        for i,cmd in enumerate(commands):
            cmd=list(map(str,cmd))
            with (out/("step_%d.log"%i)).open("w",encoding="utf-8") as log:
                result=subprocess.run(cmd,cwd=root,stdout=log,stderr=subprocess.STDOUT,timeout=a.timeout,check=False)
            receipt["steps"].append(dict(command=cmd,returncode=result.returncode,binary_sha256=sha(Path(cmd[0]))))
            if result.returncode:
                raise RuntimeError("QuadWild step failed: "+str(i))
        receipt["config_workdir"]=str(root)
        receipt["outputs"]=[dict(file=x.name,sha256=sha(x)) for x in sorted(out.glob("*.obj")) if x!=inp]
        if not any(x["file"] not in ("mesh_rem.obj","mesh_rem_p0.obj") for x in receipt["outputs"]):
            raise RuntimeError("No final OBJ candidate detected")
        receipt["status"]="outputs_need_selection_and_review"
    except Exception as exc:
        receipt["error"]=str(exc)
        raise
    finally:
        receipt["source_unchanged"]=sha(src)==original
        (out/"receipt.json").write_text(json.dumps(receipt,indent=2),encoding="utf-8")

if __name__=="__main__":
    main()

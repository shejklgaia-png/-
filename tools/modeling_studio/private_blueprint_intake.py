"""Private blueprint ZIP intake and authenticated local GitHub upload.

No credentials in files. No public upload. No fabricated approvals.
"""
import argparse
import base64
import hashlib
import json
import re
import stat
import subprocess
import zipfile
from pathlib import Path, PurePosixPath

REPO="shejklgaia-png/SERA_knowledge"
MAX=24*1024*1024
MAX_EXPANDED=128*1024*1024
FORMAT="SERA_PRIVATE_BLUEPRINT_REQUEST_V1"

def need(ok,msg):
    if not ok: raise ValueError(msg)

def sha(data): return hashlib.sha256(data).hexdigest()

def read_archive(path):
    need(path.is_file() and 0<path.stat().st_size<=MAX,"archive size")
    return path.read_bytes()

def extract(archive, expected, dest, candidate=False):
    data=read_archive(archive)
    need(sha(data)==expected,"archive SHA mismatch")
    with zipfile.ZipFile(archive) as z:
        entries=z.infolist()
        need(0<len(entries)<=256 and sum(i.file_size for i in entries)<=MAX_EXPANDED,"archive expanded limits")
        names=set()
        for i in entries:
            p=PurePosixPath(i.filename)
            need(not p.is_absolute() and len(p.parts)==1 and p.name==i.filename and "\\" not in i.filename and ":" not in i.filename and i.filename not in (".",".."),"flat safe archive entries required")
            need(not i.is_dir() and not stat.S_ISLNK(i.external_attr>>16) and i.filename not in names,"duplicate or unsafe archive entry")
            names.add(i.filename)
        approval_name="approval_pending.json" if candidate else "approval.json"
        need({"geometry.json",approval_name,"template.json"}<=names,"geometry, approval record and template required")
        if candidate: need("approval.json" not in names,"candidate cannot carry accepted approval")
        need("design.json" not in names,"archive cannot override compiled design")
        dest.mkdir(parents=True,exist_ok=False)
        for i in entries:
            with (dest/i.filename).open("xb") as f: f.write(z.read(i))
    from blueprint_lock import prepare
    prepare(dest/"geometry.json",dest/approval_name,dest/"template.json",dest/"design.json",candidate=candidate)
    return dest/"design.json"

def gh(args, body=None):
    p=subprocess.run(["gh","api",*args],input=json.dumps(body) if body is not None else None,text=True,stdout=subprocess.PIPE,stderr=subprocess.PIPE)
    if p.returncode: raise RuntimeError("gh API failed: "+p.stderr.strip()[:800])
    return json.loads(p.stdout) if p.stdout.strip() else None

def submit(archive):
    data=read_archive(archive); digest=sha(data)
    # Confirm approval before transferring; prepare will validate the same bytes again remotely.
    import tempfile
    with tempfile.TemporaryDirectory() as tmp:
        extract(archive,digest,Path(tmp)/"intake")
    repo=gh(["repos/"+REPO])
    need(repo.get("private") is True and repo.get("default_branch")=="main","private main repository required")
    path="production_inputs/blueprints/"+digest+".zip"
    endpoint="repos/"+REPO+"/contents/"+path
    # Immutable content-addressed path; existing content must be verified before reuse.
    exists=subprocess.run(["gh","api",endpoint+"?ref=main"],stdout=subprocess.PIPE,stderr=subprocess.PIPE)
    if exists.returncode==0:
        row=json.loads(exists.stdout)
        # Contents API may omit large base64 bodies; use the Git blob API.
        blob=gh(["repos/"+REPO+"/git/blobs/"+row["sha"]])
        need(sha(base64.b64decode(blob["content"]))==digest,"existing blob mismatch")
    else:
        need(b"404" in exists.stderr,"cannot determine existing archive state")
        gh(["--method","PUT",endpoint,"--input","-"],{"message":"Store private blueprint "+digest[:12],"content":base64.b64encode(data).decode(),"branch":"main"})
        row=gh([endpoint+"?ref=main"])
        blob=gh(["repos/"+REPO+"/git/blobs/"+row["sha"]])
        need(sha(base64.b64decode(blob["content"]))==digest,"uploaded blob mismatch")
    # Create a unique immutable request, rather than overwriting another active job.
    request={"format":FORMAT,"archive":path,"sha256":digest,"request_id":digest}
    ep="repos/"+REPO+"/contents/production_requests/blueprints/"+digest+".json"
    gh(["--method","PUT",ep,"--input","-"],{"message":"Request private blueprint production "+digest[:12],"content":base64.b64encode(json.dumps(request).encode()).decode(),"branch":"main"})
    print(json.dumps({"archive_sha256":digest,"request":request,"status":"request_written_not_run_verified"},indent=2))

def from_request(root,request_path,dest):
    r=json.loads(request_path.read_text(encoding="utf-8"))
    digest=r["sha256"]
    need(r["format"]==FORMAT and re.fullmatch("[0-9a-f]{64}",digest) and r["request_id"]==digest,"request identity")
    expected="production_inputs/blueprints/"+digest+".zip"
    need(r["archive"]==expected,"archive path")
    archive=(root/expected).resolve()
    need(archive.is_relative_to(root.resolve()),"archive path escapes private root")
    extract(archive,digest,dest)

def main():
    p=argparse.ArgumentParser(description=__doc__); sub=p.add_subparsers(dest="cmd",required=True)
    a=sub.add_parser("submit");a.add_argument("archive",type=Path)
    a=sub.add_parser("receive");a.add_argument("root",type=Path);a.add_argument("request",type=Path);a.add_argument("dest",type=Path)
    c=sub.add_parser("candidate");c.add_argument("archive",type=Path);c.add_argument("digest");c.add_argument("dest",type=Path)
    args=p.parse_args()
    if args.cmd=="submit":submit(args.archive)
    elif args.cmd=="candidate":
        need(re.fullmatch("[0-9a-f]{64}",args.digest) and args.archive.name==args.digest+".zip","candidate hash filename required")
        extract(args.archive,args.digest,args.dest,candidate=True)
    else:from_request(args.root,args.request,args.dest)
if __name__=="__main__":main()

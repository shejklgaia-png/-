"""Create an isolated OSS production environment from a reviewed wheelhouse.
No network in install mode; no game/CI changes; never installs into base Python.
"""
import argparse
import hashlib
import importlib.metadata as md
import importlib.util
import json
from pathlib import Path
import shutil
import subprocess
import sys
import venv

PACKAGES = {"numpy":"numpy","scipy":"scipy","Pillow":"PIL","opencv-python-headless":"cv2",
            "trimesh":"trimesh","shapely":"shapely","libigl":"igl","xatlas":"xatlas",
            "ikpy":"ikpy","mediapipe":"mediapipe","torch":"torch"}

def probe():
    packages = {}
    for name, module in PACKAGES.items():
        try:
            v = md.version(name)
        except md.PackageNotFoundError:
            v = None
        packages[name] = {"version":v,"module_discoverable":importlib.util.find_spec(module) is not None}
    return {"python":sys.version.split()[0],"packages":packages,
            "commands":{name:bool(shutil.which(name)) for name in ("blender","node","npm","gltf-transform","nvidia-smi")},
            "note":"Discovery does not establish successful import, GPU capability, or quality."}

def sha(path):
    h=hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda:f.read(1048576),b""):
            h.update(chunk)
    return h.hexdigest()

def install(target, wheelhouse, lock):
    if target.exists():
        raise ValueError("Use a fresh dedicated venv path")
    if not wheelhouse.is_dir() or not lock.is_file():
        raise ValueError("Reviewed wheelhouse and hash-pinned lock are required")
    # Restrict lock to exact names, versions and SHA256 hashes, with no includes,
    # URLs, environment substitutions or pip options.
    import re
    pattern = re.compile(r"[A-Za-z0-9_.-]+==[A-Za-z0-9_.+!-]+(?: +--hash=sha256:[0-9a-fA-F]{64})+")
    lines=[s.strip() for s in lock.read_text(encoding="utf-8").splitlines()
           if s.strip() and not s.lstrip().startswith("#")]
    if not lines or any(not pattern.fullmatch(s) for s in lines):
        raise ValueError("Lock must contain exact versions and SHA256 hashes, one package per line")
    wheels=sorted(wheelhouse.glob("*.whl"))
    if not wheels:
        raise ValueError("No wheels in reviewed wheelhouse")
    before={p.name:sha(p) for p in wheels}
    venv.EnvBuilder(with_pip=True,system_site_packages=False).create(target)
    python=target/("Scripts/python.exe" if sys.platform=="win32" else "bin/python")
    cleanlock=target/"reviewed-requirements.lock"
    cleanlock.write_text("\n".join(lines)+"\n",encoding="utf-8")
    subprocess.run([str(python),"-m","pip","--isolated","--disable-pip-version-check",
                    "install","--no-index","--find-links",str(wheelhouse),
                    "--only-binary=:all:","--require-hashes","-r",str(cleanlock)],check=True)
    subprocess.run([str(python),"-m","pip","check"],check=True)
    if before!={p.name:sha(p) for p in wheels}:
        raise ValueError("Wheelhouse changed; quarantine environment")
    info=json.loads(subprocess.check_output([str(python),str(Path(__file__).resolve()),"probe"],text=True))
    info["lock_sha256"]=sha(cleanlock)
    info["wheel_sha256"]=before
    info["quality_approved"]=False
    (target/"production_environment.json").write_text(json.dumps(info,indent=2),encoding="utf-8")
    return info

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    s=p.add_subparsers(dest="cmd",required=True)
    s.add_parser("probe")
    q=s.add_parser("install")
    q.add_argument("target",type=Path)
    q.add_argument("wheelhouse",type=Path)
    q.add_argument("lock",type=Path)
    a=p.parse_args()
    print(json.dumps(probe() if a.cmd=="probe" else install(a.target.resolve(),a.wheelhouse.resolve(),a.lock.resolve()),indent=2))

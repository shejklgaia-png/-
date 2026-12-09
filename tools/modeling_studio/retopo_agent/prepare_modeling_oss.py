"""Prepare pinned external modeling tools outside the SERA checkout.
No upstream code is executed unless the operator explicitly requests package installation.
"""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import venv

TOOLS = {
    "blender-modeler": ("https://github.com/calebrisc/blender-modeler.git", "c8f245982108e2627972768d4311cbe172b58137"),
    "mesh-workbench": ("https://github.com/shakystar/mesh-workbench.git", "f9fc2d7f149ef77ad73dee59b4686ee76705b7f3"),
    "polylidar": ("https://github.com/JeremyBYU/polylidar.git", "e64fd96274786f9126eb8597afe9a8fd40a823d2"),
}

def run(*args, cwd=None):
    return subprocess.check_output(args, cwd=cwd, text=True, stderr=subprocess.STDOUT).strip()

def prepare(root, name):
    url, pin = TOOLS[name]
    target = root / name
    if target.is_symlink():
        raise ValueError("Refusing symlink checkout")
    if not target.exists():
        run("git", "clone", "--no-checkout", "--", url, str(target))
        run("git", "checkout", "--detach", pin, cwd=target)
    if (not (target / ".git").is_dir()
        or run("git", "remote", "get-url", "origin", cwd=target) != url
        or run("git", "rev-parse", "HEAD", cwd=target) != pin
        or run("git", "status", "--porcelain", "--untracked-files=all", cwd=target)):
        raise ValueError("Checkout differs from pinned clean upstream: " + name)
    if not (target / "LICENSE").is_file():
        raise ValueError("License missing: " + name)
    return target

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("root", type=Path, help="New external directory outside SERA")
    p.add_argument("--tool", choices=TOOLS, action="append")
    p.add_argument("--install-packages", action="store_true",
                   help="After source review, build/install selected Python packages in a separate venv")
    args = p.parse_args()
    root = args.root.resolve()
    repo = Path(__file__).resolve().parents[3]
    if root == repo or repo in root.parents:
        p.error("Use a directory outside the SERA checkout")
    root.mkdir(parents=True, exist_ok=True)
    receipt = {"tools": {}, "blender_path": shutil.which("blender"),
               "runtime_verified": False}
    failed = False
    for name in dict.fromkeys(args.tool or TOOLS):
        item = receipt["tools"][name] = {"source": TOOLS[name][0], "commit": TOOLS[name][1],
                                         "license": "MIT", "state": "not_prepared"}
        try:
            target = prepare(root, name)
            item.update(state="source_prepared", path=str(target))
            if args.install_packages and name in ("mesh-workbench", "polylidar"):
                if sys.version_info < (3, 11):
                    raise RuntimeError("Use Python 3.11+ for the package environment")
                env = root / ("venv-" + name)
                if env.exists():
                    raise ValueError("Use a fresh package environment; existing venv not modified")
                venv.EnvBuilder(with_pip=True).create(env)
                python = env / ("Scripts/python.exe" if os.name == "nt" else "bin/python")
                if name == "polylidar" and (target / ".gitmodules").is_file():
                    run("git", "submodule", "update", "--init", "--recursive", cwd=target)
                run(str(python), "-m", "pip", "install", str(target))
                item.update(state="package_installed", python=str(python))
        except (OSError, ValueError, RuntimeError, subprocess.CalledProcessError) as exc:
            item.update(state="blocked", error=str(exc), detail=getattr(exc, "output", None))
            failed = True
    print(json.dumps(receipt, ensure_ascii=False, indent=2))
    return int(failed)

if __name__ == "__main__":
    raise SystemExit(main())

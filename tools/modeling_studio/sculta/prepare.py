#!/usr/bin/env python3
"""Install pinned Sculta (release CLI name: forma) into a private tools directory."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile
import urllib.request
import zipfile

VERSION = "v0.4.6"
ASSETS = {
    "x86_64": ("forma-sandbox-linux-x86_64.zip", "3a8ee3a4fcc9b9b2381b84a089334f44aa641757db9d0e893a9717943a9a5e6c"),
    "aarch64": ("forma-sandbox-linux-aarch64.zip", "1fb7575a11b6636555eba2edf5fd84af1ec1e3f99a60888c4fcd4eb974da714e"),
}
BASE = "https://github.com/wrong-nebula/sculta/releases/download/" + VERSION + "/"

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dest", required=True, type=Path)
    parser.add_argument("--archive", type=Path, help="Use an already downloaded official release ZIP")
    args = parser.parse_args()
    arch = platform.machine().lower()
    if platform.system() != "Linux" or arch not in ASSETS:
        parser.error("Pinned native release supports Linux x86_64/aarch64 only")
    name, digest = ASSETS[arch]
    dest = args.dest.resolve()
    dest.mkdir(parents=True, exist_ok=True)
    binary = dest / "forma"
    if binary.exists():
        parser.error("Destination already contains forma; use a new directory")
    with tempfile.TemporaryDirectory() as td:
        archive = Path(td) / name
        if args.archive:
            shutil.copyfile(args.archive, archive)
        else:
            with urllib.request.urlopen(BASE + name, timeout=60) as src, archive.open("wb") as out:
                shutil.copyfileobj(src, out)
        actual = hashlib.sha256(archive.read_bytes()).hexdigest()
        if actual != digest:
            raise SystemExit("Release ZIP SHA256 mismatch; refusing to execute")
        with zipfile.ZipFile(archive) as z:
            matches = [i for i in z.infolist() if Path(i.filename).name == "forma" and not i.is_dir()]
            if len(matches) != 1:
                raise SystemExit("Expected exactly one forma CLI in the release ZIP")
            with z.open(matches[0]) as src, binary.open("xb") as out:
                shutil.copyfileobj(src, out)
        binary.chmod(0o700)
        try:
            spec = subprocess.run([str(binary), "spec"], check=True, capture_output=True, text=True, timeout=30)
        except (OSError, subprocess.SubprocessError):
            binary.unlink(missing_ok=True)
            raise
        receipt = {"version": VERSION, "architecture": arch, "source": BASE + name,
                   "archive_sha256": actual, "binary_sha256": hashlib.sha256(binary.read_bytes()).hexdigest(),
                   "cli": str(binary), "spec": spec.stdout, "state": "cli_started"}
        (dest / "receipt.json").write_text(json.dumps(receipt, ensure_ascii=False, indent=2), encoding="utf-8")
        print(json.dumps(receipt, ensure_ascii=False, indent=2))

if __name__ == "__main__":
    main()

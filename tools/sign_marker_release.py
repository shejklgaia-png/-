"""Create a staged marker-only release using a release-environment key; never publishes."""
import argparse
import base64
import hashlib
import os
from pathlib import Path
import stat
import struct
import subprocess
import tempfile

p = argparse.ArgumentParser()
p.add_argument("version", type=int)
p.add_argument("output", type=Path)
a = p.parse_args()
key = Path(os.environ["SERA_CONTENT_SIGNING_KEY"])
if not key.is_file() or stat.S_IMODE(key.stat().st_mode) & 0o077:
    raise SystemExit("Signing key must be a private file accessible only to its owner")
if not 1 <= a.version <= 99_999_999:
    raise SystemExit("Invalid version")
# Exactly one non-executable text marker, no user input for the resource path.
marker_name = b"sera_updates/channel_585_delivery_test.txt"
pad = lambda b, alignment: b + b"\0" * (-len(b) % alignment)
payload = f"SERA Android content delivery check (base 585, update {a.version})\n".encode()
entry = pad(marker_name + b"\0", 4)
file_base = 128
directory = file_base + len(pad(payload, 16))
header = pad(struct.pack("<4sIIIIIQQ", b"GDPC", 4, 4, 7, 2, 2, file_base, directory), 128)
pack = header + pad(payload, 16) + struct.pack("<II", 1, len(entry)) + entry + struct.pack("<QQ", 0, len(payload)) + hashlib.md5(payload).digest() + struct.pack("<I", 0)
filename = f"sera-{a.version}.pck"
body = (f"SERA-PCK-1\nbase=585\nversion={a.version}\nbytes={len(pack)}\n"
        f"sha256={hashlib.sha256(pack).hexdigest()}\npack={filename}\n").encode()
signature = subprocess.check_output(["openssl", "dgst", "-sha256", "-sign", str(key)], input=body)
a.output.mkdir(parents=True, exist_ok=False)
(a.output / filename).write_bytes(pack)
(a.output / "latest.manifest").write_bytes(body + b"signature=" + base64.b64encode(signature) + b"\n")

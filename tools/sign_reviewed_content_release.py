"""Sign only the exact pinned, inspected SERA content PCK; no publishing."""
import base64
import hashlib
import os
from pathlib import Path
import stat
import struct
import subprocess
import sys

def fail(msg):
    raise SystemExit(msg)

if len(sys.argv) != 5:
    fail("expected release version, committed PCK, pinned SHA-256, output directory")
version_s, candidate_s, pinned, output_s = sys.argv[1:]
if version_s != "7":
    fail("this reviewed release can only be signed as version 7")
key = Path(os.environ["SERA_CONTENT_SIGNING_KEY"])
if not key.is_file() or stat.S_IMODE(key.stat().st_mode) & 0o077:
    fail("expected an owner-only release key file")
payload = Path(candidate_s).read_bytes()
if not 0 < len(payload) <= 2_097_152 or hashlib.sha256(payload).hexdigest() != pinned:
    fail("approved payload digest does not match")
magic, packformat, major, minor, patch, flags, base_offset, directory_at = struct.unpack_from("<4sIIIIIQQ", payload,0)
if (magic,packformat,major,minor,patch)!=(b"GDPC",4,4,7,2) or flags & ~2 or directory_at < base_offset or directory_at+4 > len(payload):
    fail("unsupported resource pack header")
cur=directory_at
n,=struct.unpack_from("<I",payload,cur)
cur+=4
allowed = {
    b"assets/sera_katana_data.gdc",
    b"scripts/bittaran_battle.gdc",
    b"scripts/sera_target_scaffold.gdc",
    b"scripts/sera_target_scaffold.gd.remap",
    b"scripts/sera_grave_head.gdc",
    b"scripts/sera_icon_background.gdc",
    b"scripts/sera_item_icons.gdc",
    b"scripts/sera_nexus_entry_transition.gdc",
    b"scripts/sera_nexus_mission_transition.gdc",
    b"scripts/sera_rig.gdc",

    b"scripts/sera_canonical_placement_defaults.gdc",
    b"scripts/sera_scene_id_outlines.gdc",
    b"scripts/command_nexus.gdc",
    b"scripts/nexus_r6_interior.gdc",
    b"scripts/nexus_r6_interior.gd.remap",
    b".godot/exported/133200997/export-90f2508aae0570f1c9fce279a758507c-sera_startup_mode.scn",
    b"scripts/sera_startup_version.gd.remap",
    b"scripts/sera_startup_version.gdc",
    b"scripts/version_indicator.gdc",
}
if n!=len(allowed):
    fail("invalid reviewed resource count")
names=[]
for _ in range(n):
    size,=struct.unpack_from("<I",payload,cur)
    cur+=4
    name=payload[cur:cur+size].rstrip(b"\x00").removeprefix(b"res://")
    cur+=size
    off, size=struct.unpack_from("<QQ",payload,cur)
    expected=payload[cur+16:cur+32];file_flags,=struct.unpack_from("<I",payload,cur+32)
    cur+=36
    at=base_offset+off if flags & 2 else off
    if name not in allowed or name in names or not size or file_flags!=0 or at+size>directory_at:
        fail("unexpected resource entry")
    part=payload[at:at+size]
    remaps = {
        b"scripts/sera_target_scaffold.gd.remap": b"scripts/sera_target_scaffold.gdc",
        b"scripts/sera_startup_version.gd.remap": b"scripts/sera_startup_version.gdc",
        b"scripts/nexus_r6_interior.gd.remap": b"scripts/nexus_r6_interior.gdc",
    }
    valid_type = (name.endswith(b".gdc") and part[:4] == b"GDSC") or (
        name.endswith(b".scn") and part[:4] in (b"RSRC", b"RSCC")) or (
        name in remaps and part.strip() == b'[remap]\n\npath="res://' + remaps[name] + b'"')
    if not valid_type or hashlib.md5(part).digest()!=expected:
        fail("resource type or MD5 mismatch")
    names.append(name)
if b"scripts/sera_canonical_placement_defaults.gdc" not in names:
    fail("missing canonical location")
out=Path(output_s)
out.mkdir(parents=True,exist_ok=False)
name="sera-7.pck"
body=(f"SERA-PCK-1\nbase=585\nversion=7\nbytes={len(payload)}\n"
      f"sha256={pinned}\npack={name}\n").encode()
signature=subprocess.check_output(["openssl","dgst","-sha256","-sign",str(key)],input=body)
(out/name).write_bytes(payload)
(out/"latest.manifest").write_bytes(body+b"signature="+base64.b64encode(signature)+b"\n")
print("reviewed resources:", ", ".join(n.decode() for n in names))

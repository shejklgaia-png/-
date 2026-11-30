"""Restore the exact approved R13 preview inputs for native model/texture intake.

No runtime or CI use. Does not generate an accepted mesh or claim an official bake.
"""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import zlib

HERE = Path(__file__).resolve().parent
def git_blob_sha(data):
    return hashlib.sha1(b"blob " + str(len(data)).encode("ascii") + b"\0" + data).hexdigest()

def sha256(data, expected, label):
    if hashlib.sha256(data).hexdigest() != expected:
        raise ValueError(label + " SHA-256 mismatch")
    return data

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("output", type=Path)
    args = ap.parse_args()
    out = args.output.resolve()
    if out.exists():
        raise FileExistsError(out)
    archive = json.loads((HERE / "approved_preview.json").read_text(encoding="utf-8"))
    if archive["format"] != "SERA_GRAVE_APPROVED_PREVIEW_ARCHIVE_V1" or archive["approved_version"] != "Q08-T5-R13":
        raise ValueError("Incorrect approval snapshot")
    files = {}
    for entry in archive["files"]:
        path = Path(entry["path"])
        if path.is_absolute() or ".." in path.parts or path in files:
            raise ValueError("Unsafe or duplicate archive path")
        data = base64.b64decode(entry["content_base64"], validate=True)
        if git_blob_sha(data) != entry["git_blob_sha"]:
            raise ValueError(str(path) + " Git blob mismatch")
        files[path] = data
    # Reproduce the approved 1024px comparison map exactly, not a new full-resolution bake.
    packed = zlib.decompress(sha256(files[Path("texsta-r2-preview.zlib")], "f9a06ac36cb04440931d99eb27d9f835c9ea84db0e1cb616ebf68f67716d19e3", "R2 compressed"))
    sha256(packed, "1e74733a1aecceb2376eac99e35dbeb85b7f1c2c8b18dc16d0dcdb1d970f607c", "R2 raw")
    size = 1024 * 1024
    if len(packed) != size:
        raise ValueError("Incorrect texture resolution")
    patch = zlib.decompress(base64.b64decode(files[Path("texsta-r3-patch.b64")].strip(), validate=True))
    sha256(patch, "8c744df972d5b1f9575eb4a95255ce04ffcb0faa6e311d8b1ce05418664c617c", "R3 patch")
    if len(patch) != 2 * size:
        raise ValueError("Incorrect R3 patch size")
    current = bytes(a ^ b for a, b in zip(packed, patch[:size]))
    mask = patch[size:]
    sha256(current, "a3ff8c5bb4602587f5b7dc55e586428618220e9e360635aebfa34aaf877c5ef9", "R3 packed")
    sha256(mask, "80f055fc0e0e1220c14e84283ac7e9db5c8ce4f85e4e2e0a10e13738e8429699", "R3 mask")
    patch4 = zlib.decompress(base64.b64decode(files[Path("texsta-r4-patch.b64")].strip(), validate=True))
    sha256(patch4, "b3c156f82728441b65374aa9d42061f5c62412bc20e647af321d1e7e2fa3ff90", "R4 patch")
    if len(patch4) != 2 * size:
        raise ValueError("Incorrect R4 patch size")
    current = bytes(a ^ b for a, b in zip(current, patch4[:size]))
    mask = bytes(a ^ b for a, b in zip(mask, patch4[size:]))
    sha256(current, "f91aa71aa9fd5a11b086c0c894c114c55adc1e915505f917a6e7e7c6777f4365", "R4 packed")
    sha256(mask, "d38c3d7e1a59a509c2802b9eea2a396048fee127115db95ba731377a968b3761", "R4 mask")
    uv = sha256(files[Path("texsta-r1-assets/viewer/uv.f32")], "50432f0f292f040fdf01f7ee6b20222de4d7ffec3a72fde04617cec7a3f48ecb", "UV")
    if len(uv) != 71760:
        raise ValueError("Incorrect UV size")
    out.mkdir(parents=True)
    for path, data in files.items():
        dest = out / path
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(data)
    (out / "r4_packed_1024.bin").write_bytes(current)
    (out / "r4_wear_mask_1024.bin").write_bytes(mask)
    print("Restored approved preview inputs; official R13 UV bake and native asset still required.")

if __name__ == "__main__":
    main()

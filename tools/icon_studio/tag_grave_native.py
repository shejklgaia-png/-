"""Annotate the actual H05 native capture without changing framebuffer bytes."""
from pathlib import Path
import hashlib, json, sys
import tag_all_icons as native
root = native.ROOT
target = Path(sys.argv[1]).resolve()
native.TARGET = target
entry = {"source_model":"assets/grave_h05/mesh.json","slot":"head","rig_set":"E"}
rows = {}
for name, profile in native.CAPTURE_PROFILES.items():
    png = target / "H05.png" if name == "full" else target / name / "H05.png"
    native.annotate_one("H05",entry,name)
    # Existing annotator counts Blockbench elements; H05 uses the actual array manifest.
    record = native.read_png_metadata(png)
    record["source"]["element_count"] = 59
    record["source"]["name"] = "GRAVE R13"
    record["source"]["runtime_mesh_sha256"] = hashlib.sha256((root/"assets/grave_h05/mesh.bin").read_bytes()).hexdigest()
    record["source"]["surface_transfer_sha256"] = hashlib.sha256((root/"assets/grave_h05/detail.png").read_bytes()).hexdigest()
    raw = png.read_bytes()
    import struct
    pos = 8 + 12 + struct.unpack(">I",raw[8:12])[0]
    n = struct.unpack(">I",raw[pos:pos+4])[0]
    if raw[pos+4:pos+8] != b"tEXt": raise ValueError("missing native provenance")
    payload = native.KEY + b"\x00" + json.dumps(record,ensure_ascii=True,separators=(",",":")).encode("ascii")
    png.write_bytes(raw[:pos]+native._chunk(b"tEXt",payload)+raw[pos+12+n:])
    if native.read_png_metadata(png) != record: raise ValueError("provenance roundtrip")
    rows[name]={"path":str(png.relative_to(target)),"size":profile["pixels"],"sha256":hashlib.sha256(png.read_bytes()).hexdigest()}
(target/"capture_report.json").write_text(json.dumps({"format":"SERA_GRAVE_NATIVE_ICON_CAPTURE_V1","model":"H05","meshes":59,"profiles":rows,"camera":native.PRESET_RENDER,"visual_acceptance":"pending"},ensure_ascii=False,indent=2)+"\n",encoding="utf-8")

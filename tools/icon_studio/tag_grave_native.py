"""Record provenance on H05 Godot capture; leave IDAT unchanged."""
from pathlib import Path
import hashlib, json, sys
import tag_all_icons as native
root = native.ROOT
target = Path(sys.argv[1]).resolve()
preset = json.loads((root / "assets/ui/sera_icon_presets/H05.json").read_text(encoding="utf-8"))
source = preset["source"]
for key, name in [("fingerprint", "mesh.json"), ("runtime_mesh_sha256", "mesh.bin"), ("surface_transfer_sha256", "detail.png")]:
    if hashlib.sha256((root / "assets/grave_h05" / name).read_bytes()).hexdigest() != source[key]:
        raise ValueError("H05 source hash differs: " + name)
native.TARGET = target
native.PRESET_RENDER = preset["render"]
native.OBLIQUE_POSE = tuple(float(native.PRESET_RENDER["model_rotation_deg"][a]) for a in ("x", "y", "z"))
native.CAMERA_AUTO_FIT = float(native.PRESET_RENDER["auto_fit"])
entry = {"source_model":"assets/grave_h05/mesh.json","slot":"head","rig_set":"E"}
rows = {}
for name, profile in native.CAPTURE_PROFILES.items():
    png = target / "H05.png" if name == "full" else target / name / "H05.png"
    record = native.annotate_one("H05", entry, name)
    rows[name] = {"path":str(png.relative_to(target)), "size":profile["pixels"], "sha256":hashlib.sha256(png.read_bytes()).hexdigest(), "render":record["render"]}
(target / "capture_report.json").write_text(json.dumps({"format":"SERA_GRAVE_NATIVE_ICON_CAPTURE_V1","model":"H05","meshes":59,"profiles":rows,"camera":native.PRESET_RENDER,"visual_acceptance":"pending"}, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")

#!/usr/bin/env python3
"""Stage a native Godot Web authoring preview of a real Modesta GLB.
Uses source-project renderer resources; never modifies the source project.
Requires Godot and matching Web export templates for the export step.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
def main():
    p = argparse.ArgumentParser()
    p.add_argument("--glb", type=Path, required=True)
    p.add_argument("--stage", type=Path, required=True)
    p.add_argument("--site", type=Path, required=True)
    p.add_argument("--godot", default="godot")
    p.add_argument("--export", action="store_true")
    a = p.parse_args()
    if a.stage.exists() or a.site.exists():
        raise SystemExit("Use fresh output directories")
    if a.glb.read_bytes()[:4] != b"glTF":
        raise SystemExit("Expected actual GLB")
    a.stage.mkdir(parents=True)
    a.site.mkdir(parents=True)
    shutil.copy2(a.glb, a.stage / "model.glb")
    shutil.copy2(HERE / "preview.gd", a.stage / "preview.gd")
    pending = list(re.findall(r'res://([^"\s]+)', (HERE / "preview.gd").read_text()))
    seen = set()
    while pending:
        rel = pending.pop()
        if rel in seen or rel == "model.glb":
            continue
        seen.add(rel)
        src = ROOT / rel
        if not src.is_file():
            continue
        dst = a.stage / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src, dst)
        if src.suffix in (".gd", ".gdshader", ".gdshaderinc", ".tres", ".tscn"):
            pending.extend(re.findall(r'res://([^"\s]+)', src.read_text(encoding="utf-8")))
    (a.stage / "preview.tscn").write_text('[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://preview.gd" id="1"]\n[node name="Preview" type="Node3D"]\nscript = ExtResource("1")\n')
    (a.stage / "project.godot").write_text('''config_version=5
[application]
config/name="SERA Native Model Preview"
run/main_scene="res://preview.tscn"
config/features=PackedStringArray("4.7","GL Compatibility")
[display]
window/size/viewport_width=720
window/size/viewport_height=1280
window/stretch/mode="canvas_items"
window/stretch/aspect="expand"
[input_devices]
pointing/emulate_mouse_from_touch=false
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
''')
    (a.stage / "export_presets.cfg").write_text('''[preset.0]
name="Model Web"
platform="Web"
runnable=true
export_filter="all_resources"
export_path=""
[preset.0.options]
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
''')
    source_files = {rel:hashlib.sha256((ROOT/rel).read_bytes()).hexdigest() for rel in sorted(seen) if (ROOT/rel).is_file()}
    receipt = {"model_sha256":hashlib.sha256(a.glb.read_bytes()).hexdigest(),"renderer_sources":source_files,"exported":False,"android_parity_verified":False}
    if a.export:
        subprocess.run([a.godot,"--headless","--editor","--path",str(a.stage),"--import","--quit"],check=True)
        subprocess.run([a.godot,"--headless","--path",str(a.stage),"--export-release","Model Web",str((a.site/"index.html").resolve())],check=True)
        receipt["exported"] = True
    (a.site/"preview_receipt.json").write_text(json.dumps(receipt,indent=2)+"\n")
if __name__ == "__main__":
    main()

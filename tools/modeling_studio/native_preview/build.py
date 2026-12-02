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
    p.add_argument("--expected-sha256", help="Required source identity for a published version")
    p.add_argument("--lower-body-motion", action="store_true", help="Opt-in standard lower-body source motion trial")
    a = p.parse_args()
    if a.stage.exists() or a.site.exists():
        raise SystemExit("Use fresh output directories")
    source = a.glb.read_bytes()
    if source[:4] != b"glTF":
        raise SystemExit("Expected actual GLB")
    source_sha = hashlib.sha256(source).hexdigest()
    if a.expected_sha256 and source_sha != a.expected_sha256.lower():
        raise SystemExit("Source GLB SHA256 mismatch")
    a.stage.mkdir(parents=True)
    a.site.mkdir(parents=True)
    shutil.copy2(a.glb, a.stage / "model.glb")
    shutil.copy2(HERE / "preview.gd", a.stage / "preview.gd")
    pending = list(re.findall(r'res://([^"\s]+)', (HERE / "preview.gd").read_text()))
    preview_entry = "preview.gd"
    motion_sources = {}
    if a.lower_body_motion:
        import struct
        gltf = json.loads(source[20:20+struct.unpack_from("<I", source, 12)[0]])
        nodes = {n["name"]: n for n in gltf["nodes"]}
        joints = ["Waist","Thigh_R","LowerLeg_R","Foot_R","Thigh_L","LowerLeg_L","Foot_L"]
        if any(n not in nodes or "mesh" in nodes[n] or "rotation" in nodes[n] or "matrix" in nodes[n] for n in joints):
            raise SystemExit("Lower-body rigid rest hierarchy required")
        source_path = ROOT / "models/core/Standard.bbmodel"
        raw = json.loads(source_path.read_text(encoding="utf-8"))
        groups = {g["name"]:g for g in raw["groups"]}
        # Standard faces -Z; candidate faces +Z; 180deg proper rotation swaps spatial sides.
        mapping = {n:groups[n if n=="Waist" else n[:-1]+("L" if n.endswith("R") else "R")]["uuid"] for n in joints}
        if any(groups[n if n=="Waist" else n[:-1]+("L" if n.endswith("R") else "R")].get("rotation",[0,0,0]) != [0,0,0] for n in joints):
            raise SystemExit("Source bind rotation changed: review retarget mapping")
        if not (nodes["Thigh_R"]["translation"][0]>0 and groups["Thigh_L"]["origin"][0]<0):
            raise SystemExit("Source/candidate side mapping changed")
        import math
        source_leg_length = (math.dist(groups["Thigh_R"]["origin"],groups["LowerLeg_R"]["origin"])+math.dist(groups["LowerLeg_R"]["origin"],groups["Foot_R"]["origin"]))*0.065
        allowed = {"Wait_motion","Guard","Guard_REACTION","Boost_front","Boost_back","Boost_right","Boost_Left","melee1","Melee2","Melee3","Jump","Step_R","Step_L","Frontstep","Backstep","Damageknock","Bash"}
        clips = []
        for clip in raw["animations"]:
            if clip["name"] in allowed:
                clips.append({"name":clip["name"],"length":clip.get("length",0),"animators":{k:v for k,v in clip["animators"].items() if k in mapping.values()}})
        if {c["name"] for c in clips} != allowed:
            raise SystemExit("Missing source lower-body clips")
        source_links = {}
        for side in ("R","L"):
            source_side = "L" if side=="R" else "R"
            origins = [groups[n+"_"+source_side]["origin"] for n in ("Thigh","LowerLeg","Foot")]
            source_links[side] = [[(b-a)*0.065 for a,b in zip(origins[i],origins[i+1])] for i in range(2)]
        motion = {"target_source_ids":mapping,"source_leg_length_m":source_leg_length,"source_links_m":source_links,"animations":clips}
        motion_path = a.stage/"lower_motion.json"
        motion_path.write_text(json.dumps(motion,separators=(",",":")),encoding="utf-8")
        for rel in ["models/core/Standard.bbmodel","assets/sera_v116_motion_data.gd","scripts/sera_v107_locomotion.gd"]:
            motion_sources[rel] = hashlib.sha256((ROOT/rel).read_bytes()).hexdigest()
        motion_sources["lower_motion.json"] = hashlib.sha256(motion_path.read_bytes()).hexdigest()
        motion_sources["lower_body_preview.gd"] = hashlib.sha256((HERE/"lower_body_preview.gd").read_bytes()).hexdigest()
        preview_entry = "lower_body_preview.gd"
        shutil.copy2(HERE / preview_entry,a.stage / preview_entry)
        pending.extend(re.findall(r'res://([^"\s]+)',(HERE/preview_entry).read_text()))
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
    (a.stage / "preview.tscn").write_text('[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://'+preview_entry+'" id="1"]\n[node name="Preview" type="Node3D"]\nscript = ExtResource("1")\n')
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
include_filter="*.bbmodel,*.json"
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
    required_renderer = {"scripts/sera_view_edges.gd", "scripts/sera_scene_id_outlines.gd",
                         "scripts/sera_outline_standard.gd", "scripts/sera_part_preview_lighting.gd",
                         "shaders/sera_visible_mesh_id_outline_core.gdshaderinc"}
    missing = required_renderer - source_files.keys()
    if missing:
        raise SystemExit("Missing canonical game renderer resources: " + ", ".join(sorted(missing)))
    receipt = {"format":"SERA_NATIVE_PREVIEW_V2","model_sha256":source_sha,"renderer_sources":source_files,"render_policy":"SERA_GAME_NATIVE_RENDER_REQUIRED_V1","same_source_not_pixel_parity":True,"preview_script_sha256":hashlib.sha256((HERE/"preview.gd").read_bytes()).hexdigest(),"exported":False,"android_parity_verified":False,"https_verified":False}
    if a.lower_body_motion:
        receipt["lower_body_motion_sources"] = motion_sources
        receipt["motion_parity_verified"] = False
    if a.export:
        receipt["engine_version"] = subprocess.check_output([a.godot,"--version"],text=True).strip()
        subprocess.run([a.godot,"--headless","--editor","--path",str(a.stage),"--import","--quit"],check=True)
        if a.lower_body_motion:
            audit_path = a.site/"lower_run_audit.json"
            subprocess.run([a.godot,"--headless","--path",str(a.stage),"--","--audit-lower-run",str(audit_path.resolve())],check=True,timeout=120)
            audit = json.loads(audit_path.read_text())
            if not audit.get("passed") or audit.get("samples")!=768:
                raise SystemExit("Native lower-body pose audit failed")
            receipt["lower_run_audit_sha256"] = hashlib.sha256(audit_path.read_bytes()).hexdigest()
        subprocess.run([a.godot,"--headless","--path",str(a.stage),"--export-release","Model Web",str((a.site/"index.html").resolve())],check=True)
        html_path=a.site/"index.html"
        html=html_path.read_text(encoding="utf-8")
        controls=(HERE/("lower_body_controls.html" if a.lower_body_motion else "web_controls.html")).read_text(encoding="utf-8")
        # Install the UI callbacks before the engine can invoke them, including
        # a bounded startup monitor. Keep the native Godot renderer unchanged.
        script_marker = '<script src="index.js"></script>'
        if script_marker not in html:
            raise SystemExit("Missing Godot bootstrap script")
        html = html.replace(script_marker, controls+"\n"+script_marker, 1)
        progress_marker = "'onProgress': function (current, total) {"
        started_marker = "setStatusMode('hidden');"
        error_marker = "function displayFailureNotice(err) {"
        if any(marker not in html for marker in (progress_marker, started_marker, error_marker)):
            raise SystemExit("Unknown Godot startup template")
        html = html.replace(progress_marker, progress_marker+"\n                window.seraBoot.progress(current, total);", 1)
        html = html.replace(started_marker, "window.seraBoot.started();\n            "+started_marker, 1)
        html = html.replace(error_marker, error_marker+"\n        window.seraBoot.fail(err instanceof Error ? err.message : String(err));", 1)
        html_path.write_text(html.replace('lang="en"','lang="ja"',1),encoding="utf-8")
        receipt["web_controls_sha256"]=hashlib.sha256(controls.encode()).hexdigest()
        required = ["index.html", "index.js", "index.wasm", "index.pck"]
        if any(not (a.site/name).is_file() or not (a.site/name).stat().st_size for name in required):
            raise SystemExit("Incomplete Godot Web export")
        receipt["web_files"] = {f.name:hashlib.sha256(f.read_bytes()).hexdigest() for f in sorted(a.site.iterdir()) if f.is_file()}
        receipt["exported"] = True
    (a.site/"preview_receipt.json").write_text(json.dumps(receipt,indent=2)+"\n")
if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Export one slim SERA Godot Web/GL Compatibility scene and the intake form.
Do not approximate the SeraRig mesh/material in browser JavaScript.
Usage:
  python3 tools/equipment_intake/build_web_preview.py --stage /tmp/sera-web --site /tmp/sera-site
  godot --headless --editor --path /tmp/sera-web --import --quit
  godot --headless --path /tmp/sera-web --export-release "SERA Equipment Web" /tmp/sera-site/preview/preview.html
"""
from __future__ import annotations

import argparse
import html
import hashlib
import json
import subprocess
from pathlib import Path
import re
import shutil

ROOT = Path(__file__).resolve().parents[2]
HERE = ROOT / "tools" / "equipment_intake"
SCENE = Path("tools/equipment_intake/godot_preview.tscn")
# Runtime FileAccess paths are not automatically discovered by the Godot
# resource dependency scanner. Include the exact canonical Blockbench assets.
LIVE_MODELS = (
    "assets/sera_source.json",
    "tools/modeling_studio/torso_r24.json",
    "tools/equipment_intake/r24_model.scn",
    "tools/modeling_studio/type_s_booster_r03.json",
    "tools/equipment_intake/bst_s01_r03.glb",
    "models/core/Equipment.bbmodel",
    "models/core/BirdLeg.bbmodel",
    "models/core/Katana.bbmodel",
    "models/storage/Head_C.bbmodel",
    "models/storage/LowerBody_D.bbmodel",
    "models/storage/カメラアイ頭部.bbmodel",
    "assets/grave_h05/mesh.json",
    "assets/grave_h05/mesh.bin",
    "assets/grave_h05/detail.png",
    "assets/grave_h05/fastener.png",
    *(f"assets/grave_h05/wear_{stage}.png" for stage in range(6)),
)
PRELOAD_RE = re.compile(r'(?:preload|load)\(\s*"res://([^"]+)"\s*\)')


def slim_project(stage: Path) -> list[str]:
    if stage.resolve() == ROOT.resolve():
        raise ValueError("stage must not be the source project")
    stage.mkdir(parents=True, exist_ok=True)
    pending = {SCENE, Path("tools/equipment_intake/godot_preview.gd"),
               Path("tools/equipment_intake/preview_runtime_check.gd")}
    pending.update(Path(p) for p in LIVE_MODELS)
    copied: set[Path] = set()
    while pending:
        relative = pending.pop()
        if relative in copied:
            continue
        src = ROOT / relative
        if not src.is_file():
            raise FileNotFoundError(f"Missing required SERA resource: {relative}")
        dst = stage / relative
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src, dst)
        copied.add(relative)
        if src.suffix in {".gd", ".tscn", ".tres", ".gdshader", ".gdshaderinc"}:
            content = src.read_text(encoding="utf-8")
            for match in re.finditer(r'#include\s+"res://([^"]+)"', content):
                pending.add(Path(match.group(1)))
            for match in PRELOAD_RE.finditer(content):
                pending.add(Path(match.group(1)))
            for match in re.finditer(r'(?:path|script)\s*=\s*"?res://([^"\n]+)', content):
                pending.add(Path(match.group(1)))
    project = """
config_version=5

[application]
config/name="SERA Equipment Native Preview"
run/main_scene="res://tools/equipment_intake/godot_preview.tscn"
config/features=PackedStringArray("4.7", "GL Compatibility")

[display]
window/size/viewport_width=512
window/size/viewport_height=512
window/stretch/mode="canvas_items"

[input_devices]
pointing/emulate_mouse_from_touch=false

[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/vram_compression/import_etc2_astc=true
"""
    (stage / "project.godot").write_text(project.lstrip(), encoding="utf-8")
    preset = """
[preset.0]
name="SERA Equipment Web"
platform="Web"
runnable=true
advanced_options=false
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="*.bbmodel,*.json,assets/grave_h05/mesh.bin"
exclude_filter=""
export_path=""
patches=PackedStringArray()
encryption_include_filters=""
encryption_exclude_filters=""
seed=0
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.0.options]
custom_template/debug=""
custom_template/release=""
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false
"""
    (stage / "export_presets.cfg").write_text(preset.lstrip(), encoding="utf-8")
    return sorted(map(str, copied))


def canonical_dictionary(path: str, name: str) -> dict:
    """The live catalog and stats currently use JSON-compatible GDScript literals."""
    source = (ROOT / path).read_text("utf-8")
    match = re.search(r"(?ms)^const " + re.escape(name) + r"(?:\s*:\s*Dictionary)?\s*=\s*(\{.*?^\})", source)
    if not match:
        raise ValueError(f"Missing canonical dictionary: {path}:{name}")
    literal = re.sub(r"(?m)^\s*#.*$", "", match.group(1))
    return json.loads(re.sub(r",\s*([}\]])", r"\1", literal))


def reference_database() -> dict:
    catalog = canonical_dictionary("scripts/sera_prototype_catalog.gd", "PROTOTYPES")
    profiles = canonical_dictionary("scripts/sera_part_stats.gd", "PROFILES")
    shares = canonical_dictionary("scripts/sera_part_stats.gd", "WEIGHT_SHARES")
    commit = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    parts = {}
    for blueprint, spec in catalog.items():
        slot, variant = spec["slot"], spec["rig_set"]
        path = spec["source_model"]
        raw = (ROOT / path).read_bytes()
        model = json.loads(raw)
        entry = dict(blueprint_id=blueprint, name=spec["name"], path=path,
                     sha256=hashlib.sha256(raw).hexdigest(), commit=commit,
                     model_name=model.get("name", Path(path).stem),
                     element_count=len(model.get("elements", model.get("parts", []))))
        if path == "assets/grave_h05/mesh.json":
            entry["model_name"] = "GRAVE R13"
            entry["runtime_mesh_sha256"] = hashlib.sha256((ROOT / "assets/grave_h05/mesh.bin").read_bytes()).hexdigest()
            entry["surface_transfer_sha256"] = hashlib.sha256((ROOT / "assets/grave_h05/detail.png").read_bytes()).hexdigest()
        if variant not in profiles.get(slot, {}):
            raise ValueError(f"Missing live stat profile: {blueprint}")
        if variant in parts.setdefault(slot, {}):
            raise ValueError(f"Duplicate authoring variant: {slot}/{variant}")
        parts[slot][variant] = entry
    # T03 is now in the live catalog; preserve source/native provenance.
    r24 = parts["torso"]["C"]
    r24_scene = (HERE / "r24_model.scn").read_bytes()
    if r24["sha256"] != "fa99f6a01bb356626731176d5a9579acfaa9fc147ad8f4799aa3e71dc56aee91":
        raise ValueError("R24 model source changed; refresh the native scene before publishing")
    scene_sha = hashlib.sha256(r24_scene).hexdigest()
    if scene_sha != "adb12323e5c03ee1d894b78a3eba4ff2f28738aac9bb7448bf8601b5cc1b25d2":
        raise ValueError("R24 runtime scene changed; refresh accepted provenance")
    r24.update(model_name="R24-M2", candidate=False,
        preview_glb_sha256="820a125e22d589479dd729f7243d4f264bf41d50b1c39a4eec20d870bdbbfff0",
        native_scene_sha256=scene_sha,
        model_fit={"size":143,"neck":120,"shoulder":{"x":100,"y":0,"z":-44},"waist":{"x":0,"y":4,"z":34}})
    # Candidate only: keep production catalog untouched until user exports the settings.
    bst_path = "tools/modeling_studio/type_s_booster_r03.json"
    bst_raw = (ROOT / bst_path).read_bytes()
    bst_sha = hashlib.sha256(bst_raw).hexdigest()
    bst_glb_sha = hashlib.sha256((HERE / "bst_s01_r03.glb").read_bytes()).hexdigest()
    if bst_sha != "01bd1963f344481ccb791f162fcd1c93fc16d57e24367ab7b1845cf22c71c373" or bst_glb_sha != "e5ea1615354d78192d9ab4f60ddd8d9b6d63ed0c567e1998cff7ffdee60ee955":
        raise ValueError("BST-S01 R03 provenance changed")
    if "C" in parts["booster"] or "C" in profiles["booster"] or "B03" in catalog:
        raise ValueError("BST-S01 candidate conflicts with the live catalog; migrate explicitly")
    parts["booster"]["C"] = dict(blueprint_id="B03", name="BST-S01（登録候補）",
        path=bst_path, sha256=bst_sha, commit=commit, model_name="BST-S01 R03",
        element_count=len(json.loads(bst_raw)["parts"]), candidate=True,
        preview_glb_sha256=bst_glb_sha, model_fit={"size":100,"offset":{"x":0,"y":0,"z":0}})
    # A values are editable draft defaults, not an accepted combat profile.
    profiles["booster"]["C"] = dict(profiles["booster"]["A"])
    return dict(profiles=profiles, shares=shares, parts=parts, source=parts["head"]["D"])


def webpage(site: Path) -> None:
    """Retain SERA's existing UI rules, input panels and graphics settings."""
    source = (HERE / "dist" / "SERA_Equipment_Intake_IRIS.html").read_text("utf-8")
    style = re.search(r"<style>([\s\S]*?)</style>", source)
    tabs = re.search(r'<nav id="intakeTabs"[\s\S]*?</nav>', source)
    panels = re.search(r'<section class="card intakePanel"[\s\S]*?</main>', source)
    data = re.search(r'<script type="application/json" id="intake-reference-data">([\s\S]*?)</script>', source)
    if not all((style, tabs, panels, data)):
        raise ValueError("Cannot find original SERA UI tabs/panels/reference data")
    # Guard against the old giant per-model JSON pack being embedded again.
    assert "intake-model-packs" not in data.group(0)
    json.loads(data.group(1))
    reference = '<script type="application/json" id="intake-reference-data">' + json.dumps(reference_database(), ensure_ascii=False).replace('<', '\\u003c') + '</script>'
    css = style.group(1)
    # Hiding the old HTML WebGL canvas is NOT enough: it must be removed.
    native_layout = """
<section class="card" id="intake-viewer-card">
 <div class="viewer-top"><h2>3D PREVIEW <span class="pill">GODOT / GL</span></h2>
 <small id="modelTitle">SERA NATIVE EQUIPMENT</small></div>
 <div class="viewer" id="viewer">
  <iframe id="godotPreview" title="SERA Godot 装備プレビュー"
   src="preview/preview.html" allow="fullscreen" scrolling="no"></iframe>
  <div id="frame" class="hidden"></div>
  <div class="viewer-caption" id="hint">1本指：回転 / 2本指：平行移動・ピンチ</div>
 </div>
 <div id="status" role="status">Godot WebGL2プレビューを読み込んでいます…</div>
 <div class="sample-row">
 <span id="bundleTag">SERA Rig / REAL GAME MATERIALS</span>
 <button id="reset" type="button">カメラ初期化</button></div>
 <div class="actions"><button type="button" class="primary" id="downloadPng">Godot画像を保存</button></div>
 <div id="intake-picker" hidden>
  <div class="subhead">FULL BODY / EQUIPPED PARTS</div>
  <p id="rigHint" class="helper">全身装備Aを基準に、実ゲーム用のモデルを換装します。</p>
  <div id="partChoices"></div>
 </div>
 <p class="loaded-note">描画：Godot 4.7 / SeraRig / SeraEquipment / ViewEdges。BlockbenchをJavaScriptで再メッシュ化しません。</p>
</section>
<section class="card" id="intake-controls" hidden>
 <h2>ICON STUDIO / GODOT</h2>
 <p class="helper">アイコンもGodotシーンから撮影します。モーション・輪郭線・反射はゲーム素材を使用します。</p>
 <div class="field"><label for="yaw">左右回転</label><input id="yaw" type="range" min="-180" max="180" value="160"><output id="yawVal">160°</output></div>
 <div class="field"><label for="pitch">上下回転</label><input id="pitch" type="range" min="-89" max="89" value="-18"><output id="pitchVal">-18°</output></div>
 <div class="field"><label for="roll">傾き</label><input id="roll" type="range" min="-180" max="180" value="0"><output id="rollVal">0°</output></div>
 <div class="field"><label for="zoom">拡大</label><input id="zoom" type="range" min="0.25" max="4" step="0.01" value="1"><output id="zoomVal">100%</output></div>
 <div class="field"><label for="panX">左右移動</label><input id="panX" type="range" min="-0.7" max="0.7" step="0.005" value="0"><output id="panXVal">0</output></div>
 <div class="field"><label for="panY">上下移動</label><input id="panY" type="range" min="-0.7" max="0.7" step="0.005" value="0"><output id="panYVal">0</output></div>
 <div class="field"><label for="outlinePx">輪郭線幅（本体シェーダー）</label><input id="outlinePx" type="range" min="0" max="6" step="0.5" value="3"><output id="outlinePxVal">3px</output></div>
 <div class="sample-row"><label><input id="showFrame" type="checkbox"> 撮影用ガイドを表示（PNGには含めない）</label></div>
 <div class="two"><button id="copy" class="primary">アイコン設定をコピー</button><button id="savePreset">この端末に保存</button></div>
 <textarea id="presetText" spellcheck="false" aria-label="アイコン撮影設定"></textarea>
 <div class="two"><button id="applyPreset">設定テキストを適用</button><button id="exportPreset">設定JSONを保存</button></div>
 <div class="two"><select id="saved"><option value="">保存設定を選択</option></select><button id="loadSaved">読み込む</button></div>
</section>
"""
    extra_css = """
#godotPreview{width:100%;height:100%;border:0;display:block;background:#101c26;touch-action:none}
#viewer{touch-action:none}#viewer iframe{aspect-ratio:1;width:100%;height:auto}
#intake-main .viewer{width:min(100%,600px);aspect-ratio:1;max-width:100%}
#intake-main .viewer-caption{pointer-events:none}
#intake-main #intake-viewer-card{position:sticky;top:0;z-index:2}
@media(max-width:800px){#intake-main #intake-viewer-card{position:relative}}
/* FULL BODY: the entire Godot canvas stays visible while the independent
   control pane scrolls. Do not reparent/reload the live iframe. */
body.intake-rig-workspace{height:100vh;height:100dvh;min-height:0;display:flex;flex-direction:column;overflow:hidden}
body.intake-rig-workspace>header{flex:0 0 auto;padding-block:6px}
body.intake-rig-workspace>aside{display:none}
body.intake-rig-workspace>#intakeTabs{flex:0 0 auto;width:100%;display:flex;overflow-x:auto;gap:3px;padding:3px 8px}
body.intake-rig-workspace>#intakeTabs button{flex:1 0 auto;padding:5px 9px;min-height:34px;white-space:nowrap}
body.intake-rig-workspace #intake-main{flex:1 1 0;min-height:0;width:100%;margin:0 auto;padding:6px;gap:6px;display:grid;grid-template-columns:minmax(0,1fr) minmax(300px,420px);grid-template-rows:minmax(0,1fr);align-items:stretch;overflow:hidden;padding-bottom:max(6px,env(safe-area-inset-bottom))}
body.intake-rig-workspace #intake-main>#intake-viewer-card{grid-column:1;grid-row:1;position:relative;top:auto;min-height:0;min-width:0;display:flex;flex-direction:column;align-items:center;justify-content:flex-start;gap:3px;padding:6px;overflow:hidden;container-type:size}
body.intake-rig-workspace #intake-viewer-card .viewer-top{width:100%;padding:0;flex:0 0 auto}
body.intake-rig-workspace #intake-viewer-card h2{margin:0;padding:0;border:0;font-size:11px}
body.intake-rig-workspace #intake-viewer-card .viewer{flex:0 0 auto;margin:0 auto;width:min(100%,600px,max(1px,calc(100cqh - 62px)));height:auto;aspect-ratio:1;max-width:100%}
body.intake-rig-workspace #viewer iframe{height:100%;width:100%;aspect-ratio:1}
body.intake-rig-workspace #intake-viewer-card #status{margin:0;min-height:0;font-size:10px;line-height:1.2;max-height:2.4em;overflow:auto;width:100%}
body.intake-rig-workspace #intake-viewer-card>.sample-row{padding:0;width:100%}
body.intake-rig-workspace #intake-viewer-card #reset{min-height:30px;padding:3px 8px;font-size:11px}
body.intake-rig-workspace #intake-viewer-card #bundleTag,
body.intake-rig-workspace #intake-viewer-card>.loaded-note,
body.intake-rig-workspace #intake-viewer-card>.actions,
body.intake-rig-workspace #intake-viewer-card .viewer-caption{display:none}
body.intake-rig-workspace #intake-main>[data-section="rig"]{grid-column:2;grid-row:1;min-height:0;min-width:0;overflow-y:auto;overscroll-behavior:contain;scrollbar-gutter:stable;padding:8px;touch-action:pan-y}
body.intake-rig-workspace [data-section="rig"]>.loaded-note{display:none}
body.intake-rig-workspace [data-section="rig"] h2{margin:0 0 4px;padding-bottom:4px;font-size:13px}
body.intake-rig-workspace [data-section="rig"] .subhead{margin:6px 0 2px}
body.intake-rig-workspace [data-section="rig"] .field{grid-template-columns:82px minmax(0,1fr) 64px;gap:5px;margin:0;min-height:33px}
body.intake-rig-workspace [data-section="rig"] .field input[type=range]{min-height:32px}
body.intake-rig-workspace [data-section="rig"] .ratioNumber{min-height:32px;width:64px}
body.intake-rig-workspace [data-section="rig"] .helper{margin:3px 0}
body.intake-rig-workspace #r24AttachmentField>.helper{font-size:10px}
body.intake-rig-workspace #r24AttachmentReset{width:100%;min-height:34px;padding:4px}
body.intake-rig-workspace #intake-picker{border-top:1px solid #55798a;margin-top:8px;padding-top:5px}
@media(max-width:800px) and (orientation:portrait){
 body.intake-rig-workspace>header .tag{display:none}
 body.intake-rig-workspace #intake-main{grid-template-columns:minmax(0,1fr);grid-template-rows:minmax(0,40%) minmax(0,1fr)}
 body.intake-rig-workspace #intake-main>#intake-viewer-card{grid-column:1;grid-row:1}
 body.intake-rig-workspace #intake-main>[data-section="rig"]{grid-column:1;grid-row:2}
}
@media(max-width:800px) and (orientation:landscape){
 body.intake-rig-workspace #intake-main{grid-template-columns:minmax(0,1fr) minmax(0,1fr)}
}

"""
    html_document = (
        '<!doctype html><html lang="ja"><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">'
        '<title>SERA | GODOT EQUIPMENT INTAKE</title>'
        '<style>' + css + extra_css + '</style></head><body>'
        '<header><div class="title">SERA <span>EQUIPMENT INTAKE</span></div>'
        '<span class="tag">GODOT / GAME MATERIALS</span></header>'
        '<aside style="padding:10px 14px;border-bottom:1px solid #55798a">'
        '<a href="https://shejklgaia-png.github.io/Create_Tool/previews/modeling/torso/r24-intake.html">新規胴体 R24-M2：旧専用受付（予備）</a>'
        '<small>（本編未登録の候補）</small></aside>'
        + tabs.group(0) + '<main id="intake-main">' + native_layout
        + panels.group(0).replace('id="sizeEffective">100%</output></div>', 'id="sizeEffective">100%</output></div><div id="neckDepthField" hidden><div class="field"><label for="neckDepth">首の埋まり</label><input id="neckDepth" type="range" min="-100" max="300" step="5" value="120"><output id="neckDepthValue">120%</output></div><p class="helper">R24標準深さ100%・0%はリング上端・負値は上方向。初期120%。</p></div><div id="r24AttachmentField" hidden><div class="subhead">肩・腰の接続位置</div><p class="helper">肩（左右対称）</p><div class="field"><label for="shoulder_x">肩幅（片側）</label><input id="shoulder_x" type="range" min="-100" max="100" step="1" value="0"><output id="shoulder_xValue">0 mm</output></div><div class="field"><label for="shoulder_y">肩の上下</label><input id="shoulder_y" type="range" min="-100" max="100" step="1" value="0"><output id="shoulder_yValue">0 mm</output></div><div class="field"><label for="shoulder_z">肩の前後</label><input id="shoulder_z" type="range" min="-100" max="100" step="1" value="0"><output id="shoulder_zValue">0 mm</output></div><p class="helper">腰（胴体の接続位置）</p><div class="field"><label for="waist_x">腰の左右</label><input id="waist_x" type="range" min="-100" max="100" step="1" value="0"><output id="waist_xValue">0 mm</output></div><div class="field"><label for="waist_y">腰の上下</label><input id="waist_y" type="range" min="-100" max="100" step="1" value="0"><output id="waist_yValue">0 mm</output></div><div class="field"><label for="waist_z">腰の前後</label><input id="waist_z" type="range" min="-100" max="100" step="1" value="0"><output id="waist_zValue">0 mm</output></div><p class="helper">肩幅＋は外側、上下＋は上、前後＋は前。腰の左右＋はモデルの＋X方向。腰は脚を固定して胴体・頭・腕を移動。全身で確認してください。</p><button type="button" id="r24AttachmentReset">肩・腰の位置をリセット</button></div>') + reference
        + '<script src="./godot_bridge.js"></script>'
        + '<script src="./intake_ui.js"></script></body></html>'
    )
    if "id=\"intake-model-packs\"" in html_document or "<canvas id=\"glview\"" in html_document:
        raise ValueError("Legacy WebGL renderer escaped the template")
    site.mkdir(parents=True, exist_ok=True)
    (site / "index.html").write_text(html_document, "utf-8")
    shutil.copy2(HERE / "godot_bridge.js", site / "godot_bridge.js")
    shutil.copy2(HERE / "intake_ui.js", site / "intake_ui.js")
    (site / "preview").mkdir(exist_ok=True)
    (site / ".nojekyll").write_text("", "utf-8")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--stage", type=Path, required=True)
    p.add_argument("--site", type=Path, required=True)
    a = p.parse_args()
    copied = slim_project(a.stage)
    webpage(a.site)
    print(f"SERA_GODOT_WEB_STAGE_OK files={len(copied)} page={(a.site / 'index.html').stat().st_size}")

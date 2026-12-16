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
    "tools/modeling_studio/f1_mechanical_l2c_bilateral.json",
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
    registered_ap = canonical_dictionary("scripts/sera_attachment_fit.gd", "REGISTERED_MM")
    commit = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    parts = {}
    for blueprint, spec in catalog.items():
        # Economic-validation proxy items share a real equipment mesh slot.
        # They are not independently authorable parts. Keep the production
        # blueprint as the only editor entry; reject inconsistent aliases.
        proxy = spec.get("proxy_blueprint")
        if proxy is not None:
            target = catalog.get(proxy)
            if (not target or target.get("proxy_blueprint") is not None
                    or any(spec.get(key) != target.get(key) for key in ("slot", "rig_set", "source_model"))):
                raise ValueError(f"Invalid equipment validation proxy: {blueprint} -> {proxy}")
            continue
        slot, variant = spec["slot"], spec["rig_set"]
        path = spec["source_model"]
        raw = (ROOT / path).read_bytes()
        model = json.loads(raw)
        entry = dict(blueprint_id=blueprint, name=spec["name"], path=path,
                     sha256=hashlib.sha256(raw).hexdigest(), commit=commit,
                     model_name=model.get("name", Path(path).stem),
                     element_count=len(model.get("elements", model.get("parts", []))))
        entry["registered_attachment_mm"] = registered_ap.get(slot, {}).get(variant, {})
        entry["attachment_frame_revision"] = "katana_dual_mount_v1" if slot == "weapon_r" and variant == "K" else "native_mount_v1"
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
    t03 = json.loads((ROOT / "models/manifest.json").read_text("utf-8"))["native_parts"]["torso_R24_M2"]
    derived_r24 = "tools/modeling_studio/torso_r24_budget_v2.json"
    derived_sha = hashlib.sha256((ROOT / derived_r24).read_bytes()).hexdigest()
    if ((t03["blueprint"], t03["slot"], t03["rig_set"], t03["runtime"]) != ("T03", "torso", "C", "tools/equipment_intake/r24_model.scn")
            or t03["source"] != r24["path"] or t03["source_sha256"] != r24["sha256"]
            or t03["derived_source"] != derived_r24 or derived_sha != "4860c8154c8fc654c27fe87ae13ebabd6243c76c9569c383b1970b58bacc449e"
            or derived_sha != t03["derived_source_sha256"] or scene_sha != t03["runtime_sha256"]):
        raise ValueError("R24 native/authoring provenance changed")
    r24.update(model_name="R24-M2", candidate=False,
        preview_glb_sha256=t03["labeled_glb_sha256"],
        native_scene_sha256=scene_sha,
        derived_model_path=derived_r24, derived_model_sha256=derived_sha,
        model_fit={"size":105,"neck":120,"shoulder":{"x":100,"y":0,"z":-44},"waist":{"x":0,"y":4,"z":34}})
    r24["attachment_frame_revision"] = "native_mount_v1+r24_shoulder_socket_v1"
    # B03 is now a production catalog entry. Preserve the accepted pair.
    bst = parts["booster"]["C"]
    bst_glb_sha = hashlib.sha256((HERE / "bst_s01_r03.glb").read_bytes()).hexdigest()
    if bst["sha256"] != "01bd1963f344481ccb791f162fcd1c93fc16d57e24367ab7b1845cf22c71c373" or bst_glb_sha != "e5ea1615354d78192d9ab4f60ddd8d9b6d63ed0c567e1998cff7ffdee60ee955":
        raise ValueError("BST-S01 R03 provenance changed")
    bst.update(model_name="BST-S01 R03", candidate=False,
        preview_glb_sha256=bst_glb_sha,
        model_fit={"size":172,"offset":{"x":0,"y":156,"z":68}})
    # A03 is now a production blueprint using the shared native adapter.
    f1 = parts["arms"]["C"]
    if f1["sha256"] != "d27104cb82c5c7f053ebe338ea4704805141d5342c2edd7c0bbbe11ccf153edd" or f1["element_count"] != 149:
        raise ValueError("A03 source provenance changed")
    f1.update(candidate=False, preview_kind="native_registered",
        model_fit={"size":120}, attachment_frame_revision="native_mount_v1")
    # Source provenance stays on the original assets. The R02 mesh adapter is shared
    # by the running game and native Web build, not an independent preview mesh.
    for slot, variants in parts.items():
        for variant, entry in variants.items():
            entry["common_connector"] = {"revision": "V1_R02", "state": "adapter" if (slot, variant) in (("torso", "C"), ("arms", "C")) else "pending", "source_blob": "35808b0ca8ce9bbb61e1a65856854f5de754b52c"}
    return dict(profiles=profiles, shares=shares, parts=parts, source=parts["head"]["D"],
                release={"commit": commit, "candidate_mode": "bundled_a03", "registered_blueprint": "A03"})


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
    database = reference_database()
    full_revision = database["source"]["commit"]
    revision = full_revision[:12]
    reference = '<script type="application/json" id="intake-reference-data">' + json.dumps(database, ensure_ascii=False).replace('<', '\\u003c') + '</script>'
    css = style.group(1)
    # Hiding the old HTML WebGL canvas is NOT enough: it must be removed.
    native_layout = """
<section class="card" id="intake-viewer-card">
 <div class="viewer-top"><h2>3D PREVIEW <span class="pill">GODOT / GL</span></h2>
 <small id="modelTitle">SERA NATIVE EQUIPMENT</small></div>
 <div class="viewer" id="viewer">
  <iframe id="godotPreview" title="SERA Godot 装備プレビュー"
   data-src="preview/preview.html" allow="fullscreen" scrolling="no"></iframe>
  <div id="frame" class="hidden"></div>
  <div class="viewer-caption" id="hint">1本指：回転 / 2本指：平行移動・ピンチ</div>
 </div>
 <div id="status" role="status" aria-live="polite">3Dプレビューは表示時に起動します</div>
 <button id="retryGodotPreview" type="button" hidden>3Dプレビュー再起動</button>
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
 <div class="field"><label for="panX">左右移動</label><input id="panX" type="number" step="0.005" value="0" inputmode="decimal"><output id="panXVal">0</output></div>
 <div class="field"><label for="panY">上下移動</label><input id="panY" type="number" step="0.005" value="0" inputmode="decimal"><output id="panYVal">0</output></div>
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
#intake-main .viewer{width:min(100%,1200px);aspect-ratio:1;max-width:100%}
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
body.intake-rig-workspace #intake-main{flex:1 1 0;min-height:0;width:100%;max-width:1800px;margin:0 auto;padding:6px;gap:6px;display:grid;grid-template-columns:minmax(0,1fr) minmax(280px,360px);grid-template-rows:minmax(0,1fr);align-items:stretch;overflow:hidden;padding-bottom:max(6px,env(safe-area-inset-bottom))}
body.intake-rig-workspace #intake-main>#intake-viewer-card{grid-column:1;grid-row:1;position:relative;top:auto;min-height:0;min-width:0;display:flex;flex-direction:column;align-items:center;justify-content:flex-start;gap:3px;padding:6px;overflow:hidden;container-type:size}
body.intake-rig-workspace #intake-viewer-card .viewer-top{width:100%;padding:0;flex:0 0 auto}
body.intake-rig-workspace #intake-viewer-card h2{margin:0;padding:0;border:0;font-size:11px}
body.intake-rig-workspace #intake-viewer-card .viewer{flex:0 0 auto;margin:0 auto;width:min(100%,1200px,max(1px,calc(100cqh - 62px)));height:auto;aspect-ratio:1;max-width:100%}
body.intake-rig-workspace #viewer iframe{height:100%;width:100%;aspect-ratio:1}
body.intake-rig-workspace #intake-viewer-card #status{margin:0;min-height:0;font-size:10px;line-height:1.2;max-height:4.8em;overflow:auto;width:100%}
#retryGodotPreview{min-height:32px;padding:4px 8px;font-size:12px;flex:0 0 auto}
#retryGodotPreview[hidden]{display:none!important}
#attachmentConfirm{background:#145565;border:1px solid #68c6d9;color:#f3fbff;font-weight:700;flex:1 1 100%;min-height:44px}
#attachmentConfirm:disabled{opacity:.46}
#attachmentCommitState{font-weight:600;color:#b8e8f2}
#attachmentError{font-size:12px;line-height:1.4;color:#b8e8f2;overflow-wrap:anywhere}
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
 body.intake-rig-workspace #intake-main{grid-template-columns:minmax(0,1fr);grid-template-rows:minmax(0,65%) minmax(0,1fr)}
 body.intake-rig-workspace #intake-main>#intake-viewer-card{grid-column:1;grid-row:1}
 body.intake-rig-workspace #intake-main>[data-section="rig"]{grid-column:1;grid-row:2}
}
@media(max-width:800px) and (orientation:landscape){
 body.intake-rig-workspace #intake-main{grid-template-columns:minmax(0,1fr) minmax(0,1fr)}
}

"""
    extra_css += """

/* Mobile-first equipment workspace — shared color tokens, readable touch targets. */
:root{color-scheme:dark;--ui-bg:#0c151d;--ui-panel:#152631;--ui-input:#101f29;--ui-line:#55798a;--ui-text:#eef6f8;--ui-muted:#b1c9d4;--ui-accent:#9be4f4;--ui-nav-height:108px}
*,*::before,*::after{box-sizing:border-box}
html{background:var(--ui-bg);-webkit-text-size-adjust:100%}
body{background:var(--ui-bg);color:var(--ui-text);font-size:14px;line-height:1.5}
body>header{padding:12px 16px;border-bottom:1px solid var(--ui-line);background:#101e28;min-width:0}
header .title{font-size:21px;letter-spacing:1px;line-height:1.25}
header .title span{font-size:13px;letter-spacing:0;color:var(--ui-muted)}
header .tag{font-size:10px;white-space:nowrap}
#intake-main{width:min(100%,1120px);min-width:0;padding:12px;gap:12px}
#intake-main .card{background:var(--ui-panel);border:1px solid #385363;border-radius:10px;min-width:0;box-shadow:none;padding:14px;clip-path:none}
#intake-main h2{display:block;font-size:17px;letter-spacing:.2px;color:var(--ui-text);margin:0 0 14px;padding:0 0 9px;border-bottom:1px solid var(--ui-line)}
#intake-main h3{font-size:15px;color:var(--ui-text);margin:18px 0 8px}
#intake-main .subhead{font-size:14px;color:var(--ui-accent);letter-spacing:0;margin:18px 0 7px}
#intake-main .helper,#intake-main .notice,#intake-main .loaded-note{font-size:13px;line-height:1.6;color:var(--ui-muted);overflow-wrap:anywhere}
#intake-main .loaded-note{background:#10212b;border-left:2px solid var(--ui-line);padding:9px 10px;margin:10px 0}
#intake-main button,#intakeTabs button,#partContext select{font:inherit;letter-spacing:0;clip-path:none;border-radius:7px;min-height:44px;padding:8px 12px;line-height:1.3}
#intake-main button{background:#233e4d;border:1px solid #5b7e8e;color:var(--ui-text)}
#intake-main button.primary{background:#8bd5e8;color:#10212c;border-color:#8bd5e8;font-weight:750}
#intake-main button:disabled{opacity:.45;cursor:default}
#intake-main input:not([type=range]):not([type=checkbox]):not([type=radio]),#intake-main select,#intake-main textarea,#partContext select{background:var(--ui-input);color:var(--ui-text);border:1px solid #527184;border-radius:7px;padding:9px;min-height:44px;font-size:16px;min-width:0;max-width:100%}
#intake-main input[type=checkbox],#intake-main input[type=radio]{width:22px;height:22px;flex:0 0 22px;vertical-align:middle;margin:0 4px;accent-color:#8bd5e8}
#intake-main input[type=range]{min-height:44px;accent-color:#8bd5e8}
#intake-main label{color:var(--ui-text);font-size:14px}
#intake-main :focus-visible,#intakeTabs :focus-visible,#partContext :focus-visible{outline:2px solid var(--ui-accent);outline-offset:2px}
#intake-main .two{grid-template-columns:minmax(0,1fr) minmax(0,1fr);gap:8px}
#intake-main .actions{gap:8px}
#intake-main .field{grid-template-columns:minmax(80px,1fr) minmax(0,1.7fr) minmax(60px,.7fr);gap:8px;margin:8px 0;min-height:48px}
#intake-main .field output{font-size:13px;overflow-wrap:anywhere;color:var(--ui-accent)}
#intake-main .ratioNumber{width:100%;max-width:100%;text-align:right}
#intake-main .formItem{grid-template-columns:100px minmax(0,1fr);margin:12px 0}
#intake-main .formItem input,#intake-main .formItem select{width:100%}
#intakeTabs{width:min(100%,1120px);max-width:none;grid-template-columns:repeat(8,minmax(0,1fr));gap:5px;padding:8px 12px}
#intakeTabs button{color:var(--ui-muted);background:#162a36;border:1px solid #385363;font-size:13px;white-space:normal;min-width:0}
#intakeTabs button.active{color:#10212c;background:var(--ui-accent);border-color:var(--ui-accent);font-weight:750}
#partContext{display:flex;align-items:center;gap:10px;max-width:1120px;width:100%;margin:0 auto;padding:7px 12px;background:#101e28;border-bottom:1px solid #385363;min-width:0}
#partContext label{font-size:12px;color:var(--ui-muted);white-space:nowrap}
#partContext select{flex:1 1 0;max-width:100%;width:0;min-height:40px}
#partContext{flex-wrap:wrap}#commonConnectorStatus{flex:0 0 100%;font-size:10px;line-height:1.25;color:var(--ui-muted);margin:0;overflow-wrap:anywhere}
#intake-main #intake-viewer-card{min-width:0}
#intake-main #intake-viewer-card .viewer-top{gap:7px;min-width:0}
#intake-main #intake-viewer-card .viewer-top h2{margin:0;border:0;font-size:14px;padding:0}
#intake-main #modelTitle{font-size:12px;color:var(--ui-muted);overflow-wrap:anywhere}
#intake-main .viewer{border-radius:6px;overflow:hidden}
#intake-main #status{font-size:12px;line-height:1.4}
#intake-main #statRows{max-height:none;overflow:visible}
#intake-main .statHead{display:none}
#intake-main #statRows .statrow{grid-template-columns:minmax(0,1fr) minmax(76px,auto);gap:3px 12px;min-height:66px;padding:8px 0;border-bottom:1px solid #385363}
#statRows .statrow:not(.classrow):not(.zeroStat)>span{grid-column:1;grid-row:1;font-weight:600;color:var(--ui-text)}
#statRows .statrow:not(.classrow):not(.zeroStat)>output{grid-column:2;grid-row:1;font-size:15px;font-weight:700;color:var(--ui-accent)}
#statRows .statrow:not(.classrow):not(.zeroStat)>input[type=range]{grid-column:1;grid-row:2}
#statRows .statrow:not(.classrow):not(.zeroStat)>input[type=number]{grid-column:2;grid-row:2;width:84px;justify-self:end}
#intake-main #statRows .statrow.classrow,#intake-main #statRows .statrow.zeroStat{grid-template-columns:minmax(0,1fr) minmax(0,1fr)}
#intake-main #statRows .statrow.classrow .wide{grid-column:1/-1}
#intake-main #statRows .statrow.disabled{display:none}
#intake-main .massReadout{font-size:14px;background:#10212b;padding:10px;border-radius:7px}
#intake-main #specialEffect{min-height:110px;font-size:16px}
#intake-main .materialRow{grid-template-columns:minmax(0,1fr) 76px 60px;gap:6px}
#intake-main #addMaterial{width:100%}
#intake-main .pickRow{grid-template-columns:80px minmax(0,1fr);padding:5px 0}
#intake-main .pickDropdown summary{min-height:44px;border-radius:7px;font-size:14px}
#intake-main .pickerMenu{max-height:240px}
#intake-main .pickerMenu button{white-space:normal}
#intake-main #radar,#intake-main #distribution{width:100%!important;height:auto!important;max-width:100%;border-radius:7px}
#intake-main #distLegend{grid-template-columns:repeat(2,minmax(0,1fr))}
#intake-main .distLegendRow{font-size:12px}
#intake-main #batchSearch{width:100%;margin:4px 0 8px}
#batchCount{background:#10212b;border-radius:7px;padding:9px;font-weight:600;color:var(--ui-accent)}
#batchList{display:grid;gap:6px;margin:8px 0 14px}
#batchList .batchRow{display:grid;grid-template-columns:40px minmax(0,1fr) auto;gap:8px;align-items:center;border:1px solid #3f5c6b;border-radius:8px;padding:7px;background:#11232e}
#batchList .batchRow.is-selected{border-color:#8bd5e8;background:#1a3542}
#batchList .batchCheck{display:flex;align-items:center;justify-content:center;min-height:44px;cursor:pointer}
#batchList .batchIdentity{display:grid;gap:2px;min-width:0}
#batchList .batchIdentity strong{font-size:15px;overflow-wrap:anywhere}
#batchList .batchIdentity small{color:var(--ui-muted);font-size:12px}
#batchList .batchIdentity em{font-size:12px;font-style:normal;color:var(--ui-accent)}
#batchList .batchRow button{padding:6px 10px}
#batchList .batchRow .batchRemove{grid-column:2/-1;justify-self:end;min-height:44px}
.batchSection{border:1px solid #385363;border-radius:9px;padding:12px;background:#10212b;margin:12px 0}
#intake-main .batchSection h3{margin:0 0 8px}
#batchStat,#batchValue,#batchApply,#batchDownload{width:100%;margin-top:6px}
#batchReview,#intakeReview{margin:10px 0;min-width:0}
#batchReview summary,#intakeReview summary{cursor:pointer;padding:12px 4px;color:var(--ui-muted);min-height:44px}
#batchText,#exportText,#presetText{height:180px;max-width:100%;font-size:12px!important;white-space:pre;overflow:auto}
#intake-main .stageActions{display:grid!important;grid-template-columns:1fr;gap:8px!important;background:#10212b;border:1px solid #55798a;border-radius:9px;padding:12px}
#intake-main .stageActions button{width:100%;grid-row:1}
#intake-main .stageActions label{display:flex;align-items:center;gap:7px;min-height:44px}
#intake-main .batchGroupTitle{margin:8px 0 3px;font-size:13px;color:var(--ui-muted);font-weight:700}
body.intake-rig-workspace>header{padding:6px 12px}
body.intake-rig-workspace #partContext{flex:0 0 auto;padding-block:4px}
body.intake-rig-workspace #intake-main{width:min(100%,1800px);max-width:1800px}
body.intake-rig-workspace #intake-main>[data-section="rig"]{padding:10px}
body.intake-rig-workspace [data-section="rig"] .field{min-height:48px;margin:4px 0;grid-template-columns:minmax(72px,1fr) minmax(0,1.5fr) minmax(56px,.65fr)}
body.intake-rig-workspace [data-section="rig"] .field:has(>input:nth-of-type(2)):has(>output){grid-template-columns:minmax(72px,1fr) minmax(0,1.5fr) 76px}
body.intake-rig-workspace [data-section="rig"] .field:has(>input:nth-of-type(2)):has(>output)>output{display:none}
body.intake-rig-workspace [data-section="rig"] .field input[type=range]{min-height:44px}
body.intake-rig-workspace [data-section="rig"] .ratioNumber{min-height:44px;width:100%}
body.intake-rig-workspace [data-section="rig"] h2{font-size:16px}
body.intake-rig-workspace [data-section="rig"] .helper,body.intake-rig-workspace #r24AttachmentField>.helper{font-size:12px}
body.intake-rig-workspace #intake-main #intake-viewer-card{padding:6px}
body.intake-rig-workspace #intake-main #intake-viewer-card .viewer{width:min(100%,1200px,max(1px,calc(100cqh - 80px)))}
@media(max-width:1000px){
 body:not(.intake-rig-workspace){padding-bottom:calc(var(--ui-nav-height) + env(safe-area-inset-bottom))}
 body>header{padding:9px 12px}
 header .tag{display:none}
 body>#intakeTabs,body.intake-rig-workspace>#intakeTabs{position:fixed;bottom:0;left:0;right:0;top:auto;z-index:20;width:100%;display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:5px;padding:6px 8px calc(6px + env(safe-area-inset-bottom));background:#0d1b25;border-top:1px solid var(--ui-line);overflow:visible}
 body>#intakeTabs button,body.intake-rig-workspace>#intakeTabs button{font-size:12px;min-height:44px;padding:5px 2px;white-space:normal}
 #intake-main{display:flex;flex-direction:column;padding:8px;gap:8px}
 #intake-main>.card{width:100%}
 #intake-main .card{padding:12px}
 #intake-main #intake-viewer-card{position:relative;top:auto}
 #intake-main .viewer{width:min(100%,85dvh);max-width:100%}
 #intake-main #intake-controls{width:100%}
 #intake-main .statsPreviewHeader{gap:10px}
 #intake-main #statsPartPreview{width:88px;height:88px;flex-basis:88px}
 #partContext{padding:6px 8px;gap:6px}
 #partContext select{font-size:14px;min-height:40px}
 body.intake-rig-workspace{padding-bottom:calc(var(--ui-nav-height) + env(safe-area-inset-bottom))}
 body.intake-rig-workspace #intake-main{display:grid;padding:6px;gap:6px;grid-template-columns:minmax(0,1fr) minmax(0,1fr)}
 body.intake-rig-workspace #intake-main #intake-viewer-card .viewer{width:min(100%,max(1px,calc(100cqh - 82px)))}
}
@media(max-width:1000px) and (orientation:portrait){
 body.intake-rig-workspace #intake-main{grid-template-columns:minmax(0,1fr);grid-template-rows:minmax(0,65%) minmax(0,1fr)}
 body.intake-rig-workspace #intake-main>#intake-viewer-card{grid-column:1;grid-row:1}
 body.intake-rig-workspace #intake-main>[data-section="rig"]{grid-column:1;grid-row:2}
 body.intake-rig-workspace #intake-main #intake-viewer-card{padding:4px;gap:2px}
 body.intake-rig-workspace #intake-main #intake-viewer-card .viewer{width:min(100%,88vw,max(1px,calc(100cqh - 76px)));max-width:none}
 body.intake-rig-workspace #intake-viewer-card #reset{min-height:30px;padding:4px 8px}
 body.intake-rig-workspace #intake-viewer-card #status{max-height:2.4em}
}
@media(max-width:1000px) and (orientation:portrait) and (max-height:560px){
 body.intake-rig-workspace #intake-main{grid-template-rows:minmax(0,58%) minmax(0,1fr)}
}
@media(max-width:1000px) and (orientation:landscape){
 :root{--ui-nav-height:56px}
 body>#intakeTabs,body.intake-rig-workspace>#intakeTabs{grid-template-columns:repeat(8,minmax(0,1fr))}
 body.intake-rig-workspace #intake-main #intake-viewer-card .viewer{width:min(100%,max(1px,calc(100cqh - 65px)))}
}
@media(max-width:360px){
 #intake-main .formItem{grid-template-columns:1fr;gap:4px}
 #intake-main .materialRow{grid-template-columns:minmax(0,1fr) 64px 54px}
 #intake-main .materialRow button{padding:4px}
 #intake-main .field{grid-template-columns:72px minmax(0,1fr) 60px;gap:5px}
}

"""
    html_document = (
        '<!doctype html><html lang="ja"><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">'
        '<title>SERA | GODOT EQUIPMENT INTAKE</title>'
        '<style>' + css + extra_css + '</style></head><body>'
        '<header><div class="title">SERA <span>装備登録・編集</span></div>'
        '<a href="?part=A03" class="candidate-entry" aria-label="登録済み装備 A03">A03 装備設定</a>'
        '<span class="tag">GODOT / GAME MATERIALS</span></header>'
        + tabs.group(0) + '<main id="intake-main">' + native_layout.replace('preview/preview.html', f'preview/{full_revision}/preview.html').replace('SERA NATIVE EQUIPMENT', f'SERA / AP V4 / {revision}')
        + panels.group(0) + reference
        + f'<script src="./godot_bridge.js?v={revision}"></script>'
        + f'<script src="./intake_ui.js?v={revision}"></script></body></html>'
    )
    if "id=\"intake-model-packs\"" in html_document or "<canvas id=\"glview\"" in html_document:
        raise ValueError("Legacy WebGL renderer escaped the template")
    site.mkdir(parents=True, exist_ok=True)
    (site / "index.html").write_text(html_document, "utf-8")
    shutil.copy2(HERE / "godot_bridge.js", site / "godot_bridge.js")
    shutil.copy2(HERE / "intake_ui.js", site / "intake_ui.js")
    (site / "preview").mkdir(exist_ok=True)
    (site / ".nojekyll").write_text("", "utf-8")
    (site / "intake-release.json").write_text(json.dumps(database["release"], ensure_ascii=False) + "\n", encoding="utf-8")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--stage", type=Path, required=True)
    p.add_argument("--site", type=Path, required=True)
    a = p.parse_args()
    copied = slim_project(a.stage)
    webpage(a.site)
    print(f"SERA_GODOT_WEB_STAGE_OK files={len(copied)} page={(a.site / 'index.html').stat().st_size}")

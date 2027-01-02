#!/usr/bin/env python3
"""Build the public Windows desktop or demo from one SERA checkout (Godot 4.7.2).
Uses only a private staging tree, never changes the original Android project.
"""
import argparse
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SLIM = ROOT / "tools/android_pack/slim.py"
PREVIEW = ("tools/equipment_intake/godot_preview.gd", "tools/equipment_intake/attachment_preview.gd",
           "tools/modeling_studio/native_preview/preview.gd", "tools/modeling_studio/native_preview/retarget_trial.gd",
           "tools/modeling_studio/native_preview/torso_articulation.gd")
WINDOWS = """
[preset.0.options]

custom_template/debug=""
custom_template/release=""
debug/export_console_wrapper=0
binary_format/embed_pck=false
binary_format/architecture="x86_64"
codesign/enable=false
application/modify_resources=false
ssh_remote_deploy/enabled=false
"""

def once(text, old, new):
    if old not in text:
        raise ValueError(f"Missing project setting: {old}")
    return text.replace(old, new, 1)

def setting(text, key, value):
    updated, count = re.subn(rf'(?m)^{re.escape(key)}=.*$', f"{key}={value}", text)
    if count != 1:
        raise ValueError(key)
    return updated

def copy_project(stage):
    # Standalone media and runtime scripts only. The author's tools, tests,
    # publishing credentials and build products are outside this file set.
    names = subprocess.check_output(["git", "ls-files", "-z"], cwd=ROOT).decode().split("\0")
    for name in names:
        if not name:
            continue
        p = Path(name)
        if len(p.parts) == 1 and name not in ("project.godot", "export_presets.cfg"):
            continue
        if p.parts[0] in ("tools", ".github", "tests", "docs", "bbmodel", "blockbench", "parts_stock",
                           "turbo-loop-3d-portrait-fixed-2-godot") and name not in PREVIEW:
            continue
        if p.suffix.lower() in (".md", ".blend", ".bbmodel", ".zip", ".apk", ".psd", ".blend1",
                                ".sh", ".py", ".mp4", ".html", ".tgz", ".7z", ".gz"):
            continue
        (stage / p).parent.mkdir(exist_ok=True, parents=True)
        shutil.copy2(ROOT / p, stage / p)
    shutil.copy2(ROOT / "tools/android_pack/icon/main.png", stage / "assets/sera_windows.png")

def prepare(stage, demo):
    if stage.resolve() == ROOT or (stage / ".git").exists():
        raise ValueError("Use an isolated export copy")
    for file in HERE.glob("pc_*.gd"):
        shutil.copy2(file, stage / "scripts" / file.name)
    text = (ROOT / "project.godot").read_text(encoding="utf-8")
    number = re.search(r'^config/name="SERA v(\d+)"', text, re.M)[1]
    title = "SERA_Trial" if demo else "SERA"
    text = once(text, '[application]', '[application]\nconfig/use_custom_user_dir=true\n'
                f'config/custom_user_dir_name="UCHIDAYA/{title}"\nconfig/version="v{number}"\n'
                'config/icon="res://assets/sera_windows.png"\nboot_splash/show_image=false\n'
                'boot_splash/bg_color=Color(0.027, 0.06, 0.10, 1)')
    text = re.sub(r'(?m)^Sera(InAppUpdate|AndroidBackGuard)=.*\n', '', text)
    text = once(text, '[display]', 'SeraPC="*res://scripts/pc_input.gd"\n\n[display]')
    for key, value in {"window/size/viewport_width": 2276, "window/size/viewport_height": 1280,
                       "window/size/window/width_override": 1280, "window/size/window/height_override": 720,
                       "window/handheld/orientation": 0, "window/stretch/aspect": '"keep"',
                       "textures/vram_compression/import_etc2_astc": "false"}.items():
        text = setting(text, key, value)
    (stage / "project.godot").write_text(text, encoding="utf-8")
    text = (ROOT / "export_presets.cfg").read_text(encoding="utf-8").split("[preset.0.options]")[0]
    tags = "sera_pc,sera_public" + (",sera_demo" if demo else "")
    for key, value in {"name": "Windows", "platform": "Windows Desktop", "custom_features": tags,
                       "export_path": ""}.items():
        text = setting(text, key, f'"{value}"')
    (stage / "export_presets.cfg").write_text(text + WINDOWS, encoding="utf-8")
    # Keep a stable vertical FOV on a wide monitor. No change to camera yaw,
    # the targeting basis, or the giant machine's authored shots.
    profile = Path("scripts/sera_display_profile.gd")
    text = (ROOT / profile).read_text(encoding="utf-8")
    text = once(text, """window.content_scale_aspect = (
        Window.CONTENT_SCALE_ASPECT_EXPAND if get_mode(path) == MODE_EXPANDED
        else Window.CONTENT_SCALE_ASPECT_KEEP)""", "window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP")
    text = once(text, "if view_size.x <= 0.0 or view_size.y <= 0.0:",
                "if view_size.x >= view_size.y or view_size.x <= 0.0 or view_size.y <= 0.0:")
    (stage / profile).write_text(text, encoding="utf-8")
    for name in ("sera_startup_mode", "command_nexus", "base_exploration"):
        scene = Path(f"scenes/{name}.tscn")
        text = (ROOT / scene).read_text(encoding="utf-8")
        # Restrict only the top-level room, not the battle SubViewport or HUD.
        text = once(text, "anchors_preset = 15\nanchor_right = 1.0\nanchor_bottom = 1.0",
                    "anchors_preset = -1\nanchor_left = 0.5\nanchor_right = 0.5\nanchor_bottom = 1.0\n"
                    "offset_left = -360.0\noffset_right = 360.0")
        (stage / scene).write_text(text, encoding="utf-8")
    # Keep the centre free for the active lock. The portrait HUD normally
    # scales every bar with the full viewport width, obscuring the boss.
    meters = Path("scripts/sera_clean_training_hud.gd")
    text = (ROOT / meters).read_text(encoding="utf-8")
    text = once(text, "var scale_factor: float = size.x / DESIGN_WIDTH",
                "var scale_factor: float = size.x / (2.0 * DESIGN_WIDTH)")
    text = once(text, '    _draw_target_row("BOSS", boss_hp, boss_max,',
                """    draw_set_transform(Vector2(size.x - DESIGN_WIDTH * scale_factor, -58.0 * scale_factor),
        0.0, Vector2(scale_factor, scale_factor))
    _draw_target_row("BOSS", boss_hp, boss_max,""")
    (stage / meters).write_text(text, encoding="utf-8")
    # Several arenas use batched geometry and draw all text last. Offset
    # its background, filled bars and labels together in design space.
    fast = Path("works_gate/works_vitals_hud.gd")
    text = (ROOT / fast).read_text(encoding="utf-8")
    text = once(text, "size.x / DESIGN_WIDTH", "size.x / (2.0 * DESIGN_WIDTH)")
    text = once(text, "const BAR_LEFT := 113.0",
                "const ENEMY := Vector2(DESIGN_WIDTH, -58.0)\nconst BAR_LEFT := 113.0")
    for row, end, height in (("BOSS", "695.0", "12.0"), ("PART", "385.0", "7.0")):
        track = f"_slanted_quad(25.0, {row}_ROW_TOP + 8.0, {end}, {height})"
        text = once(text, track, f"_slanted_quad(ENEMY.x + 25.0, ENEMY.y + {row}_ROW_TOP + 8.0, "
                    f"ENEMY.x + {end}, {height})")
    for x in ("25.0", "694.0"):
        text = once(text, f"Vector2({x}, top)", f"ENEMY + Vector2({x}, top)")
    text = once(text, "_slanted_quad(25.0, top + 8.0, lerpf(25.0,",
                "_slanted_quad(ENEMY.x + 25.0, ENEMY.y + top + 8.0, ENEMY.x + lerpf(25.0,")
    (stage / fast).parent.mkdir(exist_ok=True, parents=True)
    (stage / fast).write_text(text, encoding="utf-8")
    prompt = Path("scripts/sera_title_screen.gd")
    (stage / prompt).write_text((ROOT / prompt).read_text(encoding="utf-8").replace(
        '"Tap to Start"', '"Press any button"'), encoding="utf-8")
    # A new PC profile has no saved preview material. An empty value
    # means to use the defaults and is not a JSON document.
    presets = Path("scripts/sera_iris_material_presets.gd")
    text = (ROOT / presets).read_text(encoding="utf-8")
    text = once(text, "    if raw.length() > 8192:", "    if raw.is_empty() or raw.length() > 8192:")
    (stage / presets).write_text(text, encoding="utf-8")
    updater = Path("scripts/sera_update_config.gd")
    text = (ROOT / updater).read_text(encoding="utf-8")
    for name in ("FEED", "PUBLIC_KEY_PEM"):
        text, count = re.subn(rf'(?ms)^const {name}: String = (""".*?"""|"[^"\n]*")$',
                              f'const {name}: String = ""', text)
        if count != 1:
            raise ValueError(name)
    (stage / updater).write_text(text, encoding="utf-8")
    return title, number

def godot(godot_path, stage, *args):
    proc = subprocess.run([godot_path, "--headless", "--single-threaded-scene", *args], cwd=stage,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
    failures = [s for s in proc.stdout.splitlines() if any(x in s for x in
                ("SCRIPT ERROR", "Parse Error", "Cannot export", "Failed to load script", "Failed loading resource"))]
    if proc.returncode or failures:
        print(proc.stdout, file=sys.stderr)
        raise RuntimeError("Godot export failed: " + "\n".join(failures[:8]))

def package(folder, title, number, stage, notices, out):
    target = out / f"{title}_Windows_v{number}.zip"
    if target.exists():
        raise FileExistsError(target)
    with zipfile.ZipFile(target, "x", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for ext in (".exe", ".pck"):
            file = folder / (title + ext)
            z.write(file, f"{title}/{file.name}")
        for name in ("LICENSE.txt", "COPYRIGHT.txt"):
            z.write(notices / name, f"{title}/Licenses/Godot-{name}")
        for font in (stage / "assets/fonts").glob("OFL-*.txt"):
            z.write(font, f"{title}/Licenses/{font.name}")
        readme = (HERE / "play_ja.txt").read_text(encoding="utf-8")
        readme = readme.replace("@TITLE@", title).replace("@BUILD@", number)
        z.writestr(f"{title}/Readme.txt", readme.replace("\n","\r\n").encode("utf-8-sig"))
    print(target, target.stat().st_size, flush=True)

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--notices", required=True, type=Path, help="Godot 4.7.2 LICENSE.txt and COPYRIGHT.txt")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--standard", action="store_true", help="Standard mode (default: trial)")
    args = parser.parse_args()
    args.out.mkdir(exist_ok=True, parents=True)
    editor = args.godot.resolve()
    if not subprocess.check_output([editor, "--version"], text=True).startswith("4.7.2.stable"):
        parser.error("Use Godot 4.7.2 stable")
    with tempfile.TemporaryDirectory(prefix="sera-win-") as tmp:
        stage = Path(tmp) / "src"
        stage.mkdir()
        copy_project(stage)
        title, number = prepare(stage, not args.standard)
        subprocess.run([sys.executable, str(SLIM), "fonts", str(stage)], check=True)
        godot(editor, stage, "--import")
        subprocess.run([sys.executable, str(SLIM), "assets", str(stage)], check=True)
        godot(editor, stage, "--export-release", "Windows", str(Path(tmp) / (title+".exe")))
        package(Path(tmp), title, number, stage, args.notices, args.out)

if __name__ == "__main__":
    main()

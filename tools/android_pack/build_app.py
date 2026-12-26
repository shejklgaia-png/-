#!/usr/bin/env python3
"""アプリ本体(APK)を作る。署名の鍵はGitHubの中にしか無いので、署名は sera-android-signer の手順だけが行う。
  build_app.py --godot Godotの実行ファイル --sdk Android SDK --java JDK --out アプリ.apk [--ref コミット]   署名なしで作る
  build_app.py --plan 空のフォルダー [--ref コミット]   GitHubで作って署名する手順書(sign_app.yml を埋めた物)を作る
要: Godot 4.7.2 stable と、同じ版の書き出しテンプレート。土台の番号は scripts/sera_update_config.gd。"""
import argparse, hashlib, os, re, subprocess, sys, tempfile, zipfile
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
PACKAGE = "org.shejklgaia.sera.game"   # 変えると別のアプリになる
NAME = "SERA"
ICONS = {"main_192x192": "main", "adaptive_foreground_432x432": "foreground", "adaptive_background_432x432": "background", "adaptive_monochrome_432x432": "monochrome"}   # icon/make_icon.py で作る


def plan(out, ref):
    git = lambda *x: subprocess.run(["git", *x], cwd=ROOT, stdin=subprocess.DEVNULL, capture_output=True, check=True, text=True).stdout.strip()
    git("fetch", "-q", "origin", "+refs/heads/sera-android-signer:refs/remotes/origin/sera-android-signer")
    config = git("show", f"{ref}:scripts/sera_update_config.gd"); number = lambda name: re.search(rf"(?m)^const {name}: int = (\d+)$", config)[1]
    fill = {"BASE": number("BASE"), "FLOOR": number("BUNDLED_VERSION_FLOOR"), "SOURCE": git("rev-parse", ref), "SIGNER": git("rev-parse", "origin/sera-android-signer")}
    cert = Path(__file__).with_name("app-certificate.pem").read_bytes(); fill["CERT_SHA"] = hashlib.sha256(cert).hexdigest()
    text = re.sub(r"@([A-Z_]+)@", lambda m: fill[m[1]], Path(__file__).with_name("sign_app.yml").read_text(encoding="utf-8").split("\n", 1)[1])
    flows, content = out / ".github/workflows", out / "reviewed-content"; assert not out.exists() or not any(out.iterdir()), f"{out} が空ではない"
    flows.mkdir(parents=True); content.mkdir(); (flows / f"sera-app-{fill['BASE']}.yml").write_text(text, encoding="utf-8")
    (content / "app-certificate.pem").write_bytes(cert)
    (content / f"dispatch-app-{fill['BASE']}.txt").write_text(f"app {fill['BASE']} source={fill['SOURCE']}\n")
    print(f"土台 {fill['BASE']}、コミット {fill['SOURCE']}。{out} の中身を {fill['SIGNER'][:7]} の上に1コミットで積む")


def main():
    a = argparse.ArgumentParser(); a.add_argument("--godot", type=Path); a.add_argument("--sdk", type=Path); a.add_argument("--java", type=Path)
    a.add_argument("--out", type=Path); a.add_argument("--plan", type=Path); a.add_argument("--ref", default="HEAD"); a = a.parse_args()
    if a.plan: return plan(a.plan, a.ref)
    if not (a.godot and a.sdk and a.java and a.out): sys.exit("--godot --sdk --java --out が要る")
    out = a.out.resolve(); assert not out.exists(), f"{out} がもうある"
    godot = a.godot.resolve()
    with tempfile.TemporaryDirectory(prefix="sera-app-") as work:
        src, config = Path(work) / "src", Path(work) / "config"; src.mkdir()
        tar = subprocess.Popen(["git", "archive", a.ref], cwd=ROOT, stdout=subprocess.PIPE)
        subprocess.run(["tar", "-x", "-C", str(src)], stdin=tar.stdout, check=True); assert tar.wait() == 0
        base = int(re.search(r"^const BASE: int = (\d+)$", (src / "scripts/sera_update_config.gd").read_text(encoding="utf-8"), re.M)[1])
        preset = src / "export_presets.cfg"; text = preset.read_text(encoding="utf-8")
        for key, value in (("version/code", str(base)), ("version/name", f'"{base}"'), ("package/unique_name", f'"{PACKAGE}"'), ("package/name", f'"{NAME}"'), ("package/signed", "false")):
            text, n = re.subn(rf"(?m)^{re.escape(key)}=.*$", f"{key}={value}", text); assert n == 1, key
        for key, name in ICONS.items():
            file = f"tools/android_pack/icon/{name}.png"; assert (src / file).is_file() and f"launcher_icons/{key}=" not in text, file
            text = text.replace("[preset.0.options]\n\n", f'[preset.0.options]\n\nlauncher_icons/{key}="res://{file}"\n', 1)
        assert text.count("launcher_icons/") == len(ICONS); preset.write_text(text, encoding="utf-8")
        (config / "godot").mkdir(parents=True)
        (config / "godot/editor_settings-4.7.tres").write_text('[gd_resource type="EditorSettings" format=3]\n\n[resource]\n'
            f'export/android/android_sdk_path = "{a.sdk.resolve()}"\nexport/android/java_sdk_path = "{a.java.resolve()}"\n', encoding="utf-8")
        env = {**os.environ, "XDG_CONFIG_HOME": str(config)}
        for step in (["--import"], ["--export-release", "Android", str(out)]):
            done = subprocess.run([str(godot), "--headless", *step], cwd=src, env=env, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            log = done.stdout.decode("utf-8", "replace"); bad = [x for x in log.splitlines() if "SCRIPT ERROR" in x or "Parse Error" in x or "Cannot export" in x]
            if done.returncode or bad: sys.exit("\n".join(bad[:20] or log.splitlines()[-30:]))
    names = zipfile.ZipFile(out).namelist()
    for need in ("AndroidManifest.xml", "lib/arm64-v8a/libgodot_android.so", "assets/scripts/sera_in_app_update.gdc", "assets/scripts/sera_update_config.gdc"): assert need in names, need
    print(f"{out.name}: 土台 {base}、{out.stat().st_size:,}バイト、{len(names):,}ファイル、署名なし")


if __name__ == "__main__":
    main()

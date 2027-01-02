#!/usr/bin/env python3
"""アプリ本体(APK)を作る。署名の鍵はGitHubの中にしか無いので、署名は sera-android-signer の手順だけが行う。
  build_app.py --godot Godotの実行ファイル --sdk Android SDK --java JDK --out アプリ.apk [--ref コミット]   署名なしで作る
  build_app.py --plan 空のフォルダー [--ref コミット]   GitHubで作って署名する手順書(sign_app.yml を埋めた物)を作る
  どちらも --public を足すと「配布用」(通常モードだけ、更新なし、通信なし。別のアプリとして入る)になる
  --demo は体験版（配布用と同じ制限、独立パッケージ）
要: Godot 4.7.2 stable と、同じ版の書き出しテンプレート。pip install zstandard pillow fonttools(slim.py が中身を小さくする)。土台の番号は scripts/sera_update_config.gd。"""
import argparse, hashlib, os, re, subprocess, sys, tempfile, zipfile
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
PACKAGE = "org.shejklgaia.sera.game"   # 変えると別のアプリになる
PUBLIC_PACKAGE = "app.seragame.sera"   # 配布用。人に渡すので、アカウント名を入れない。変えると、渡した相手が上書きできなくなる
DEMO_PACKAGE = "app.seragame.sera.demo"
NAME = "SERA"
ICONS = {"main_192x192": "main", "adaptive_foreground_432x432": "foreground", "adaptive_background_432x432": "background", "adaptive_monochrome_432x432": "monochrome"}   # icon/make_icon.py で作る


def game_version(project):
    """配布用の番号。ゲームの版(SERA v677 → 677)をそのまま使う"""
    return int(re.search(r'(?m)^config/name="SERA v(\d+)"$', project)[1])


def plan(out, ref, public, demo=False):
    git = lambda *x: subprocess.run(["git", *x], cwd=ROOT, stdin=subprocess.DEVNULL, capture_output=True, check=True, text=True).stdout.strip()
    git("fetch", "-q", "origin", "+refs/heads/sera-android-signer:refs/remotes/origin/sera-android-signer")
    config = git("show", f"{ref}:scripts/sera_update_config.gd"); number = lambda name: re.search(rf"(?m)^const {name}: int = (\d+)$", config)[1]
    fill = {"BASE": number("BASE"), "FLOOR": number("BUNDLED_VERSION_FLOOR"), "SOURCE": git("rev-parse", ref), "SIGNER": git("rev-parse", "origin/sera-android-signer")}
    fill |= {"APP": fill["BASE"], "CODE": fill["BASE"], "FLAG": "", "PACKAGE": PACKAGE}
    if public:
        code = str(game_version(git("show", f"{ref}:project.godot"))); fill |= {"APP": "public-" + code, "CODE": code, "FLAG": " --public", "PACKAGE": PUBLIC_PACKAGE}
    if demo:
        fill.update(APP="public-demo-" + code, FLAG=" --demo", PACKAGE=DEMO_PACKAGE)
    cert = Path(__file__).with_name("app-certificate.pem").read_bytes(); fill["CERT_SHA"] = hashlib.sha256(cert).hexdigest()
    text = re.sub(r"@([A-Z_]+)@", lambda m: fill[m[1]], Path(__file__).with_name("sign_app.yml").read_text(encoding="utf-8").split("\n", 1)[1])
    flows, content = out / ".github/workflows", out / "reviewed-content"; assert not out.exists() or not any(out.iterdir()), f"{out} が空ではない"
    flows.mkdir(parents=True); content.mkdir(); (flows / f"sera-app-{fill['APP']}.yml").write_text(text, encoding="utf-8")
    (content / "app-certificate.pem").write_bytes(cert)
    (content / f"dispatch-app-{fill['APP']}.txt").write_text(f"app {fill['APP']} source={fill['SOURCE']}\n")
    print(f"アプリ {fill['APP']}、コミット {fill['SOURCE']}。{out} の中身を {fill['SIGNER'][:7]} の上に1コミットで積む")


def main():
    a = argparse.ArgumentParser(); a.add_argument("--godot", type=Path); a.add_argument("--sdk", type=Path); a.add_argument("--java", type=Path)
    a.add_argument("--out", type=Path); a.add_argument("--plan", type=Path); a.add_argument("--ref", default="HEAD")
    editions = a.add_mutually_exclusive_group()
    editions.add_argument("--public", action="store_true")
    editions.add_argument("--demo", action="store_true")
    a = a.parse_args()
    public = a.public or a.demo
    if a.plan: return plan(a.plan, a.ref, public, a.demo)
    if not (a.godot and a.sdk and a.java and a.out): sys.exit("--godot --sdk --java --out が要る")
    out = a.out.resolve(); assert not out.exists(), f"{out} がもうある"
    godot = a.godot.resolve()
    with tempfile.TemporaryDirectory(prefix="sera-app-") as work:
        src, config = Path(work) / "src", Path(work) / "config"; src.mkdir()
        tar = subprocess.Popen(["git", "archive", a.ref], cwd=ROOT, stdout=subprocess.PIPE)
        subprocess.run(["tar", "-x", "-C", str(src)], stdin=tar.stdout, check=True); assert tar.wait() == 0
        base = int(re.search(r"^const BASE: int = (\d+)$", (src / "scripts/sera_update_config.gd").read_text(encoding="utf-8"), re.M)[1])
        preset = src / "export_presets.cfg"; text = preset.read_text(encoding="utf-8"); changes = [("package/name", '"SERA 体験版"' if a.demo else f'"{NAME}"'), ("package/signed", "false")]
        if public:
            code = game_version((src / "project.godot").read_text(encoding="utf-8")); package = DEMO_PACKAGE if a.demo else PUBLIC_PACKAGE
            changes += [("custom_features", '"sera_public,sera_demo"' if a.demo else '"sera_public"'), ("permissions/internet", "false")]   # scripts/sera_edition.gd が見る印
            conf = src / "scripts/sera_update_config.gd"; body = conf.read_text(encoding="utf-8")   # 更新の受け取り先と鍵を外す。空なら、更新の仕組みは動かない
            for name in ("FEED", "PUBLIC_KEY_PEM"):
                body, n = re.subn(rf'(?ms)^const {name}: String = (""".*?"""|"[^"\n]*")$', f'const {name}: String = ""', body); assert n == 1, name
            conf.write_text(body, encoding="utf-8")
        else: code, package = base, PACKAGE
        for key, value in changes + [("version/code", str(code)), ("version/name", f'"{code}"'), ("package/unique_name", f'"{package}"')]:
            text, n = re.subn(rf"(?m)^{re.escape(key)}=.*$", f"{key}={value}", text); assert n == 1, key
        for key, name in ICONS.items():
            file = f"tools/android_pack/icon/{name}.png"; assert (src / file).is_file() and f"launcher_icons/{key}=" not in text, file
            text = text.replace("[preset.0.options]\n\n", f'[preset.0.options]\n\nlauncher_icons/{key}="res://{file}"\n', 1)
        assert text.count("launcher_icons/") == len(ICONS); preset.write_text(text, encoding="utf-8")
        (config / "godot").mkdir(parents=True)
        (config / "godot/editor_settings-4.7.tres").write_text('[gd_resource type="EditorSettings" format=3]\n\n[resource]\n'
            f'export/android/android_sdk_path = "{a.sdk.resolve()}"\nexport/android/java_sdk_path = "{a.java.resolve()}"\n', encoding="utf-8")
        env = {**os.environ, "XDG_CONFIG_HOME": str(config)}
        slim = lambda what: subprocess.run([sys.executable, str(Path(__file__).with_name("slim.py")), what, str(src)], stdin=subprocess.DEVNULL, check=True)
        slim("fonts")
        for step in (["--import"], ["--export-release", "Android", str(out)]):
            if step[0] != "--import":
                slim("assets")
                packed = {p.name: p.stat().st_size for p in (src / ".godot/imported").glob("*.ctex")}
                # 取り込み直しや梱包漏れは、署名する前に検出する。
                exact = {f"assets/{p.relative_to(src).as_posix()}": hashlib.sha256(p.read_bytes()).digest()
                         for p in (src / ".godot/imported").glob("*.fontdata")
                         if p.name.startswith(("MoralerspaceNeon-", "UDEVGothic-"))}
                for stem in ("mega", "mega_in", "guardian"):
                    for part in ("hi", "fix"):
                        name = f"mega/{stem}_{part}.bin"
                        exact["assets/" + name] = hashlib.sha256((src / name).read_bytes()).digest()
            done = subprocess.run([str(godot), "--headless", *step], cwd=src, env=env, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            log = done.stdout.decode("utf-8", "replace"); bad = [x for x in log.splitlines() if "SCRIPT ERROR" in x or "Parse Error" in x or "Cannot export" in x]
            if done.returncode or bad: sys.exit("\n".join(bad[:20] or log.splitlines()[-30:]))
    with zipfile.ZipFile(out) as apk:
        names = apk.namelist()
        for name, digest in exact.items():
            if hashlib.sha256(apk.read(name)).digest() != digest:
                sys.exit(f"書き出し用コピーと梱包物が不一致: {name}")
    # Godotが書き出しの時に元の絵から取り込み直していたら、小さくした物が入っていない
    for item in zipfile.ZipFile(out).infolist():
        name = item.filename.rsplit("/", 1)[-1]
        if name in packed: assert item.file_size == packed[name], f"{name} が取り込み直された"
    for need in ("AndroidManifest.xml", "lib/arm64-v8a/libgodot_android.so", "assets/scripts/sera_in_app_update.gdc", "assets/scripts/sera_update_config.gdc"): assert need in names, need
    print(f"{out.name}: {'体験版 v' if a.demo else '配布用 v' if public else '土台 '}{code}、{out.stat().st_size:,}バイト、{len(names):,}ファイル、署名なし")


if __name__ == "__main__":
    main()

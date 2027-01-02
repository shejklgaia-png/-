#!/usr/bin/env python3
"""mainから、アプリの更新(sera-番号.pck)と、公開用の一式を作る。使い方は README_ja.md。
  make_update.py --godot Godotの実行ファイル --out 空のフォルダー --message "英語の短い説明"
mainをGodotで書き出し、アプリの土台(APK本体を作ったコミット)から変わった物だけを入れる。スマホ用に別の中身を作らない。
要: pip install zstandard pillow pyoxipng、Godot 4.7.2 stable。書き出しに数分かかる。"""
import argparse, hashlib, importlib.util, io, json, re, struct, subprocess, sys, tempfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import zstandard
ROOT = Path(__file__).resolve().parents[2]
CONFIG = "scripts/sera_update_config.gd"   # 土台の番号と受け取り先。更新には決して入れない
# 土台の番号: APK本体の元になったコミット。build_app.py で本体を作り直した時に足す
APPS = {700: "9f1ff6b98d6d3621b61752a13680b29ef1492c93", 701: "4a8063bf44d7362597d6c9bed28f5d741b8bb8e5",
    702: "29d9b32a4243d67e80700601fa472cc5c749dd17", 703: "f98374bf835c4f235c95f2d00a7330a7d061d7ea",
    704: "70d37958af3314a4d7110a8a7526cdaad95e4761",
    705: "08354af672f57f32d4d24879e6ef4fff0bde6451", 706: "92a0240cb32be38e334f2ed47a4f60c79ceaf1ad",
    707: "42cdcd0d8afdb2192cb1744af6026755a8449575",
    708: "88668abdea9717a0d5162f16fcfbb035add0d535"}
OLD = 587   # 2026-12-26 までのアプリ。引っ越しの更新を最後に、もう配らない
APPS[OLD] = "16aba0851c63c8e23ac7e889dd6c35ed2a11441c"
OLD_OWN = re.compile(r"scripts/sera_(in_app_update|update_\w+|save_transfer)\.gd")   # 587のアプリの中だけにあった物。mainの物で替えない
SIGNER, UPDATES = "origin/sera-android-signer", "origin/sera-android-updates"
# 実物の587の中身が、上のコミットと違う物(2026-12-26 にスマホの実物のファイル一覧と照合)。mainで変わっていなくても必ず入れる
DIFFERS = re.compile(r"assets/sera_(data\.gd|equipment_data\.gd|source\.json)|opening/cinema/opening_rig\.gd|scripts/sera_startup_version\.gd|assets/ui/sera_equipment_icons/(\w+/)?(B0[12]|W[LR]0[12])\.png")
LIMIT = 104_857_600   # GitHubに置ける1ファイルの上限
FIXED = ("project.binary", ".godot/uid_cache.bin", ".godot/global_script_class_cache.cfg")   # 起動時に読み終わっていて、更新では替わらない
spec = importlib.util.spec_from_file_location("diet", Path(__file__).with_name("diet.py"))
diet = importlib.util.module_from_spec(spec); spec.loader.exec_module(diet)
sha = lambda b: hashlib.sha256(b).hexdigest()


def git(*a, raw=False):
    out = subprocess.run(["git", *a], cwd=ROOT, stdin=subprocess.DEVNULL, capture_output=True, check=True).stdout
    return out if raw else out.decode().strip()


def tree(ref):
    out = {}
    for line in git("ls-tree", "-r", "-z", ref, raw=True).decode().split("\0"):
        if line: meta, path = line.split("\t", 1); out[path] = meta.split()[2]
    return out


def shipped(ref, files):
    """土台のAPKに本当に入っていた物。土台の時に .gdignore や除外の一覧で外れていた物は、後で使い始めても中身が変わらないので、比べるだけでは気付けない。"""
    off = tuple(p[:-9] for p in files if p.endswith("/.gdignore"))
    rule = re.findall(r'(?m)^exclude_filter="([^"]*)"', git("show", f"{ref}:export_presets.cfg"))[0].split(",")
    out = re.compile("|".join(re.escape(x).replace(r"\*", ".*").replace(r"\?", ".") for x in rule if x) or r"(?!)")
    return {p: h for p, h in files.items() if not p.startswith(off) and not out.fullmatch(p.removesuffix(".import"))}


def export(godot, ref, work):
    """そのコミットだけを取り出して、AndroidのAPKに入る中身を書き出す。"""
    src, pack = work / "main", work / "main.pck"; src.mkdir()
    tar = subprocess.Popen(["git", "archive", ref], cwd=ROOT, stdout=subprocess.PIPE)
    subprocess.run(["tar", "-x", "-C", str(src)], stdin=tar.stdout, check=True); assert tar.wait() == 0
    for step in (["--import"], ["--export-pack", "Android", str(pack)]):
        with open(work / "godot.log", "ab") as log:
            subprocess.run([str(godot), "--headless", *step], cwd=src, stdin=subprocess.DEVNULL, stdout=log, stderr=log, check=True)
    log = (work / "godot.log").read_text(encoding="utf-8", errors="replace")
    bad = [x for x in log.splitlines() if "SCRIPT ERROR" in x or "Parse Error" in x]
    if bad: sys.exit("書き出しでスクリプトのエラー:\n" + "\n".join(bad[:20]))
    return dict(diet.entries(pack.read_bytes()))


def plain(path, b):
    """縮め方の違いを取り除いた中身。同じ物かどうかを比べる時だけに使う。"""
    if path.endswith(".glb"): return diet.restore(b)
    # GLBから作られた絵の .import は、番号(uid)が書き出しのたびに変わる
    if path.endswith(".import") and b"generator_parameters=" in b: return re.sub(rb'(?m)^uid="[^"]*"$', b"", b)
    if b[:4] == b"RSCC": return diet.resource_bytes(b)
    if b[:4] == b"GST2" and struct.unpack_from("<I", b, 36)[0] == 2:
        from PIL import Image
        at, out = 52, [b[:52]]
        while at < len(b):
            size = struct.unpack_from("<I", b, at)[0]; image = Image.open(io.BytesIO(b[at+4:at+4+size])); at += 4 + size
            out.append(repr((image.mode, image.size)).encode() + image.tobytes())
        return b"".join(out)
    return b


def fit(job):
    """前の更新と同じ中身なら前のまま、違えば縮めて返す。"""
    path, now, before, packed = job
    if before is not None and (before == now or plain(path, before) == plain(path, now)): return path, before
    end = path.rsplit(".", 1)[-1]
    small = diet.glb(now) if end == "glb" and packed else diet.resource(now) if end in ("scn", "res") else diet.texture(now) if end == "ctex" else diet.png(now) if end == "png" else now
    small = min((now, small), key=len); assert plain(path, small) == plain(path, now), path
    return path, small


def pack_battle_sounds(files, sources):
    """戦闘の入場時にまとめて読む音だけを、再エンコードせず戦闘ごとに格納する。"""
    for gate in ("kite_gate", "renso_gate", "quadtwin_gate", "downburst_gate"):
        folder = gate + "/se/"
        keys = sorted(p for p in sources if p.startswith(folder) and p.endswith(".snd"))
        bank = folder + "bank.sbz"
        if not keys or bank in files:
            raise ValueError(f"{folder} の音源または出力先が不正")
        # works_slim_sound.gd と共通。展開長と各音源の長さはリトルエンディアン。
        raw = bytearray()
        for path in keys:
            name = Path(path).stem.encode("utf-8")
            sound = files[path]
            if path != folder + name.decode("utf-8") + ".snd" or not sound.startswith(b"OggS"):
                raise ValueError(f"音源名または形式が不正: {path}")
            raw.extend(struct.pack("<BI", len(name), len(sound)))
            raw.extend(name)
            raw.extend(sound)
        if len(raw) > 16 * 1024 * 1024:
            raise ValueError(f"{bank} が読み込み側の展開上限を超過")
        block = zstandard.ZstdCompressor(level=19).compress(raw)
        if diet.expand(block, len(raw)) != raw:
            raise ValueError(f"{bank} の展開内容が元の音源と一致しない")
        files[bank] = struct.pack("<I", len(raw)) + block
        for path in keys:
            del files[path]


def write_pack(path, head, files):
    with open(path, "wb") as f:
        f.write(head); base, index = len(head), []
        for name, raw in sorted(files.items()):
            f.write(b"\0" * (-f.tell() % 16)); at = f.tell() - base; f.write(raw)
            n = name.encode(); n += b"\0" * (-len(n) % 4)
            index.append(struct.pack("<I", len(n)) + n + struct.pack("<QQ16sI", at, len(raw), hashlib.md5(raw).digest(), 0))
        f.write(b"\0" * (-f.tell() % 16)); at = f.tell(); f.write(struct.pack("<I", len(index))); f.writelines(index); f.seek(32); f.write(struct.pack("<Q", at))


def main():
    a = argparse.ArgumentParser(); a.add_argument("--godot", type=Path, required=True); a.add_argument("--out", type=Path, required=True)
    a.add_argument("--message", required=True); a.add_argument("--ref", default="HEAD")
    a.add_argument("--app", type=int, choices=sorted(APPS), default=max(APPS)); a = a.parse_args(); app, BASE = a.app, APPS[a.app]
    assert "'" not in a.message and "\n" not in a.message, "説明に ' と改行は使えない"
    a.out.mkdir(parents=True, exist_ok=True); assert not any(a.out.iterdir()), f"{a.out} が空ではない"
    version = subprocess.run([str(a.godot), "--version"], stdin=subprocess.DEVNULL, capture_output=True, text=True).stdout.strip()
    assert version.startswith("4.7.2.stable"), f"Godotの版が違う: {version}"

    commit = git("rev-parse", a.ref)
    git("fetch", "-q", "origin", "+refs/heads/sera-android-signer:refs/remotes/origin/sera-android-signer", "+refs/heads/sera-android-updates:refs/remotes/origin/sera-android-updates")
    if subprocess.run(["git", "cat-file", "-e", BASE], cwd=ROOT, stderr=subprocess.DEVNULL).returncode: git("fetch", "-q", "--filter=blob:none", "origin", BASE)
    signer, updates = git("rev-parse", SIGNER), git("rev-parse", UPDATES)
    live = dict(x.split("=", 1) for x in git("show", f"{updates}:base-{app}/latest.manifest").splitlines() if "=" in x)
    prev, number = int(live["version"]), int(live["version"]) + 1
    old = git("show", f"{updates}:base-{app}/{live['pack']}", raw=True); assert sha(old) == live["sha256"] and len(old) == int(live["bytes"])
    carried = dict(diet.entries(old)); head = old[:struct.unpack_from("<Q", old, 24)[0]]
    note = f"reviewed-content/sera-{prev}-overlay.json"   # 土台ができた直後の、空の更新には無い
    last = json.loads(git("show", f"{signer}:{note}")).get("game_commit") if git("ls-tree", signer, note) else None

    then, now = shipped(BASE, tree(BASE)), tree(commit)
    # 起動時に読み終わる設定は、更新では替わらない。変わっていたら、アプリの入れ直しが要る
    settings = lambda ref: re.sub(r'(?m)^config/name=.*$' + (r'|^SeraInAppUpdate=.*\n' if app == OLD else ""), "", git("show", f"{ref}:project.godot"))
    if settings(BASE) != settings(commit): sys.exit("project.godot の設定が土台と違う。アプリ内の更新では届かない。設定を使わない形に直す")

    with tempfile.TemporaryDirectory(prefix="sera-update-") as work: full = export(a.godot, commit, Path(work))
    # 差分選別の前に、今回の書き出し全体から組み直す。編集・追加・削除をすべて反映する。
    if app == 707:
        pack_battle_sounds(full, now)
    owner = {}
    for path, body in full.items():
        if path.endswith((".import", ".remap")):
            source = owner[path] = path.rsplit(".", 1)[0]
            for made in re.findall(r'(?m)^path(?:\.\w+)?="res://([^"]+)"', body.decode()): owner[made] = source
    origin = lambda p: (owner.get(p) or (p[:-1] if p.endswith(".gdc") else p))
    models = [p for p in now if p.endswith(".glb")]
    # モデルから自動で作られる絵は、リポジトリに無い。元のモデルが変わったかどうかで決める
    root = lambda s: s if s in now else max((m for m in models if s.startswith(m[:-4] + "_")), key=len, default=s)
    held = {p[:-1] if p.endswith(".gdc") else re.sub(r"\.(import|remap)$", "", p) for p in carried if not p.startswith(".godot/")}
    same = lambda s, was: s in now and was.get(s) == now[s] and was.get(s + ".import") == now.get(s + ".import")
    # 元のファイルが土台から変わった物と、前の更新が運んでいた物を入れる
    skip = lambda s: s == CONFIG or app == OLD and OLD_OWN.fullmatch(s)
    # 土台709以降では、_fix が置き換えた古い行を _hi から省いてある。
    # 後の修正で部屋が元に戻る場合は、未変更の _hi も完全な原本から配り直す。
    restore_hi = set()
    if app >= 709:
        import compact_mega
        for stem, old_keys in compact_mega.OLD_KEYS.items():
            fix = f"mega/{stem}_fix.bin"
            hi = f"mega/{stem}_hi.bin"
            if fix not in then or hi not in then or same(fix, then):
                continue
            if fix not in full or hi not in full:
                sys.exit(f"{stem}: 土台にある修正データは削除せず、空の辞書で置き換えてください")
            rooms = {k.partition("__p")[0] for k in compact_mega.rows(full[fix])}
            if any(k.partition("__p")[0] not in rooms for k in old_keys):
                restore_hi.add(hi)
    must = lambda s: s in restore_hi or (app == OLD and DIFFERS.fullmatch(s))
    want = {p: b for p, b in full.items() if p not in FIXED and not skip(origin(p)) and (not same(root(origin(p)), then) or origin(p) in held or must(origin(p)))}
    recent = tree(last) if last else {}
    packed = {p: diet.reads_packed(ROOT / p) for p in want if p.endswith(".glb")}
    jobs = [(p, b, carried.get(p), packed.get(p)) for p, b in want.items() if not (p in carried and last and same(origin(p), recent))]
    new = {p: carried[p] for p in want if p in carried}
    with ProcessPoolExecutor() as pool:
        for path, body in pool.map(fit, sorted(jobs, key=lambda x: -len(x[1]))): new[path] = body

    pack = a.out / f"sera-{number}.pck"; write_pack(pack, head, new)
    final = pack.read_bytes(); assert dict(diet.entries(final)) == new and len(final) < LIMIT
    changed = sorted(p for p in new if carried.get(p) != new[p]); removed = sorted(set(carried) - set(new))
    content = a.out / "signer/reviewed-content"; content.mkdir(parents=True)
    for p in changed: q = content / f"u{number}" / p; q.parent.mkdir(parents=True, exist_ok=True); q.write_bytes(new[p])
    dump = lambda name, x: (content / name).write_text(json.dumps(x, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    dump(f"sera-{number}-overlay.json", {"base": app, "base_pck_sha256": live["sha256"], "base_entries": len(carried), "merged_entries": len(new), "version": number, "game_commit": commit,
        "changed": [{"path": p, "before": sha(carried[p]) if p in carried else None, "sha256": sha(new[p])} for p in changed],
        "removed": [{"path": p, "before": sha(carried[p])} for p in removed]})
    dump(f"sera-{number}-allowlist.json", {"base": app, "version": number, "bytes": len(final), "sha256": sha(final), "paths": {p: sha(b) for p, b in sorted(new.items())}})
    (content / f"dispatch-v{app}-{number}-reviewed.txt").write_text(f"v{app} update={number} sha256={sha(final)}\n")

    here = Path(__file__).parent; tool = (here / "signer_rebuild.py").read_bytes()
    (a.out / "signer/tools").mkdir(); (a.out / "signer/tools/sera_rebuild_pack.py").write_bytes(tool)
    fill = {"BASE": app, "NUMBER": number, "PREV": prev, "SHA": sha(final), "PREV_SHA": live["sha256"], "BYTES": len(final), "SIGNER": signer, "UPDATES": updates,
        "TOOL_SHA": sha(tool), "ALLOW_SHA": sha((content / f"sera-{number}-allowlist.json").read_bytes()), "MESSAGE": a.message}
    text = re.sub(r"@([A-Z_]+)@", lambda m: str(fill[m[1]]), (here / "publish.yml").read_text(encoding="utf-8").split("\n", 1)[1])
    flows = a.out / "signer/.github/workflows"; flows.mkdir(parents=True); (flows / f"sera-reviewed-{number}-publish.yml").write_text(text, encoding="utf-8")
    print(f"アプリ {app} の更新 {number}（前は {prev}）、対象コミット {commit}\n{len(new)}ファイル、{len(final):,}バイト（上限まで {LIMIT-len(final):,}）、SHA-256 {sha(final)}")
    print(f"変更・追加 {len(changed)}、外す {len(removed)}。{pack} をGodotで確かめてから、{a.out / 'signer'} の中身を {signer[:7]} の上に1コミットで積む")


if __name__ == "__main__":
    main()

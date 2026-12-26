#!/usr/bin/env python3
"""mainから、アプリの更新(sera-番号.pck)と、公開用の一式を作る。使い方は README_ja.md。
  make_update.py --godot Godotの実行ファイル --out 空のフォルダー --message "英語の短い説明"
mainをGodotで書き出し、土台(v584)から変わった物だけを入れる。スマホ用に別の中身を作らない。
要: pip install zstandard pillow pyoxipng、Godot 4.7.2 stable。書き出しに数分かかる。"""
import argparse, hashlib, importlib.util, io, json, re, struct, subprocess, sys, tempfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
BASE = "16aba0851c63c8e23ac7e889dd6c35ed2a11441c"   # アプリの土台(v587)の元になったソース
SIGNER, UPDATES = "origin/sera-android-signer", "origin/sera-android-updates"
# 実物のv587の中身が、BASEのソースと違う物(2026-12-26 にスマホの実物のファイル一覧と照合)。mainで変わっていなくても必ず入れる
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
    a.add_argument("--message", required=True); a.add_argument("--ref", default="HEAD"); a = a.parse_args()
    assert "'" not in a.message and "\n" not in a.message, "説明に ' と改行は使えない"
    a.out.mkdir(parents=True, exist_ok=True); assert not any(a.out.iterdir()), f"{a.out} が空ではない"
    version = subprocess.run([str(a.godot), "--version"], stdin=subprocess.DEVNULL, capture_output=True, text=True).stdout.strip()
    assert version.startswith("4.7.2.stable"), f"Godotの版が違う: {version}"

    commit = git("rev-parse", a.ref)
    git("fetch", "-q", "origin", "+refs/heads/sera-android-signer:refs/remotes/origin/sera-android-signer", "+refs/heads/sera-android-updates:refs/remotes/origin/sera-android-updates")
    if subprocess.run(["git", "cat-file", "-e", BASE], cwd=ROOT, stderr=subprocess.DEVNULL).returncode: git("fetch", "-q", "--filter=blob:none", "origin", BASE)
    signer, updates = git("rev-parse", SIGNER), git("rev-parse", UPDATES)
    live = dict(x.split("=", 1) for x in git("show", f"{updates}:base-587/latest.manifest").splitlines() if "=" in x)
    prev, number = int(live["version"]), int(live["version"]) + 1
    old = git("show", f"{updates}:base-587/{live['pack']}", raw=True); assert sha(old) == live["sha256"] and len(old) == int(live["bytes"])
    carried = dict(diet.entries(old)); head = old[:struct.unpack_from("<Q", old, 24)[0]]
    flow = git("show", f"{signer}:.github/workflows/sera-reviewed-{prev}-publish.yml")
    last = json.loads(git("show", f"{signer}:reviewed-content/sera-{prev}-overlay.json")).get("game_commit")

    then, now = tree(BASE), tree(commit)
    # 起動時に読み終わる設定は、更新では替わらない。変わっていたら、アプリの入れ直しが要る
    settings = lambda ref: re.sub(r'(?m)^config/name=.*$', "", git("show", f"{ref}:project.godot"))
    if settings(BASE) != settings(commit): sys.exit("project.godot の設定が土台と違う。アプリ内の更新では届かない。設定を使わない形に直す")

    with tempfile.TemporaryDirectory(prefix="sera-update-") as work: full = export(a.godot, commit, Path(work))
    owner = {}
    for path, body in full.items():
        if path.endswith((".import", ".remap")):
            source = owner[path] = path.rsplit(".", 1)[0]
            for made in re.findall(r'(?m)^path(?:\.\w+)?="res://([^"]+)"', body.decode()): owner[made] = source
    origin = lambda p: (owner.get(p) or (p[:-1] if p.endswith(".gdc") else p))
    held = {p[:-1] if p.endswith(".gdc") else re.sub(r"\.(import|remap)$", "", p) for p in carried if not p.startswith(".godot/")}
    same = lambda s, was: s in now and was.get(s) == now[s] and was.get(s + ".import") == now.get(s + ".import")
    # 元のファイルが土台から変わった物と、前の更新が運んでいた物を入れる
    want = {p: b for p, b in full.items() if p not in FIXED and (not same(origin(p), then) or origin(p) in held or DIFFERS.fullmatch(origin(p)))}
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
    dump(f"sera-{number}-overlay.json", {"base_pck_sha256": live["sha256"], "base_entries": len(carried), "merged_entries": len(new), "version": number, "game_commit": commit,
        "changed": [{"path": p, "before": sha(carried[p]) if p in carried else None, "sha256": sha(new[p])} for p in changed],
        "removed": [{"path": p, "before": sha(carried[p])} for p in removed]})
    dump(f"sera-{number}-allowlist.json", {"base": 587, "version": number, "bytes": len(final), "sha256": sha(final), "paths": {p: sha(b) for p, b in sorted(new.items())}})
    (content / f"dispatch-v587-{number}-reviewed.txt").write_text(f"v587 update={number} sha256={sha(final)}\n")

    # 公開の手順書は、前の番号の物から、番号と照合値だけを差し替える
    pick = lambda pattern: re.search(pattern, flow)[1]
    swap = {live["sha256"]: sha(final), pick(r"PREV_GAME_SHA: (\w{64})"): live["sha256"], live["bytes"]: str(len(final)), str(prev): str(number), str(prev - 1): str(prev),
        pick(r"github\.event\.before == '(\w{40})'"): signer, pick(r'rev-parse HEAD\)" = "(\w{40})"'): updates, pick(r"'(\w{64})' reviewed-content/sera-"): sha((content / f"sera-{number}-allowlist.json").read_bytes())}
    text = re.sub(r"(?<![0-9a-f])(?:[0-9a-f]{64}|[0-9a-f]{40}|\d+)(?![0-9a-f])", lambda m: swap.get(m[0], m[0]), flow)
    text = re.sub(rf"(commit -m 'Publish signed SERA v587 update {number}: )[^']*'", lambda m: m[1] + a.message + "'", text)
    # 前の更新が「外すだけ」だった時は、中身のフォルダーが取り出す一覧に無い
    text = re.sub(r"(?m)^ *reviewed-content/u\d+/\*\n", "", text)
    text = re.sub(rf"(?m)^( *)(reviewed-content/sera-{number}-overlay\.json)$", rf"\1reviewed-content/u{number}/*\n\1\2", text, count=1)
    assert text.count(f"reviewed-content/u{number}/*\n") == 1
    assert a.message in text and text.count(signer) == 2 and text.count(updates) == 2 and text.count(sha(final)) == 1
    flows = a.out / "signer/.github/workflows"; flows.mkdir(parents=True); (flows / f"sera-reviewed-{number}-publish.yml").write_text(text + "\n", encoding="utf-8")
    print(f"更新 {number}（前は {prev}）、対象コミット {commit}\n{len(new)}ファイル、{len(final):,}バイト（上限まで {LIMIT-len(final):,}）、SHA-256 {sha(final)}")
    print(f"変更・追加 {len(changed)}、外す {len(removed)}。{pack} をGodotで確かめてから、{a.out / 'signer'} の中身を {signer[:7]} の上に1コミットで積む")


if __name__ == "__main__":
    main()

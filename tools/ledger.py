#!/usr/bin/env python3
"""SERA開発台帳と版番号の道具。使い方は DEVELOPMENT.md。

  ledger.py recent [件数]          新しい記録の見出しを出す
  ledger.py search 言葉 [言葉…]    全部の言葉を含む記録の見出しを出す
  ledger.py absorb                 DEVELOPMENT.md へ直接書かれた記録を docs/ledger/ へ移す
  ledger.py land [--no-version]    手元のコミットを最新の main に載せ、版番号を付けて送る
"""
import re, signal, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LEDGER = ROOT / "docs" / "ledger"
ENTRY = re.compile(r"(?m)^(?=## (?:\d{4}-\d\d-\d\d|v\d))")
NAME = re.compile(r'(?m)^config/name="SERA v(\d+)"$')


def stop(message):
    sys.exit("中止: " + message)


def git(*args, check=True):
    r = subprocess.run(["git", "-c", "core.quotePath=false", *args], cwd=ROOT, text=True, capture_output=True)
    if check and r.returncode:
        stop("git %s\n%s" % (" ".join(args), r.stderr.strip()))
    return r.stdout.strip() if check else r


def entries():
    rows = []
    for p in LEDGER.glob("*/*.md"):
        text = p.read_text(encoding="utf-8")
        v = re.match(r"v(\d+)", p.name)
        rows.append((p.parent.name.replace("undated", ""), int(v[1]) if v else 0, p.name, p, text))
    return sorted(rows, key=lambda r: r[:3], reverse=True)


def show(rows):
    for _, _, _, p, text in rows:
        print("%s\t%s" % (p.relative_to(ROOT), text.split("\n", 1)[0].lstrip("# ")))
    if ENTRY.search((ROOT / "DEVELOPMENT.md").read_text(encoding="utf-8")):
        print("注意: DEVELOPMENT.md に直接書かれた記録があります。absorb で移してください。", file=sys.stderr)


def absorb():
    path = ROOT / "DEVELOPMENT.md"
    head, *parts = ENTRY.split(path.read_text(encoding="utf-8"))
    for part in parts:
        title = part.split("\n", 1)[0]
        day = re.search(r"\d{4}-\d\d-\d\d", title)
        version = re.search(r"\bv\d+", title)
        folder = LEDGER / (day[0] if day else "undated")
        folder.mkdir(parents=True, exist_ok=True)
        stem, n = version[0] if version else "note", 1
        target = folder / (stem + ".md")
        while target.exists():
            n += 1
            target = folder / ("%s-%d.md" % (stem, n))
        part = re.sub(r"\]\((?=(?:docs|tools|assets|scripts|models)/)", "](../../../", part)
        target.write_text(part, encoding="utf-8")
        print(target.relative_to(ROOT))
    path.write_text(head, encoding="utf-8")


def next_version():
    found = NAME.search((ROOT / "project.godot").read_text(encoding="utf-8"))
    if not found:
        stop("project.godot の版番号が読めません")
    used = [int(m[1]) for p in LEDGER.glob("*/v*.md") if (m := re.match(r"v(\d+)", p.name))]
    return max([int(found[1]), *used]) + 1


def land(versioned):
    if git("status", "--porcelain"):
        stop("コミットしていない変更があります")
    for _ in range(5):
        git("fetch", "origin", "+refs/heads/main:refs/remotes/origin/main")
        base = git("merge-base", "HEAD", "origin/main", check=False).stdout.strip()
        if not base:
            stop("main との分かれ目が見つかりません。git fetch --unshallow origin main の後でやり直してください")
        if git("rev-parse", "HEAD") == base:
            stop("送るコミットがありません")
        if git("rev-list", "--merges", base + "..HEAD"):
            stop("手元にマージコミットがあります。通常のコミットに直してください")
        if git("rebase", "--onto", "origin/main", base, check=False).returncode:
            git("rebase", "--abort", check=False)
            stop("main の変更とぶつかりました。手元は元のままです。git rebase origin/main で直してください")
        saved = git("rev-parse", "HEAD")
        message = git("log", "-1", "--format=%B")
        changed = git("diff", "--name-only", "--diff-filter=AM", "origin/main..HEAD", "--", "docs/ledger").splitlines()
        pending = [ROOT / p for p in changed if Path(p).name.startswith("vNEXT")]
        if not versioned and (pending or "vNEXT" in message):
            stop("vNEXT が残っています。--no-version を外してください")
        if versioned:
            if not pending or "vNEXT" not in message:
                stop("docs/ledger/日付/vNEXT-名前.md と、コミット文の vNEXT が要ります")
            label = "v%d" % next_version()
            project = ROOT / "project.godot"
            project.write_text(NAME.sub('config/name="SERA %s"' % label, project.read_text(encoding="utf-8")), encoding="utf-8")
            for p in pending:
                p.write_text(p.read_text(encoding="utf-8").replace("vNEXT", label), encoding="utf-8")
                p.rename(p.with_name(p.name.replace("vNEXT", label, 1)))
            git("add", "-A", "--", "project.godot", "docs/ledger")
            git("commit", "--amend", "-m", message.replace("vNEXT", label))
        pushed = git("push", "origin", "HEAD:main", check=False)
        if pushed.returncode == 0:
            print("送りました: %s %s" % (git("rev-parse", "--short", "HEAD"), label if versioned else "（版番号なし）"))
            return
        git("reset", "--hard", saved)
        if not re.search(r"non-fast-forward|fetch first|cannot lock ref|\[remote rejected\].*(lock|reference)", pushed.stderr):
            stop("送れませんでした。版番号は付ける前に戻しました\n" + pushed.stderr.strip())
    stop("ほかの作業が続けて入ったため、5回とも送れませんでした。もう一度実行してください")


def main(a):
    if a[:1] == ["recent"] and len(a) <= 2:
        show(entries()[: int(a[1]) if len(a) > 1 else 15])
    elif a[:1] == ["search"] and len(a) > 1:
        show([r for r in entries() if all(w.lower() in r[4].lower() for w in a[1:])])
    elif a == ["absorb"]:
        absorb()
    elif a in (["land"], ["land", "--no-version"]):
        land(len(a) == 1)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    if hasattr(signal, "SIGPIPE"):
        signal.signal(signal.SIGPIPE, signal.SIG_DFL)
    main(sys.argv[1:])

#!/usr/bin/env python3
"""署名の手順(sera-android-signer)の中だけで動く。前の更新と差分から、更新を1バイトも違わずに組み直して照合する。鍵には触らない。
  signer_rebuild.py 前の更新.pck 差分のフォルダー overlay.json 出力.pck allowlist.json"""
import json, struct, sys
from hashlib import md5, sha256
from pathlib import Path
digest = lambda b: sha256(b).hexdigest()


def read(data):
    magic, fmt, major, minor, patch, flags, base, at = struct.unpack_from("<4s5IQQ", data)
    assert (magic, fmt, major, minor, patch, flags) == (b"GDPC", 4, 4, 7, 2, 2) and 40 <= base <= at <= len(data) - 4
    count, = struct.unpack_from("<I", data, at); at += 4; out, spans, end = {}, [], at - 4
    for _ in range(count):
        size, = struct.unpack_from("<I", data, at); at += 4; assert 0 < size <= 1024
        name = data[at:at+size].rstrip(b"\0").decode(); at += size
        offset, length, check, flag = struct.unpack_from("<QQ16sI", data, at); at += 36
        body = data[base+offset:base+offset+length]
        assert flag == 0 and name not in out and len(body) == length and base + offset + length <= end and md5(body).digest() == check, name
        assert not name.startswith("/") and ".." not in name.split("/"), name
        out[name] = body; spans.append((offset, offset + length))
    spans.sort(); assert at == len(data) and all(a[1] <= b[0] for a, b in zip(spans, spans[1:]))
    return data[:base], out


def main():
    before, patch, overlay, out, allow = map(Path, sys.argv[1:6])
    raw, plan, allowed = before.read_bytes(), json.loads(overlay.read_bytes()), json.loads(allow.read_bytes())
    assert digest(raw) == plan["base_pck_sha256"]
    head, old = read(raw); assert len(old) == plan["base_entries"]
    changed, removed, new = {x["path"]: x for x in plan["changed"]}, {x["path"]: x["before"] for x in plan["removed"]}, dict(old)
    assert {p.relative_to(patch).as_posix() for p in patch.rglob("*") if p.is_file()} == set(changed) and not set(changed) & set(removed)
    for path, x in changed.items():
        assert (digest(old[path]) if path in old else None) == x["before"], path
        new[path] = (patch / path).read_bytes(); assert digest(new[path]) == x["sha256"], path
    for path, was in removed.items(): assert digest(old[path]) == was, path; del new[path]
    with out.open("wb") as f:
        f.write(head); index = []
        for name, body in sorted(new.items()):
            f.write(b"\0" * (-f.tell() % 16)); at = f.tell() - len(head); f.write(body)
            n = name.encode(); n += b"\0" * (-len(n) % 4)
            index.append(struct.pack("<I", len(n)) + n + struct.pack("<QQ16sI", at, len(body), md5(body).digest(), 0))
        f.write(b"\0" * (-f.tell() % 16)); at = f.tell(); f.write(struct.pack("<I", len(index))); f.writelines(index); f.seek(32); f.write(struct.pack("<Q", at))
    final = out.read_bytes(); assert read(final)[1] == new and len(new) == plan["merged_entries"]
    assert allowed == {"base": plan["base"], "version": plan["version"], "bytes": len(final), "sha256": digest(final), "paths": {p: digest(b) for p, b in new.items()}}
    print(len(final), digest(final))


if __name__ == "__main__":
    main()

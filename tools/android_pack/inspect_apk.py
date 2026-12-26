#!/usr/bin/env python3
"""APK本体を作り直す準備：スマホに入っているAPKから、作り直しに要る物を取り出して調べる。APKは変えない。
  inspect_apk.py アプリ.apk 出力フォルダー(空)
  inspect_apk.py SERA-app-parts.zip 出力フォルダー(空)   更新142の「アプリの部品を書き出す」で作った物
- 署名：証明書と公開鍵の指紋を出し、更新に使っている鍵(UPDATE_KEY)と同じかを見る。
- 中身：main に無いファイル、設定(project.binary)を、そのまま取り出す。更新の処理(SeraInAppUpdate)はここにある。"""
import hashlib, re, struct, subprocess, sys, zipfile
from pathlib import Path
from cryptography import x509
from cryptography.hazmat.primitives.serialization import Encoding, PublicFormat
ROOT = Path(__file__).resolve().parents[2]
# sera-android-signer の PUB_SHA。更新の一覧に署名している鍵
UPDATE_KEY = "a9c47d1d1d45a080471270e5f67650576d0bdad2a59b3a73c4747c6c8ca11753"
SCHEMES = {0x7109871A: "v2", 0xF05368C0: "v3", 0x1B93AD61: "v3.1"}
SETTINGS = ("project.binary", ".godot/uid_cache.bin", ".godot/global_script_class_cache.cfg", "_cl_")


def chunks(b):
    """長さ(4バイト)つきの並びを、1つずつ返す。"""
    at = 0
    while at < len(b):
        n = struct.unpack_from("<I", b, at)[0]; yield b[at+4:at+4+n]; at += 4 + n


def signing_block(data):
    """APKの中の署名ブロック(先頭の長さ8バイトを除く)。"""
    end = data.rindex(b"PK\5\6"); directory = struct.unpack_from("<I", data, end + 16)[0]
    if data[directory-16:directory] != b"APK Sig Block 42": return b""
    return data[directory-struct.unpack_from("<Q", data, directory - 24)[0]:directory]


def certificates(block):
    """署名ブロックの中の {方式: 証明書}。"""
    at, out = 0, {}
    while at < len(block) - 24:
        n, kind = struct.unpack_from("<QI", block, at)
        if kind in SCHEMES:
            signer = next(chunks(next(chunks(block[at+12:at+8+n])))); signed = list(chunks(next(chunks(signer))))[:2]
            out[SCHEMES[kind]] = next(chunks(signed[1]))
        at += 8 + n
    return out


def manifest(b):
    """AndroidManifest.xml(変換済み)の、先頭の要素の属性。"""
    count, _, flags, start = struct.unpack_from("<4I", b, 16); texts, at = [], 8 + struct.unpack_from("<I", b, 12)[0]
    for i in range(count):
        p = 8 + start + struct.unpack_from("<I", b, 36 + 4 * i)[0]
        if flags & 256:
            p += 2 if b[p] & 128 else 1; n = b[p]; p += 1
            if n & 128: n = (n & 127) << 8 | b[p]; p += 1
            texts.append(b[p:p+n].decode())
        else: n = struct.unpack_from("<H", b, p)[0]; texts.append(b[p+2:p+2+2*n].decode("utf-16-le"))
    while struct.unpack_from("<H", b, at)[0] != 0x102: at += struct.unpack_from("<I", b, at + 4)[0]
    first, each, n = struct.unpack_from("<3H", b, at + 24)
    out = {}
    for i in range(n):
        _, name, _, _, kind, value = struct.unpack_from("<IIIHxBI", b, at + 16 + first + each * i)
        out[texts[name]] = texts[value] if kind == 3 else value
    return out


def main():
    apk, out = Path(sys.argv[1]), Path(sys.argv[2]); out.mkdir(parents=True, exist_ok=True); assert not any(out.iterdir()), f"{out} が空ではない"
    data = apk.read_bytes(); z = zipfile.ZipFile(apk); parts = "about.txt" in z.namelist()
    print(f"{apk.name}  {len(data):,}バイト  SHA-256 {hashlib.sha256(data).hexdigest()}")
    if parts: print(z.read("about.txt").decode()); block = z.read("signing_block.bin") if "signing_block.bin" in z.namelist() else b""
    else:
        info = manifest(z.read("AndroidManifest.xml")); block = signing_block(data)
        print("アプリ", info.get("package"), " 版", info.get("versionCode"), info.get("versionName"))
    found = certificates(block)
    if not found: print("署名ブロックが無い(v1だけの署名か、読めなかった)。apksigner verify --print-certs で調べる")
    for kind, der in found.items():
        cert = x509.load_der_x509_certificate(der); key = hashlib.sha256(cert.public_key().public_bytes(Encoding.DER, PublicFormat.SubjectPublicKeyInfo)).hexdigest()
        print(f"署名 {kind}  {cert.subject.rfc4514_string()}  {cert.not_valid_after_utc:%Y-%m-%d} まで\n  証明書 {hashlib.sha256(der).hexdigest()}\n  公開鍵 {key}\n  更新の鍵と", "同じ" if key == UPDATE_KEY else "違う")
        (out / f"certificate-{kind}.der").write_bytes(der)
    tracked = set(subprocess.run(["git", "ls-files", "-z"], cwd=ROOT, stdin=subprocess.DEVNULL, capture_output=True, check=True).stdout.decode().split("\0"))
    inside = {n[7:] for n in z.namelist() if n.startswith("assets/") and not n.endswith("/")}
    source = lambda p: p[:-1] if p.endswith(".gdc") else re.sub(r"\.(import|remap)$", "", p)
    only = sorted(p for p in inside if p in SETTINGS or (not p.startswith(".godot/") and source(p) not in tracked))
    for p in only:
        q = (out / "assets" / p).resolve(); assert q.is_relative_to(out.resolve()), p
        q.parent.mkdir(parents=True, exist_ok=True); q.write_bytes(z.read("assets/" + p))
    print(f"ゲームのファイル {len(inside):,}、取り出した物 {len(only)}（設定と、main に無い物）")
    for p in only: print("  ", p, z.getinfo("assets/" + p).file_size)
    packs = [n for n in inside if n.endswith(".pck")]
    if packs: print("中にパックがある。別に開いて調べる:", packs)


if __name__ == "__main__":
    main()

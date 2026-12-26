extends RefCounted
## 更新の一覧(latest.manifest)の読み方と、署名・大きさ・ハッシュの検証
const MAX_PACK: int = 192 * 1024 * 1024
const MAX_MANIFEST: int = 4096

static func parse(raw: String, public_pem: String, base: int, current: int) -> Dictionary:
    if public_pem.is_empty() or raw.length() > MAX_MANIFEST:
        return {}
    var lines := raw.split("\n", true)
    if lines.size() != 8 or lines[0] != "SERA-PCK-1" or not lines[7].is_empty():
        return {}
    if lines[1] != "base=" + str(base):
        return {}
    var ver := _decimal(lines[2], "version=", 8)
    var size := _decimal(lines[3], "bytes=", 9)
    if ver <= current or size < 1 or size > MAX_PACK:
        return {}
    var sha := lines[4].trim_prefix("sha256=")
    if not lines[4].begins_with("sha256=") or sha.length() != 64 or sha != sha.to_lower() or not sha.is_valid_hex_number(false):
        return {}
    var name := "sera-%d.pck" % ver
    if lines[5] != "pack=" + name or not lines[6].begins_with("signature="):
        return {}
    var key := CryptoKey.new()
    if key.load_from_string(public_pem, true) != OK:
        return {}
    var input := ""
    for i in range(6):
        input += lines[i] + "\n"
    var digest := input.sha256_buffer()
    var sig := Marshalls.base64_to_raw(lines[6].trim_prefix("signature="))
    if sig.is_empty() or not Crypto.new().verify(HashingContext.HASH_SHA256, digest, sig, key):
        return {}
    return { "version": ver, "bytes": size, "sha": sha, "pack": name }

static func _decimal(line: String, prefix: String, max_len: int) -> int:
    if not line.begins_with(prefix):
        return -1
    var digits := line.trim_prefix(prefix)
    if digits.length() < 1 or digits.length() > max_len or digits.begins_with("0"):
        return -1
    for i in range(digits.length()):
        var c := digits.unicode_at(i)
        if c < 48 or c > 57:
            return -1
    return int(digits)

static func matches_file(path: String, manifest: Dictionary) -> bool:
    if manifest.is_empty() or not FileAccess.file_exists(path):
        return false
    var f := FileAccess.open(path, FileAccess.READ)
    if f == null:
        return false
    var length := f.get_length()
    f.close()
    return length == manifest.get("bytes", -1) and FileAccess.get_sha256(path) == manifest["sha"]

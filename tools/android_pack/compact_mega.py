"""APKを書き出す写しだけで、超巨大重機の差し替え済みの旧部品を省く。

mega/mega_kit.gd の swap / meshes は _fix を先に読み、同じ部屋の _hi を
すべて飛ばす。_fix はそのまま残し、_hi も下記以外の行を勝手に省かない。
"""
import struct
from pathlib import Path
from tempfile import NamedTemporaryFile

import zstandard


OLD_KEYS = {
    "mega_in": tuple(f"in_core__p{i}" for i in range(8)),
    "mega": ("jaw", "mt_L1", "conveyor", "shutter", "cleat"),
    "guardian": ("head",),
}

# Godot 4 の var_to_bytes。頂点や面は解釈せず、辞書の各行の境界だけ読む。
_FIXED = {0: 0, 1: 4, 2: 4, 3: 4, 0x10002: 8, 0x10003: 8,
          5: 8, 6: 8, 7: 16, 8: 16, 9: 12, 10: 12, 11: 24, 12: 16,
          13: 16, 14: 16, 15: 16, 16: 24, 17: 36, 18: 48, 19: 64, 20: 16}
_ELEMENT = {4: 1, 21: 1, 29: 1, 30: 4, 31: 8, 32: 4, 33: 8, 35: 8, 36: 12, 37: 16, 38: 16}


def _u32(data, pos):
    return struct.unpack_from("<I", data, pos)[0]


def _end(data, pos):
    kind = _u32(data, pos)
    pos += 4
    if kind in _FIXED:
        return pos + _FIXED[kind]
    if kind in _ELEMENT:
        size = _u32(data, pos) * _ELEMENT[kind]
        return pos + 4 + ((size + 3) & ~3)
    if kind in (27, 28):  # 型指定のない Dictionary と Array
        count = _u32(data, pos) & 0x7fffffff
        pos += 4
        for _ in range(count * (2 if kind == 27 else 1)):
            pos = _end(data, pos)
        return pos
    raise ValueError(f"SGM1: 未対応の型 {kind} (位置 {pos - 4})")


def _expand(packed):
    if packed[:4] != b"SGZ1":
        return packed
    size = _u32(packed, 4)
    data = zstandard.ZstdDecompressor().decompress(packed[8:], max_output_size=size, allow_extra_data=False)
    if len(data) != size:
        raise ValueError("SGZ1: 展開長が違う")
    return data


def rows(packed: bytes) -> dict[str, memoryview]:
    """SGZ1 か生の SGM1 から、部品名と、その名前を含む行の元バイト列を順に返す。"""
    data = _expand(packed)
    if len(data) < 16 or data[:4] != b"SGM1" or _u32(data, 4) != len(data) - 8 or _u32(data, 8) != 27:
        raise ValueError("SGM1: 辞書の先頭が不正")
    view = memoryview(data)
    result = {}
    pos = 16
    for _ in range(_u32(data, 12)):
        if _u32(data, pos) != 4:
            raise ValueError("SGM1: 部品名が文字列でない")
        name = data[pos + 8:pos + 8 + _u32(data, pos + 4)].decode("utf-8")
        value = _end(data, pos)
        if not name or name in result or _u32(data, value) != 28 or _u32(data, value + 4) < 2:
            raise ValueError(f"SGM1: 部品の行が不正 {name!r}")
        stop = _end(data, value)
        result[name] = view[pos:stop]
        pos = stop
    if pos != len(data):
        raise ValueError("SGM1: 辞書の終端が合わない")
    return result


def _room(name):
    return name.partition("__p")[0]


def _compact_pair(hi, fix, old_keys):
    original = hi.read_bytes()
    before = rows(original)
    repairs = rows(fix.read_bytes())
    replaced = {_room(k) for k in repairs}
    remove = {k for k in old_keys if k in before and _room(k) in replaced}
    if not remove:
        return
    keep = {k: row for k, row in before.items() if k not in remove}
    size = sum(map(len, keep.values()))
    header = b"SGM1" + struct.pack("<III", size + 8, 27, len(keep))
    raw = b"".join([header, *keep.values()])
    packed = b"SGZ1" + struct.pack("<I", len(raw)) + zstandard.ZstdCompressor(level=19).compress(raw)
    if len(packed) >= len(original):
        return

    def effective(parts):
        return list(repairs.items()) + [(k, v) for k, v in parts.items() if _room(k) not in replaced]

    restored = _expand(packed)
    after = rows(restored)
    if restored != raw or list(after.items()) != list(keep.items()) or effective(before) != effective(after):
        raise ValueError(f"{hi.name}: 詰め直し後に部品の順序か内容が変わった")
    with NamedTemporaryFile(dir=hi.parent, delete=False) as tmp:
        tmp.write(packed)
    Path(tmp.name).replace(hi)
    print(f"{hi.name}: 旧部品{len(remove)}件を省略 {len(original):,} -> {len(packed):,}")


def compact(src: Path) -> None:
    """build_app.py が git archive で用意した書き出し用コピーにだけ適用する。"""
    src = src.resolve()
    if (src / ".git").exists() or (src / "mega").is_symlink():
        raise ValueError(f"APK用の写しを指定してください: {src}")
    for stem, old_keys in OLD_KEYS.items():
        hi = src / "mega" / f"{stem}_hi.bin"
        fix = src / "mega" / f"{stem}_fix.bin"
        if hi.is_file() and fix.is_file():
            _compact_pair(hi, fix, old_keys)

"""A read-only verifier. Does not access any signing credentials."""
import hashlib, json, re, struct, sys
from pathlib import Path
pack = Path(sys.argv[1]).read_bytes()
expected = json.loads(Path(sys.argv[2]).read_text())
assert hashlib.sha256(pack).hexdigest()==expected["sha256"], "Unexpected pack digest"
magic,fmt,major,minor,patch,flags,base,directory=struct.unpack_from("<4sIIIIIQQ",pack)
assert (magic,fmt,major,minor,patch)==(b"GDPC",4,4,7,2), "Expected production 4.7.2 pack"
assert flags in (0,2) and 40<=base<=directory<=len(pack)-4
number,=struct.unpack_from("<I",pack,directory)
assert number==len(expected["paths"]), "Unexpected resource count"
cur=directory+4;spans=[];actual={}
for _ in range(number):
    length,=struct.unpack_from("<I",pack,cur); cur+=4
    assert 0<length<=1024 and cur+length+36<=len(pack)
    name=pack[cur:cur+length].rstrip(b"\0").decode("utf-8").removeprefix("res://");cur+=length
    off, size=struct.unpack_from("<QQ",pack,cur)
    checksum=pack[cur+16:cur+32]; entry_flags,=struct.unpack_from("<I",pack,cur+32);cur+=36
    off+=base if flags&2 else 0
    assert name not in actual and name in expected["paths"] and entry_flags==0 and 40<=off<off+size<=directory
    piece=pack[off:off+size]; spans.append((off,off+size))
    assert hashlib.md5(piece).digest()==checksum
    assert hashlib.sha256(piece).hexdigest()==expected["paths"][name]
    actual[name]=size
spans.sort();assert all(a[1]<=b[0] for a,b in zip(spans,spans[1:]))
assert set(actual)==set(expected["paths"])
print(json.dumps({"base":587,"minimum_version":9,"engine":"4.7.2","pack_bytes":len(pack),"resources":actual},ensure_ascii=False,indent=2))

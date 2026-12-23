from pathlib import Path
from struct import unpack_from, pack
from hashlib import sha256,md5
import json,sys
def read(data):
 magic,fmt,major,minor,patch,flags,base,d=unpack_from('<6IQQ',data)
 assert data[:4]==b'GDPC' and (fmt,major,minor,patch,flags)==(4,4,7,2,2)
 out={}
 n=unpack_from('<I',data,d)[0];d+=4
 for _ in range(n):
  l=unpack_from('<I',data,d)[0];d+=4
  p=data[d:d+l].split(b'\0')[0].decode();d+=l
  o,k,m,f=unpack_from('<QQ16sI',data,d);d+=36
  b=data[base+o:base+o+k]
  assert f==0 and md5(b).digest()==m and p not in out
  out[p]=b
 return base,out
basefile,patchdir,manifest,out,allow=map(Path,sys.argv[1:6])
s=basefile.read_bytes();m=json.loads(manifest.read_bytes());digest=lambda x:sha256(x).hexdigest()
assert digest(s)==m["base_pck_sha256"]
base,files=read(s)
assert len(files)==m["base_entries"]
checks={a['path']:(a.get('before',a.get('u65_sha256')),a['sha256']) for a in m['changed']}
assert {f.relative_to(patchdir).as_posix() for f in patchdir.rglob('*') if f.is_file()}==set(checks)
new=files.copy()
for name,(before,after) in checks.items():
 assert (digest(files[name]) if name in files else None)==before
 d=(patchdir/name).read_bytes();assert digest(d)==after
 new[name]=d
removed={a['path']:a['before'] for a in m.get('removed',[])}
for name,before in removed.items():
 assert name not in checks and digest(files[name])==before
 del new[name]
with out.open('wb') as f:
 f.write(s[:base]);index=[]
 for name,raw in sorted(new.items()):
  f.write(b'\0'*(-f.tell()%16));o=f.tell()-base;f.write(raw)
  n=name.encode();n+=b'\0'*(-len(n)%4)
  index.append(pack('<I',len(n))+n+pack('<QQ16sI',o,len(raw),md5(raw).digest(),0))
 f.write(b'\0'*(-f.tell()%16));d=f.tell();f.write(pack('<I',len(index)));f.writelines(index);f.seek(32);f.write(pack('<Q',d))
_,final=read(out.read_bytes())
assert final==new and len(final)==m['merged_entries']
assert {p for p,v in final.items() if files.get(p)!=v}==set(checks) and set(files)-set(final)==set(removed)
expected={'base':587,'version':m['version'],'bytes':out.stat().st_size,'sha256':digest(out.read_bytes()),'paths':{k:digest(v) for k,v in final.items()}}
if allow.is_file():assert json.loads(allow.read_text())==expected
else:allow.write_text(json.dumps(expected,ensure_ascii=False,indent=2)+'\n')
print(expected['bytes'],expected['sha256'])


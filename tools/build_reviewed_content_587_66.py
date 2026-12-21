from pathlib import Path
from struct import unpack_from, pack
from hashlib import sha256,md5
import json,sys
def read(data):
 h=unpack_from('<6IQQ',data)
 _magic,fmt,major,minor,patch,flags,base,d=h
 assert data[:4]==b'GDPC' and fmt in (3,4)
 out={}
 n=unpack_from('<I',data,d)[0];d+=4
 for i in range(n):
  l=unpack_from('<I',data,d)[0]; d+=4
  name=data[d:d+l].split(b'\0')[0].decode(); d+=l
  off,size,digest,flag=unpack_from('<QQ16sI',data,d);d+=36
  raw=data[base+off:base+off+size]
  assert flag==0 and md5(raw).digest()==digest and name not in out
  out[name]=raw
 return base,out
s=Path('reviewed-content/sera-65.pck').read_bytes()
assert sha256(s).hexdigest()=='34ad89fa360766bfe20ba99620f5c651298cc1bf858290140f92c107716d7fce'
base,files=read(s); new=files.copy(); old=files['scripts/main.gd']; candidate=Path('reviewed-content/sera-66-main.gd').read_bytes(); assert sha256(old).hexdigest()=='b6fad74462a7e9d312b2fd4e4d715d4639708368221ffb2e8d9dd7dda7a17bb5' and sha256(candidate).hexdigest()=='850a607ffc3e1f383f47234b33538b2cc4b5638c1fa1d719e4c405d3b4e954b3'
assert new['scripts/main.gd']==old and candidate!=old
new['scripts/main.gd']=candidate
out=Path('sera-66.pck')
with out.open('wb') as f:
 f.write(s[:base]); index=[]
 for name,raw in sorted(new.items()):
  f.write(b'\0'*(-f.tell()%16)); off=f.tell()-base; f.write(raw)
  p=name.encode();p+=b'\0'*(-len(p)%4)
  index.append(pack('<I',len(p))+p+pack('<QQ16sI',off,len(raw),md5(raw).digest(),0))
 f.write(b'\0'*(-f.tell()%16)); d=f.tell();f.write(pack('<I',len(index)));f.writelines(index);f.seek(32);f.write(pack('<Q',d))
base2,checked=read(out.read_bytes());assert base2==base and checked.keys()==files.keys();assert [name for name in files if files[name]!=checked[name]]==['scripts/main.gd']
print(len(checked),out.stat().st_size,sha256(out.read_bytes()).hexdigest())
assert sha256(out.read_bytes()).hexdigest()=='7a9ba2c8fba74ce850f519f9dabba7b0e6768130923e7d96212f2e7de80db489'

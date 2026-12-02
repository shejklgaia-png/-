"""Export ONLY the verified model positions/indices for provisional shape viewing.
No external files, credentials, materials textures or knowledge content in transfer.
One JSON receipt line is for connector-to-connector byte transfer, not manual copying.
"""
import argparse,base64,hashlib,json,struct,math
from pathlib import Path
from production_gate import base

NAMES=("ProximalArmor","DistalArmor","RaisedImpactCap","ProxyFrame","ElbowSaddle","WristSaddle","CapMountA","CapMountB")
def export(root):
    evidence,rows=base(root);data=(root/"model.glb").read_bytes()
    magic,version,size=struct.unpack_from("<4sII",data)
    assert magic==b"glTF" and version==2 and size==len(data)
    n,t=struct.unpack_from("<II",data,12);assert t==0x4e4f534a
    g=json.loads(data[20:20+n]);offset=20+n
    bl,bt=struct.unpack_from("<II",data,offset);assert bt==0x004e4942 and offset+8+bl==len(data)
    binary=data[offset+8:];assert len(g["buffers"])==1 and "uri" not in g["buffers"][0]
    def access(i,kind):
        a=g["accessors"][i];b=g["bufferViews"][a["bufferView"]]
        assert a["type"]==kind and "sparse" not in a and b["buffer"]==0
        fmt={5126:"f",5121:"B",5123:"H",5125:"I"}[a["componentType"]]
        ar=3 if kind=="VEC3" else 1
        assert (fmt=="f")== (kind=="VEC3")
        width=struct.calcsize("<"+fmt*ar);step=b.get("byteStride",width)
        start=b.get("byteOffset",0)+a.get("byteOffset",0)
        assert start+(a["count"]-1)*step+width<=b.get("byteOffset",0)+b["byteLength"]
        return [struct.unpack_from("<"+fmt*ar,binary,start+j*step) for j in range(a["count"])]
    nodes=g["nodes"];assert set(n["name"] for n in nodes)==set(NAMES) and len(nodes)==8
    chunks=[];tri=0;part_rows={r["part"]:r for r in rows}
    for name in NAMES:
        node=next(n for n in nodes if n["name"]==name)
        assert set(node)<={"name","mesh"},"transformed model not supported"
        mesh=g["meshes"][node["mesh"]];assert len(mesh["primitives"])==1
        p=mesh["primitives"][0];assert p.get("mode",4)==4 and 0<=p["material"]<4
        points=access(p["attributes"]["POSITION"],"VEC3");ix=access(p["indices"],"SCALAR")
        unique=[];mapping={};indices=[]
        for (i,) in ix:
            v=points[i];assert all(math.isfinite(x) for x in v)
            if v not in mapping:mapping[v]=len(unique);unique.append(v)
            indices.append(mapping[v])
        assert len(unique)<=256 and len(indices)%3==0 and len(indices)//3==2*part_rows[name]["faces"]
        for i in range(0,len(indices),3):
            a,b,c=[unique[j] for j in indices[i:i+3]]
            u=[y-x for x,y in zip(a,b)];v=[y-x for x,y in zip(a,c)]
            assert math.hypot(u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0])>1e-12
        chunks.append(struct.pack("<HHB",len(unique),len(indices),p["material"])+b"".join(struct.pack("<fff",*v) for v in unique)+bytes(indices))
        tri+=len(indices)//3
    raw=b"".join(chunks);h=2166136261
    for b in raw:h=((h^b)*16777619)&0xffffffff
    return {"format":"SERA_PREVIEW_PAYLOAD_V1","model_sha256":evidence["files"]["model.glb"],"payload_sha256":hashlib.sha256(raw).hexdigest(),"fnv32":format(h,"08x"),"size":len(raw),"triangles":tri,"quads":tri//2,"names":NAMES,"chunks":[base64.b64encode(x).decode() for x in chunks]}
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("root",type=Path);a=p.parse_args()
    print("PUBLIC_MODEL_PAYLOAD "+json.dumps(export(a.root),separators=(",",":")))

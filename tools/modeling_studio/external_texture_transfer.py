"""V13: transfer original atlas by immutable source face/corner lineage, on V8."""
import json,struct,sys,math,hashlib
from pathlib import Path
import bpy
from mathutils import Vector
from mathutils.kdtree import KDTree
sys.path.insert(0,str(Path(__file__).resolve().parent))
from external_mesh_build import sha
from external_material_review import R02

def glb(path):
    raw=path.read_bytes()
    if struct.unpack_from("<4sII",raw)!=(b"glTF",2,len(raw)):raise ValueError("GLB header")
    n,t=struct.unpack_from("<I4s",raw,12)
    if t!=b"JSON":raise ValueError("GLB JSON")
    m,k=struct.unpack_from("<I4s",raw,20+n)
    if k!=b"BIN\0" or 28+n+m!=len(raw):raise ValueError("GLB BIN")
    return json.loads(raw[20:20+n]),raw[28+n:]
def access(d,raw,i):
    a=d["accessors"][i];b=d["bufferViews"][a["bufferView"]]
    if b.get("buffer",0)!=0 or a.get("sparse") or a.get("normalized"):raise ValueError("unsupported accessor")
    fmt={5126:"f",5125:"I",5123:"H",5121:"B"}[a["componentType"]]
    width={"SCALAR":1,"VEC2":2,"VEC3":3}[a["type"]]
    size=struct.calcsize("<"+fmt*width);stride=b.get("byteStride",size)
    start=b.get("byteOffset",0)+a.get("byteOffset",0)
    if start+(a["count"]-1)*stride+size>b.get("byteOffset",0)+b["byteLength"]:raise ValueError("accessor bounds")
    return [struct.unpack_from("<"+fmt*width,raw,start+j*stride) for j in range(a["count"])]
def atlas(d,raw):
    if len(d["images"])!=1 or len(d["textures"])!=1:raise ValueError("expected single atlas")
    i=d["images"][0];v=d["bufferViews"][i["bufferView"]]
    return raw[v.get("byteOffset",0):v.get("byteOffset",0)+v["byteLength"]],i["mimeType"]
def preserve_atlas(path,jpeg):
    """Ensure the exported GLB embeds the actual uploaded JPEG bytes."""
    d,raw=glb(path);existing,mime=atlas(d,raw)
    if existing!=jpeg or mime!="image/jpeg":
        raw+=b"\0"*((-len(raw))%4);start=len(raw);raw+=jpeg
        raw+=b"\0"*((-len(raw))%4)
        d["images"][0]["bufferView"]=len(d["bufferViews"])
        d["images"][0]["mimeType"]="image/jpeg"
        d["bufferViews"].append({"buffer":0,"byteOffset":start,"byteLength":len(jpeg)})
        d["buffers"][0]["byteLength"]=len(raw)
        js=json.dumps(d,separators=(",",":")).encode();js+=b" "*((-len(js))%4)
        path.write_bytes(struct.pack("<4sII",b"glTF",2,28+len(js)+len(raw))+struct.pack("<I4s",len(js),b"JSON")+js+struct.pack("<I4s",len(raw),b"BIN\0")+raw)
    a,t=atlas(*glb(path))
    if a!=jpeg or t!="image/jpeg":raise ValueError("atlas preservation")
def winding(face,triangles):
    """Orient each source triangle consistently with the repaired polygon boundary."""
    boundary=set(zip(face,face[1:]+face[:1]));out=[]
    for tri in triangles:
        t=list(tri);edges=set(zip(t,t[1:]+t[:1]));reverse={(b,a) for a,b in edges}
        yes=len(edges&boundary);no=len(reverse&boundary)
        if not yes and not no or yes and no:raise ValueError("ambiguous orientation")
        if no:t.reverse()
        out.append(t)
    return out
def geometry(o):
    return ([tuple(v.co) for v in o.data.vertices],[tuple(f.vertices) for f in o.data.polygons],tuple(tuple(r) for r in o.matrix_world))
def build(blend,rig_report,plan,sheet,fit,textured,out):
    rig=json.loads(rig_report.read_text());p=json.loads(plan.read_text());s=json.loads(sheet.read_text());f=json.loads(fit.read_text())
    if rig["format"]!="SERA_EXTERNAL_RIGID_HIERARCHY_V8" or rig["output_sha256"]["rigid_candidate.blend"]!=sha(blend) or rig["source_fit_report_sha256"]!=sha(fit) or f["plan_sha256"]!=sha(plan) or f["v4_sha256"]!=sha(sheet) or s["plan_sha256"]!=sha(plan) or s["source_sha256"]!=p["source_sha256"]:raise ValueError("V8 source provenance")
    if any(x["registration"]!="blocked" for x in (rig,p,s,f)):raise ValueError("registration")
    if sha(textured)!="622fe14c849d3921438e3ed9b29bfb975de953a95b39bbd02cad9ae257e7cf05":raise ValueError("texture source digest")
    d,raw=glb(textured)
    if len(d["meshes"])!=1 or len(d["meshes"][0]["primitives"])!=1 or any(any(k in n for k in ("matrix","translation","rotation","scale")) for n in d["nodes"]):raise ValueError("unsupported source structure")
    pr=d["meshes"][0]["primitives"][0];at=pr["attributes"]
    if pr.get("mode",4)!=4 or pr.get("material")!=0 or d["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]["index"]!=0:raise ValueError("material contract")
    v=access(d,raw,at["POSITION"]);uv=access(d,raw,at["TEXCOORD_0"]);ix=[a[0] for a in access(d,raw,pr["indices"])]
    if len(v)!=len(uv) or len(ix)!=len(p["triangles"])*3:raise ValueError("source counts")
    kd=KDTree(len(p["vertices"]))
    for j,x in enumerate(p["vertices"]):kd.insert(Vector(x),j)
    kd.balance();mapped=[];errors=[]
    for x in v:
        _,j,dist=kd.find(Vector(x))
        if dist>1e-6:raise ValueError("source geometry mismatch")
        mapped.append(j);errors.append(dist)
    if set(mapped)!=set(range(len(p["vertices"]))):raise ValueError("vertex coverage")
    lookup={}
    for j in range(0,len(ix),3):
        a=ix[j:j+3];ids=tuple(sorted(mapped[i] for i in a))
        if len(set(ids))!=3 or ids in lookup:raise ValueError("duplicate triangle")
        lookup[ids]={mapped[i]:uv[i] for i in a}
    source=[lookup[tuple(sorted(t))] for t in p["triangles"]]
    if len(lookup)!=len(source) or len(set(tuple(sorted(t)) for t in p["triangles"]))!=len(source):raise ValueError("triangle bijection")
    jpeg,mime=atlas(d,raw)
    if mime!="image/jpeg":raise ValueError("atlas format")
    out.mkdir(parents=True,exist_ok=False);jpg=out/"source_basecolor.jpg";jpg.write_bytes(jpeg)
    bpy.ops.wm.open_mainfile(filepath=str(blend));bpy.context.view_layer.update()
    meshes={o.name:o for o in bpy.context.scene.objects if o.type=="MESH"}
    rows={x["name"]:x for x in s["parts"]}
    if set(meshes)!=set(rows)|R02 or len(meshes)!=33:raise ValueError("mesh coverage")
    pivots={o.name:(o.parent.name if o.parent else None,tuple(tuple(r) for r in o.matrix_world)) for o in bpy.context.scene.objects if o.type=="EMPTY"}
    if set(pivots)!={r["name"] for r in rig["pivots"]}:raise ValueError("pivot coverage")
    before={n:geometry(o) for n,o in meshes.items()};owners={n:o.parent.name for n,o in meshes.items()}
    image=bpy.data.images.load(str(jpg),check_existing=False);image.name="SERA_user_basecolor";image.colorspace_settings.name="sRGB";image.pack()
    if tuple(image.size)!=(2048,2048):raise ValueError("image dimensions")
    mat=bpy.data.materials.new("SERA_user_atlas_V13");mat.use_nodes=True
    nodes=mat.node_tree.nodes;bs=nodes.get("Principled BSDF")
    bs.inputs["Metallic"].default_value=0;bs.inputs["Roughness"].default_value=.9
    tex=nodes.new("ShaderNodeTexImage");tex.image=image;tex.interpolation="Linear"
    mat.node_tree.links.new(tex.outputs["Color"],bs.inputs["Base Color"])
    scale=f["scale_to_m"];floor=min(x[1] for x in p["vertices"]);records=[];covered=[];count_seams=0;count_diagonals=0;total_uv_corners=0
    for n,row in rows.items():
        o=meshes[n];m=o.data;origin=row["vertex_origin"];polys=row["polygons"];links=row["lineage"]
        ids=sorted({i for face in polys for i in face});compact={i:j for j,i in enumerate(ids)}
        old_faces=[[compact[i] for i in face] for face in polys]
        if old_faces!=[list(q.vertices) for q in m.polygons] or len(ids)!=len(m.vertices):raise ValueError("V8 polygon lineage "+n)
        for j,i in enumerate(ids):
            x,y,z=p["vertices"][origin[i]]
            if (o.matrix_world@m.vertices[j].co-Vector((x*scale,-z*scale,(y-floor)*scale))).length>2e-6:raise ValueError("V8 vertex lineage "+n)
        m.calc_loop_triangles();tess={}
        for t in m.loop_triangles:tess.setdefault(t.polygon_index,set()).add(tuple(sorted(t.vertices)))
        result=[];uv_rows=[];seams=0;diagonals=0
        for pi,(face,link) in enumerate(zip(old_faces,links)):
            covered.extend(link);src_to_local={origin[ids[i]]:i for i in face}
            if set(src_to_local)!={i for j in link for i in p["triangles"][j]}:raise ValueError("polygon face lineage")
            uv_by_source=[source[j] for j in link]
            src_tris=[[src_to_local[i] for i in p["triangles"][j]] for j in link]
            seam=len(link)==2 and any(max(abs(a-b) for a,b in zip(uv_by_source[0][i],uv_by_source[1][i]))>1e-7 for i in uv_by_source[0].keys()&uv_by_source[1].keys())
            diagonal=len(link)==2 and tess[pi]!={tuple(sorted(t)) for t in src_tris}
            if seam or diagonal:
                seams+=int(seam);diagonals+=int(diagonal)
                for tri,mapping in zip(winding(face,src_tris),uv_by_source):
                    result.append(tri);uv_rows.append([mapping[origin[ids[i]]] for i in tri])
            else:
                mapping={i:q for a in uv_by_source for i,q in a.items()}
                result.append(face);uv_rows.append([mapping[origin[ids[i]]] for i in face])
        new=bpy.data.meshes.new(n+"_UV13");new.from_pydata([tuple(v.co) for v in m.vertices],[],result)
        if new.validate(verbose=False):raise ValueError("UV mesh validation modified geometry")
        new.update();new.materials.append(mat);layer=new.uv_layers.new(name="UVMap")
        for poly,values in zip(new.polygons,uv_rows):
            if len(poly.loop_indices)!=len(values):raise ValueError("loop count")
            poly.use_smooth=False
            for li,(u,v) in zip(poly.loop_indices,values):
                if not math.isfinite(u) or not math.isfinite(v):raise ValueError("nonfinite UV")
                layer.data[li].uv=(u,1-v);total_uv_corners+=1
        new.calc_loop_triangles()
        exact={}
        for t in new.loop_triangles:
            keys=tuple(sorted(origin[ids[i]] for i in t.vertices))
            if keys in exact:raise ValueError("duplicate output triangle")
            exact[keys]={origin[ids[new.loops[li].vertex_index]]:(layer.data[li].uv.x,1-layer.data[li].uv.y) for li in t.loops}
        if set(exact)!={tuple(sorted(p["triangles"][j])) for link in rows[n]["lineage"] for j in link}:raise ValueError("source triangle restore "+n)
        for key,mapping in exact.items():
            if any(max(abs(a-b) for a,b in zip(v,lookup[key][i]))>1e-7 for i,v in mapping.items()):raise ValueError("UV corner mismatch")
        old_count=len(m.polygons);o.data=new;o["texture_source_sha256"]=sha(textured)
        count_seams+=seams;count_diagonals+=diagonals
        records.append({"mesh":n,"original_faces":old_count,"textured_faces":len(new.polygons),"quads_retained":sum(len(q.vertices)==4 for q in new.polygons),"seam_quads_split":seams,"diagonal_quads_split":diagonals,"source_triangles":len(exact)})
    bpy.context.view_layer.update()
    if sorted(covered)!=list(range(len(source))):raise ValueError("whole source coverage")
    for n,o in meshes.items():
        now=geometry(o)
        if now[0]!=before[n][0] or now[2]!=before[n][2] or owners[n]!=o.parent.name or (n in R02 and now!=before[n]):raise ValueError("V8 position/rig changed")
    if pivots!={o.name:(o.parent.name if o.parent else None,tuple(tuple(r) for r in o.matrix_world)) for o in bpy.context.scene.objects if o.type=="EMPTY"}:raise ValueError("pivot changed")
    b=out/"textured_candidate.blend";g=out/"textured_candidate.glb"
    bpy.ops.wm.save_as_mainfile(filepath=str(b));bpy.ops.export_scene.gltf(filepath=str(g),export_format="GLB",export_extras=True)
    preserve_atlas(g,jpeg)
    report={"format":"SERA_EXTERNAL_TEXTURE_TRANSFER_V13","registration":"blocked","source_blend_sha256":sha(blend),"source_rig_report_sha256":sha(rig_report),"texture_source_sha256":sha(textured),"image_sha256":hashlib.sha256(jpeg).hexdigest(),"image_dimensions":[2048,2048],"source_triangles":len(source),"matched_vertices":len(set(mapped)),"max_input_coordinate_error":max(errors),"mesh_count":len(meshes),"pivot_count":len(pivots),"seam_quads_split":count_seams,"diagonal_quads_split":count_diagonals,"uv_corners":total_uv_corners,"body_rows":records,"output_sha256":{x.name:sha(x) for x in (b,g,jpg)},"limitations":["User atlas only; not material region masks, wear, emission or recolor approval","V8 positions, transforms and R02 retained; source triangles restored at UV or tessellation boundaries only","Original V8 editing BLEND retained separately; no game registration"]}
    (out/"texture_report.json").write_text(json.dumps(report,indent=2))
if __name__=="__main__":
    build(*(Path(x).resolve() for x in sys.argv[sys.argv.index("--")+1:]))

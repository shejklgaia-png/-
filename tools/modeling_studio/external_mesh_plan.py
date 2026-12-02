"""Read-only source inspection and conservative planar-quad candidate planning."""
import argparse, hashlib, json, re
from pathlib import Path
import numpy as np
import trimesh

def plan(source, assignment):
    digest=hashlib.sha256(source.read_bytes()).hexdigest()
    a=json.loads(assignment.read_text(encoding='utf-8'))
    if a['source_sha256']!=digest: raise ValueError('source hash mismatch')
    scene=trimesh.load(source,force='scene',process=False)
    if len(scene.graph.nodes_geometry)!=1: raise ValueError('one mesh node required')
    m=scene.to_geometry(); v=np.asarray(m.vertices); f=np.asarray(m.faces)
    if not len(f) or not np.isfinite(v).all(): raise ValueError('invalid geometry')
    if getattr(m.visual,'uv',None) is not None or m.visual.kind in ('vertex','face'):
        raise ValueError('V2 geometry-only: UV/colored input needs separate preservation route')
    labels=trimesh.graph.connected_component_labels(m.edges,node_count=len(v))
    groups=sorted((np.flatnonzero(labels[f[:,0]]==i) for i in np.unique(labels[f[:,0]])),key=lambda x:(-len(x),int(x[0])))
    ids=[i for g in a['groups'].values() for i in g]
    if any(type(i) is not int for i in ids) or sorted(ids)!=list(range(len(groups))): raise ValueError('component coverage')
    edges={}
    for i,face in enumerate(f):
        for x,y in zip(face,np.roll(face,-1)):
            edges.setdefault(tuple(sorted((int(x),int(y)))),[]).append(i)
    normal=m.face_normals; scale=float(np.linalg.norm(np.ptp(v,axis=0))); options=[]
    for e,fs in edges.items():
        if len(fs)!=2: continue
        i,j=fs
        if np.dot(normal[i],normal[j])<np.cos(np.deg2rad(1.0)): continue
        directed=[]
        for n in fs:
            directed.extend((int(x),int(y)) for x,y in zip(f[n],np.roll(f[n],-1)) if tuple(sorted((int(x),int(y))))!=e)
        nxt=dict(directed)
        if len(nxt)!=4: continue
        q=[min(nxt)]
        for _ in range(3):
            if q[-1] not in nxt: break
            q.append(nxt[q[-1]])
        if len(set(q))!=4 or nxt.get(q[-1])!=q[0]: continue
        p=v[q]; n=normal[i]
        if max(abs((p-p[0])@n))>scale*1e-5: continue
        d=np.roll(p,-1,axis=0)-p
        if min(np.einsum('ij,j->i',np.cross(d,np.roll(d,-1,axis=0)),n))<=scale**2*1e-10: continue
        options.append((float(np.dot(normal[i],normal[j])),i,j,q))
    used=set(); pairs={}
    for _,i,j,q in sorted(options,key=lambda t:(-t[0],t[1],t[2])):
        if i in used or j in used: continue
        used.update((i,j)); pairs[i]=(j,q)
    second={j for j,q in pairs.values()}; parts=[]
    for name,cs in a['groups'].items():
        if not re.fullmatch(r'[A-Za-z0-9_]+',name) or not cs: raise ValueError('invalid/empty part')
        face_ids=sorted(int(i) for c in cs for i in groups[c]); polygons=[]; lineage=[]
        for i in face_ids:
            if i in second: continue
            if i in pairs:
                j,q=pairs[i]; polygons.append(q); lineage.append([i,j])
            else: polygons.append(f[i].tolist()); lineage.append([i])
        p=v[np.unique(f[face_ids])]
        parts.append({'name':name,'component_ids':cs,'source_faces':face_ids,'candidate_polygons':polygons,'lineage':lineage,'bounds':[p.min(0).tolist(),p.max(0).tolist()], 'quads':sum(len(x)==4 for x in polygons),'triangles_remaining':sum(len(x)==3 for x in polygons)})
    return {'format':'SERA_EXTERNAL_MESH_PLAN_V2','source_sha256':digest,'trimesh_version':trimesh.__version__,'status':'unapproved_plan','registration':'blocked','coordinate_system':'glTF Y up; anatomical sides, forward and scale pending','vertices':v.tolist(),'triangles':f.tolist(),'parts':parts,'summary':{'source_triangles':len(f),'source_vertices':len(v),'components':len(groups),'parts':len(parts),'candidate_quads':len(pairs),'remaining_triangles':len(f)-2*len(pairs),'boundary_edges':sum(len(x)==1 for x in edges.values()),'nonmanifold_edges':sum(len(x)>2 for x in edges.values())},'limitations':['No UV or vertex color processing; source materials not reproduced','No hole filling, weld, cuts or automatic joint fit','Quad candidates are not approved quad topology','No native rendering or motion approval']}

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('source',type=Path);p.add_argument('assignment',type=Path);p.add_argument('output',type=Path);a=p.parse_args(); result=plan(a.source,a.assignment)
    with a.output.open('x',encoding='utf-8') as f: json.dump(result,f,ensure_ascii=False,separators=(',',':'))

"""SERA external GLB intake: read-only geometry inspection, no registration."""
import argparse, hashlib, json
from pathlib import Path
import numpy as np
import trimesh


def inspect(source):
    scene = trimesh.load(source, force='scene', process=False)
    if len(scene.graph.nodes_geometry) != 1:
        raise ValueError('V1 requires one mesh node; review multi-node models separately')
    mesh = scene.to_geometry()
    v, f = mesh.vertices, mesh.faces
    if not len(f) or not np.isfinite(v).all():
        raise ValueError('Empty or non-finite geometry')
    labels = trimesh.graph.connected_component_labels(mesh.edges, node_count=len(v))
    groups = sorted((np.flatnonzero(labels[f[:,0]] == i) for i in np.unique(labels[f[:,0]])), key=lambda a: (-len(a), int(a[0])))
    edges, counts = np.unique(np.sort(mesh.edges,axis=1),axis=0,return_counts=True)
    components=[]
    for i, fs in enumerate(groups):
        p = v[np.unique(f[fs])]
        components.append({'id':i,'face_count':len(fs),'bounds':[p.min(0).tolist(),p.max(0).tolist()], 'source_face_indices':fs.tolist()})
    return {'format':'SERA_EXTERNAL_GLB_INTAKE_V1','source_sha256':hashlib.sha256(Path(source).read_bytes()).hexdigest(),'status':'unapproved_intake','coordinate_system':'glTF Y up; front and scale require review','vertices':len(v),'triangles':len(f),'bounds':mesh.bounds.tolist(),'boundary_edges':int((counts==1).sum()),'nonmanifold_edges':int((counts>2).sum()),'zero_area_faces':int((mesh.area_faces<=1e-15).sum()),'components':components,'gates':{'quad_authoring':'pending','material_separation':'pending','common_connector_r02':'pending','rig_motion_collision':'pending','native_preview':'pending','registration':'blocked'}}


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('source',type=Path);p.add_argument('output',type=Path);p.add_argument('--assignment',type=Path);a=p.parse_args()
    report=inspect(a.source)
    if a.assignment:
        assignment=json.loads(a.assignment.read_text(encoding='utf-8'))
        if assignment['source_sha256']!=report['source_sha256']: raise ValueError('Source hash mismatch')
        ids=[int(i) for group in assignment['groups'].values() for i in group]
        if sorted(ids)!=list(range(len(report['components']))): raise ValueError('Assign each component exactly once')
        report['assignment']=assignment
    a.output.parent.mkdir(parents=True,exist_ok=True)
    with a.output.open('x',encoding='utf-8') as file: json.dump(report,file,ensure_ascii=False,indent=2)

if __name__=='__main__': main()

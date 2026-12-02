"""Modesta Blender-only candidate builder. Never registers equipment."""
import hashlib, json, sys, re
from pathlib import Path
import bpy
import bmesh

def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()

def make_mesh(name, verts, faces):
    ids=sorted({i for f in faces for i in f})
    remap={i:k for k,i in enumerate(ids)}
    mesh=bpy.data.meshes.new(name)
    # glTF (x,y,z) to Blender (x,-z,y), proper rotation.
    mesh.from_pydata([(verts[i][0],-verts[i][2],verts[i][1]) for i in ids],[],[[remap[i] for i in f] for f in faces])
    if mesh.validate(verbose=False):
        raise ValueError('invalid source geometry in '+name)
    mesh.update()
    obj=bpy.data.objects.new(name,mesh); bpy.context.collection.objects.link(obj)
    obj['candidate_only']=True
    for poly in mesh.polygons: poly.use_smooth=False
    return obj

def build(source, plan_path, output):
    d=json.loads(plan_path.read_text(encoding='utf-8'))
    if d['format']!='SERA_EXTERNAL_MESH_PLAN_V2' or sha(source)!=d['source_sha256']:
        raise ValueError('source/plan mismatch')
    v,f=d['vertices'],d['triangles']; parts=d['parts']
    if sorted(i for p in parts for i in p['source_faces'])!=list(range(len(f))): raise ValueError('face coverage')
    names=[p['name'] for p in parts]
    if len(set(names))!=len(names) or any(not re.fullmatch(r'[A-Za-z0-9_]+',n) for n in names): raise ValueError('part names')
    for p in parts:
        if len(p['lineage'])!=len(p['candidate_polygons']) or sorted(i for a in p['lineage'] for i in a)!=sorted(p['source_faces']): raise ValueError('lineage coverage')
        for poly,ids in zip(p['candidate_polygons'],p['lineage']):
            if len(ids) not in (1,2) or len(poly)!=len(ids)+2 or set(poly)!={i for j in ids for i in f[j]}:
                raise ValueError('invalid face lineage')
    output.mkdir(parents=True,exist_ok=False)
    result={'source_sha256':sha(source),'plan_sha256':sha(plan_path),'registration':'blocked','variants':{},'limitations':['Geometry-only; no source materials, UV, rig or physical joint fit','Repair is diagnosis only; no global weld/hole fill','Not native game preview or approved all-quad topology']}
    for variant in ('split_exact','quad_candidate'):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        report=[]
        for p in parts:
            faces=[f[i] for i in p['source_faces']] if variant=='split_exact' else p['candidate_polygons']
            obj=make_mesh(p['name'],v,faces)
            bm=bmesh.new()
            try:
                bm.from_mesh(obj.data)
                report.append({'name':obj.name,'vertices':len(bm.verts),'faces':len(bm.faces),'quads':sum(len(x.verts)==4 for x in bm.faces),'triangles':sum(len(x.verts)==3 for x in bm.faces),'boundary_edges':sum(e.is_boundary for e in bm.edges),'nonmanifold_edges':sum(len(e.link_faces)>2 for e in bm.edges),'zero_area_faces':sum(x.calc_area()<=1e-15 for x in bm.faces)})
            finally: bm.free()
        blend=output/(variant+'.blend'); glb=output/(variant+'.glb')
        bpy.ops.wm.save_as_mainfile(filepath=str(blend))
        bpy.ops.export_scene.gltf(filepath=str(glb),export_format='GLB')
        result['variants'][variant]={'parts':report,'blend_sha256':sha(blend),'glb_sha256':sha(glb)}
    (output/'candidate_report.json').write_text(json.dumps(result,indent=2),encoding='utf-8')

if __name__=='__main__':
    source,plan,output=map(Path,sys.argv[sys.argv.index('--')+1:])
    build(source.resolve(),plan.resolve(),output.resolve())

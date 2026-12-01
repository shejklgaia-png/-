"""Bind stable authoring IDs to real Blender mesh and project them on review images."""
import json
import math
from xml.sax.saxutils import escape
from quad_authoring import require
from mesh_edit_session import edge, fingerprint

def bind(objects,states,out):
    from mathutils import Vector
    from mathutils.kdtree import KDTree
    nodes={o.name:o for o in objects}
    report={}
    constraint_path=out/"edit_constraints.json"
    constraints=json.loads(constraint_path.read_text(encoding="utf-8"))["parts"] if constraint_path.exists() else {}
    actual_constraints={}
    for name,s in states.items():
        obj=nodes[name]; data=obj.data
        require(len(data.vertices)==len(s["vertices"]) and len(data.polygons)==len(s["faces"]),"actual topology changed: "+name)
        ids=list(s["vertices"])
        tree=KDTree(len(ids))
        for i,k in enumerate(ids): tree.insert(Vector(s["vertices"][k]),i)
        tree.balance()
        mapped={}
        for v in data.vertices:
            nearest=tree.find_n(v.co,min(2,len(ids)))
            _,i,d=nearest[0]
            require(d<=1e-6 and (len(nearest)==1 or nearest[1][2]>1e-6),"ambiguous actual vertex mapping")
            mapped[v.index]=ids[i]
        require(len(set(mapped.values()))==len(ids),"non-bijective vertex mapping")
        lookup={frozenset(f):k for k,f in s["faces"].items()}
        fids={p.index:lookup[frozenset(mapped[i] for i in p.vertices)] for p in data.polygons}
        require(len(set(fids.values()))==len(s["faces"]),"non-bijective face mapping")
        for key,domain,values in (("modesta_vertex_id","POINT",mapped),("modesta_face_id","FACE",fids)):
            attr=data.attributes.new(name=key,type="INT",domain=domain)
            for i,v in values.items(): attr.data[i].value=int(v[1:])
        eids={e.index:edge(*(mapped[i] for i in e.vertices)) for e in data.edges}
        rows=[]
        by_edge={}
        for p in data.polygons:
            for a,b in p.edge_keys: by_edge.setdefault(tuple(sorted((a,b))),[]).append(p.index)
            points=[data.vertices[i].co for i in p.vertices]
            normal=p.normal.normalized()
            lengths=[(points[(i+1)%4]-points[i]).length for i in range(4)]
            rows.append({"id":fids[p.index],"area_m2":p.area,"normal_local":list(normal),
                         "edge_ratio":max(lengths)/max(min(lengths),1e-12),
                         "plane_residual_m":max(abs((q-p.center).dot(normal)) for q in points)})
        angles=[]
        for e in data.edges:
            a,b=e.vertices; attached=by_edge.get(tuple(sorted((a,b))),[])
            angle=None
            if len(attached)==2:
                angle=math.degrees(data.polygons[attached[0]].normal.angle(data.polygons[attached[1]].normal))
            angles.append({"id":eids[e.index],"length_m":(data.vertices[a].co-data.vertices[b].co).length,"dihedral_deg":angle,
                           "faces":[fids[i] for i in attached]})
        if name in constraints:
            from constrained_edit import verify_actual
            actual_state={"vertices":{mapped[v.index]:list(v.co) for v in data.vertices},"faces":s["faces"]}
            actual_constraints[name]=verify_actual(actual_state,constraints[name])
        report[name]={"state_sha256":fingerprint(s),"vertices":mapped,"faces":fids,"edges":eids,
                      "face_metrics":rows,"edge_metrics":angles}
    (out/"edit_actual_mesh.json").write_text(json.dumps({"format":"SERA_EDIT_ACTUAL_V3","parts":report,"limits":"Local coordinates, no aesthetic or collision approval."},indent=2),encoding="utf-8")
    if constraints:
        passed=set(actual_constraints)==set(constraints) and all(r["passed"] for r in actual_constraints.values())
        (out/"edit_constraints_actual.json").write_text(json.dumps({"passed":passed,"parts":actual_constraints},indent=2),encoding="utf-8")
        require(passed,"actual Blender constraint gate failed")
    return report

def project(objects,report,scene,camera,resolution,out,view,visible=False):
    from mathutils import Vector
    from bpy_extras.object_utils import world_to_camera_view
    nodes={o.name:o for o in objects}
    records={}
    for name,meta in report.items():
        obj=nodes[name]; data=obj.data
        def point(co):
            p=world_to_camera_view(scene,camera,obj.matrix_world@co)
            return [p.x*resolution,(1-p.y)*resolution,p.z]
        records[name]={
            "vertex":{meta["vertices"][v.index]:point(v.co) for v in data.vertices},
            "edge":{meta["edges"][e.index]:point(sum((data.vertices[i].co for i in e.vertices),Vector())/2) for e in data.edges},
            "face":{meta["faces"][p.index]:point(p.center) for p in data.polygons}}
    folder=out/"edit_views";folder.mkdir(exist_ok=True)
    (folder/(view+".json")).write_text(json.dumps(records,indent=2),encoding="utf-8")
    if visible:
        from visible_edit_map import render_map
        render_map(objects,report,scene,camera,resolution,out,view,records)
    # Highlight measured warped quads, regardless of whether constraints are enabled.
    # This is an x-ray diagnostic overlay; hidden surfaces are not occlusion-tested.
    heat=[f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 {resolution} {resolution}">',f'<image xlink:href="../{view}.png" width="{resolution}" height="{resolution}"/>']
    for name,meta in report.items():
        obj=nodes[name]; data=obj.data
        metrics={f["id"]:f["plane_residual_m"] for f in meta["face_metrics"]}
        for p in data.polygons:
            ident=meta["faces"][p.index]; residual=metrics[ident]
            if residual<=.0001: continue
            coords=[world_to_camera_view(scene,camera,obj.matrix_world@data.vertices[i].co) for i in p.vertices]
            if any(q.z<=0 for q in coords): continue
            xy=" ".join(f"{q.x*resolution:.2f},{(1-q.y)*resolution:.2f}" for q in coords)
            x,y,z=records[name]["face"][ident]
            color="#ff6548" if residual>.0005 else "#ffcf66"
            heat.append(f'<polygon points="{xy}" fill="{color}" fill-opacity=".27" stroke="{color}" stroke-width="1.5"/>')
            heat.append(f'<text x="{x:.2f}" y="{y:.2f}" font-size="11" fill="white" stroke="#101b24" stroke-width="2" paint-order="stroke">{escape(name+" "+ident)} {residual*1000:.3f}mm</text>')
    heat.append("</svg>")
    (folder/(view+"_planarity.svg")).write_text("\\n".join(heat),encoding="utf-8")
    # Separate layers keep vertex, edge and face labels readable. Occlusion is
    # intentionally not inferred; hidden elements can overlap visible labels.
    for kind in ("vertex","edge","face"):
        labels=[]
        for part,items in records.items():
            for ident,(x,y,z) in items[kind].items():
                if 0<=x<=resolution and 0<=y<=resolution and z>0:
                    labels.append((z,x,y,part+" "+ident))
        labels.sort(reverse=True)
        svg=[f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 {resolution} {resolution}">',
             f'<image xlink:href="../{view}.png" width="{resolution}" height="{resolution}"/>',
             '<g font-family="monospace" font-size="10" fill="#fff" stroke="#101b24" stroke-width="2" paint-order="stroke">']
        for _,x,y,label in labels[-500:]:
            svg.append(f'<circle cx="{x:.2f}" cy="{y:.2f}" r="2" fill="#6ee7ff"/><text x="{x+3:.2f}" y="{y-3:.2f}">{escape(label)}</text>')
        svg.extend(['</g>','</svg>'])
        (folder/(view+"_"+kind+".svg")).write_text("\n".join(svg),encoding="utf-8")

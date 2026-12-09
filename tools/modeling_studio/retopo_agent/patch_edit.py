"""Explicit, unpainted local quad patch rebuild. Boundary geometry cannot move."""
from collections import Counter
from math import isfinite
import bmesh
from mathutils import Vector

def directed_boundary(rows):
    counts=Counter()
    for f in rows:
        for u,v in zip(f,f[1:]+f[:1]):
            if u==v: raise ValueError("Collapsed edge")
            counts[u,v]+=1
    result=set()
    for (u,v),n in counts.items():
        reverse=counts[v,u]
        if n>1 or reverse>1: raise ValueError("Duplicate directed edge")
        if not reverse: result.add((u,v))
    return result

def rebuild(bm, plan):
    if len(bm.loops.layers.uv) or len(bm.verts.layers.deform):
        raise ValueError("V3 patch only supports unpainted, unweighted geometry")
    bm.faces.ensure_lookup_table()
    bm.verts.ensure_lookup_table()
    faces=list(bm.faces); verts=list(bm.verts)
    ids=plan["remove_faces"]
    if not ids or len(set(ids))!=len(ids) or any(type(i)!=int or not 0<=i<len(faces) for i in ids):
        raise ValueError("Invalid source face IDs")
    old=[faces[i] for i in ids]
    oldset=set(old)
    material=old[0].material_index
    if any(f.material_index!=material for f in old):
        raise ValueError("Patch crosses a material boundary")
    oldrows=[[v.index for v in f.verts] for f in old]
    boundary=directed_boundary(oldrows)
    if not boundary: raise ValueError("Patch must retain an explicit boundary")
    fixed={v for e in boundary for v in e}
    region={v for f in old for v in f.verts}
    # Any vertex shared outside the patch is fixed, including point-only contact.
    fixed.update(v.index for v in region if any(f not in oldset for f in v.link_faces))
    for e in {e for f in old for e in f.edges}:
        if all(f in oldset for f in e.link_faces) and len(e.link_faces)==2 and (e.seam or not e.smooth):
            raise ValueError("Patch removes a protected internal edge")
    created=plan.get("new_vertices",{})
    moved=plan.get("move_vertices",{})
    positions={v.index:v.co.copy() for v in region}
    for key,xyz in moved.items():
        i=int(key)
        if i in fixed or i not in positions: raise ValueError("Cannot move protected or external vertex")
        if len(xyz)!=3 or not all(isfinite(x) for x in xyz): raise ValueError("Invalid position")
        positions[i]=Vector(xyz)
    for key,xyz in created.items():
        if not isinstance(key,str) or not key.startswith("new:") or len(xyz)!=3 or not all(isfinite(x) for x in xyz):
            raise ValueError("Invalid new vertex")
        positions[key]=Vector(xyz)
    rows=plan["quads"]
    if not rows or any(len(f)!=4 or len(set(f))!=4 or any(v not in positions for v in f) for f in rows):
        raise ValueError("Only explicit four-corner faces allowed")
    if directed_boundary(rows)!=boundary: raise ValueError("Patch boundary or winding changed")
    used={v for f in rows for v in f}
    if not fixed<=used or not set(created)<=used: raise ValueError("Unused protected/new vertices")
    for row in rows:
        q=[positions[i] for i in row]
        n=(q[1]-q[0]).cross(q[2]-q[0])
        if n.length<=1e-12: raise ValueError("Degenerate face")
        n.normalize()
        diag=max((a-b).length for a in q for b in q)
        if max(abs((v-q[0]).dot(n)) for v in q)>diag*0.001:
            raise ValueError("Nonplanar new quad")
        if any((q[i]-q[i-1]).cross(q[(i+1)%4]-q[i]).dot(n)<=1e-12 for i in range(4)):
            raise ValueError("Nonconvex new quad")
    # No duplicate face or disconnected island is allowed.
    adjacency={i:set() for i in range(len(rows))}
    edge_faces={}
    for i,row in enumerate(rows):
        for u,v in zip(row,row[1:]+row[:1]):
            edge_faces.setdefault(frozenset((u,v)),[]).append(i)
    for members in edge_faces.values():
        if len(members)==2:
            a,b=members; adjacency[a].add(b); adjacency[b].add(a)
    visited={0}; stack=[0]
    while stack:
        for j in adjacency[stack.pop()]-visited:
            visited.add(j); stack.append(j)
    if len(visited)!=len(rows): raise ValueError("Disconnected replacement patch")
    refs={v.index:v for v in region}
    internal_edges=[e for e in {e for f in old for e in f.edges} if len(e.link_faces)==2 and all(f in oldset for f in e.link_faces)]
    for f in old: bm.faces.remove(f)
    for e in internal_edges:
        if e.is_valid and not e.link_faces: bm.edges.remove(e)
    for key in moved: refs[int(key)].co=positions[int(key)]
    for key in created: refs[key]=bm.verts.new(positions[key])
    for row in rows:
        f=bm.faces.new([refs[i] for i in row]); f.material_index=material; f.smooth=False
    for v in region:
        if v.is_valid and not v.link_edges: bm.verts.remove(v)
    bm.normal_update()

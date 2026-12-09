"""Propose disjoint triangle pairs from a Modesta inspection, never edit geometry.
NetworkX maximum-weight matching, with convexity, planarity and corner checks.
"""
import argparse
import json
import math
from collections import Counter
from pathlib import Path
import networkx as nx

def sub(a,b): return tuple(x-y for x,y in zip(a,b))
def dot(a,b): return sum(x*y for x,y in zip(a,b))
def cross(a,b): return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def norm(a): return math.sqrt(dot(a,a))

def score(a,b,angle_limit,warp_limit,min_corner):
    # Reconstruct the oriented perimeter, excluding the single common diagonal.
    if len(a["vertices"])!=3 or len(b["vertices"])!=3 or a["material"]!=b["material"]:
        return None
    xyz=dict(zip(a["vertices"],a["xyz"]))
    xyz.update(zip(b["vertices"],b["xyz"]))
    if len(xyz)!=4:
        return None
    edges=[(u,v) for face in (a,b) for u,v in zip(face["vertices"],face["vertices"][1:]+face["vertices"][:1])]
    counts=Counter(tuple(sorted(e)) for e in edges)
    boundary=[e for e in edges if counts[tuple(sorted(e))]==1]
    if len(boundary)!=4 or len({u for u,v in boundary})!=4:
        return None
    follow=dict(boundary)
    order=[boundary[0][0]]
    for _ in range(3):
        if order[-1] not in follow: return None
        order.append(follow[order[-1]])
    if len(set(order))!=4 or follow.get(order[-1])!=order[0]:
        return None
    pts=[xyz[i] for i in order]
    n=a["normal"]
    if norm(n)<1e-10 or norm(b["normal"])<1e-10:
        return None
    angle=math.degrees(math.acos(max(-1,min(1,dot(n,b["normal"])/(norm(n)*norm(b["normal"]))))))
    if angle>angle_limit: return None
    lengths=[norm(sub(pts[i],pts[(i+1)%4])) for i in range(4)]
    diag=max(norm(sub(x,y)) for x in pts for y in pts)
    if min(lengths)<=1e-12 or diag<=1e-12: return None
    warp=max(abs(dot(sub(x,pts[0]),n))/norm(n) for x in pts)/diag
    if warp>warp_limit: return None
    corners=[]
    for i in range(4):
        prev=sub(pts[i],pts[i-1]); nxt=sub(pts[(i+1)%4],pts[i])
        if dot(cross(prev,nxt),n)<=1e-12: return None
        cos=-dot(prev,nxt)/(norm(prev)*norm(nxt))
        corners.append(math.degrees(math.acos(max(-1,min(1,cos)))))
    if min(corners)<min_corner or max(corners)>180-min_corner: return None
    # Prefer right angles and even opposite lengths; long rectangles are allowed.
    corner_penalty=sum(abs(x-90) for x in corners)/360
    opposite_penalty=(abs(math.log(lengths[0]/lengths[2]))+abs(math.log(lengths[1]/lengths[3])))/2
    penalty=corner_penalty+0.2*opposite_penalty+0.25*angle/max(angle_limit,1e-9)+0.25*warp/warp_limit
    return max(1,round(100000/(1+penalty)))

def main():
    p=argparse.ArgumentParser()
    p.add_argument("report",type=Path)
    p.add_argument("plan",type=Path)
    p.add_argument("--max-angle",type=float,default=3)
    p.add_argument("--max-warp",type=float,default=0.001)
    p.add_argument("--min-corner",type=float,default=15)
    a=p.parse_args()
    if not 0<=a.max_angle<=30 or not 0<a.max_warp<=0.05 or not 0<a.min_corner<90:
        raise ValueError("Invalid thresholds")
    if a.plan.exists(): raise FileExistsError(a.plan)
    raw=json.loads(a.report.read_text(encoding="utf-8"))
    if raw["format"]!="SERA_RETOPO_AGENT_V1" or raw["status"]!="inspected":
        raise ValueError("Fresh inspection report required")
    ref=raw["reference"]; faces={f["id"]:f for f in ref["faces"]}
    g=nx.Graph()
    for edge in ref["edges"]:
        if len(edge["faces"])!=2 or edge["seam"] or edge["sharp"] or not edge.get("uv_continuous"):
            continue
        u,v=edge["faces"]
        w=score(faces[u],faces[v],a.max_angle,a.max_warp,a.min_corner)
        if w is not None: g.add_edge(u,v,weight=w)
    matched=[]
    for component in nx.connected_components(g):
        matched.extend(nx.algorithms.matching.max_weight_matching(g.subgraph(component),maxcardinality=True))
    pairs=sorted([sorted([u,v]) for u,v in matched])
    plan=dict(source_sha256=raw["source_sha256"],object=raw["object"],pairs=pairs,
              status="proposal_needs_visual_review",eligible_edges=g.number_of_edges(),
              unmatched_triangles=sum(len(f["vertices"])==3 for f in faces.values())-2*len(pairs),
              settings=dict(max_angle=a.max_angle,max_warp=a.max_warp,min_corner=a.min_corner))
    with a.plan.open("x",encoding="utf-8") as f: json.dump(plan,f,ensure_ascii=False,indent=2)
if __name__=="__main__":
    main()

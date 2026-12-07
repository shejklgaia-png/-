"""Optional external geometry routes, deliberately never replace approved mesh.
CAD output is millimetres (STEP); Gmsh candidate is one planar 4-corner patch.
No automatic installation, no GPL redistribution, no geometry approval."""
from face_graph import require
from pathlib import Path
def export_step(spec,out):
    import cadquery as cq
    require(not out.exists() and out.suffix.lower()==".step","new STEP path")
    solids=[]
    for p in spec["parts"]:
        pts=[cq.Vector(*(1000*x for x in v)) for v in p["vertices"]]
        faces=[]
        for f in p["faces"]:
            wire=cq.Wire.makePolygon([pts[i] for i in f],close=True)
            face=cq.Face.makeFromWires(wire);require(face.isValid(),"invalid CAD face")
            faces.append(face)
        shell=cq.Shell.makeShell(faces);solid=cq.Solid.makeSolid(shell)
        require(solid.isValid() and solid.Volume()>0,"invalid CAD solid: "+p["name"])
        solids.append(solid)
    cq.exporters.export(cq.Compound.makeCompound(solids),str(out),exportType="STEP")
def gmsh_patch(doc,swm,coords,fid,div,out):
    import gmsh
    import numpy as np
    from face_graph import write
    f=doc["faces"][fid];require(len(f["patch_faces"])==1 and 1<=div<=64,"single four-corner patch required")
    key=f["patch_faces"][0]
    rows=[r for p in swm["patches"] for r in p["faces"] if p["id"]+"/"+r["id"]==key]
    require(len(rows)==1 and len(rows[0]["vertices"])==4,"four corners required")
    xyz=np.asarray([coords[i] for i in rows[0]["vertices"]]);require(not out.exists(),"new candidate output")
    gmsh.initialize()
    try:
        gmsh.option.setNumber("General.Terminal",0)
        gmsh.model.add("sfm_candidate")
        g=gmsh.model.geo;ps=[g.addPoint(*map(float,p)) for p in xyz]
        es=[g.addLine(ps[i],ps[(i+1)%4]) for i in range(4)];loop=g.addCurveLoop(es);face=g.addPlaneSurface([loop]);g.synchronize()
        for e in es:gmsh.model.mesh.setTransfiniteCurve(e,div+1)
        gmsh.model.mesh.setTransfiniteSurface(face,cornerTags=ps);gmsh.model.mesh.setRecombine(2,face)
        gmsh.model.mesh.generate(2)
        tags,pts,_=gmsh.model.mesh.getNodes();coords_out=np.asarray(pts).reshape(-1,3)
        types,_,nodes=gmsh.model.mesh.getElements(2,face);require(list(types)==[3],"Gmsh did not emit only 4-node quads")
        ix={int(t):i for i,t in enumerate(tags)};quads=[[ix[int(t)] for t in row] for row in np.asarray(nodes[0]).reshape(-1,4)]
        n=np.asarray(f["normal"]);require(np.max(np.abs((coords_out-xyz[0])@n))<1e-7,"Gmsh plane drift")
        for p in xyz:require(np.min(np.linalg.norm(coords_out-p,axis=1))<1e-8,"corner drift")
        write(out,{"format":"SERA_SFM_GMSH_CANDIDATE_V1","face":fid,"vertices":coords_out.tolist(),"faces":quads,"divisions":div,"approved":False,"limits":"One isolated face; shared edge IDs and adjacent subdivision must be reconciled before use."})
    finally:gmsh.finalize()

"""Joint linear plane/edge/vertex constraints. CPU SciPy; exact hard constraints.
Known or explicitly authored normals only. Unknown offsets are solved together with XYZ."""
import math
import numpy as np
from scipy.linalg import lstsq,null_space
from face_graph import require,number,point,AXES
from semantic_wireframe import calibrate,project,edge_review

def solve(doc,swm,members):
    ids=list(swm["points"]);faces=doc["faces"];require(0<len(ids)<=1000,"dense solver supports up to 1000 points")
    offsets=[f for f in faces if faces[f].get("offset_m") is None]
    dim=3*len(ids)+len(offsets);require(dim<=3600,"dense solver dimension limit")
    ix={p:3*i for i,p in enumerate(ids)};di={f:3*len(ids)+i for i,f in enumerate(offsets)}
    E=[];b=[];A=[];y=[];obs=[];tags=[]
    def row(terms):
        require((len(E)+len(A)+1)*dim<=24000000 and len(E)+len(A)<30000,"solver matrix budget")
        v=np.zeros(dim)
        for i,x in terms:v[i]+=x
        return v
    def hard(terms,val,tag):
        r=row(terms);require(np.linalg.norm(r)>0,"empty hard row");E.append(r);b.append(val);tags.append(tag)
    def soft(terms,val,weight):
        r=row(terms);A.append(r*weight);y.append(val*weight)
    for fid,f in faces.items():
        n=f["normal"]
        for p in members[fid]:
            terms=[(ix[p]+i,n[i]) for i in range(3)]
            if fid in di:terms.append((di[fid],-1));d=0.
            else:d=number(f["offset_m"])
            hard(terms,d,"plane:"+fid+"/"+p)
    for p,info in swm["points"].items():
        for axis,val in info.get("fixed",{}).items():
            require(axis in "xyz" and len(axis)==1 and info.get("fixed_reason"),"fixed reason")
            hard([(ix[p]+"xyz".index(axis),1)],number(val),"fixed:"+p+"/"+axis)
        for o in info.get("observations",[]):
            l=swm["lines"][o["line"]];j=o["index"]
            require(type(j) is int and 0<=j<len(l["pixels"]),"observation index")
            view=l["view"];v=swm["views"][view];xy=point(l["pixels"][j],2)
            (ox,oy),s=calibrate(v);ax,sign=AXES[view];w=number(o.get("weight",1));require(w>0,"weight")
            obs.append((p,view,xy))
            for i,val in ((ax,sign*(xy[0]-ox)/s),(2,(oy-xy[1])/s)):
                terms=[(ix[p]+i,1)]
                if v["role"]=="protected" and (l["locked"] or o.get("hard",False)):
                    hard(terms,val,"protected:"+p+"/"+view)
                else:soft(terms,val,math.sqrt(w)*s)
    for g in swm.get("equal_coordinates",[]):
        a=g["axis"];ps=g["points"];require(a in (0,1,2) and len(set(ps))>=2 and set(ps)<=ix.keys(),"shared coordinate")
        for p in ps[1:]:hard([(ix[p]+a,1),(ix[ps[0]]+a,-1)],0,"shared:"+p)
    for lock in doc.get("linear_constraints",[]):
        require(lock.get("reason"),"constraint reason")
        kind=lock["kind"]
        if kind=="symmetry":
            a=lock["axis"];p,q=lock["points"];require(a in (0,1,2) and p!=q,"symmetry")
            for i in range(3):hard([(ix[p]+i,1),(ix[q]+i,1 if i==a else -1)],2*number(lock["center_m"]) if i==a else 0,"symmetry")
        elif kind=="collinear":
            n=np.asarray(point(lock["direction"],3));require(abs(np.linalg.norm(n)-1)<1e-6,"unit line direction")
            o=point(lock["origin"],3)
            basis=null_space(n.reshape(1,3)).T
            for p in lock["points"]:
                for v in basis:hard([(ix[p]+i,v[i]) for i in range(3)],float(v@o),"collinear:"+p)
        elif kind=="plane_distance":
            f,g=lock["faces"];require(f!=g and np.linalg.norm(np.array(faces[f]["normal"])-faces[g]["normal"])<1e-6,"parallel same-oriented planes required")
            val=number(lock["distance_m"]);terms=[]
            for k,sign in ((f,1),(g,-1)):
                if k in di:terms.append((di[k],sign))
                else:val-=sign*number(faces[k]["offset_m"])
            if terms:hard(terms,val,"plane_distance")
            else:require(abs(val)<1e-8,"fixed plane distance conflict")
        else:raise ValueError("unsupported linear constraint "+kind)
    require(len(E)+len(A)<=30000 and dim*(len(E)+len(A))<=24000000,"solver matrix budget")
    e=np.array(E,float).reshape(-1,dim);bb=np.array(b);a=np.array(A,float).reshape(-1,dim);yy=np.array(y)
    if len(E):
        x,_,rank,_=lstsq(e,bb,cond=1e-11)
        residual=e@x-bb;worst=int(np.argmax(np.abs(residual)))
        require(abs(residual[worst])<=1e-8,"inconsistent hard constraint: "+tags[worst])
        z=null_space(e,rcond=1e-11)
    else:x=np.zeros(dim);rank=0;z=np.eye(dim)
    if z.shape[1]:
        require(len(A)>0,"underconstrained geometry")
        q,_,r,svals=lstsq(a@z,yy-a@x,cond=1e-11)
        require(r==z.shape[1],"unobserved degrees of freedom: "+str(z.shape[1]-r))
        require(svals is not None and svals[-1]>0 and svals[0]/svals[-1]<1e9,"ill conditioned geometry")
        x=x+z@q
    require(np.isfinite(x).all() and (not len(E) or np.max(np.abs(e@x-bb))<=1e-8),"hard constraints drift")
    coords={p:x[ix[p]:ix[p]+3].tolist() for p in ids}
    lim=number(swm.get("max_error_px",2));require(0<=lim<=10,"point tolerance")
    errors=[]
    # Find an alternative feasible solution within the hard-equality nullspace
    # when unconstrained least squares violates protected projection disks.
    protected=[(p,v,xy) for p,v,xy in obs if swm["views"][v]["role"]=="protected"]
    if z.shape[1] and any(math.dist(project(x[ix[p]:ix[p]+3],v,swm["views"][v]),xy)>lim+1e-7 for p,v,xy in protected):
        from scipy.optimize import minimize
        # Work in displacement variables scaled to millimetres for numerical conditioning.
        matrices=[];targets=[]
        for p,v,xy in protected:
            view=swm["views"][v];(ox,oy),scale=calibrate(view);ax,sign=AXES[v]
            m=np.vstack((sign*scale*z[ix[p]+ax],-scale*z[ix[p]+2]))*.001
            matrices.append(m);targets.append(np.asarray(project(x[ix[p]:ix[p]+3],v,view))-xy)
        m=np.asarray(matrices);t=np.asarray(targets);az=(a@z)*.001;res=a@x-yy
        def fun(q):rr=res+az@q;return float(rr@rr)
        def jac(q):return 2*az.T@(res+az@q)
        def cons(q):rr=t+np.einsum("ijk,k->ij",m,q);return lim*lim-np.sum(rr*rr,axis=1)
        def cj(q):rr=t+np.einsum("ijk,k->ij",m,q);return -2*np.einsum("ij,ijk->ik",rr,m)
        require(m.size<=24000000,"projection constraint budget")
        opt=minimize(fun,np.zeros(z.shape[1]),jac=jac,method="SLSQP",constraints=[{"type":"ineq","fun":cons,"jac":cj}],options={"maxiter":200,"ftol":1e-9})
        require(opt.success and np.min(cons(opt.x))>=-1e-7,"no feasible protected projection found")
        x=x+z@opt.x*.001
        require(not len(E) or np.max(np.abs(e@x-bb))<=1e-8,"protected optimization drift")
        coords={p:x[ix[p]:ix[p]+3].tolist() for p in ids}
    for p,v,xy in obs:
        error=math.dist(project(coords[p],v,swm["views"][v]),xy)
        errors.append({"point":p,"view":v,"error_px":error})
        if swm["views"][v]["role"]=="protected":require(error<=lim+1e-7,"protected point projection: "+p+"/"+v)
    solved={f:{"normal":faces[f]["normal"],"offset_m":float(x[di[f]]) if f in di else number(faces[f]["offset_m"])} for f in faces}
    # Optional inequalities are gates, not soft corrections that silently distort original.
    for c in doc.get("clearances",[]):
        n=np.asarray(point(c["direction"],3));require(abs(np.linalg.norm(n)-1)<1e-6 and c.get("reason"),"clearance direction/reason")
        a,b=c["points"];dist=float(n@(np.array(coords[b])-coords[a]))
        require(dist>=number(c["min_m"])-1e-8,"clearance violated")
    intersections=[]
    for fa,fb in doc.get("intersection_pairs",[]):
        n=np.array([solved[fa]["normal"],solved[fb]["normal"]]);d=np.array([solved[fa]["offset_m"],solved[fb]["offset_m"]])
        direction=np.cross(*n);length=np.linalg.norm(direction)
        require(length>1e-5,"parallel/near parallel intersection")
        p0,*_=lstsq(n,d)
        intersections.append({"faces":[fa,fb],"origin":p0.tolist(),"direction":(direction/length).tolist()})
    edge= edge_review(swm,coords)
    return coords,{"planes":solved,"rank":int(rank),"variables":dim,"hard_residual_m":float(np.max(np.abs(e@x-bb))) if len(E) else 0,
        "point_errors":errors,"edge_review":edge,"intersections":intersections,"limits":"Fixed normals; fit offsets/vertices jointly. Rank deficiency and infeasibility rejected. Protected point projection disks optionally searched using SLSQP. No free-normal iteration."}

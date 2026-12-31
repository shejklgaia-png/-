"""Leaves out of a high-model sector what no shot of the film can show.
The camera track comes from probe/cams.gd: one row per tenth of a second,
[t, cut, place, fov, keep, .., .., origin 3, basis 9], taken on a 1080x2520
screen: a taller phone only adds height, so this holds every narrower case."""
import json, math, numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

def track(path, place, step=2):
    rows = [r for r in json.load(open(path)) if r[2] == place]; keep = []; last = None
    for r in rows:
        o = np.array(r[7:10]); b = np.array(r[10:19]).reshape(3,3).T; z = b[:,2]; key = (o, z, r[3])
        if last is None or np.linalg.norm(o-last[0]) > .10 or z@last[1] < .9998 or abs(r[3]-last[2]) > .4 or r[1] != last[3]: keep.append((o,b,r[3],1.42 if abs(r[3]-75.417) < .1 else 1.)); last = (o,z,r[3],r[1])
    return keep

def pieces(v, gg):
    """Welded components of (n,3,3)."""
    _, at = np.unique(np.round(v.reshape(-1,3),3), axis=0, return_inverse=True); q = at.ravel().reshape(-1,3); k = q.max()+1
    n, lab = connected_components(coo_matrix((np.ones(2*len(q)),(np.r_[q[:,0],q[:,1]],np.r_[q[:,1],q[:,2]])),shape=(k,k)),directed=False); return q, lab[q[:,0]], n

def seen(v, fn, cams, blockers, min_px=2.2, W=1080, Ht=2520):
    """fn: outward face normals. Returns keep mask and the largest px per metre."""
    import trimesh; from trimesh.ray.ray_pyembree import RayMeshIntersector
    M = trimesh.Trimesh(blockers.reshape(-1,3), np.arange(len(blockers)*3).reshape(-1,3), process=False); I = RayMeshIntersector(M, scale_to_box=False)
    n = len(v); cen = v.mean(1); g = np.random.default_rng(1).dirichlet((.6,.6,.6),8); pts = np.stack([cen]+[cen+(v[:,i]-cen)*.9 for i in range(3)]+[np.einsum('i,nij->nj',w,v) for w in g],1); area = np.linalg.norm(np.cross(v[:,1]-v[:,0],v[:,2]-v[:,0]),axis=1)/2
    pts = pts+fn[:,None]*.004; ok = np.zeros(n,bool); ppm = np.zeros(n); rad = np.linalg.norm(v-cen[:,None],axis=2).max(1)
    for j,(o,b,fov,wide) in enumerate(cams):
        d = o-cen; face = (d*fn).sum(1) > 0
        l = (pts-o)@b; z = -l[:,:,2]; f = (Ht/2)/math.tan(math.radians(fov)/2); zz = np.maximum(z,.05); inn = ((z > .05)&(np.abs(l[:,:,0])*f/zz < W/2*1.10*wide)&(np.abs(l[:,:,1])*f/zz < Ht/2*1.06*wide)).any(1); c = face&inn
        p = f/np.maximum(z[:,0],.4); ppm = np.where(c,np.maximum(ppm,p),ppm); t = np.where(c&~ok)[0]
        if not len(t): continue
        for k in range(pts.shape[1]):
            if not len(t): break
            if k > 3: t = t[rad[t] > .30]
            if not len(t): break
            P = pts[t,k]; D = o-P; L = np.linalg.norm(D,axis=1); D /= L[:,None]; loc, ri, _ = I.intersects_location(P+D*.003,D,multiple_hits=False); hit = np.zeros(len(P),bool)
            if len(ri): hit[ri] = np.linalg.norm(loc-P[ri],axis=1) < L[ri]-.05
            ok[t[~hit]] = True; t = t[hit]
    q, lab, m = pieces(v, None); vis = np.zeros(q.max()+1,bool); vis[q[ok].ravel()] = True; near = vis[q].any(1) & (ppm > 0); ok = ok | near
    size = np.bincount(lab,minlength=m); any_ = np.bincount(lab,ok,m) > 0; ok |= (size[lab] <= 90)&any_[lab]&(ppm > 0)
    lo = np.full((m,3),1e9); hi = -lo
    for i in range(3): np.minimum.at(lo,lab,v[:,i]); np.maximum.at(hi,lab,v[:,i])
    ext = np.sort(hi-lo,1); pp = np.zeros(m); np.maximum.at(pp,lab,ppm); long_ = np.linalg.norm(ext,axis=1); thick = np.bincount(lab,area,m)/(3.1*np.maximum(long_,1e-6)); small = (long_*pp < min_px)|(thick*pp < .8)
    return ok & ~small[lab], ppm, ext[lab], area

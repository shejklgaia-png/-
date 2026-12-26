"""The old yard (v685) split into its loose pieces. raw/ holds the arrays that
dump_yard.gd writes from opening/environment/yard_shell.scn of commit 8f970a6."""
import os
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'raw', '')

def load(n):
    p = np.fromfile(R+n+'_0_0_t36.bin', '<f4').reshape(-1,3); nn = np.fromfile(R+n+'_0_1_t36.bin', '<f4').reshape(-1,3)
    c = np.fromfile(R+n+'_0_3_t37.bin', '<f4').reshape(-1,4); i = np.fromfile(R+n+'_0_12_t30.bin', '<i4').reshape(-1,3)
    return p, nn, c, i

def comps(n):
    p, nn, c, i = load(n); u, inv = np.unique(np.round(p,3), axis=0, return_inverse=True); inv = inv.ravel()
    t = inv[i]; e = np.r_[t[:,:2], t[:,1:]]
    k, l = connected_components(coo_matrix((np.ones(len(e)), (e[:,0], e[:,1])), shape=(len(u), len(u))))
    tl = l[t[:,0]]; out = []
    for q in range(k):
        m = tl == q; v = p[i[m]].reshape(-1,3); out.append((v.min(0), v.max(0), int(m.sum()), m))
    return p, nn, c, i, out

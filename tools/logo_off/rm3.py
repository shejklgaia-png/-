"""ベスパの前腕の「6」(材質の中の別のかたまり2つ: 本体と、切れ込みで分かれた足)を外す。 python rm3.py 元のmodular 出力先"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from rm2 import *
if __name__=='__main__':
    src,out=sys.argv[1:3]; j,B=load(src+'/vespa_r12.glb')
    for i,n,k,p,A,I,W in prims(j,B):
        if n not in('arms__Forearm_L__FrameSub','arms__Forearm_R__FrameSub'): continue
        q=comps(A['POSITION'],I); m=np.zeros(len(I),bool)
        for x in np.unique(q):
            P=A['POSITION'][I[q==x]].reshape(-1,3); N=A['NORMAL'][I[q==x]].reshape(-1,3).mean(0)
            if N[2]<-.75 and N[1]>.4 and P[:,2].max()<-.05 and np.abs(P[:,0]).min()>.1: m|=q==x; print('  ',x,(q==x).sum(),(P.min(0)*1000).round(),(P.max(0)*1000).round())
        print(n,'外す三角形',m.sum()); assert m.sum()==110; keep(j,B,p,~m)
    save(*pack(j,B),out+'/vespa_r12.glb')

"""剣先と根元が1コマで動く距離の、標準との違い(腕ごとの跳び): tipstep.py 記録…"""
import json,sys,numpy as np
D={}
for f in sys.argv[1:]:
    L=[q for q in json.load(open(f)) if q['clip']=='FLOW_1' and 'seg' in q]; D[f.split('/')[-1]]={q['tick']:np.array(q['seg']) for q in L}
for t in range(60,80): print(t,' '.join('%s 根元%3.0f 剣先%4.0f cm |'%(n[:9],*(np.linalg.norm((d[t+1]-d[t]).reshape(2,3),axis=1)*100)) for n,d in D.items() if t+1 in d))

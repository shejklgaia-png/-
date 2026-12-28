"""2つの計算の結果で、FLOW_1 の姿勢の表が同じか: same.py 名前 名前"""
import sys,pickle as pk,numpy as np
a,b=[np.asarray(pk.load(open(f'../out/{x}.pkl','rb'))['FLOW_1'][0],int) for x in sys.argv[1:3]]; print('同じ' if a.shape==b.shape and (a==b).all() else '違う 最大%d'%np.abs(a-b).max())

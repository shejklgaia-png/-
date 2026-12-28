"""ゲームが2撃目へ向けて体を足すれすれまで沈めた時の、剣先の高さの見積もり(cm): floor.py 名前 技 始め 終わり"""
import sys,pickle as pk
r,i,c=pk.load(open(f'../out/{sys.argv[1]}.pkl','rb'))[sys.argv[2]][:3]; a,b=map(int,sys.argv[3:5])
print(sys.argv[2],' '.join('%d:%d'%(t,100*(i[t]['tip'][1]-max(0,r[t,79]/1000-.05))) for t in range(a,b+1)))

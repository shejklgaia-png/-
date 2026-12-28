"""連続写真(計算だけの絵): sh.py 名前 技 出力 カメラ,… コマ,コマ,…"""
import sys; sys.path.insert(0,'/home/user/flowwork/view'); import view,pickle as pk
from multiprocessing import Pool
D=pk.load(open(f'../out/{sys.argv[1]}.pkl','rb'))[sys.argv[2]][0]; T=[int(x) for x in sys.argv[5].split(',')]; C=sys.argv[4].split(',')
def f(a): c,t=a; return view.label(view.draw(D[t],c,int(__import__("os").environ.get("SZ","260")),dist=float(__import__("os").environ.get("DI","6.6"))),f'{t} {c}')
if __name__=='__main__':
    with Pool(4) as p: o=p.map(f,[(c,t) for c in C for t in T])
    view.sheet(o,len(T),sys.argv[3])

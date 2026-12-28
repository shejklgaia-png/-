import sys,view,pickle as pk
D=pk.load(open(sys.argv[1],'rb'))['FLOW_1'][0]; f=eval(sys.argv[2]); cams=sys.argv[4].split(','); o=[]
for c in cams: o+=[view.label(view.draw(D[t],c,int(sys.argv[5]) if len(sys.argv)>5 else 230,dist=7.2),f'{t}'+('*' if t==42 else '')) for t in f]
view.sheet(o,len(f),sys.argv[3])

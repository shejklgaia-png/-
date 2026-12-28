import sys,view,pickle as pk,numpy as np
D=pk.load(open('../out/tryn.pkl','rb'))['NORMAL_S'][0]; f=[int(x) for x in np.linspace(0,147,48)]; f=sorted(set(f)|{19,60,133}); o=[]
W=17
f=f+[147]*((-len(f))%W)
for a in range(0,len(f),W):
    for c in ('back','left'): o+=[view.label(view.draw(D[t],c,200,dist=7.4),f'{t}'+('*' if t in (19,60,133) else '')) for t in f[a:a+W]]
view.sheet(o,W,'/tmp/claude-0/s/293457622661/scratchpad/n1.png')

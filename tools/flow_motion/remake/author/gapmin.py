"""剣と胴体(腰・腹・胸)の一番深い重なりと、重なるコマ数、左右の手首: gapmin.py 名前 始 終"""
import sys,subprocess,os,re
for n in sys.argv[3:]:
    t=subprocess.run(['python3','frames.py',n,sys.argv[1],sys.argv[2],'1'],capture_output=True,text=True,env={**os.environ,'DRAFT':'1'}).stdout.splitlines()[1:]; R=[]
    for l in t:
        c=l.split('|'); g=list(map(int,c[1].split())); R.append((int(c[0]),g[:3],g[4],g[5:7],int(c[3].split()[0]),int(c[4].split()[2]),int(c[5])))
    lo=[(min(g),t) for t,g,*_ in R]; print(n,'胴体 最小',min(lo),'0未満のコマ',[t for v,t in lo if v<0],'頭',min((h,t) for t,g,h,*_ in R),'もも',min((min(m),t) for t,g,h,m,*_ in R),'左手首最大',max((w,t) for t,g,h,m,e,w,k in R),'傾け最大',max((k,t) for t,g,h,m,e,w,k in R))

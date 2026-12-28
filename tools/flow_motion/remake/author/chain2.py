from mid6 import *; import pickle as pk
D={t:pk.load(open(f'../out/ch{t}.pkl','rb')) for t in (2,3,4)}; 
def world(q): P,Q,B,g=view.world(np.asarray(q['r'],float)); return g,P['Hand_L'],P['Forearm_L'],P['Hand_R']
s0=world(dict(r=pk.load(open('../out/c5.pkl','rb'))['FLOW_1'][0][43])); s5=world(dict(r=json.load(open('../out/kf/mid.json'))[0]['row']))
for t in D:
    for q in D[t]: q['w']=world(q)
seq=[[dict(w=s0,cost=0)]]+[D[t] for t in (2,3,4)]+[[dict(w=s5,cost=0)]]
print('手の移動(当たり→左下)',[round(float(np.linalg.norm(a-b)),2) for a,b in zip(s0,s5)])
def step(a,b): return 9*sum(k*(np.linalg.norm(x-y)/.1)**2 for k,x,y in zip((1,1,1),a['w'],b['w']))/3
acc=[0.]; back=[]
for A,Bk in zip(seq,seq[1:]):
    M_=np.array([[acc[i]+step(a,b)+b['cost'] for i,a in enumerate(A)] for b in Bk]); back.append(M_.argmin(1)); acc=M_.min(1)
j=0; path=[]
for t in range(4,0,-1): j=back[t-1][j]; path.append(j)
path=path[::-1][1:]; print('合計',acc)
for t,j in zip((2,3,4),path): print(t,end=' '); pr(D[t][j])
W_=[s0]+[D[t][j]['w'] for t,j in zip((2,3,4),path)]+[s5]
print('1コマの動き(cm) 握り/左手/左ひじ',[[round(100*float(np.linalg.norm(a[k]-b[k]))) for a,b in zip(W_,W_[1:])] for k in (0,1,2)])

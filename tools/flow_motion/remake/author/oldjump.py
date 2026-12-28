"""表(poses.gd)の1つの動きの、関節の1コマの回りの大きい順: oldjump.py poses.gd 名前"""
import re,sys,json,gzip,base64,numpy as np; from make import J
t=open(sys.argv[1]).read(); a=np.frombuffer(gzip.decompress(base64.b64decode(re.search(r'const FRAMES = "([^"]+)"',t)[1])),'<i2').reshape(-1,96)
j=json.loads(re.search(r'^    "'+sys.argv[2]+r'": (\{"start".*\}),?$',t,re.M)[1]); q=a[j['start']:j['start']+j['length'],:76].reshape(-1,19,4)/32767.; d=np.degrees(2*np.arccos(np.clip(np.abs((q[1:]*q[:-1]).sum(-1)),0,1)))
o=np.argsort(-d.ravel())[:8]; print(j['hits'],[(int(x//19),J[x%19],round(float(d.ravel()[x]))) for x in o])
